# Shared Credit Tool

[English](README.md) | **简体中文**

Shared Credit Tool 是一个仅面向两种客户端的本地 MCP 服务：

- Codex 通过 stdio 连接。
- ChatGPT 网页端通过带 OAuth 2.1 认证的 Streamable HTTP 连接。

连接后，客户端可以读取和写入文件、创建文本文档、编写代码、运行本机程序
和命令、管理长时间运行的进程、操作 Git，并查看图片。

> **默认全权限：** 命令继承启动服务器进程的权限和全部环境变量。在
> Windows 上使用项目提供的启动脚本并确认 UAC，才能真正获得 Administrator
> 权限。任何成功通过公网 MCP 地址授权的人，都能以相同权限操作这台电脑。

## 安装

```powershell
py -m pip install -e ".[image]"
```

需要 Python 3.11 或更高版本。

## Codex

在 `~/.codex/config.toml` 中加入：

```toml
[mcp_servers.shared_credit_tool]
command = "shared-credit-tool"
args = ["--stdio"]
```

文件工具默认可以访问当前用户主目录，默认 cwd 是服务器启动目录。需要扩大
文件工具范围时可传入 `--workspace C:\`。只有以管理员身份启动 Codex，MCP
子进程才会继承管理员权限。

## ChatGPT 网页端

完整安装、连接与项目实战流程见：
[《在 ChatGPT 网页端连接 Shared Credit Tool》](docs/chatgpt-web-guide.zh-CN.md)。

启动器在找不到 `cloudflared` 时，会从 Cloudflare 官方 GitHub Release 自动
下载最新 Windows amd64 版本到 `~/.shared-credit-tool/bin`。也可以提前安装：

```powershell
winget install Cloudflare.cloudflared
```

然后运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-chatgpt.ps1
```

脚本会请求管理员权限、启动本地 MCP、启用 OAuth、打印授权密码，并创建
Cloudflare HTTPS 隧道。识别到 Tunnel 地址后，它会自动输出已经包含 `/mcp`
的“`MCP 服务器 URL`”和“`身份验证: OAuth`”，并把 URL 复制到剪贴板。
在 ChatGPT 的 **Settings → Security and login** 中启用 Developer mode，打开
[ChatGPT Plugins](https://chatgpt.com/plugins) 点击加号，填写完整 URL 并选择
OAuth；授权页面填写脚本显示的密码。

再次运行脚本会先安全识别并停止旧的 Shared Credit Tool 服务与对应 Tunnel，
再完成 UAC 提权和重启；若 8765 端口属于其他程序，脚本会拒绝终止它。

动态客户端注册同时支持 `authorization_code` 和 `refresh_token`，刷新令牌
采用一次性轮换，ChatGPT 可以续期会话而不必重复注册和授权。

## 核心能力

保留的工具包括：服务器与 cwd 信息、文件读取与目录浏览、`write_file` 文档
创建、文本搜索、补丁编辑、命令执行与长任务会话、Git 操作和图片查看。

`write_file` 可直接创建 UTF-8 文本、Markdown、CSV、JSON、HTML 和源码。
DOCX、XLSX、PPTX、PDF 或 Office 自动化通过 `exec_command` 调用本机已安装
的软件完成。

默认配置为：`dangerous` 权限模式、继承全部环境变量、用户主目录作为文件
根目录、`127.0.0.1:8765` 监听、HTTP 自动启用 OAuth。
