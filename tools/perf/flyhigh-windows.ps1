# Launches with FlyHigh frame generation and lists every window the process owns (visible or not).
param(
    [string]$Exe = 'Z:\Games\Switch\Lichii\lichii.exe',
    [string]$Game = 'Z:\Games\Switch\Games\Mario Kart World [0400C3F00006E000][v917504].nup',
    [int]$WaitSec = 35
)
$ErrorActionPreference = 'Stop'
$cfg = Join-Path $env:APPDATA 'lichii\config\qt-config.ini'
$backup = "$cfg.flyhigh-backup"

Add-Type @"
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public class WinEnum {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
}
"@

Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
Start-Sleep -Seconds 2
if (-not (Test-Path $backup)) { Copy-Item $cfg $backup -Force }

try {
    $t = Get-Content $cfg -Raw
    $t = [regex]::Replace($t, '(?m)^frame_gen=.*$', 'frame_gen=true')
    $t = [regex]::Replace($t, '(?m)^frame_gen\\default=.*$', 'frame_gen\default=false')
    $t = [regex]::Replace($t, '(?m)^frame_gen_type=.*$', 'frame_gen_type=3')
    $t = [regex]::Replace($t, '(?m)^frame_gen_type\\default=.*$', 'frame_gen_type\default=false')
    Set-Content $cfg $t -NoNewline

    $log = Join-Path $env:APPDATA 'lichii\log\eden_log.txt'
    Remove-Item $log -Force -ErrorAction SilentlyContinue
    Start-Process $Exe -ArgumentList @('-f', "`"$Game`"")
    Start-Sleep -Seconds $WaitSec

    $proc = Get-Process lichii -ErrorAction SilentlyContinue
    if (-not $proc) { 'lichii exited'; return }
    "pid: $($proc.Id)  main title: $($proc.MainWindowTitle)"

    $windows = New-Object System.Collections.ArrayList
    $cb = [WinEnum+EnumProc]{
        param($h, $l)
        $p = 0
        $pid32 = [uint32]0
        [WinEnum]::GetWindowThreadProcessId($h, [ref]$pid32) | Out-Null
        if ($pid32 -eq $script:targetPid) {
            $sb = New-Object System.Text.StringBuilder 512
            [WinEnum]::GetWindowText($h, $sb, 512) | Out-Null
            $null = $script:windows.Add([pscustomobject]@{
                Visible = [WinEnum]::IsWindowVisible($h)
                Title   = $sb.ToString()
            })
        }
        return $true
    }
    $script:targetPid = $proc.Id
    $script:windows = $windows
    [WinEnum]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
    'windows:'
    $windows | Where-Object { $_.Title } | Format-Table -AutoSize | Out-String

    'log tail:'
    Get-Content $log -Tail 6 | ForEach-Object { $_.Trim() }
} finally {
    Get-Process lichii -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill(); $_.WaitForExit(8000) | Out-Null }
    if (Test-Path $backup) { Copy-Item $backup $cfg -Force }
    'config restored'
}