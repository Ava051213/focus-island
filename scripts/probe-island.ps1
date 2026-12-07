# DPI 感知的窗口几何探针：核对岛的真实物理位置与 settings.json 的 islandEdge。
# 用法（应用运行时）：powershell -NoProfile -ExecutionPolicy Bypass -File scripts\probe-island.ps1
# 必须在 DPI 感知进程里测：否则读到的坐标会被系统虚拟化，无法和 work-area 对账。
# 本机实测（2026-12-07）：DISPLAY1 1920x1080 @(-1920,0)，DISPLAY2 1536x960 @(0,0) 为主屏。
# 两者分辨率与 DPI 都不同，换机器或改缩放后请先重测再解读本脚本输出。

$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class IslandProbe {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr l);
  public delegate bool EnumWindowsProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
  [DllImport("user32.dll")] public static extern bool GetMonitorInfo(IntPtr h, ref MONITORINFO m);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO {
    public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags;
  }
}
"@
[void][IslandProbe]::SetProcessDPIAware()

$proc = @(Get-Process -Name 'focus-island' -ErrorAction SilentlyContinue)
if ($proc.Count -eq 0) { Write-Host '没有正在运行的 focus-island 进程。'; exit 1 }
$targetPid = [uint32]$proc[0].Id

$rows = New-Object System.Collections.ArrayList
$cb = [IslandProbe+EnumWindowsProc]{
    param($h, $l)
    $p = [uint32]0
    [void][IslandProbe]::GetWindowThreadProcessId($h, [ref]$p)
    if ($p -eq $script:targetPid) {
        $t = New-Object System.Text.StringBuilder 256
        [void][IslandProbe]::GetWindowText($h, $t, 256)
        $r = New-Object IslandProbe+RECT
        [void][IslandProbe]::GetWindowRect($h, [ref]$r)
        [void]$rows.Add([pscustomobject]@{
            HWND=$h; Title=$t.ToString(); Visible=[IslandProbe]::IsWindowVisible($h)
            X=$r.L; Y=$r.T; W=($r.R-$r.L); H=($r.B-$r.T)
        })
    }
    $true
}
[void][IslandProbe]::EnumWindows($cb, [IntPtr]::Zero)

Write-Output '=== focus-island 窗口（物理像素） ==='
$rows | Format-Table -AutoSize | Out-String -Width 160

$main = $rows | Where-Object { $_.Title -eq 'FocusIsland' } | Select-Object -First 1
if ($main) {
    $mi = New-Object IslandProbe+MONITORINFO
    $mi.cbSize = [System.Runtime.InteropServices.Marshal]::SizeOf($mi)
    $mon = [IslandProbe]::MonitorFromWindow($main.HWND, 2)
    [void][IslandProbe]::GetMonitorInfo($mon, [ref]$mi)
    Write-Output "work-area: ($($mi.rcWork.L),$($mi.rcWork.T)) - ($($mi.rcWork.R),$($mi.rcWork.B))"
    Write-Output "岛: X=$($main.X) Y=$($main.Y) W=$($main.W) H=$($main.H)"
    $workH = $mi.rcWork.B - $mi.rcWork.T
    $workW = $mi.rcWork.R - $mi.rcWork.L
    if ($main.Y -le ($mi.rcWork.T + 2)) { Write-Output '判定：岛贴【顶】' }
    elseif (($main.Y + $main.H) -ge ($mi.rcWork.B - 2)) { Write-Output '判定：岛贴【底】' }
    else { Write-Output '判定：岛【未贴边】' }
    $ratio = if ($workW -gt $main.W) { [math]::Round(($main.X - $mi.rcWork.L) / ($workW - $main.W), 4) } else { 0 }
    Write-Output "按当前位置反推 islandEdgeRatio ≈ $ratio"
}

$settings = "$env:APPDATA\com.ava.focusisland\focus-island\settings.json"
if (Test-Path $settings) {
    $data = (Get-Content $settings -Raw | ConvertFrom-Json).data
    Write-Output "settings.json: islandEdge=$($data.islandEdge) islandEdgeRatio=$($data.islandEdgeRatio)"
}
