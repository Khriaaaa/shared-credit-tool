# Troubleshooting

## The server is not Administrator

The server cannot silently elevate itself. On Windows, run
`scripts/start-chatgpt.ps1` and approve UAC, or start Codex from an Administrator
terminal. `server_info.host_privileges` reports the inherited privilege level.

## ChatGPT cannot connect

- Confirm `cloudflared` is installed and still running.
- Use the HTTPS tunnel URL with `/mcp` appended.
- Keep the local server bound to `127.0.0.1:8765`.
- Enter the current OAuth password printed at startup.
- A restart invalidates dynamic registrations and ephemeral access tokens;
  reconnect the ChatGPT connector.

## A command is still running

Poll `write_stdin` with empty `chars`, read retained output with `read_output`,
or terminate it with `kill_session`.

## A file is outside the direct-file root

Start with a broader `--workspace`, or use `exec_command` for an explicit
operating-system path. Full-control commands are not confined to the file-tool
workspace.

## Debug logging

Set `SHARED_CREDIT_TOOL_TRACE=1`. JSON trace lines go to stderr so stdio MCP
responses remain valid.
