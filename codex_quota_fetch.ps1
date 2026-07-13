param(
    [string]$OutputPath = "$PSScriptRoot\codex_quota_live.json"
)

$ErrorActionPreference = "Stop"

function Convert-Window {
    param(
        [string]$Title,
        $Window
    )

    if ($null -eq $Window) {
        return @{
            title = $Title
            remainingPercent = $null
            resetAt = $null
            windowMinutes = $null
        }
    }

    $used = 0
    if ($null -ne $Window.used_percent) {
        $used = [double]$Window.used_percent
    }
    $remaining = [math]::Max(0, [math]::Min(100, 100 - $used))
    $resetAt = if ($Window.reset_at) {
        [DateTimeOffset]::FromUnixTimeSeconds([int64]$Window.reset_at).ToLocalTime().ToString("o")
    } else {
        $null
    }

    return @{
        title = $Title
        remainingPercent = [int][math]::Round($remaining)
        usedPercent = [int][math]::Round($used)
        resetAt = $resetAt
        windowMinutes = if ($null -ne $Window.limit_window_seconds) { [int]($Window.limit_window_seconds / 60) } else { $null }
    }
}

function Find-WindowByMinutes {
    param(
        $Usage,
        [int]$Minutes
    )

    $windows = @(
        $Usage.rate_limit.primary_window,
        $Usage.rate_limit.secondary_window
    )

    foreach ($window in $windows) {
        if ($null -eq $window -or $null -eq $window.limit_window_seconds) {
            continue
        }

        $windowMinutes = [int]($window.limit_window_seconds / 60)
        if ($windowMinutes -eq $Minutes) {
            return $window
        }
    }

    return $null
}

function Find-WeeklyWindow {
    param($Usage)

    $weekly = Find-WindowByMinutes -Usage $Usage -Minutes 10080
    if ($null -ne $weekly) {
        return $weekly
    }

    if ($null -ne $Usage.rate_limit.secondary_window) {
        return $Usage.rate_limit.secondary_window
    }

    return $Usage.rate_limit.primary_window
}

function Get-NumberOrNull {
    param($Value)

    if ($null -eq $Value) { return $null }
    return [double]$Value
}

function Set-ObjectProperty {
    param(
        $Object,
        [string]$Name,
        $Value
    )

    if ($null -eq $Object) { return }

    if ($Object.PSObject.Properties.Name -contains $Name) {
        $Object.$Name = $Value
    }
    else {
        $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value
    }
}

function Test-TransientFreshWindow {
    param(
        $Current,
        $Previous
    )

    if ($null -eq $Current -or $null -eq $Previous) { return $false }
    if ($null -eq $Previous.weekly -or $null -eq $Current.weekly) { return $false }

    $currentWeeklyUsed = Get-NumberOrNull $Current.weekly.usedPercent
    $previousWeeklyUsed = Get-NumberOrNull $Previous.weekly.usedPercent

    if ($null -eq $currentWeeklyUsed) { return $false }
    if ($null -eq $previousWeeklyUsed) { return $false }

    $looksLikeFreshEmptyBucket = ($currentWeeklyUsed -le 2)
    $previousHadRealUsage = ($previousWeeklyUsed -ge 5)

    if (-not ($looksLikeFreshEmptyBucket -and $previousHadRealUsage)) {
        return $false
    }

    try {
        $currentWeeklyReset = [datetimeoffset]::Parse([string]$Current.weekly.resetAt)
        $previousWeeklyReset = [datetimeoffset]::Parse([string]$Previous.weekly.resetAt)
        $weeklyResetJumpMinutes = [math]::Abs(($currentWeeklyReset - $previousWeeklyReset).TotalMinutes)
    }
    catch {
        return $false
    }

    return ($weeklyResetJumpMinutes -ge 30)
}

$previousData = $null
if (Test-Path -LiteralPath $OutputPath) {
    try {
        $previousData = Get-Content -LiteralPath $OutputPath -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    catch {
        $previousData = $null
    }
}

$authPath = Join-Path $env:USERPROFILE ".codex\auth.json"
$auth = Get-Content -LiteralPath $authPath -Raw -Encoding UTF8 | ConvertFrom-Json
$token = $auth.tokens.access_token
if (-not $token) {
    throw "没有找到 Codex 登录 token：$authPath"
}

$headers = @{
    Authorization = "Bearer $token"
    "OAI-Language" = "zh-CN"
    originator = "Codex Desktop"
}

$url = "https://chatgpt.com/backend-api/wham/usage?supports_rewardless_invites=true"
$usage = Invoke-RestMethod -Uri $url -Headers $headers -Method GET -TimeoutSec 30

$shortWindow = Find-WindowByMinutes -Usage $usage -Minutes 300
$weeklyWindow = Find-WeeklyWindow -Usage $usage

$data = [ordered]@{
    shortWindow = Convert-Window -Title "5 小时限制" -Window $shortWindow
    weekly = Convert-Window -Title "每周限额" -Window $weeklyWindow
    source = @{
        type = "api"
        updatedAt = [DateTimeOffset]::Now.ToString("o")
        planType = $usage.plan_type
        allowed = [bool]$usage.rate_limit.allowed
        limitReached = [bool]$usage.rate_limit.limit_reached
        rejectedFreshWindowCount = 0
    }
}

if (Test-TransientFreshWindow -Current $data -Previous $previousData) {
    $rejectCount = 1
    if ($null -ne $previousData.source -and $null -ne $previousData.source.rejectedFreshWindowCount) {
        $rejectCount = [int]$previousData.source.rejectedFreshWindowCount + 1
    }

    if ($rejectCount -lt 3) {
        Set-ObjectProperty -Object $previousData.source -Name "rejectedFreshWindowCount" -Value $rejectCount
        Set-ObjectProperty -Object $previousData.source -Name "lastRejectedAt" -Value ([DateTimeOffset]::Now.ToString("o"))
        Set-ObjectProperty -Object $previousData.source -Name "lastRejectedReason" -Value "忽略一次疑似后端瞬时空额度窗口"
        $json = $previousData | ConvertTo-Json -Depth 10
        Set-Content -LiteralPath $OutputPath -Value $json -Encoding UTF8
        Write-Output $json
        return
    }

    $data.source.acceptedAfterTransientChecks = $true
}

$json = $data | ConvertTo-Json -Depth 10
Set-Content -LiteralPath $OutputPath -Value $json -Encoding UTF8
Write-Output $json
