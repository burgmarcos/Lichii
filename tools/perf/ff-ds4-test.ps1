# Tests Fast Fusion with a virtual DualShock 4 (the DS4 clue from #3309) instead of an XInput pad.
param(
    [string]$Exe = 'Z:\Games\Switch\Lichii\lichii.exe',
    [string]$Game = 'Z:\Games\Switch\Games\Fast Fusion [040041E0212AE000][v0].nup',
    [string]$Out = 'C:\Users\mrburg\ff-ds4.png',
    [int]$BootSec = 50
)
$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
$backup = "$cfg.ds4-backup"

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2
if (-not (Test-Path $backup)) { Copy-Item $cfg $backup -Force }

Add-Type -Path 'C:\Users\mrburg\tools\vigemclient\lib\netstandard2.0\Nefarius.ViGEm.Client.dll'
$client = New-Object Nefarius.ViGEm.Client.ViGEmClient
$pad = $client.CreateDualShock4Controller()
$pad.Connect()
Start-Sleep -Seconds 3
"DS4 connected: $($pad.GetType().Name)"

# DS4 report bits: Cross 0x02, L1 0x10, R1 0x20.

try {
    $t = Get-Content $cfg -Raw
    $t = [regex]::Replace($t, '(?m)^(player_0_(?:button|analog)_\w+)="[^"]*"\s*$', '$1="engine:any"')
    $t = [regex]::Replace($t, '(?m)^pauseWhenInBackground=.*$', 'pauseWhenInBackground=false')
    $t = [regex]::Replace($t, '(?m)^pauseWhenInBackground\\default=.*$', 'pauseWhenInBackground\default=false')
    Set-Content $cfg $t -NoNewline

    Remove-Item $log -Force -ErrorAction SilentlyContinue
    Start-Process $Exe -ArgumentList @('-f', "`"$Game`"")
    Start-Sleep -Seconds $BootSec
    Select-String -Path $log -Pattern 'Auto-assigned' | ForEach-Object { $_.Line }

    # Focus the game over whatever is in front, then press L1+R1 (the prompt's L+R).
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\ff-focus-test.ps1' -Match '*Fast Fusion*' -NoPress -Out 'C:\Users\mrburg\ff-ds4-before.png' | Out-Null

    $pad.SetButtonsFull([UInt16]0x30)   # L1 + R1
    Start-Sleep -Milliseconds 500
    $pad.SetButtonsFull([UInt16]0)
    Start-Sleep -Seconds 4

    for ($i = 0; $i -lt 3; $i++) {
        $pad.SetButtonsFull([UInt16]0x02)   # Cross
        Start-Sleep -Milliseconds 150
        $pad.SetButtonsFull([UInt16]0)
        Start-Sleep -Seconds 2
    }

    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\mrburg\ff-focus-test.ps1' -Match '*Fast Fusion*' -NoPress -Out $Out | Out-Null
    'DS4 presses sent'
    Select-String -Path $log -Pattern 'SDLDriver: (DualShock|.*Controller connected|GUID)' | Select-Object -Last 4 | ForEach-Object { $_.Line }
} finally {
    Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
    $pad.Disconnect()
    $client.Dispose()
    if (Test-Path $backup) { Copy-Item $backup $cfg -Force }
    'config restored'
}
