param(
    [Parameter(Mandatory = $true)][string]$Game,
    [ValidateSet('baseline', 'up1080', 'up1080fg', 'mode60', 'clocks', 'custom')]
    [string]$Preset = 'baseline',
    [int]$Seconds = 90,
    [string]$Exe = 'Z:\Games\Switch\Lichii\lichii.exe',
    [switch]$Cold,
    [switch]$KeepLog,
    [switch]$ApplyOnly
)

$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
$cache = Join-Path $env:APPDATA 'lichii\cache\game_list\scan.v1'
$result = 'C:\Users\mrburg\bench-result.txt'
$ts = Get-Date -Format 'yyyyMMdd-HHmmss'

# resolution_setup: 1=0.5x, 2=0.75x, 3=1x
# scaling_filter: 5=ScaleForce, 6=FSR, 15=FSR3
# anti_aliasing: 0=None, 1=FXAA, 2=SMAA
# frame_gen_type: 1=OpticalFlow, 3=FlyHigh
$presets = @{
    baseline = @{ resolution_setup = 3; scaling_filter = 5; anti_aliasing = 2; frame_gen = 'false'; mkw_60fps = 'false'; force_max_clock = 'false' }
    up1080   = @{ resolution_setup = 2; scaling_filter = 15; anti_aliasing = 0; frame_gen = 'false'; mkw_60fps = 'false'; force_max_clock = 'false' }
    up1080fg = @{ resolution_setup = 2; scaling_filter = 15; anti_aliasing = 0; frame_gen = 'true'; frame_gen_type = 3; frame_gen_multiplier = 2; frame_gen_target_rate = 60; frame_gen_flyhigh_protect_hud = 'true'; mkw_60fps = 'false' }
    mode60   = @{ resolution_setup = 1; scaling_filter = 15; anti_aliasing = 0; frame_gen = 'false'; mkw_60fps = 'true'; mkw_60fps_fallback = 'true'; force_max_clock = 'false' }
    clocks   = @{ force_max_clock = 'true'; use_custom_cpu_ticks = 'true' }
    custom   = @{}
}

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2
Copy-Item $cfg "$cfg.bench-$ts.bak" -Force

$values = $presets[$Preset]
foreach ($key in $values.Keys) {
    $value = $values[$key]
    $text = Get-Content $cfg -Raw
    if ($text -match "(?m)^$([regex]::Escape($key))=.*$") {
        $text = [regex]::Replace($text, "(?m)^$([regex]::Escape($key))=.*$", "$key=$value")
        $text = [regex]::Replace($text, "(?m)^$([regex]::Escape($key))\\default=.*$",
                                 "$key\default=false")
        Set-Content -LiteralPath $cfg -Value $text -NoNewline
    } else {
        "missing key $key" | Add-Content $result
    }
}

if ($ApplyOnly) {
    "applied preset=$Preset at $(Get-Date -Format o)" | Set-Content $result
    Select-String -Path $cfg -Pattern '^(resolution_setup|scaling_filter|anti_aliasing|frame_gen|frame_gen_type|frame_gen_multiplier|frame_gen_target_rate|mkw_60fps|force_max_clock|use_custom_cpu_ticks)=' | ForEach-Object { $_.Line } | Add-Content $result
    Get-Content $result
    return
}

if ($Cold -and (Test-Path $cache)) {
    Copy-Item $cache "$cache.bench-$ts.bak" -Force
    Remove-Item $cache -Force
}
Remove-Item $log -Force -ErrorAction SilentlyContinue

$env:EDEN_NX2_STUTTER_TRACE = '1'
$p = Start-Process -FilePath $Exe -ArgumentList @('-f', ('"' + $Game + '"')) -PassThru
"[$(Get-Date -Format HH:mm:ss)] preset=$Preset pid=$($p.Id) game=$Game" | Set-Content $result
Start-Sleep -Seconds $Seconds

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2

"--- settings ---" | Add-Content $result
Select-String -Path $cfg -Pattern '^(resolution_setup|scaling_filter|anti_aliasing|frame_gen|frame_gen_type|frame_gen_multiplier|frame_gen_target_rate|mkw_60fps|force_max_clock|use_custom_cpu_ticks)=' | ForEach-Object { $_.Line } | Add-Content $result
"--- perf ---" | Add-Content $result
& 'C:\Users\mrburg\perf-summary.ps1' -Log $log | Out-String | Add-Content $result
Get-Content $result
