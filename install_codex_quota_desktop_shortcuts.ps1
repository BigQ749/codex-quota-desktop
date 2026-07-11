$desktop = [Environment]::GetFolderPath("Desktop")
$root = $PSScriptRoot
$startVbs = Join-Path $root "launch_codex_quota_widget.vbs"

$shell = New-Object -ComObject WScript.Shell

$startShortcut = $shell.CreateShortcut((Join-Path $desktop "Codex额度.lnk"))
$startShortcut.TargetPath = "$env:WINDIR\System32\wscript.exe"
$startShortcut.Arguments = "`"$startVbs`""
$startShortcut.WorkingDirectory = $root
$startShortcut.Description = "显示 Codex 实时额度小窗"
$startShortcut.Save()

$oldStopShortcut = Join-Path $desktop "关闭Codex额度.lnk"
if (Test-Path -LiteralPath $oldStopShortcut) {
    Remove-Item -LiteralPath $oldStopShortcut -Force
}

Write-Host "Installed desktop shortcut:"
Write-Host (Join-Path $desktop "Codex额度.lnk")
