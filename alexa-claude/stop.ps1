# Stops the Alexa -> Claude server and the ngrok tunnel (and their windows).

function Stop-WithWindow([int]$procId) {
    # If the process runs inside a PowerShell window, close that window too; /T also ends
    # child processes such as the Claude Code process the server keeps running.
    $info = Get-CimInstance Win32_Process -Filter "ProcessId = $procId" -ErrorAction SilentlyContinue
    $target = $procId
    if ($info) {
        $parent = Get-Process -Id $info.ParentProcessId -ErrorAction SilentlyContinue
        if ($parent -and $parent.ProcessName -in @("powershell", "pwsh")) { $target = $parent.Id }
    }
    taskkill /PID $target /T /F | Out-Null
}

$port = 3000
foreach ($p in @("$env:USERPROFILE\.alexa-claude.json", "$env:USERPROFILE\.alexa-claude\config.json")) {
    if (Test-Path $p) { try { $c = Get-Content $p -Raw | ConvertFrom-Json; if ($c.port) { $port = [int]$c.port } } catch {} }
}
foreach ($c in Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) {
    Stop-WithWindow $c.OwningProcess
}
foreach ($p in Get-Process ngrok -ErrorAction SilentlyContinue) {
    Stop-WithWindow $p.Id
}
Write-Host "Alexa-Claude stopped."
Start-Sleep -Seconds 2
