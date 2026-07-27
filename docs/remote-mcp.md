# ChatGPT Web Access

The server listens only on `127.0.0.1:8765` and uses OAuth 2.1 Authorization
Code with PKCE by default. `scripts/start-chatgpt.ps1` places a Cloudflare HTTPS
tunnel in front of that loopback endpoint.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-chatgpt.ps1
```

The script performs four actions:

1. Requests Windows Administrator elevation through UAC when necessary.
2. Downloads the latest official `cloudflared` Windows binary when missing.
3. Starts `shared-credit-tool` with OAuth and full-control defaults.
4. Prints the OAuth password and runs the loopback Cloudflare Tunnel.

Running the launcher again detects and stops only the previous Shared Credit
Tool server and its tunnel on port 8765 before restarting. It refuses to stop
an unrelated process that owns the port.

Enable ChatGPT Developer mode, create an app from the plus button at
[ChatGPT Plugins](https://chatgpt.com/plugins), and use the tunnel URL with
`/mcp`. The following discovery endpoints are available automatically:

- `/.well-known/oauth-protected-resource`
- `/.well-known/oauth-authorization-server`
- `/oauth/register`
- `/oauth/authorize`
- `/oauth/token`

The launcher extracts the quick-tunnel hostname and prints the exact connector
fields automatically:

```text
MCP 服务器 URL: https://<generated>.trycloudflare.com/mcp
身份验证: OAuth
```

Dynamic registration accepts `grant_types` containing both
`authorization_code` and `refresh_token`. The token endpoint issues and rotates
refresh tokens; a used refresh token is immediately rejected to prevent replay.

For a stable hostname, set `SHARED_CREDIT_TOOL_SERVER_URL` and run a named
Cloudflare Tunnel instead of the quick tunnel. Set
`SHARED_CREDIT_TOOL_OAUTH_PASSWORD` and a hex-encoded 32-byte-or-longer
`SHARED_CREDIT_TOOL_OAUTH_TOKEN_SECRET` when credentials must survive restarts.

Do not use `SHARED_CREDIT_TOOL_AUTH_MODE=noauth` through a public tunnel. Stop
both processes immediately when remote computer control is no longer needed.

The complete end-user workflow is documented in the
[Chinese ChatGPT web guide](chatgpt-web-guide.zh-CN.md).
