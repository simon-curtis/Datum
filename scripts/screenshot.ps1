param(
    [Parameter(Mandatory)][string]$Executable,
    [Parameter(Mandatory)][string]$Path,
    [string[]]$Arguments = @(),
    [string]$UserData,
    [int]$Settle = 3000,
    [int[]]$Click = @(),
    [int]$Timeout = 60000
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -Namespace Datum -Name Screen -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Rect rect);
[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint message, IntPtr wide, IntPtr packed);
[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr window, IntPtr context, uint flags);
[DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out Rect value, int size);
'@

[Datum.Screen]::SetProcessDPIAware() | Out-Null
$clock = [System.Diagnostics.Stopwatch]::StartNew()
$start = @{ FilePath = (Resolve-Path $Executable).Path; PassThru = $true }
if ($Arguments) { $start.ArgumentList = $Arguments }
if ($UserData) { $start.Environment = @{ DATUM_USER_DATA = $UserData } }
$process = Start-Process @start
try {
    $handle = [IntPtr]::Zero
    $rect = New-Object Datum.Screen+Rect
    $shown = $false
    while (-not $shown -and $clock.ElapsedMilliseconds -lt $Timeout) {
        $process.Refresh()
        if ($process.HasExited) { throw "$Executable exited with code $($process.ExitCode) before it showed a window" }
        $handle = $process.MainWindowHandle
        $shown = $handle -ne [IntPtr]::Zero -and [Datum.Screen]::IsWindowVisible($handle) -and [Datum.Screen]::GetWindowRect($handle, [ref]$rect) -and $rect.Right -gt $rect.Left -and $rect.Bottom -gt $rect.Top
        if (-not $shown) { Start-Sleep -Milliseconds 20 }
    }
    if (-not $shown) { throw "$Executable showed no window within $Timeout ms" }
    $visibleAfter = $clock.ElapsedMilliseconds
    Start-Sleep -Milliseconds $Settle
    for ($at = 0; $at + 1 -lt $Click.Count; $at += 2) {
        $packed = [IntPtr](($Click[$at + 1] -shl 16) -bor $Click[$at])
        [Datum.Screen]::PostMessage($handle, 0x0200, [IntPtr]::Zero, $packed) | Out-Null
        [Datum.Screen]::PostMessage($handle, 0x0201, [IntPtr]1, $packed) | Out-Null
        [Datum.Screen]::PostMessage($handle, 0x0202, [IntPtr]::Zero, $packed) | Out-Null
        Start-Sleep -Milliseconds 500
    }

    [Datum.Screen]::GetWindowRect($handle, [ref]$rect) | Out-Null
    $frame = New-Object Datum.Screen+Rect
    if ([Datum.Screen]::DwmGetWindowAttribute($handle, 9, [ref]$frame, 16) -ne 0) { $frame = $rect }
    $bitmap = New-Object System.Drawing.Bitmap ($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $context = $graphics.GetHdc()
        [Datum.Screen]::PrintWindow($handle, $context, 2) | Out-Null
        $graphics.ReleaseHdc($context)
        $visible = [System.Drawing.Rectangle]::new($frame.Left - $rect.Left, $frame.Top - $rect.Top, $frame.Right - $frame.Left, $frame.Bottom - $frame.Top)
        $cropped = $bitmap.Clone($visible, $bitmap.PixelFormat)
        try { $cropped.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $cropped.Dispose() }
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
    [pscustomobject]@{ Path = $Path; VisibleAfterMs = $visibleAfter; Width = $frame.Right - $frame.Left; Height = $frame.Bottom - $frame.Top }
} finally {
    Stop-Process -Id $process.Id -Confirm:$false -ErrorAction SilentlyContinue
    $process.WaitForExit(10000) | Out-Null
}
