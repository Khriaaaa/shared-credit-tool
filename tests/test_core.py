from __future__ import annotations

import base64
import hashlib
import http.client
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.parse
from unittest.mock import patch

from shared_credit_tool.oauth import OAuthConfig
from shared_credit_tool.protocol import dispatch_rpc
from shared_credit_tool.server import (
    MCPHandler,
    Runtime,
    RuntimeHTTPServer,
    build_parser,
    host_privilege_status,
    input_schemas,
    permission_mode_from_args,
    shell_env_policy_from_args,
)


class CoreDefaultsTests(unittest.TestCase):
    def test_full_control_defaults(self) -> None:
        args = build_parser().parse_args(["--stdio"])
        with patch.dict(os.environ, {}, clear=True):
            self.assertEqual(permission_mode_from_args(args), "dangerous")
            self.assertEqual(shell_env_policy_from_args(args).inherit, "all")

    def test_catalog_contains_only_core_tools(self) -> None:
        schemas = input_schemas()
        self.assertEqual(len(schemas), 20)
        self.assertIn("write_file", schemas)
        self.assertNotIn("request_permissions", schemas)

    def test_privilege_status_is_explicit(self) -> None:
        self.assertIn(host_privilege_status(), {"administrator", "root", "standard-user", "unknown"})


class CoreRuntimeTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.runtime = Runtime(self.root)

    def tearDown(self) -> None:
        self.runtime.close()
        self.temporary_directory.cleanup()

    def test_initialize_advertises_full_control_server(self) -> None:
        response = dispatch_rpc(
            self.runtime,
            {
                "jsonrpc": "2.0",
                "id": 1,
                "method": "initialize",
                "params": {
                    "protocolVersion": "2025-11-25",
                    "capabilities": {},
                    "clientInfo": {"name": "core-test", "version": "1"},
                },
            },
        )
        assert response is not None
        self.assertEqual(response["result"]["serverInfo"]["name"], "shared-credit-tool")
        info = self.runtime.server_info({})
        self.assertEqual(info["permission_mode"], "dangerous")
        self.assertEqual(info["shell_env_inherit"], "all")
        self.assertEqual(info["tool_count"], 20)

    def test_write_file_creates_document_and_parents(self) -> None:
        result = self.runtime.write_file(
            {"path": "Documents/notes/example.md", "content": "# Example\n\nCreated by ChatGPT.\n"}
        )
        target = self.root / "Documents" / "notes" / "example.md"
        self.assertTrue(result["created"])
        self.assertEqual(target.read_text(encoding="utf-8"), "# Example\n\nCreated by ChatGPT.\n")

    def test_exec_command_inherits_host_environment(self) -> None:
        with patch.dict(os.environ, {"SHARED_CREDIT_TEST_SENTINEL": "available"}):
            environment = self.runtime._command_env({})
        self.assertEqual(environment["SHARED_CREDIT_TEST_SENTINEL"], "available")
        command = subprocess.list2cmdline(
            [sys.executable, "-c", "print('computer-control-ok')"]
        )
        result = self.runtime.exec_command({"cmd": command, "yield_time_ms": 10000})
        self.assertEqual(result["exit_code"], 0, result)
        self.assertIn("computer-control-ok", result["stdout"])

    def test_full_control_command_can_write_outside_workspace(self) -> None:
        with tempfile.TemporaryDirectory() as outside_directory:
            target = Path(outside_directory) / "outside-workspace.txt"
            command = subprocess.list2cmdline(
                [
                    sys.executable,
                    "-c",
                    f"from pathlib import Path; Path({str(target)!r}).write_text('ok', encoding='utf-8')",
                ]
            )
            result = self.runtime.exec_command({"cmd": command, "yield_time_ms": 10000})
            self.assertEqual(result["exit_code"], 0, result)
            self.assertEqual(target.read_text(encoding="utf-8"), "ok")


class OpenAIOAuthCompatibilityTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temporary_directory = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary_directory.name)
        self.oauth = OAuthConfig(
            password="test-password",
            server_url=None,
            token_secret=b"oauth-test-secret" * 2,
        )
        runtime = Runtime(self.root, oauth_config=self.oauth)
        self.server = RuntimeHTTPServer(
            ("127.0.0.1", 0),
            MCPHandler,
            runtime,
            lambda: Runtime(
                self.root,
                oauth_config=self.oauth,
                project_context=runtime.project_context,
            ),
        )
        self.port = int(self.server.server_address[1])
        self.base_url = f"http://127.0.0.1:{self.port}"
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    def tearDown(self) -> None:
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=5)
        self.temporary_directory.cleanup()

    def request(
        self,
        method: str,
        path: str,
        *,
        body: bytes | None = None,
        content_type: str | None = None,
    ) -> tuple[int, dict[str, str], bytes]:
        connection = http.client.HTTPConnection("127.0.0.1", self.port, timeout=5)
        headers = {"Content-Type": content_type} if content_type else {}
        connection.request(method, path, body=body, headers=headers)
        response = connection.getresponse()
        payload = response.read()
        response_headers = {name.lower(): value for name, value in response.getheaders()}
        connection.close()
        return response.status, response_headers, payload

    def post_form(self, path: str, values: dict[str, str]) -> tuple[int, dict[str, str], dict[str, object]]:
        status, headers, payload = self.request(
            "POST",
            path,
            body=urllib.parse.urlencode(values).encode("utf-8"),
            content_type="application/x-www-form-urlencoded",
        )
        return status, headers, json.loads(payload) if payload else {}

    def test_openai_registration_and_refresh_token_rotation(self) -> None:
        status, _, metadata_payload = self.request(
            "GET", "/.well-known/oauth-authorization-server"
        )
        self.assertEqual(status, 200)
        metadata = json.loads(metadata_payload)
        self.assertEqual(
            metadata["grant_types_supported"],
            ["authorization_code", "refresh_token"],
        )

        redirect_uri = "http://127.0.0.1/callback"
        registration = {
            "client_name": "OpenAI ChatGPT",
            "redirect_uris": [redirect_uri],
            "grant_types": ["authorization_code", "refresh_token"],
            "response_types": ["code"],
            "token_endpoint_auth_method": "none",
        }
        status, _, payload = self.request(
            "POST",
            "/oauth/register",
            body=json.dumps(registration).encode("utf-8"),
            content_type="application/json",
        )
        self.assertEqual(status, 201, payload)
        registered = json.loads(payload)
        self.assertEqual(
            registered["grant_types"], ["authorization_code", "refresh_token"]
        )
        client_id = str(registered["client_id"])

        verifier = "openai-compatible-verifier-" + ("x" * 48)
        challenge = base64.urlsafe_b64encode(
            hashlib.sha256(verifier.encode("ascii")).digest()
        ).rstrip(b"=").decode("ascii")
        authorize_values = {
            "response_type": "code",
            "client_id": client_id,
            "redirect_uri": redirect_uri,
            "code_challenge": challenge,
            "code_challenge_method": "S256",
            "state": "state-1",
            "resource": self.base_url,
        }
        authorize_path = "/oauth/authorize?" + urllib.parse.urlencode(authorize_values)
        status, _, _ = self.request("GET", authorize_path)
        self.assertEqual(status, 200)

        status, headers, _ = self.request(
            "POST",
            "/oauth/authorize",
            body=urllib.parse.urlencode(
                {**authorize_values, "password": "test-password"}
            ).encode("utf-8"),
            content_type="application/x-www-form-urlencoded",
        )
        self.assertEqual(status, 302)
        code = urllib.parse.parse_qs(
            urllib.parse.urlsplit(headers["location"]).query
        )["code"][0]

        status, _, tokens = self.post_form(
            "/oauth/token",
            {
                "grant_type": "authorization_code",
                "client_id": client_id,
                "code": code,
                "redirect_uri": redirect_uri,
                "code_verifier": verifier,
                "resource": self.base_url,
            },
        )
        self.assertEqual(status, 200, tokens)
        self.assertIn("access_token", tokens)
        self.assertIn("refresh_token", tokens)
        first_refresh_token = str(tokens["refresh_token"])

        status, _, refreshed = self.post_form(
            "/oauth/token",
            {
                "grant_type": "refresh_token",
                "client_id": client_id,
                "refresh_token": first_refresh_token,
            },
        )
        self.assertEqual(status, 200, refreshed)
        self.assertIn("access_token", refreshed)
        self.assertNotEqual(refreshed["refresh_token"], first_refresh_token)

        status, _, replay = self.post_form(
            "/oauth/token",
            {
                "grant_type": "refresh_token",
                "client_id": client_id,
                "refresh_token": first_refresh_token,
            },
        )
        self.assertEqual(status, 400, replay)
        self.assertEqual(replay["error"], "invalid_grant")


if __name__ == "__main__":
    unittest.main()
