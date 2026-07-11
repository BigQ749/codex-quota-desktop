param(
    [string]$OutputPath = "$PSScriptRoot\codex_quota_live.json",
    [int]$IntervalSeconds = 60
)

$logPath = Join-Path $PSScriptRoot "codex_quota_fetch.log"
$historyPath = Join-Path $PSScriptRoot "codex_quota_history.csv"

function Add-HistoryRow {
    param($Data)

    $row = [pscustomobject]@{
        timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
        short_remaining = $Data.shortWindow.remainingPercent
        short_used = $Data.shortWindow.usedPercent
        short_reset = $Data.shortWindow.resetAt
        weekly_remaining = $Data.weekly.remainingPercent
        weekly_used = $Data.weekly.usedPercent
        weekly_reset = $Data.weekly.resetAt
    }

    if (Test-Path -LiteralPath $historyPath) {
        $row | Export-Csv -LiteralPath $historyPath -NoTypeInformation -Append -Encoding UTF8
    }
    else {
        $row | Export-Csv -LiteralPath $historyPath -NoTypeInformation -Encoding UTF8
    }
}

while ($true) {
    try {
        & "$PSScriptRoot\codex_quota_fetch.ps1" -OutputPath $OutputPath | Out-Null
        $data = Get-Content -LiteralPath $OutputPath -Raw | ConvertFrom-Json
        Add-HistoryRow -Data $data
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] OK" | Add-Content -LiteralPath $logPath -Encoding UTF8
    }
    catch {
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $($_.Exception.Message)" | Add-Content -LiteralPath $logPath -Encoding UTF8
    }

    Start-Sleep -Seconds ([math]::Max(10, $IntervalSeconds))
}
