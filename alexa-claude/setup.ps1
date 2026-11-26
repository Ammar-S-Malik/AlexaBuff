# One-time setup for Alexa-Claude. Safe to re-run: press Enter to keep any current value.
#
#   powershell -ExecutionPolicy Bypass -File setup.ps1
#
# It checks/installs the tools, asks for your Alexa skill ID, ngrok domain and Voice Monkey
# details, writes your settings to %USERPROFILE%\.alexa-claude\, and creates Start/Stop
# shortcuts on your desktop. Nothing is sent anywhere except the Voice Monkey test call.

$ErrorActionPreference = "Continue"
$root      = Split-Path -Parent $MyInvocation.MyCommand.Path
$cfgDir    = Join-Path $env:USERPROFILE ".alexa-claude"
$cfgFile   = Join-Path $cfgDir "config.json"
$accFile   = Join-Path $cfgDir "access.json"
$legacyCfg = Join-Path $env:USERPROFILE ".alexa-claude.json"

function Step([string]$text)  { Write-Host "`n== $text" -ForegroundColor Cyan }
function Ok([string]$text)    { Write-Host "   $text" -ForegroundColor Green }
function Warn([string]$text)  { Write-Host "   $text" -ForegroundColor Yellow }
function Ask([string]$q, [string]$default = "") {
    $hint = if ($default) { " [$default]" } else { "" }
    $a = Read-Host "   $q$hint"
    if ([string]::IsNullOrWhiteSpace($a)) { return $default } else { return $a.Trim() }
}
function YesNo([string]$q, [bool]$default = $true) {
    $a = Read-Host ("   $q " + $(if ($default) { "[Y/n]" } else { "[y/N]" }))
    if ([string]::IsNullOrWhiteSpace($a)) { return $default }
    return $a.Trim().ToLower().StartsWith("y")
}
function Read-Json([string]$path) {
    if (Test-Path $path) { try { return Get-Content $path -Raw | ConvertFrom-Json } catch {} }
    return $null
}
function Write-Json([string]$path, $obj) {
    $json = $obj | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding $false))
}
function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "User") + ";" +
                [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                (Join-Path $env:USERPROFILE ".local\bin")
}

Write-Host "Alexa-Claude setup" -ForegroundColor White
Refresh-Path
New-Item -ItemType Directory -Force $cfgDir | Out-Null

# Current values (from a previous run, or the older single-file location).
$cfg = @{}
foreach ($p in @($legacyCfg, $cfgFile)) {
    $j = Read-Json $p
    if ($j) { $j.PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value } }
}

# ---------------------------------------------------------------- 1. Python
Step "Python"
$python = $null
foreach ($cand in Get-Command python -All -ErrorAction SilentlyContinue) {
    $v = & $cand.Source -c "import sys; print(int(sys.version_info >= (3, 10)))" 2>$null
    if ($v -eq "1") { $python = $cand.Source; break }
}
if (-not $python) {
    Warn "Python 3.10 or newer is required. Install it from https://www.python.org/downloads/"
    Warn "(tick 'Add python.exe to PATH'), then run setup again."
    exit 1
}
Ok "Using $python"
& $python -m pip install --quiet --disable-pip-version-check -r (Join-Path $root "server\requirements.txt")
if ($LASTEXITCODE -eq 0) { Ok "Python packages installed." } else { Warn "pip reported a problem; see above."; exit 1 }

# ---------------------------------------------------------------- 2. Claude Code
Step "Claude Code"
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    if (YesNo "Claude Code isn't installed. Install it now (official installer from claude.ai)?") {
        Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression
        Refresh-Path
    }
}
if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Warn "Claude Code is required: https://claude.com/claude-code"; exit 1
}
$status = $null
try { $status = (claude auth status 2>$null | Out-String) | ConvertFrom-Json } catch {}
if (-not ($status -and $status.loggedIn)) {
    Warn "Claude Code isn't signed in. A browser window will open; sign in with your Claude subscription."
    claude auth login
}
Ok "Claude Code is ready."

