# 只读检查：列出观察期结束、准备发版前可以清理的运行时残留。
# 用法：powershell -NoProfile -ExecutionPolicy Bypass -File scripts\audit-leftovers.ps1
# 本脚本【不做任何删除或改名】，只输出建议；所有清理在应用退出后手工执行。

$ErrorActionPreference = 'Stop'
Write-Output '=== 1. focus-island 进程 ==='
$procs = @(Get-Process -Name 'focus-island' -ErrorAction SilentlyContinue)
if ($procs.Count -eq 0) { Write-Output '  无运行实例（可以安全清理）' }
else { $procs | ForEach-Object { Write-Output "  PID=$($_.Id) 启动=$($_.StartTime) —— 应用仍在运行，勿清理" } }

Write-Output ''
Write-Output '=== 2. 数据目录 ==='
$appdata = Join-Path $env:APPDATA 'com.ava.focusisland\focus-island'
$old = Join-Path $env:APPDATA 'com.focus-island.desktop'
if (Test-Path $appdata) {
  Write-Output "  当前：$appdata"
  Get-ChildItem $appdata | Sort-Object LastWriteTime -Descending | Select-Object -First 4 Name,LastWriteTime |
    ForEach-Object { Write-Output "    $($_.Name)  $($_.LastWriteTime)" }
} else { Write-Output '  当前数据目录不存在' }
if (Test-Path $old) {
  $last = (Get-ChildItem $old -Recurse -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime
  Write-Output "  旧目录：$old （最后写入 $last）—— 确认无用后改名为 $old.bak"
} else { Write-Output '  旧目录不存在' }

Write-Output ''
Write-Output '=== 3. 死配置 hideOnFullscreen ==='
$settings = Join-Path $appdata 'settings.json'
if (Test-Path $settings) {
  $raw = Get-Content $settings -Raw
  if ($raw -match 'hideOnFullscreen') {
    Write-Output '  settings.json 含 hideOnFullscreen（代码零引用，可删；删前先备份 settings.json）'
  } else { Write-Output '  无此字段' }
}

Write-Output ''
Write-Output '=== 4. 过期调试 exe ==='
$debugExe = 'src-tauri\target\debug\focus-island.exe'
if (Test-Path $debugExe) {
  $v = (Get-Item $debugExe).VersionInfo.FileVersion
  Write-Output "  debug exe 版本 $v —— 若非 1.8.1 属过期，可改名为 focus-island.exe.old"
} else { Write-Output '  无 debug exe' }

Write-Output ''
Write-Output '=== 5. 近期 AppHang 事件（基线 8 条，新增应为 0） ==='
$since = (Get-Date).AddDays(-30)
$hangs = @(Get-WinEvent -FilterHashtable @{LogName='Application'; StartTime=$since} -ErrorAction SilentlyContinue |
  Where-Object { $_.Message -match 'focus-island' -and $_.Id -in @(1001,1002) })
Write-Output "  近 30 天共 $($hangs.Count) 条"
$hangs | Select-Object -First 10 |
  ForEach-Object { Write-Output "    $($_.TimeCreated.ToString('yyyy-MM-dd HH:mm')) id=$($_.Id)" }
