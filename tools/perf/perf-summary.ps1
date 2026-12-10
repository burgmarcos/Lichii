param(
    [string]$Log = (Join-Path $env:APPDATA 'lichii\log\eden_log.txt'),
    [int]$Last = 12
)

$lines = Select-String -Path $Log -Pattern 'Nx2StutterSummary' | ForEach-Object { $_.Line }
if (-not $lines) {
    'no Nx2StutterSummary lines; run with EDEN_NX2_STUTTER_TRACE=1'
    return
}

$rows = foreach ($line in $lines) {
    $window = [double]([regex]::Match($line, 'window_s=([0-9.]+)').Groups[1].Value)
    $frames = [int]([regex]::Match($line, 'frames=(\d+)').Groups[1].Value)
    $over33 = [int]([regex]::Match($line, 'over33=(\d+)').Groups[1].Value)
    $histRaw = [regex]::Match($line, 'hist=([^ ]+)').Groups[1].Value
    $hist = @{}
    if ($histRaw -and $histRaw -ne 'none') {
        foreach ($pair in $histRaw.Split(',')) {
            $kv = $pair.Split(':')
            $hist[[int]$kv[0]] = [int]$kv[1]
        }
    }
    $total = ($hist.Values | Measure-Object -Sum).Sum
    $p99 = 0
    if ($total -gt 0) {
        $running = 0
        foreach ($bin in ($hist.Keys | Sort-Object)) {
            $running += $hist[$bin]
            if ($running -ge [math]::Ceiling($total * 0.99)) { $p99 = $bin; break }
        }
    }
    [pscustomobject]@{
        window_s = $window
        frames   = $frames
        fps      = if ($window -gt 0) { [math]::Round($frames / $window, 1) } else { 0 }
        over33   = $over33
        p99_ms   = $p99
    }
}

$rows | Select-Object -Last $Last | Format-Table -AutoSize

$tail = $rows | Select-Object -Last $Last
$frames = ($tail | Measure-Object frames -Sum).Sum
$seconds = ($tail | Measure-Object window_s -Sum).Sum
"weighted FPS (last $($tail.Count) windows): $([math]::Round($frames / $seconds, 1))"
