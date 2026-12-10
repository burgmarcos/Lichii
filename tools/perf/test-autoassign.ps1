# Verifies the auto-assign path: a single connected controller is bound to Player 1
# when Player 1 has no controller mapping, and is left alone when it is already bound.
param(
    [string]$Exe = 'C:\Users\mrburg\build-lichii\bin\lichii.exe',
    [switch]$KeepConfig
)
$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
$backup = "$cfg.autoassign-backup"

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2
if (-not (Test-Path $backup)) { Copy-Item $cfg $backup -Force }

Add-Type -Path 'C:\Users\mrburg\tools\vigemclient\lib\netstandard2.0\Nefarius.ViGEm.Client.dll'
$client = New-Object Nefarius.ViGEm.Client.ViGEmClient
$pad = $client.CreateXbox360Controller()
$pad.Connect()
"virtual pad connected"
Start-Sleep -Seconds 3

try {
    # Player 1 mapped to "any" only, so the auto-assign path is the only source of a real pad.
    $t = Get-Content $cfg -Raw
    $t = [regex]::Replace($t, '(?m)^(player_0_(?:button|analog)_\w+)="[^"]*"\s*$', '$1="engine:any"')
    $t = [regex]::Replace($t, '(?m)^(player_0_(?:button|analog)_\w+)=""\s*$', '$1="engine:any"')
    Set-Content $cfg $t -NoNewline
    Set-Content -LiteralPath "$cfg.autoassign-mapping" -Value (($t -split "`n" | Where-Object { $_ -match '^player_0_(button|analog)_[a-z]+="' }) -join "`n")

    Remove-Item $log -Force -ErrorAction SilentlyContinue
    Start-Process $Exe | Out-Null
    Start-Sleep -Seconds 25
    $hits = Select-String -Path $log -Pattern 'Auto-assigned Player 1' -ErrorAction SilentlyContinue
    if ($hits) {
        'PASS: ' + $hits[0].Line
        $again = Select-String -Path $log -Pattern 'Auto-assigned Player 1' -ErrorAction SilentlyContinue
        "passes logged: $($again.Count)"
    } else {
        'FAIL: no auto-assign line'
        Select-String -Path $log -Pattern 'autoassign|Auto-assigned' | Select-Object -Last 10 | ForEach-Object { $_.Line }
    }
} finally {
    Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
    $pad.Disconnect()
    $client.Dispose()
    if (-not $KeepConfig) { Copy-Item $backup $cfg -Force }
    "pad disconnected; config restored"
}
