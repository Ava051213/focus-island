# Observe the bubble overlay window lifecycle (read-only, changes nothing).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\watch-bubble.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\watch-bubble.ps1 -ProcessId 1234 -Seconds 60
#
# Purpose: verify the "resident overlay" behaviour. When a bubble is emitted the
# 'bubble' window should appear; after the bubble finishes drifting (~12-13s plus a
# 3s grace period) the window must STILL EXIST but be invisible. The pre-1.8.2 build
# destroyed the window at that point, so a "seen then gone" verdict means the old
# destroy path is still in play.
#
# Notes on why this is written the way it is:
# - Output is ASCII-only. Windows PowerShell decodes .ps1 files with the system ANSI
#   code page unless they carry a BOM, which corrupts CJK string literals.
# - EnumWindows takes a delegate. The delegate appends into an ArrayList that is
#   captured as a plain local of the enclosing function; do not rely on script-scope
#   assignment from inside the callback, and do not share one buffer between nested
#   helper calls (a .Clear() in an inner call silently empties the outer result).
# - Each snapshot therefore builds a fresh buffer and returns it.

param(
    [int]$ProcessId = 0,
    [int]$Seconds = 30,
    [int]$IntervalMs = 500
)

$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class BubbleWatch {
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
  public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
}
"@

if ($ProcessId -le 0) {
    $proc = @(Get-Process -Name 'focus-island' -ErrorAction SilentlyContinue)
    if ($proc.Count -eq 0) {
        Write-Output 'ERROR: focus-island is not running and -ProcessId was not given.'
        exit 2
    }
    $ProcessId = $proc[0].Id
    Write-Output "resolved focus-island pid=$ProcessId"
}

# Enumerate every top-level window owned by $ProcessId.
# The buffer is a local captured by the delegate; nothing else clears it.
function Get-ProcessWindows {
    param([int]$TargetPid)

    $buffer = New-Object System.Collections.ArrayList

    $callback = [BubbleWatch+EnumWindowsProc]{
        param($h, $l)
        $owner = [uint32]0
        [void][BubbleWatch]::GetWindowThreadProcessId($h, [ref]$owner)
        if ($owner -eq $TargetPid) {
            $title = New-Object System.Text.StringBuilder 256
            [void][BubbleWatch]::GetWindowText($h, $title, 256)
            $cls = New-Object System.Text.StringBuilder 256
            [void][BubbleWatch]::GetClassName($h, $cls, 256)
            $rect = New-Object BubbleWatch+RECT
            [void][BubbleWatch]::GetWindowRect($h, [ref]$rect)
            [void]$buffer.Add([pscustomobject]@{
                Title   = $title.ToString()
                Class   = $cls.ToString()
                Visible = [BubbleWatch]::IsWindowVisible($h)
                Width   = $rect.R - $rect.L
                Height  = $rect.B - $rect.T
                X       = $rect.L
                Y       = $rect.T
            })
        }
        return $true
    }

    [void][BubbleWatch]::EnumWindows($callback, [IntPtr]::Zero)
    return @($buffer)
}

Write-Output "watching pid=$ProcessId for $Seconds s (interval $IntervalMs ms)"
Write-Output 'time      bubble   visible  size          pos'
Write-Output '----------------------------------------------------------------'

$deadline = (Get-Date).AddSeconds($Seconds)
$everSeen = $false
$everVisible = $false
$lastSeen = $null
$disappearedAt = $null

while ((Get-Date) -lt $deadline) {
    $snapshot = Get-ProcessWindows -TargetPid $ProcessId
    $bubble = @($snapshot | Where-Object { $_.Title -eq 'bubble' })
    $stamp = (Get-Date).ToString('HH:mm:ss')

    if ($bubble.Count -gt 0) {
        $everSeen = $true
        $b = $bubble[0]
        $lastSeen = $b
        if ($b.Visible) { $everVisible = $true }
        Write-Output ("{0}  yes      {1,-7}  {2}x{3}  ({4},{5})" -f $stamp, $b.Visible, $b.Width, $b.Height, $b.X, $b.Y)
    } else {
        if ($everSeen -and -not $disappearedAt) { $disappearedAt = $stamp }
        Write-Output "$stamp  no       -        -             -"
    }
    Start-Sleep -Milliseconds $IntervalMs
}

Write-Output '----------------------------------------------------------------'

$final = Get-ProcessWindows -TargetPid $ProcessId
Write-Output 'final window list (all Tauri windows owned by the process):'
$final |
    Where-Object { $_.Class -like 'Tauri*' } |
    ForEach-Object { Write-Output ("  {0,-24} visible={1,-5} {2}x{3} ({4},{5})" -f $_.Title, $_.Visible, $_.Width, $_.Height, $_.X, $_.Y) }
Write-Output ''

if (-not $everSeen) {
    Write-Output 'VERDICT: never saw a window titled "bubble".'
    Write-Output '         Either no bubble was emitted during this window, or lazy creation'
    Write-Output '         never ran. Re-run while triggering a bubble to tell them apart.'
    exit 1
}

if ($disappearedAt) {
    Write-Output "VERDICT: bubble window appeared but DISAPPEARED at $disappearedAt."
    Write-Output '         That is the old destroy path (pre-1.8.2). A resident overlay must'
    Write-Output '         stay alive and only hide.'
    exit 1
}

$nowVisible = ($lastSeen.Visible -eq $true)
Write-Output 'VERDICT: bubble window still EXISTS at the end of the observation.'
Write-Output ("         ever visible during run = {0}; visible at end = {1}" -f $everVisible, $nowVisible)
if ($everVisible -and -not $nowVisible) {
    Write-Output '         Appeared, drifted, then hid itself: resident overlay works as designed.'
} elseif (-not $everVisible) {
    Write-Output '         Never became visible. If you did trigger a bubble, the overlay is'
    Write-Output '         being created but never shown (check ensure_bubble_window show path).'
}
exit 0
