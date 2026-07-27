[CmdletBinding()]
param(
    [string]$Workspace = $env:USERPROFILE,
    [int]$Port = 8765,
    [string]$ServerCommand = "shared-credit-tool",
    [switch]$NoElevation
)

$ErrorActionPreference = "Stop"

function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function New-Secret {
    $bytes = New-Object byte[] 32
    $generator = [Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $generator.GetBytes($bytes)
    }
    finally {
        $generator.Dispose()
    }
    return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

function Resolve-Cloudflared {
    $installed = Get-Command cloudflared -ErrorAction SilentlyContinue
    if ($installed) {
        return $installed.Source
    }

    $installDirectory = Join-Path $env:USERPROFILE ".shared-credit-tool\bin"
    $executable = Join-Path $installDirectory "cloudflared.exe"
    if (Test-Path -LiteralPath $executable) {
        return $executable
    }

    Write-Host "cloudflared was not found; downloading the latest official Windows amd64 release..."
    New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null
    $headers = @{
        "User-Agent" = "Shared-Credit-Tool"
        "Accept" = "application/vnd.github+json"
    }
    $release = Invoke-RestMethod `
        -Uri "https://api.github.com/repos/cloudflare/cloudflared/releases/latest" `
        -Headers $headers
    $asset = $release.assets | Where-Object {
        $_.name -eq "cloudflared-windows-amd64.exe"
    } | Select-Object -First 1
    if (-not $asset) {
        throw "The latest Cloudflare release does not contain cloudflared-windows-amd64.exe."
    }

    $temporary = "$executable.download"
    try {
        Invoke-WebRequest `
            -Uri $asset.url `
            -Headers @{
                "User-Agent" = "Shared-Credit-Tool"
                "Accept" = "application/octet-stream"
            } `
            -OutFile $temporary `
            -UseBasicParsing
        if ((Get-Item -LiteralPath $temporary).Length -lt 1MB) {
            throw "The downloaded cloudflared asset is unexpectedly small."
        }
        Move-Item -LiteralPath $temporary -Destination $executable -Force
    }
    finally {
        if (Test-Path -LiteralPath $temporary) {
            Remove-Item -LiteralPath $temporary -Force
        }
    }
    & $executable --version | Out-Host
    return $executable
}

function Test-SharedCreditToolServerProcess($Process) {
    if (-not $Process) {
        return $false
    }
    $commandLine = [string]$Process.CommandLine
    if ($commandLine -notmatch '(?i)(?:^|\s)--oauth-mode(?:\s|$)') {
        return $false
    }
    if ([string]$Process.Name -ieq "shared-credit-tool.exe") {
        return $true
    }
    return (
        $commandLine -match '(?i)(?:^|\s)-m\s+shared_credit_tool(?:\s|$)' -or
        $commandLine -match '(?i)(?:^|[\s"''][^\s"'']*[\\/])shared-credit-tool(?:\.exe)?(?:[\s"'']|$)'
    )
}

function Stop-ExistingSession([int]$LocalPort) {
    $tunnels = Get-CimInstance Win32_Process | Where-Object {
        $_.Name -eq "cloudflared.exe" -and
        $_.CommandLine -match "tunnel\s+--url\s+http://127\.0\.0\.1:$LocalPort(?:\s|$)"
    }
    foreach ($tunnel in $tunnels) {
        Write-Host "Stopping previous Shared Credit Tool tunnel (PID $($tunnel.ProcessId))..."
        Stop-Process -Id $tunnel.ProcessId -Force -ErrorAction Stop
    }

    $listeners = Get-NetTCPConnection -State Listen -LocalPort $LocalPort -ErrorAction SilentlyContinue
    foreach ($listener in @($listeners)) {
        $owner = Get-CimInstance Win32_Process -Filter "ProcessId = $($listener.OwningProcess)"
        if (-not (Test-SharedCreditToolServerProcess $owner)) {
            throw "Port $LocalPort is occupied by another program (PID $($listener.OwningProcess)); refusing to stop it."
        }
        Write-Host "Stopping previous Shared Credit Tool server (PID $($owner.ProcessId))..."
        Stop-Process -Id $owner.ProcessId -Force -ErrorAction Stop
    }

    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    do {
        Start-Sleep -Milliseconds 100
        $remaining = Get-NetTCPConnection -State Listen -LocalPort $LocalPort -ErrorAction SilentlyContinue
    } until (-not $remaining -or [DateTime]::UtcNow -gt $deadline)
    if ($remaining) {
        throw "Port $LocalPort is still in use after stopping the previous Shared Credit Tool session."
    }
}

if (-not (Test-Administrator) -and -not $NoElevation) {
    $scriptPath = $PSCommandPath.Replace("'", "''")
    $workspaceArg = $Workspace.Replace("'", "''")
    $serverArg = $ServerCommand.Replace("'", "''")
    $elevatedCommand = "& '$scriptPath' -Workspace '$workspaceArg' -Port $Port -ServerCommand '$serverArg' -NoElevation"
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($elevatedCommand))
    Start-Process powershell.exe -Verb RunAs -WindowStyle Normal -ArgumentList @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-EncodedCommand", $encoded
    )
    exit 0
}

