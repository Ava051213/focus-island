# 清理 WebView2 运行时缓存与旧 identifier 残留目录。
# 不会碰 %APPDATA%\com.ava.focusisland\focus-island\*.json（那是真实用户数据）。
# 用法：npm run clean:webview
$ErrorActionPreference = 'Stop'

$appId = 'com.ava.focusisland'
$candidates = @(
    (Join-Path $env:LOCALAPPDATA $appId),
    (Join-Path $env:LOCALAPPDATA 'com.focus-island.desktop'),
    (Join-Path $env:APPDATA 'com.focus-island.desktop')
)

function Get-DirSize($path) {
    if (-not (Test-Path $path)) { return 0 }
    (Get-ChildItem $path -Recurse -File -Force -ErrorAction SilentlyContinue |
        Measure-Object -Sum Length).Sum
}

# 应用必须已退出，否则 WebView2 文件被占用删不掉
$running = Get-Process -Name 'focus-island' -ErrorAction SilentlyContinue
if ($running) {
    Write-Output '应用正在运行，请先退出（托盘菜单 → 退出）再清理。'
    exit 1
}

$totalFreed = 0
foreach ($path in $candidates) {
    if (-not (Test-Path $path)) { continue }
    $size = Get-DirSize $path
    if ($size -eq 0) { continue }
    Remove-Item $path -Recurse -Force
    $totalFreed += $size
    Write-Output ('已删除 {0}（{1:N1} MB）' -f $path, ($size / 1MB))
}

if ($totalFreed -eq 0) {
    Write-Output '没有可清理的缓存目录。'
} else {
    Write-Output ('共释放 {0:N1} MB。下次启动会自动重建。' -f ($totalFreed / 1MB))
}
