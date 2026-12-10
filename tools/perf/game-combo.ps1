param(
    [string]$Match = '*Mario*',
    [string[]]$Keys = @('q', 'e'),
    [int]$HoldMs = 300,
    [int]$WaitMs = 2500,
    [string]$Out = 'C:\Users\mrburg\game-shot.png'
)

$script:match = $Match
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class ComboKeys2 {
    [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
    public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr pid);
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
Start-Sleep -Milliseconds 400

$proc = Get-Process lichii -ErrorAction SilentlyContinue | Sort-Object StartTime -Descending | Select-Object -First 1
if (-not $proc) { 'no lichii'; exit 1 }
$pidL = $proc.Id
$script:hwnd = [IntPtr]::Zero
$cb = [ComboKeys2+EnumWindowsProc]{
    param($h, $l)
    $p = 0
    [ComboKeys2]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null
    if ($p -eq $pidL) {
        $sb = New-Object System.Text.StringBuilder 512
        [ComboKeys2]::GetWindowText($h, $sb, 512) | Out-Null
        if ($sb.ToString() -like $script:match) { $script:hwnd = $h }
    }
    return $true
}
[ComboKeys2]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null

$fg = [ComboKeys2]::GetForegroundWindow()
$fgThread = [ComboKeys2]::GetWindowThreadProcessId($fg, [IntPtr]::Zero)
$my = [ComboKeys2]::GetCurrentThreadId()
[ComboKeys2]::AttachThreadInput($my, $fgThread, $true) | Out-Null
[ComboKeys2]::ShowWindow($script:hwnd, 9) | Out-Null
[ComboKeys2]::BringWindowToTop($script:hwnd) | Out-Null
[ComboKeys2]::SetForegroundWindow($script:hwnd) | Out-Null
Start-Sleep -Milliseconds 300
[ComboKeys2]::AttachThreadInput($my, $fgThread, $false) | Out-Null
Start-Sleep -Milliseconds 200

foreach ($k in $Keys) {
    $vk = [byte][char]::ToUpper($k[0])
    [ComboKeys2]::keybd_event($vk, 0, 0, [UIntPtr]::Zero)
}
Start-Sleep -Milliseconds $HoldMs
foreach ($k in $Keys) {
    $vk = [byte][char]::ToUpper($k[0])
    [ComboKeys2]::keybd_event($vk, 0, 2, [UIntPtr]::Zero)
}
Start-Sleep -Milliseconds $WaitMs
& 'C:\Users\mrburg\game-shot.ps1' -Out $Out -NoClick