if (-not (Test-Administrator)) {
    Write-Warning "UAC elevation was not granted. The server will run with standard-user privileges."
}

Stop-ExistingSession -LocalPort $Port
$cloudflaredPath = Resolve-Cloudflared

$server = Get-Command $ServerCommand -ErrorAction SilentlyContinue
if ($server) {
    $serverExecutable = $server.Source
    $serverArguments = @("--oauth-mode")
}
else {
    $python = Get-Command py -ErrorAction SilentlyContinue
    if (-not $python) {
        $python = Get-Command python -ErrorAction SilentlyContinue
    }
    if (-not $python) {
        throw "shared-credit-tool and Python were not found on PATH."
    }
    $serverExecutable = $python.Source
    $serverArguments = @("-m", "shared_credit_tool", "--oauth-mode")
}

$env:SHARED_CREDIT_TOOL_WORKSPACE = (Resolve-Path -LiteralPath $Workspace).Path
$env:SHARED_CREDIT_TOOL_PORT = [string]$Port
$env:SHARED_CREDIT_TOOL_AUTH_MODE = "oauth"
$env:SHARED_CREDIT_TOOL_PERMISSION_MODE = "dangerous"
$env:SHARED_CREDIT_TOOL_SHELL_ENV_INHERIT = "all"
if (-not $env:SHARED_CREDIT_TOOL_OAUTH_PASSWORD) {
    $env:SHARED_CREDIT_TOOL_OAUTH_PASSWORD = New-Secret
}

Write-Host "Shared Credit Tool full-control session"
Write-Host "Privilege: $(if (Test-Administrator) { 'Administrator' } else { 'Standard user' })"
Write-Host "Workspace: $env:SHARED_CREDIT_TOOL_WORKSPACE"
Write-Host "OAuth password: $env:SHARED_CREDIT_TOOL_OAUTH_PASSWORD"
Write-Host "Waiting for the Cloudflare URL. The final ChatGPT fields will be printed automatically."
Write-Host "Press Ctrl+C to stop both the server and tunnel."

$serverProcess = Start-Process -FilePath $serverExecutable -ArgumentList $serverArguments -PassThru -NoNewWindow
try {
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    $ready = $false
    while ([DateTime]::UtcNow -lt $deadline) {
        if ($serverProcess.HasExited) {
            throw "Shared Credit Tool exited before opening port $Port."
        }
        $client = [Net.Sockets.TcpClient]::new()
        try {
            $client.Connect("127.0.0.1", $Port)
            $ready = $true
            break
        }
        catch {
            Start-Sleep -Milliseconds 200
        }
        finally {
            $client.Dispose()
        }
    }
    if (-not $ready) {
        throw "Shared Credit Tool did not open port $Port within 15 seconds."
    }
    $printedConnectorSettings = $false
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $cloudflaredPath tunnel --url "http://127.0.0.1:$Port" 2>&1 | ForEach-Object {
            $line = [string]$_
            Write-Host $line
            if (-not $printedConnectorSettings -and $line -match 'https://[A-Za-z0-9-]+\.trycloudflare\.com') {
                $mcpUrl = $Matches[0].TrimEnd('/') + "/mcp"
                $printedConnectorSettings = $true
                try {
                    Set-Clipboard -Value $mcpUrl
                    $clipboardMessage = " (URL copied to clipboard)"
                }
                catch {
                    $clipboardMessage = ""
                }
                Write-Host ""
                Write-Host "ChatGPT MCP settings$clipboardMessage" -ForegroundColor Green
                Write-Host "MCP 服务器 URL: $mcpUrl" -ForegroundColor Green
                Write-Host "身份验证: OAuth" -ForegroundColor Green
                Write-Host "OAuth password: $env:SHARED_CREDIT_TOOL_OAUTH_PASSWORD" -ForegroundColor Green
                Write-Host ""
            }
        }
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
}
finally {
    if ($serverProcess -and -not $serverProcess.HasExited) {
        Stop-Process -Id $serverProcess.Id -Force
    }
}
