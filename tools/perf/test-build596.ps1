# Tests Fast Fusion input and FlyHigh on the unmodified public build-596.
param(
    [string]$Exe = 'C:\Users\mrburg\build-596\app\lichii.exe',
    [string]$Game = 'Z:\Games\Switch\Games\Fast Fusion [040041E0212AE000][v0].nup',
    [int]$BootSec = 55,
    [ValidateSet('input', 'flyhigh')]
    [string]$Test = 'input'
)
$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
$backup = "$cfg.b596-backup"

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2
if (-not (Test-Path $backup)) { Copy-Item $cfg $backup -Force }
$t = Get-Content $cfg -Raw
if ($Test -eq 'flyhigh') {
    $t = [regex]::Replace($t, '(?m)^frame_gen=.*$', 'frame_gen=true')
    $t = [regex]::Replace($t, '(?m)^frame_gen\\default=.*$', 'frame_gen\default=false')
    $t = [regex]::Replace($t, '(?m)^frame_gen_type=.*$', 'frame_gen_type=3')
    $t = [regex]::Replace($t, '(?m)^frame_gen_type\\default=.*$', 'frame_gen_type\default=false')
} else {
    $t = [regex]::Replace($t, '(?m)^frame_gen=.*$', 'frame_gen=false')
    $t = [regex]::Replace($t, '(?m)^frame_gen\\default=.*$', 'frame_gen\default=false')
}
Set-Content $cfg $t -NoNewline

try {
    Remove-Item $log -Force -ErrorAction SilentlyContinue
    Start-Process $Exe -ArgumentList @('-f', "`"$Game`"")
    Start-Sleep -Seconds $BootSec
    $proc = Get-Process lichii -ErrorAction SilentlyContinue
    if (-not $proc) { 'lichii exited'; return }
    "window: $($proc.MainWindowTitle)"
    $booted = Select-String -Path $log -Pattern 'Booting game' -ErrorAction SilentlyContinue
    "booted: $([bool]$booted)"

    if ($Test -eq 'input') {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\ff-focus-test.ps1' -Match '*Fast Fusion*' -NoPress -Out 'C:\Users\mrburg\b596-ff-before.png' | Out-Null
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\game-combo.ps1' -Keys q,e -HoldMs 800 -WaitMs 4000 -Match '*Fast Fusion*' -Out 'C:\Users\mrburg\tmp.png' | Out-Null
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\ff-focus-test.ps1' -Match '*Fast Fusion*' -NoPress -Out 'C:\Users\mrburg\b596-ff-after.png' | Out-Null
        'L+R sent'
    } else {
        "flyhigh dll only: $((Get-ChildItem (Join-Path $env:APPDATA 'lichii\flyhigh') -ErrorAction SilentlyContinue | Measure-Object).Count) files"
        Select-String -Path $log -Pattern 'FlyHigh|frame gen|Booting|Waiting for the game list' | Select-Object -First 6 | ForEach-Object { $_.Line }
    }
} finally {
    Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
    if (Test-Path $backup) { Copy-Item $backup $cfg -Force }
    'config restored'
}
