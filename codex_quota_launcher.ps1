$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$widgetPath = Join-Path $scriptRoot "codex_quota_widget.ps1"
$loopPath = Join-Path $scriptRoot "codex_quota_fetch_loop.ps1"

# Only one visible widget at a time.
Get-CimInstance Win32_Process |
    Where-Object { $_.CommandLine -like "*codex_quota_widget.ps1*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$loop = Get-CimInstance Win32_Process |
    Where-Object { $_.CommandLine -like "*codex_quota_fetch_loop.ps1*" } |
    Select-Object -First 1

if ($null -eq $loop) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$loopPath`""
}

Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$widgetPath`""
