# 卡死取证：对正在运行的 focus-island 进程抓一份完整内存转储。
# 用法（应用卡住但还没被系统关掉时，另开一个 PowerShell 窗口运行）：
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\capture-hang.ps1
# 产物写到 $env:TEMP\focus-island-hang\ 下，带时间戳。
#
# 需要 Sysinternals ProcDump：
#   - 已装 choco：choco install procdump -y
#   - 或手动下载 https://learn.microsoft.com/sysinternals/downloads/procdump
#   - 也可把 procdump64.exe 直接放到本脚本同目录
# 找不到 procdump 时脚本只提示、不改动系统。

$ErrorActionPreference = 'Stop'
$outDir = Join-Path $env:TEMP 'focus-island-hang'

function Find-ProcDump {
    $local = Join-Path $PSScriptRoot 'procdump64.exe'
    if (Test-Path $local) { return $local }
    $cmd = Get-Command procdump64.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $cmd = Get-Command procdump.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $common = @(
        'C:\Tools\Sysinternals\procdump64.exe',
        'C:\Sysinternals\procdump64.exe',
        "$env:ProgramFiles\Sysinternals\procdump64.exe"
    ) | Where-Object { Test-Path $_ }
    if ($common) { return $common[0] }
    return $null
}

$procdump = Find-ProcDump
if (-not $procdump) {
    Write-Host '没有找到 ProcDump，没有抓到转储。'
    Write-Host '安装任选其一：'
    Write-Host '  choco install procdump -y'
    Write-Host '  或 https://learn.microsoft.com/sysinternals/downloads/procdump 下载后把 procdump64.exe 放到 scripts\ 目录'
    exit 1
}

$proc = @(Get-Process -Name 'focus-island' -ErrorAction SilentlyContinue)
if ($proc.Count -eq 0) {
    Write-Host '没有找到正在运行的 focus-island 进程，无法抓转储。'
    exit 1
}
if ($proc.Count -gt 1) {
    Write-Host "发现 $($proc.Count) 个 focus-island 进程，逐个抓转储。"
}

New-Item -ItemType Directory -Path $outDir -Force | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
foreach ($p in $proc) {
    $target = Join-Path $outDir "focus-island-$($p.Id)-$stamp.dmp"
    Write-Host "抓取 PID $($p.Id) -> $target"
    # -ma = full dump；-accepteula 跳过首次许可弹窗
    & $procdump -ma -accepteula $p.Id $target
    if (Test-Path $target) {
        $size = [math]::Round((Get-Item $target).Length / 1MB, 1)
        Write-Host "完成：$size MB"
    } else {
        Write-Host '抓取失败，检查 ProcDump 输出。'
    }
}
Write-Host "产物目录：$outDir"
