# Sweeps Lichii settings against a fixed MKW benchmark run and records a CSV.
# Each config: boot -> automated Grand Prix entry -> warm-up -> 60 s measured window.
# Usage: powershell -File sweep-lichii.ps1 [-Only name,name]
param(
    [string]$Game = 'Z:\Games\Switch\Games\Mario Kart World [0400C3F00006E000][v917504].nup',
    [string]$Exe = 'C:\Users\mrburg\build-lichii\bin\lichii.exe',
    [string]$ConfigsFile = 'C:\Users\mrburg\sweep-configs.txt',
    [string]$Out = 'C:\Users\mrburg\sweep-results.csv',
    [int]$BootSec = 32,
    [int]$WarmSec = 40,
    [int]$MeasureSec = 60,
    [string]$Only = '',
    [switch]$NoRelaunch
)

$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
$onlyList = @($Only -split ',' | Where-Object { $_ })

function Set-Setting([string]$k, [string]$v) {
    $t = Get-Content $cfg -Raw
    if ($t -match "(?m)^$([regex]::Escape($k))\\default=") {
        $t = [regex]::Replace($t, "(?m)^$([regex]::Escape($k))\\default=.*$", "$k\default=false")
    } else {
        $t = $t -replace '(?m)^(\[.?Settings.?\]|\[Renderer\]|\[System\]|\[Core\]|\[Cpu\])$', "`$1`n$k\default=false"
    }
    if ($t -match "(?m)^$([regex]::Escape($k))=") {
        $t = [regex]::Replace($t, "(?m)^$([regex]::Escape($k))=.*$", "$k=$v")
    } else {
        $t = $t -replace '(?m)^(\[.?Settings.?\]|\[Renderer\]|\[System\]|\[Core\]|\[Cpu\])$', "`$1`n$k=$v"
    }
    Set-Content $cfg $t -NoNewline
}

function Measure-Window([int]$sec) {
    Remove-Item $log -Force -ErrorAction SilentlyContinue
    $env:EDEN_NX2_STUTTER_TRACE = '1'
    Start-Process $Exe -ArgumentList @('-f', "`"$Game`"")
    Start-Sleep -Seconds $BootSec
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\run-gp.ps1' -StartWaitSec 0 -Out 'C:\Users\mrburg\sweep-last.png' | Out-Null
    Start-Sleep -Seconds $WarmSec
    Start-Sleep -Seconds $sec

    $text = Get-Content $log -Raw -ErrorAction SilentlyContinue
    if (-not $text) { return $null }
    $rows = [regex]::Matches($text, 'Nx2StutterSummary window_s=([\d.]+) frames=(\d+) over33=(\d+) over100=(\d+)') |
        ForEach-Object {
            [pscustomobject]@{
                w   = [double]$_.Groups[1].Value
                f   = [int]$_.Groups[2].Value
                o33 = [int]$_.Groups[3].Value
            }
        }
    if (-not $rows -or $rows.Count -lt 3) { return $null }
    $rows = @($rows | Select-Object -Last 6)
    # All-60 windows means the automated menu entry did not reach the race: press A and retake.
    $allSixty = ($rows | Where-Object { $_.fps -lt 58 } | Measure-Object).Count -eq 0
    $rows = $rows | ForEach-Object { $_ | Add-Member -NotePropertyName fps -NotePropertyValue ($_.f / $_.w) -PassThru }
    if (($rows | Where-Object { $_.fps -lt 58 } | Measure-Object).Count -eq 0) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\game-tap.ps1' -Vk c -NoClick -WaitMs 20000 -Out 'C:\Users\mrburg\sweep-last.png' | Out-Null
        Start-Sleep -Seconds ($WarmSec + $sec)
        $text = Get-Content $log -Raw -ErrorAction SilentlyContinue
        $rows = [regex]::Matches($text, 'Nx2StutterSummary window_s=([\d.]+) frames=(\d+) over33=(\d+) over100=(\d+)') |
            ForEach-Object {
                [pscustomobject]@{
                    w   = [double]$_.Groups[1].Value
                    f   = [int]$_.Groups[2].Value
                    o33 = [int]$_.Groups[3].Value
                    fps = [double]$_.Groups[2].Value / [double]$_.Groups[1].Value
                }
            }
        $rows = @($rows | Select-Object -Last 6)
        if (-not $rows) { return $null }
    }
    $frames = ($rows | Measure-Object -Property f -Sum).Sum
    $secs = ($rows | Measure-Object -Property w -Sum).Sum
    $p99 = ($rows | Measure-Object -Property o33 -Sum).Sum
    $gpu = (& 'C:\Windows\System32\nvidia-smi.exe' --query-gpu=memory.used,utilization.gpu,temperature.gpu,power.draw --format=csv,noheader) -replace ' MiB','' -replace ' %','' -replace ' W',''
    $g = $gpu -split ',\s*'
    $fg = [regex]::Matches($text, 'Frame generation[^:]*: (\d+) game FPS \+ (\d+) generated') | Select-Object -Last 1
    return [pscustomobject]@{
        fps      = [math]::Round($frames / $secs, 1)
        over33   = $p99
        vram_mib = $g[0]
        gpu_pct  = $g[1]
        temp_c   = $g[2]
        watts    = $g[3]
        fg       = if ($fg) { "$($fg.Groups[1].Value)+$($fg.Groups[2].Value)" } else { '' }
    }
}

$results = @()
foreach ($line in Get-Content $ConfigsFile) {
    $line = $line.Trim()
    if (-not $line -or $line.StartsWith('#')) { continue }
    $parts = $line -split '\|', 2
    $name = $parts[0].Trim()
    $pairs = if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }
    if ($onlyList.Count -gt 0 -and $onlyList -notcontains $name) { continue }

    "=== $name  ($pairs)"
    Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
    Start-Sleep -Seconds 2
    if ($pairs) {
        foreach ($kv in ($pairs -split ';')) {
            $kvp = $kv -split '=', 2
            Set-Setting $kvp[0].Trim() $kvp[1].Trim()
        }
    }
    $r = Measure-Window $MeasureSec
    if (-not $r) { "    no measurement"; continue }
    $row = [pscustomobject]@{ name = $name; config = $pairs; fps = $r.fps; over33 = $r.over33; vram_mib = $r.vram_mib; gpu_pct = $r.gpu_pct; temp_c = $r.temp_c; watts = $r.watts; fg = $r.fg }
    $results += $row
    $row | Export-Csv -Path $Out -NoTypeInformation -Append -Encoding utf8
    "    FPS $($r.fps)  over33 $($r.over33)  VRAM $($r.vram_mib) MiB  GPU $($r.gpu_pct)%  $($r.temp_c) C  $($r.watts) W  $($r.fg)"
}
$results | Format-Table -AutoSize
