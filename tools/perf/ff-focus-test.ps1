# Focuses the Lichii game window over other apps, presses a virtual pad, and screenshots.
param(
    [string]$Match = '*Fast Fusion*',
    [int]$Presses = 4,
    [int]$ButtonMask = 0x1000,   # A
    [string]$Out = 'C:\Users\mrburg\ff-focus.png',
    [switch]$NoPress
)
$ErrorActionPreference = 'Stop'
Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class FWin {
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
    public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    public struct RECT { public int Left, Top, Right, Bottom; }
}
"@
Add-Type -AssemblyName System.Drawing

function Find-Window([string]$match) {
    $found = [IntPtr]::Zero
    $cb = [FWin+EnumWindowsProc]{
        param($h, $l)
        $sb = New-Object System.Text.StringBuilder 512
        [FWin]::GetWindowText($h, $sb, 512) | Out-Null
        if ($sb.ToString() -like $match) { $script:found = $h }
        return $true
    }
    $script:found = [IntPtr]::Zero
    [FWin]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
    return $script:found
}

$game = Find-Window $Match
if ($game -eq [IntPtr]::Zero) { 'game window not found'; exit 1 }

# Move whatever holds the foreground out of the way (minimize it), then focus the game.
$fg = [FWin]::GetForegroundWindow()
if ($fg -ne $game) {
    $sb = New-Object System.Text.StringBuilder 512
    [FWin]::GetWindowText($fg, $sb, 512) | Out-Null
    "foreground was: $($sb.ToString())"
    [FWin]::ShowWindow($fg, 6) | Out-Null   # SW_MINIMIZE
    Start-Sleep -Milliseconds 400
}
$fgT = [FWin]::GetWindowThreadProcessId($fg, [IntPtr]::Zero)
$myT = [FWin]::GetCurrentThreadId()
[FWin]::AttachThreadInput($myT, $fgT, $true) | Out-Null
[FWin]::ShowWindow($game, 9) | Out-Null
[FWin]::BringWindowToTop($game) | Out-Null
[FWin]::SetForegroundWindow($game) | Out-Null
Start-Sleep -Milliseconds 500
[FWin]::AttachThreadInput($myT, $fgT, $false) | Out-Null
"focused: $([FWin]::GetForegroundWindow() -eq $game)"

if (-not $NoPress) {
    Add-Type -Path 'C:\Users\mrburg\tools\vigemclient\lib\netstandard2.0\Nefarius.ViGEm.Client.dll'
    $client = New-Object Nefarius.ViGEm.Client.ViGEmClient
    $pad = $client.CreateXbox360Controller()
    $pad.Connect()
    Start-Sleep -Seconds 2
    for ($i = 0; $i -lt $Presses; $i++) {
        $pad.SetButtonsFull([UInt16]$ButtonMask)
        Start-Sleep -Milliseconds 150
        $pad.SetButtonsFull([UInt16]0)
        Start-Sleep -Milliseconds 2500
    }
    "pad presses: $Presses"
    $pad.Disconnect()
    $client.Dispose()
}

Start-Sleep -Seconds 1
$r = New-Object FWin+RECT
if ([FWin]::GetWindowRect($game, [ref]$r)) {
    $w = $r.Right - $r.Left
    $h = $r.Bottom - $r.Top
    $bmp = New-Object System.Drawing.Bitmap $w, $h
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.Left, $r.Top, 0, 0, (New-Object System.Drawing.Size $w, $h))
    $bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
    "saved $Out ($w x $h)"
}
