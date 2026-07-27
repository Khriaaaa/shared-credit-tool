# Quickstart

## Install

```powershell
py -m pip install -e ".[dev,image]"
```

## Codex stdio

```powershell
shared-credit-tool --stdio
```

The server defaults to full-control mode, inherits the complete environment,
uses the current user's home directory as the file root, and uses the launch
directory as the initial cwd.

## ChatGPT web

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-chatgpt.ps1
```

缺少 `cloudflared` 时，脚本会从 Cloudflare 官方 GitHub Release 自动安装到
当前用户目录。

Add the printed `https://...trycloudflare.com/mcp` URL as an MCP connector in
ChatGPT, then enter the printed password on the OAuth authorization page.

Stop the PowerShell process when the remote session is finished.
