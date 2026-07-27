# 在 ChatGPT 网页端连接 Shared Credit Tool

本教程适用于 Windows 10/11。完成后，ChatGPT 网页端可以通过 MCP 调用本机的
文件、命令、Git、进程和图片工具，用来编写代码、创建文档并完成本地项目。

> Shared Credit Tool 默认使用全权限模式。批准 UAC 后，远程 ChatGPT 会继承
> Administrator 权限。只连接自己启动并信任的服务器，OAuth 密码不要发给他人，
> 不使用时按 `Ctrl+C` 停止服务和 Tunnel。

## 1. 准备环境

需要以下环境：

- ChatGPT Pro、Plus、Business、Enterprise 或 Education 网页版账号。
- Windows 10/11 与 PowerShell。
- Python 3.11 或更高版本，并确保 `py` 或 `python` 可在终端运行。
- Git。

打开 PowerShell，执行：

```powershell
git clone https://github.com/Minglink/shared-credit-tool.git
cd shared-credit-tool
py -m pip install -e ".[image]"
```

如果系统没有 `py` 命令，把最后一行的 `py` 换成 `python`。

## 2. 启动本机 MCP 与 HTTPS Tunnel

在项目目录执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-chatgpt.ps1
```

脚本会请求 UAC 管理员权限。点击“是”后，新的 PowerShell 窗口会完成以下操作：

1. 在 `127.0.0.1:8765` 启动 Shared Credit Tool。
2. 自动启用 OAuth 2.1。
3. 缺少 `cloudflared` 时自动下载官方 Windows x64 版本。
4. 创建 Cloudflare HTTPS Quick Tunnel。
5. 输出并复制完整的 ChatGPT MCP URL。

等待终端出现类似内容：

```text
Privilege: Administrator
MCP 服务器 URL: https://example.trycloudflare.com/mcp
身份验证: OAuth
OAuth password: <随机密码>
```

必须使用脚本打印的完整 URL，结尾应为 `/mcp`。保留这个 PowerShell 窗口运行；
关闭窗口或按 `Ctrl+C` 后，ChatGPT 将无法继续访问电脑。

默认直接文件工具范围是当前 Windows 用户的主目录。若想让这些文件工具以一个
项目目录为根，可以指定 `-Workspace`：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-chatgpt.ps1 `
  -Workspace "C:\Projects\my-project"
```

`-Workspace` 不是操作系统沙箱。默认全权限模式下，`exec_command` 仍可访问启动
账号有权访问的其他位置；需要严格隔离时，应使用专用 Windows 账号或虚拟机。

## 3. 在 ChatGPT 开启 Developer mode

1. 打开 [ChatGPT](https://chatgpt.com)。
2. 进入 **Settings（设置）→ Security and login（安全与登录）**。
3. 打开 **Developer mode（开发者模式）**。

如果没有这个开关，先确认账号套餐和组织策略。OpenAI 当前说明 Developer mode
可用于 Pro、Plus、Business、Enterprise 和 Education 网页版账号，但企业或教育
工作区管理员仍可能限制此功能。

## 4. 添加 MCP

1. 打开 [ChatGPT Plugins](https://chatgpt.com/plugins)。
2. 点击加号，创建 Developer mode app。
3. 名称填写 `Shared Credit Tool`。
4. 描述可填写 `Operate my authorized Windows computer to write code and create documents.`
5. MCP Server URL 粘贴脚本输出的完整 `https://...trycloudflare.com/mcp` 地址。
6. 身份验证选择 **OAuth**。
7. 如果高级 OAuth 选项询问客户端注册方式，选择 **DCR / Dynamic Client Registration**。
8. 创建连接并等待 ChatGPT 读取工具列表。
9. 浏览器打开授权页后，输入启动脚本显示的 `OAuth password` 并确认授权。

服务器支持 ChatGPT 动态客户端注册所需的：

```json
{
  "grant_types": ["authorization_code", "refresh_token"]
}
```

访问令牌响应也会返回可轮换的刷新令牌，因此正常使用时不需要反复创建连接。

## 5. 在对话中启用工具

1. 新建一个 ChatGPT 对话。
2. 从输入框旁的加号菜单选择 **Developer mode**。
3. 勾选 `Shared Credit Tool` app。
4. 发送一个只读测试请求：

```text
只使用 Shared Credit Tool。先调用 server_info 和 get_default_cwd，告诉我当前权限、
工作目录和可用工具数量，不要修改任何文件。
```

