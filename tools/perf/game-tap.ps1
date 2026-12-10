param(
    [string]$Match = '*Mario*',
    [string]$Vk = 'DOWN',
    [int]$HoldMs = 150,
    [int]$WaitMs = 1500,
    [string]$Out = 'C:\Users\mrburg\game-shot.png',
    [switch]$NoClick
)

$script:match = $Match
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class TapWin {
    [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
    public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint dx, uint dy, uint d, IntPtr e);
    public struct RECT { public int Left, Top, Right, Bottom; }
    public struct POINT { public int X, Y; }
}
"@
$vkMap = @{ LEFT = 0x25; UP = 0x26; RIGHT = 0x27; DOWN = 0x28; ENTER = 0x0D; ESC = 0x1B; F11 = 0x7A }
if ($vkMap.ContainsKey($Vk.ToUpper())) { $code = [byte]$vkMap[$Vk.ToUpper()] }
else { $code = [byte][char]::ToUpper($Vk[0]) }

$proc = Get-Process lichii -ErrorAction SilentlyContinue | Sort-Object StartTime -Descending | Select-Object -First 1
if (-not $proc) { 'no lichii'; exit 1 }
$pidL = $proc.Id
$script:hwnd = [IntPtr]::Zero
$cb = [TapWin+EnumWindowsProc]{
    param($h, $l)
    $p = 0
    [TapWin]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null
    if ($p -eq $pidL) {
        $sb = New-Object System.Text.StringBuilder 512
        [TapWin]::GetWindowText($h, $sb, 512) | Out-Null
        if ($sb.ToString() -like $script:match) { $script:hwnd = $h }
    }
    return $true
}
[TapWin]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
$fgT=[TapWin]::GetWindowThreadProcessId([TapWin]::GetForegroundWindow(),[IntPtr]::Zero)
$myT=[TapWin]::GetCurrentThreadId()
[TapWin]::AttachThreadInput($myT,$fgT,$true) | Out-Null
[TapWin]::ShowWindow($script:hwnd, 9) | Out-Null
[TapWin]::BringWindowToTop($script:hwnd) | Out-Null
[TapWin]::SetForegroundWindow($script:hwnd) | Out-Null
Start-Sleep -Milliseconds 250
[TapWin]::AttachThreadInput($myT,$fgT,$false) | Out-Null
Start-Sleep -Milliseconds 400

if (-not $NoClick) {
    $r = New-Object TapWin+RECT
    [TapWin]::GetClientRect($script:hwnd, [ref]$r) | Out-Null
    $pt = New-Object TapWin+POINT
    $pt.X = [int](($r.Right - $r.Left) / 2)
    $pt.Y = [int](($r.Bottom - $r.Top) / 2)
    [TapWin]::ClientToScreen($script:hwnd, [ref]$pt) | Out-Null
    [TapWin]::SetCursorPos($pt.X, $pt.Y) | Out-Null
    Start-Sleep -Milliseconds 150
    [TapWin]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero)
    [TapWin]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 250
}

[TapWin]::keybd_event($code, 0, 0, [UIntPtr]::Zero)
Start-Sleep -Milliseconds $HoldMs
[TapWin]::keybd_event($code, 0, 2, [UIntPtr]::Zero)
Start-Sleep -Milliseconds $WaitMs
& 'C:\Users\mrburg\game-shot.ps1' -Out $Out -NoClick
