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

Run `scripts/start-chatgpt.ps1`, enable Developer mode under **Settings ->
Security and login**, then open [ChatGPT Plugins](https://chatgpt.com/plugins)
and create an app from the plus button. Use the complete HTTPS URL printed by
the launcher, including `/mcp`, and choose OAuth. ChatGPT discovers OAuth,
registers dynamically, and opens the authorization page. Enter the password
printed by the script.

See the [complete Chinese tutorial](chatgpt-web-guide.zh-CN.md) for account
requirements, screenshots-equivalent field names, project prompts, and
troubleshooting.

The MCP protocol versions `2025-11-25` and `2025-06-18` are supported.
