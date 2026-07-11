param(
    [string]$DataPath = "$PSScriptRoot\codex_quota_live.json"
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "Stop"

function Read-QuotaData {
    param([string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        return $null
    }

    return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-PercentText {
    param($Value)

    if ($null -eq $Value) { return "--%" }
    $number = [int][math]::Round([double]$Value)
    $number = [math]::Max(0, [math]::Min(100, $number))
    return "$number%"
}

function Format-ResetText {
    param($ResetAt)

    if ([string]::IsNullOrWhiteSpace([string]$ResetAt)) {
        return "重置时间未知"
    }

    $reset = [datetimeoffset]::Parse([string]$ResetAt)
    $left = $reset - [datetimeoffset]::Now
    $local = $reset.LocalDateTime

    if ($left.TotalSeconds -le 0) {
        return "正在重置"
    }

    if ($left.TotalDays -ge 1) {
        return "重置 $($local.ToString('M月d日 HH:mm'))"
    }

    return "重置 $($local.ToString('HH:mm'))"
}

function New-Label {
    param(
        [string]$Text,
        [int]$X,
        [int]$Y,
        [int]$W,
        [int]$H,
        [int]$Size,
        [System.Drawing.FontStyle]$Style = [System.Drawing.FontStyle]::Regular,
        [System.Drawing.Color]$Color = [System.Drawing.Color]::White,
        [System.Drawing.ContentAlignment]$Align = [System.Drawing.ContentAlignment]::MiddleLeft
    )

    $label = New-Object System.Windows.Forms.Label
    $label.Text = $Text
    $label.Location = New-Object System.Drawing.Point($X, $Y)
    $label.Size = New-Object System.Drawing.Size($W, $H)
    $label.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", $Size, $Style)
    $label.ForeColor = $Color
    $label.TextAlign = $Align
    return $label
}

$form = New-Object System.Windows.Forms.Form
$form.Text = "Codex 额度"
$form.FormBorderStyle = "None"
$form.Size = New-Object System.Drawing.Size(268, 108)
$form.StartPosition = "Manual"
$form.TopMost = $true
$form.BackColor = [System.Drawing.Color]::FromArgb(28, 28, 28)
$form.Opacity = 0.94
$form.ShowInTaskbar = $false

$screen = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$form.Location = New-Object System.Drawing.Point(($screen.Right - $form.Width - 18), ($screen.Top + 48))

$titleLabel = New-Label "Codex 额度" 12 6 100 22 10 ([System.Drawing.FontStyle]::Bold)
$closeLabel = New-Label "×" 240 4 20 20 11 ([System.Drawing.FontStyle]::Regular) ([System.Drawing.Color]::FromArgb(210, 210, 210)) ([System.Drawing.ContentAlignment]::MiddleCenter)
$shortTitle = New-Label "5 小时" 14 34 58 18 9
$shortPercent = New-Label "--%" 76 28 60 28 16 ([System.Drawing.FontStyle]::Bold)
$shortReset = New-Label "读取中" 138 34 116 18 8 ([System.Drawing.FontStyle]::Regular) ([System.Drawing.Color]::FromArgb(185, 185, 185))
$weeklyTitle = New-Label "每周" 14 66 58 18 9
$weeklyPercent = New-Label "--%" 76 60 60 28 16 ([System.Drawing.FontStyle]::Bold)
$weeklyReset = New-Label "读取中" 138 66 116 18 8 ([System.Drawing.FontStyle]::Regular) ([System.Drawing.Color]::FromArgb(185, 185, 185))
$statusLabel = New-Label "等待同步" 14 88 230 16 7 ([System.Drawing.FontStyle]::Regular) ([System.Drawing.Color]::FromArgb(135, 135, 135))

foreach ($control in @($titleLabel, $closeLabel, $shortTitle, $shortPercent, $shortReset, $weeklyTitle, $weeklyPercent, $weeklyReset, $statusLabel)) {
    $form.Controls.Add($control)
}

$closeLabel.Add_Click({ $form.Close() })

$form.Add_FormClosed({
    Get-CimInstance Win32_Process |
        Where-Object { $_.CommandLine -like "*codex_quota_fetch_loop.ps1*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
})

$dragging = $false
$dragStart = New-Object System.Drawing.Point
$form.Add_MouseDown({
    if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $script:dragging = $true
        $script:dragStart = $_.Location
    }
})
$form.Add_MouseMove({
    if ($script:dragging) {
        $cursor = [System.Windows.Forms.Cursor]::Position
        $form.Location = New-Object System.Drawing.Point(($cursor.X - $script:dragStart.X), ($cursor.Y - $script:dragStart.Y))
    }
})
$form.Add_MouseUp({ $script:dragging = $false })

function Update-Ui {
    try {
        $data = Read-QuotaData -Path $DataPath
        if ($null -eq $data) {
            $statusLabel.Text = "等待首次同步"
            return
        }

        $shortPercent.Text = Get-PercentText $data.shortWindow.remainingPercent
        $weeklyPercent.Text = Get-PercentText $data.weekly.remainingPercent
        $shortReset.Text = Format-ResetText $data.shortWindow.resetAt
        $weeklyReset.Text = Format-ResetText $data.weekly.resetAt

        $updatedAt = [datetimeoffset]::Parse([string]$data.source.updatedAt).LocalDateTime
        $statusLabel.Text = "已同步 " + $updatedAt.ToString("HH:mm:ss")
    }
    catch {
        $statusLabel.Text = "同步失败"
    }
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 5000
$timer.Add_Tick({ Update-Ui })
$timer.Start()

Update-Ui
[void]$form.ShowDialog()
