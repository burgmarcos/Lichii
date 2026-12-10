param(
    [int]$StartWaitSec = 0,
    [string]$Out = 'C:\Users\mrburg\gp-race.png'
)

Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class GPKeys {
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte s, uint f, UIntPtr e);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
    public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
}
"@
Get-Process AsMonitorControl,AsHDRControl,AsHotplugCtrl -ErrorAction SilentlyContinue | ForEach-Object { $_.Kill() }

function Tap([byte]$vk, [int]$hold = 120, [int]$wait = 2200) {
    [GPKeys]::keybd_event($vk, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds $hold
    [GPKeys]::keybd_event($vk, 0, 2, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds $wait
}

Start-Sleep -Seconds $StartWaitSec
$proc = Get-Process lichii -ErrorAction SilentlyContinue | Sort-Object StartTime -Descending | Select-Object -First 1
if (-not $proc) { 'no lichii'; exit 1 }
$pidL = $proc.Id
$script:hwnd = [IntPtr]::Zero
$cb = [GPKeys+EnumWindowsProc]{
    param($h, $l)
    $p = 0
    [GPKeys]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null
    if ($p -eq $pidL) {
        $sb = New-Object System.Text.StringBuilder 512
        [GPKeys]::GetWindowText($h, $sb, 512) | Out-Null
        if ($sb.ToString() -like '*Mario*') { $script:hwnd = $h }
    }
    return $true
}
[GPKeys]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
if ($script:hwnd -eq [IntPtr]::Zero) { 'game window not found'; exit 1 }

$fg = [GPKeys]::GetForegroundWindow()
$fgT = [GPKeys]::GetWindowThreadProcessId($fg, [IntPtr]::Zero)
$my = [GPKeys]::GetCurrentThreadId()
[GPKeys]::AttachThreadInput($my, $fgT, $true) | Out-Null
[GPKeys]::ShowWindow($script:hwnd, 9) | Out-Null
[GPKeys]::BringWindowToTop($script:hwnd) | Out-Null
[GPKeys]::SetForegroundWindow($script:hwnd) | Out-Null
Start-Sleep -Milliseconds 300
[GPKeys]::AttachThreadInput($my, $fgT, $false) | Out-Null

# Title: L + R
[GPKeys]::keybd_event(0x51, 0, 0, [UIntPtr]::Zero)
[GPKeys]::keybd_event(0x45, 0, 0, [UIntPtr]::Zero)
Start-Sleep -Milliseconds 350
[GPKeys]::keybd_event(0x51, 0, 2, [UIntPtr]::Zero)
[GPKeys]::keybd_event(0x45, 0, 2, [UIntPtr]::Zero)
Start-Sleep -Milliseconds 4000

Tap 0x43 120 2400   # Single Player
Tap 0x43 120 2200   # Grand Prix
Tap 0x43 120 2200   # character
Tap 0x43 120 2200   # kart
Tap 0x43 120 1800   # cup -> class screen
Tap 0x27 120 500    # 100cc
Tap 0x27 120 500    # 150cc
Tap 0x43 120 1800   # confirm class
Tap 0x43 120 2000   # Start Grand Prix? OK
Tap 0x43 120 2500   # harmless if the prompt already closed (A = accelerate)
Start-Sleep -Seconds 8
& 'C:\Users\mrburg\game-shot.ps1' -Out $Out -NoClick
