param(
    [string]$OutputPath = "$PSScriptRoot\codex_quota_live.json",
    [int]$IntervalSeconds = 60
)

$logPath = Join-Path $PSScriptRoot "codex_quota_fetch.log"
$historyPath = Join-Path $PSScriptRoot "codex_quota_history.csv"
$mutexName = 'Local\QuotaDockCodexSyncMutex'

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

function Write-JsonAtomic {
    param(
        [string]$Path,
        $Data
    )
    $json = $Data | ConvertTo-Json -Depth 12
    $tmpPath = "$Path.$PID.tmp"
    [System.IO.File]::WriteAllText($tmpPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    try {
        if (Test-Path -LiteralPath $Path) {
            [System.IO.File]::Replace($tmpPath, $Path, $null, $true)
        }
        else {
            [System.IO.File]::Move($tmpPath, $Path)
        }
    }
    catch {
        Move-Item -LiteralPath $tmpPath -Destination $Path -Force
    }
}

$mutex = New-Object System.Threading.Mutex($false, $mutexName)
$ownsMutex = $false
try { $ownsMutex = $mutex.WaitOne(0) } catch { $ownsMutex = $false }
if (-not $ownsMutex) {
    "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] skipped: another Codex sync process is already running" | Add-Content -LiteralPath $logPath -Encoding UTF8
    $mutex.Dispose()
    exit 0
}

function Set-SyncMetadata {
    param(
        $Data,
        [string]$AttemptAt,
        [string]$Status,
        [string]$ErrorText = ''
    )
    if ($null -eq $Data.source) {
        $Data | Add-Member -MemberType NoteProperty -Name source -Value ([pscustomobject]@{})
    }
    if ($null -ne $Data.source.PSObject.Properties['lastAttemptAt']) { $Data.source.lastAttemptAt = $AttemptAt } else { $Data.source | Add-Member -MemberType NoteProperty -Name lastAttemptAt -Value $AttemptAt }
    if ($null -ne $Data.source.PSObject.Properties['syncStatus']) { $Data.source.syncStatus = $Status } else { $Data.source | Add-Member -MemberType NoteProperty -Name syncStatus -Value $Status }
    if ($Status -eq 'success') {
        # Keep the cross-process contract in ISO-8601. ConvertFrom-Json may
        # materialize an ISO field as DateTime, whose default ToString() is
        # culture-dependent and was previously displayed inconsistently.
        $successAt = $AttemptAt
        if ($null -ne $Data.source.PSObject.Properties['lastSuccessAt']) { $Data.source.lastSuccessAt = $successAt } else { $Data.source | Add-Member -MemberType NoteProperty -Name lastSuccessAt -Value $successAt }
        if ($null -ne $Data.source.PSObject.Properties['lastError']) { $Data.source.lastError = $null } else { $Data.source | Add-Member -MemberType NoteProperty -Name lastError -Value $null }
    }
    else {
        if ($null -ne $Data.source.PSObject.Properties['lastError']) { $Data.source.lastError = $ErrorText } else { $Data.source | Add-Member -MemberType NoteProperty -Name lastError -Value $ErrorText }
    }
    return $Data
}

function Write-SyncMetadataOnFailure {
    param([string]$AttemptAt, [string]$ErrorText)
    if (-not (Test-Path -LiteralPath $OutputPath)) { return }
    try {
        $existing = Get-Content -LiteralPath $OutputPath -Raw | ConvertFrom-Json
        $existing = Set-SyncMetadata $existing $AttemptAt 'error' $ErrorText
        Write-JsonAtomic $OutputPath $existing
    }
    catch {
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] metadata update failed: $($_.Exception.Message)" | Add-Content -LiteralPath $logPath -Encoding UTF8
    }
}

try {
while ($true) {
    $attemptAt = [DateTimeOffset]::Now.ToString('o')
    try {
        & "$PSScriptRoot\codex_quota_fetch.ps1" -OutputPath $OutputPath | Out-Null
        $data = Get-Content -LiteralPath $OutputPath -Raw | ConvertFrom-Json
        $data = Set-SyncMetadata $data $attemptAt 'success'
        Write-JsonAtomic $OutputPath $data
        Add-HistoryRow -Data $data
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] OK" | Add-Content -LiteralPath $logPath -Encoding UTF8
    }
    catch {
        $message = $_.Exception.Message
        "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $message" | Add-Content -LiteralPath $logPath -Encoding UTF8
        Write-SyncMetadataOnFailure $attemptAt $message
    }

    Start-Sleep -Seconds ([math]::Max(10, $IntervalSeconds))
}
}
finally {
    if ($ownsMutex) { try { $mutex.ReleaseMutex() } catch {} }
    $mutex.Dispose()
}
