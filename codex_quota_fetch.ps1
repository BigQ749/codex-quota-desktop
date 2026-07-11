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

$data = [ordered]@{
    shortWindow = Convert-Window -Title "5 小时限制" -Window $usage.rate_limit.primary_window
    weekly = Convert-Window -Title "每周限额" -Window $usage.rate_limit.secondary_window
    source = @{
        type = "api"
        updatedAt = [DateTimeOffset]::Now.ToString("o")
        planType = $usage.plan_type
        allowed = [bool]$usage.rate_limit.allowed
        limitReached = [bool]$usage.rate_limit.limit_reached
    }
}

$json = $data | ConvertTo-Json -Depth 10
Set-Content -LiteralPath $OutputPath -Value $json -Encoding UTF8
Write-Output $json
