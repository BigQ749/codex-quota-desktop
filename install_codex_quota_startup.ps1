$shortcutPath = Join-Path ([Environment]::GetFolderPath("Startup")) "CodexQuotaWidget.lnk"
$targetPath = Join-Path $PSScriptRoot "launch_codex_quota_widget.vbs"

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$shortcut.Arguments = "`"$targetPath`""
$shortcut.WorkingDirectory = $PSScriptRoot
$shortcut.WindowStyle = 1
$shortcut.Description = "Codex quota desktop widget"
$shortcut.Save()

Write-Host "Installed startup shortcut: $shortcutPath"
