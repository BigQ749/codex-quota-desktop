$desktop = [Environment]::GetFolderPath("Desktop")
$root = $PSScriptRoot
$startVbs = Join-Path $root "launch_codex_quota_widget.vbs"
$stopVbs = Join-Path $root "stop_codex_quota_widget.vbs"

$shell = New-Object -ComObject WScript.Shell

$startShortcut = $shell.CreateShortcut((Join-Path $desktop "Codex额度.lnk"))
$startShortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$startShortcut.Arguments = "`"$startVbs`""
$startShortcut.WorkingDirectory = $root
$startShortcut.Description = "显示 Codex 实时额度小窗"
$startShortcut.Save()

$stopShortcut = $shell.CreateShortcut((Join-Path $desktop "关闭Codex额度.lnk"))
$stopShortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$stopShortcut.Arguments = "`"$stopVbs`""
$stopShortcut.WorkingDirectory = $root
$stopShortcut.Description = "关闭 Codex 额度小窗和后台同步"
$stopShortcut.Save()

Write-Host "Installed desktop shortcuts:"
Write-Host (Join-Path $desktop "Codex额度.lnk")
Write-Host (Join-Path $desktop "关闭Codex额度.lnk")
