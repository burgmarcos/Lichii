param(
    [string]$Out = 'C:\Users\mrburg\game-shot.png',
    [int]$Width = 1280,
    [switch]$NoClick
)

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class ShotWin {
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
    public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
}
"@

$proc = Get-Process lichii -ErrorAction SilentlyContinue | Sort-Object StartTime -Descending | Select-Object -First 1
if (-not $proc) { 'no lichii'; exit 1 }
$pidL = $proc.Id
$script:hwnd = [IntPtr]::Zero
$cb = [ShotWin+EnumWindowsProc]{
    param($h, $l)
    $p = 0
    [ShotWin]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null
    if ($p -eq $pidL) {
        $sb = New-Object System.Text.StringBuilder 512
        [ShotWin]::GetWindowText($h, $sb, 512) | Out-Null
        if ($sb.ToString() -like '*Mario*' -or $sb.ToString() -like '*Lichii*') { $script:hwnd = $h }
    }
    return $true
}
[ShotWin]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
if (-not $NoClick) {
    [ShotWin]::BringWindowToTop($script:hwnd) | Out-Null
    [ShotWin]::SetForegroundWindow($script:hwnd) | Out-Null
    Start-Sleep -Milliseconds 400
}

$screen = [System.Windows.Forms.SystemInformation]::VirtualScreen
$bmp = New-Object System.Drawing.Bitmap $screen.Width, $screen.Height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($screen.Left, $screen.Top, 0, 0, $bmp.Size)
$g.Dispose()
$h = [int]($screen.Height * $Width / $screen.Width)
$small = New-Object System.Drawing.Bitmap $Width, $h
$g2 = [System.Drawing.Graphics]::FromImage($small)
$g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g2.DrawImage($bmp, 0, 0, $Width, $h)
$g2.Dispose()
$small.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$small.Dispose(); $bmp.Dispose()
"focus=$([ShotWin]::GetForegroundWindow() -eq $script:hwnd) hwnd=$script:hwnd saved=$Out"