# ---------------------------------------------------------------- 3. ngrok
Step "ngrok (free tunnel so Alexa can reach this PC)"
if (-not (Get-Command ngrok -ErrorAction SilentlyContinue)) {
    if (YesNo "ngrok isn't installed. Install it with winget?") {
        winget install --id ngrok.ngrok -e --accept-source-agreements --accept-package-agreements
        Refresh-Path
    }
}
if (-not (Get-Command ngrok -ErrorAction SilentlyContinue)) {
    Warn "ngrok is required: https://ngrok.com/download"; exit 1
}
$ver = (ngrok version 2>$null) -replace "[^0-9.]", ""
if ($ver -and [version]$ver -lt [version]"3.30.0") {
    Warn "ngrok $ver is too old for free accounts; updating..."
    ngrok update | Out-Null
}
$ngrokYml = Join-Path $env:LOCALAPPDATA "ngrok\ngrok.yml"
if (-not ((Test-Path $ngrokYml) -and (Select-String -Path $ngrokYml -Pattern "authtoken" -Quiet))) {
    Write-Host "   Get your authtoken at https://dashboard.ngrok.com/get-started/your-authtoken"
    $tok = Ask "Paste your ngrok authtoken"
    if ($tok) { ngrok config add-authtoken $tok | Out-Null }
}
Write-Host "   Claim your free static domain at https://dashboard.ngrok.com/domains"
do {
    $domain = Ask "Your ngrok domain (e.g. something-random.ngrok-free.app)" $cfg["ngrok_domain"]
    $domain = ($domain -replace "^https?://", "").TrimEnd("/")
} until ($domain -match "^[a-z0-9.-]+\.[a-z]+$")
$cfg["ngrok_domain"] = $domain
Ok "Tunnel address: https://$domain/"

# ---------------------------------------------------------------- 4. Alexa skill
Step "Alexa skill"
Write-Host "   Create the skill first (see README, 'Create the Alexa skill'), then copy its Skill ID"
Write-Host "   from https://developer.amazon.com/alexa/console/ask (Copy Skill ID under its name)."
do {
    $skill = Ask "Alexa Skill ID (amzn1.ask.skill....)" $cfg["skill_id"]
} until ($skill -match "^amzn1\.ask\.skill\.[0-9a-f-]+$")
$cfg["skill_id"] = $skill
Ok "Skill ID saved."

# ---------------------------------------------------------------- 5. Voice Monkey
Step "Voice Monkey (lets your Echo speak announcements; free plan)"
Write-Host "   Create a token at https://app.voicemonkey.io/tokens and a Speaker at https://app.voicemonkey.io/speakers"
$haveToken = [bool]$cfg["token"]
$prompt = if ($haveToken) { "Voice Monkey token (Enter to keep the current one)" } else { "Voice Monkey token" }
$t = Read-Host "   $prompt" -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($t))
if ($plain) { $cfg["token"] = $plain.Trim() }
if ($cfg["token"]) {
    try {
        $devices = @((Invoke-RestMethod "https://api-v3.voicemonkey.io/devices" -Headers @{ Authorization = "Bearer $($cfg['token'])" }).data |
                     Where-Object { $_.capability -eq "speakers" })
        if ($devices.Count -eq 0) {
            Warn "No Speaker devices found. Create one at https://app.voicemonkey.io/speakers and re-run setup."
        } else {
            for ($i = 0; $i -lt $devices.Count; $i++) { Write-Host ("   {0}) {1}" -f ($i + 1), $devices[$i].name) }
            $pick = Ask "Which Echo should speak? (number)" "1"
            $cfg["device"] = $devices[[int]$pick - 1].id
            Ok "Announcements will play on $($devices[[int]$pick - 1].name)."
        }
    } catch {
        Warn "Voice Monkey rejected the token ($($_.ErrorDetails.Message)). Re-run setup to fix it."
    }
} else {
    Warn "Skipped: slow answers can't be announced until you add a token."
}

# Save settings (private: holds your Voice Monkey token).
$out = [ordered]@{}
foreach ($k in $cfg.Keys) { $out[$k] = $cfg[$k] }
Write-Json $cfgFile $out
Ok "Settings saved to $cfgFile"