ChatGPT 的写操作默认会要求确认。展开工具调用可以检查完整 JSON 参数；确认路径、
命令和目标文件正确后再批准。只有在完全信任当前任务时，才为整段对话记住批准。

## 6. 让 ChatGPT 完成一个代码项目

推荐先指定项目路径、验收目标和工作顺序：

```text
只使用 Shared Credit Tool 操作我的电脑。项目位于 C:\Projects\demo。

目标：检查现有项目，实现用户登录功能，补齐测试，并把使用说明写入 README.md。

要求：
1. 先读取项目结构、AGENTS.md、README 和 Git 状态。
2. 先给出简短实施计划，再修改文件。
3. 使用现有框架和代码风格，不覆盖我已有的未提交改动。
4. 修改后运行相关测试和静态检查。
5. 最后汇总改动文件、测试结果和仍需人工确认的事项。
6. 不要发布、推送、删除仓库或安装系统软件，除非我再次明确批准。
```

适合从零创建项目的提示词：

```text
只使用 Shared Credit Tool，在 C:\Projects\expense-tracker 创建一个可运行的个人记账
Web 应用。先检查本机已有的 Node.js 和包管理器，再选择兼容的技术栈。完成页面、
数据存储、输入校验、测试和 README，启动本地开发服务器并验证主要流程。不要使用
占位功能；遇到需要我选择的产品需求时先询问。
```

## 7. 创建文档

文本、Markdown、CSV、JSON、HTML 和源码可直接通过 `write_file` 创建。Office、
PDF 等二进制文件可让 ChatGPT 使用本机已经安装的软件或 Python 库生成：

```text
只使用 Shared Credit Tool，在 C:\Projects\demo\docs 下创建项目交付文档：
- deployment-guide.md
- test-report.csv
- project-summary.docx

先读取项目的 README、配置文件和测试结果，内容必须来自项目实际状态。DOCX 使用
本机可用的 Python 或 Office 工具生成，完成后检查文件存在且可以打开。
```

## 8. 更新服务器后的处理

工具名称、描述、Schema 或认证配置变化后：

1. 重启 Shared Credit Tool。
2. 回到 [ChatGPT Plugins](https://chatgpt.com/plugins)。
3. 打开 app 详情并点击 **Refresh**，重新读取工具元数据。
4. 新建对话后重新测试。

Cloudflare Quick Tunnel 每次启动通常会生成新域名。URL 改变后，需要编辑 app 的
MCP URL；若当前界面不允许编辑，则删除旧 Draft 并用新 URL 重新创建。

## 9. 常见问题

### URL 无效或返回 404

确认使用的是 `https://...trycloudflare.com/mcp`，而不是只填写域名。保持启动脚本
窗口运行，并在浏览器中重新创建或刷新 app。

### 出现 `grant_types must contain only authorization_code`

这表示连接的仍是旧版服务。拉取本仓库最新代码、重新安装并重启：

```powershell
git pull
py -m pip install -e ".[image]"
powershell -ExecutionPolicy Bypass -File .\scripts\start-chatgpt.ps1
```

当前版本接受 `authorization_code` 与 `refresh_token`，并支持刷新令牌轮换。

### OAuth 页面密码错误

使用当前启动窗口最后打印的密码。未预设 `SHARED_CREDIT_TOOL_OAUTH_PASSWORD`
时，新启动会生成随机密码；显式设置该环境变量时会复用指定密码。始终以当前启动
窗口输出为准。

### ChatGPT 没有调用工具

确认新对话已从加号菜单启用 **Developer mode** 并勾选 `Shared Credit Tool`。
在提示中明确写出 app 名和工具名，例如“只使用 Shared Credit Tool 的
`git_status` 和 `read_file`”。

### 没有管理员权限

检查启动输出是否为 `Privilege: Administrator`。若显示 `Standard user`，关闭
脚本后重新运行并批准 UAC。程序不能绕过 Windows UAC 静默提权。

### Quick Tunnel 地址失效

重新运行启动脚本，复制新的 `/mcp` URL，然后更新或重新创建 ChatGPT app。

## 10. 官方参考

- [OpenAI: ChatGPT Developer mode](https://developers.openai.com/api/docs/guides/developer-mode)
- [OpenAI: Connect and test an MCP server in ChatGPT](https://developers.openai.com/plugins/deploy/connect-chatgpt)
- [ChatGPT Plugins](https://chatgpt.com/plugins)
