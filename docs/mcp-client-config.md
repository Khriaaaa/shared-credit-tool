# MCP Client Configuration

## Codex

Add to `~/.codex/config.toml`:

```toml
[mcp_servers.shared_credit_tool]
command = "shared-credit-tool"
args = ["--stdio"]
```

To restrict direct file tools to one project, append `--workspace` and the
absolute project directory. To inherit Windows Administrator rights, launch
Codex from an elevated terminal.

## ChatGPT web

Run `scripts/start-chatgpt.ps1`, then configure a custom MCP connector with the
HTTPS URL printed by Cloudflare Tunnel plus `/mcp`. ChatGPT discovers OAuth,
registers dynamically, and opens the authorization page. Enter the password
printed by the script.

The MCP protocol versions `2025-11-25` and `2025-06-18` are supported.
