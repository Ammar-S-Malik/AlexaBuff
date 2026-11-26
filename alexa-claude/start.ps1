# Starts the Alexa -> Claude server and the ngrok tunnel, each in its own minimized window.
# Safe to run twice: anything already running is left alone.

$ErrorActionPreference = "Continue"  # a Python without the packages prints an error; that's expected
$root   = Split-Path -Parent $MyInvocation.MyCommand.Path
$server = Join-Path $root "server\server.py"
$port   = 3000

function Read-Json([string]$path) {
    if (Test-Path $path) { try { return Get-Content $path -Raw | ConvertFrom-Json } catch {} }
    return $null
}

# Settings: ~/.alexa-claude/config.json (older installs: ~/.alexa-claude.json).
$domain = $null
foreach ($p in @("$env:USERPROFILE\.alexa-claude.json", "$env:USERPROFILE\.alexa-claude\config.json")) {
    $cfg = Read-Json $p
    if ($cfg -and $cfg.ngrok_domain) { $domain = $cfg.ngrok_domain }
    if ($cfg -and $cfg.port) { $port = [int]$cfg.port }
}
if (-not $domain) {
    Write-Host "No ngrok domain configured. Run setup.ps1 first." -ForegroundColor Red
    Start-Sleep -Seconds 8; exit 1
}

# Pick up tools installed since this window opened.
$env:Path = [Environment]::GetEnvironmentVariable("Path", "User") + ";" + [Environment]::GetEnvironmentVariable("Path", "Machine")

# Find a Python that has the Alexa packages (a PC can have several Pythons installed).
$python = $null
foreach ($cand in Get-Command python -All -ErrorAction SilentlyContinue) {
    & $cand.Source -c "import ask_sdk_core, ask_sdk_webservice_support" 2>$null
    if ($LASTEXITCODE -eq 0) { $python = $cand.Source; break }
}
if (-not $python) {
    Write-Host "No Python with the required packages found. Run setup.ps1 first." -ForegroundColor Red
    Start-Sleep -Seconds 8; exit 1
}

# Opens a minimized PowerShell window running $command. The command is passed encoded so
# paths with spaces survive intact.
function Start-Window([string]$title, [string]$command) {
    $script = "`$host.UI.RawUI.WindowTitle = '$title'; $command"
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
    Start-Process powershell -WindowStyle Minimized -ArgumentList "-NoExit", "-EncodedCommand", $encoded
}

# 1. Server
if (Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) {
    Write-Host "Server already running on port $port."
} else {
    Start-Window "Alexa-Claude server" "& '$python' '$server'"
    Write-Host "Started server."
}

# 2. Tunnel
if (Get-Process ngrok -ErrorAction SilentlyContinue) {
    Write-Host "ngrok already running."
} else {
    Start-Window "Alexa-Claude tunnel" "ngrok http --url=$domain $port"
    Write-Host "Started ngrok tunnel at https://$domain"
}

# 3. Wait until the server answers through the tunnel.
$ok = $false
for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 1
    try {
        $r = Invoke-WebRequest "https://$domain" -UseBasicParsing -TimeoutSec 5 -Headers @{ "ngrok-skip-browser-warning" = "1" }
        if ($r.Content -match "alexa-claude server is running") { $ok = $true; break }
    } catch {}
}
if ($ok) {
    Write-Host "`nReady. Say 'Alexa, open' and your skill's name." -ForegroundColor Green
} else {
    Write-Host "`nNot reachable yet. Open the minimized 'Alexa-Claude' windows to see what's wrong." -ForegroundColor Yellow
}
Start-Sleep -Seconds 4
