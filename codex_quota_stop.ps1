Get-CimInstance Win32_Process |
    Where-Object {
        $_.CommandLine -like "*codex_quota_widget.ps1*" -or
        $_.CommandLine -like "*codex_quota_fetch_loop.ps1*"
    } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
