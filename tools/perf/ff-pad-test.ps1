# Boots Fast Fusion, focuses it, and drives it with a virtual Xbox 360 pad.
param(
    [string]$Exe = 'C:\Users\mrburg\build-lichii\bin\lichii.exe',
    [string]$Game = 'Z:\Games\Switch\Games\Fast Fusion [040041E0212AE000][v0].nup',
    [string]$Out = 'C:\Users\mrburg\ff-pad.png',
    [int]$BootSec = 50,
    [int]$Presses = 4
)
$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
$backup = "$cfg.ff-pad-backup"

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2
if (-not (Test-Path $backup)) { Copy-Item $cfg $backup -Force }

Add-Type -Path 'C:\Users\mrburg\tools\vigemclient\lib\netstandard2.0\Nefarius.ViGEm.Client.dll'
$client = New-Object Nefarius.ViGEm.Client.ViGEmClient
$pad = $client.CreateXbox360Controller()
$pad.Connect()
Start-Sleep -Seconds 3

# XInput button bits: start 0x0010, A 0x1000, B 0x2000, X 0x4000, Y 0x8000.
function Press([int]$mask, [int]$hold = 150, [int]$wait = 2000) {
    $pad.SetButtonsFull([UInt16]$mask)
    Start-Sleep -Milliseconds $hold
    $pad.SetButtonsFull([UInt16]0)
    Start-Sleep -Milliseconds $wait
}

try {
    $t = Get-Content $cfg -Raw
    $t = [regex]::Replace($t, '(?m)^(player_0_(?:button|analog)_\w+)="[^"]*"\s*$', '$1="engine:any"')
    $t = [regex]::Replace($t, '(?m)^pauseWhenInBackground=.*$', 'pauseWhenInBackground=false')
    $t = [regex]::Replace($t, '(?m)^pauseWhenInBackground\\default=.*$', 'pauseWhenInBackground\default=false')
    Set-Content $cfg $t -NoNewline

    Remove-Item $log -Force -ErrorAction SilentlyContinue
    $env:EDEN_NX2_STUTTER_TRACE = '1'
    Start-Process $Exe -ArgumentList @('-f', "`"$Game`"")
    Start-Sleep -Seconds $BootSec

    Select-String -Path $log -Pattern 'Auto-assigned' | ForEach-Object { $_.Line }

    for ($i = 0; $i -lt $Presses; $i++) {
        # Focus with an unmapped key so the pad presses land on a foreground window.
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\game-tap.ps1' -Vk p -NoClick -WaitMs 600 -Match '*Fast Fusion*' -Out 'C:\Users\mrburg\tmp.png' | Out-Null
        Press 0x1000 150 2500
    }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\game-shot.ps1' -Out $Out | Out-Null
    'pad presses sent'
} finally {
    Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
    $pad.Disconnect()
    $client.Dispose()
    if (Test-Path $backup) { Copy-Item $backup $cfg -Force }
    'pad disconnected; config restored'
}