# ---------------------------------------------------------------- 6. What Claude may access
Step "What the Echo's Claude can access"
$acc = Read-Json $accFile
if ($acc -and -not (YesNo "Access settings already exist. Change them?" $false)) {
    Ok "Keeping $accFile"
} else {
    $template = Read-Json (Join-Path $root "config\access.example.json")
    $name = Ask "Your name, so Claude can greet you (optional)" $(if ($acc) { $acc.name } else { "" })
    Write-Host "   File access: anyone near your Echo can use it, so read-only is the safer choice."
    $mode = Ask "File access: none, read or readwrite" $(if ($acc) { $acc.file_access } else { "none" })
    if ($mode -notin @("none", "read", "readwrite")) { $mode = "none" }
    $github = ""
    if ((Get-Command gh -ErrorAction SilentlyContinue) -and (YesNo "Let it read your GitHub (repos, issues, PRs; read-only)?" $false)) {
        gh auth status 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) { gh auth login }
        $github = "read"
    }
    $access = [ordered]@{
        name        = $name
        about_me    = $(if ($acc -and $acc.about_me) { $acc.about_me } else { "" })
        file_access = $mode
        folders     = $template.folders
        blocked     = $template.blocked
        github      = $github
    }
    Write-Json $accFile $access
    Ok "Saved $accFile (edit it any time; changes apply next time you open the skill)."
}

# ---------------------------------------------------------------- 7. Claude Code announcements
Step "Announcements from your other Claude Code chats"
Write-Host "   Lets you say 'let me know when it's done' in any Claude Code chat and hear it on your Echo."
$claudeMd = Join-Path $env:USERPROFILE ".claude\CLAUDE.md"
$marker   = "<!-- alexa-claude -->"
if ((Test-Path $claudeMd) -and (Select-String -Path $claudeMd -SimpleMatch $marker -Quiet)) {
    Ok "Already set up in $claudeMd"
} elseif (YesNo "Add this to your Claude Code instructions?") {
    $say  = (Join-Path $root "announce\alexa_say.py") -replace "\\", "/"
    $text = (Get-Content (Join-Path $root "docs\claude-code-announcements.md") -Raw)
    $block = ($text -split "<!-- snippet -->")[1].Trim() -replace "<PATH-TO-ALEXA_SAY>", $say
    New-Item -ItemType Directory -Force (Split-Path $claudeMd) | Out-Null
    Add-Content -Path $claudeMd -Value "`n$marker`n$block`n" -Encoding UTF8
    Ok "Added to $claudeMd"
}

# ---------------------------------------------------------------- 8. Shortcuts
Step "Desktop shortcuts"
$desk = [Environment]::GetFolderPath("Desktop")
$sh = New-Object -ComObject WScript.Shell
foreach ($s in @(@("Start Alexa-Claude", "start.ps1", 137), @("Stop Alexa-Claude", "stop.ps1", 131))) {
    $lnk = $sh.CreateShortcut((Join-Path $desk "$($s[0]).lnk"))
    $lnk.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $root $s[1])`""
    $lnk.WorkingDirectory = $root
    $lnk.IconLocation = "%SystemRoot%\System32\SHELL32.dll,$($s[2])"
    $lnk.Save()
}
Ok "Created 'Start Alexa-Claude' and 'Stop Alexa-Claude' on your desktop."

# ---------------------------------------------------------------- 9. Test + next steps
if ($cfg["token"] -and $cfg["device"] -and (YesNo "Test an announcement on your Echo now?")) {
    & $python (Join-Path $root "announce\alexa_say.py") "Hello from Claude. Setup is working."
}

Step "Almost done: finish in the Alexa Developer Console"
Write-Host @"
   1. Build > Interaction Model > JSON Editor: paste skill\interaction-model.json
      (set "invocationName" to the name you'll say), then Save and Build skill.
   2. Build > Endpoint > HTTPS:  https://$domain/
      SSL: "My development endpoint is a sub-domain of a domain that has a wildcard certificate".
   3. Test tab: set testing to Development.

   Then double-click 'Start Alexa-Claude' and say "Alexa, open <your skill name>".
"@
