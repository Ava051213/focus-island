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
# identifier 以 tauri.conf.json 为准，别写死：改了 identifier 这里会静默指向错目录。
$confPath = Join-Path $PSScriptRoot '..\src-tauri\tauri.conf.json'
$identifier = $null
if (Test-Path $confPath) {
  $identifier = (Get-Content $confPath -Raw | ConvertFrom-Json).identifier
}
if (-not $identifier) {
  Write-Output '  读不到 tauri.conf.json 的 identifier，跳过数据目录检查'
  $appdata = $null
} else {
  $appdata = Join-Path $env:APPDATA "$identifier\focus-island"
}
$old = Join-Path $env:APPDATA 'com.focus-island.desktop'
if ($appdata -and (Test-Path $appdata)) {
  Write-Output "  当前（identifier=$identifier）：$appdata"
  Get-ChildItem $appdata | Sort-Object LastWriteTime -Descending | Select-Object -First 4 Name,LastWriteTime |
    ForEach-Object { Write-Output "    $($_.Name)  $($_.LastWriteTime)" }
} elseif ($appdata) { Write-Output "  当前数据目录不存在：$appdata" }
if (Test-Path $old) {
  $last = (Get-ChildItem $old -Recurse -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime
  Write-Output "  旧目录：$old （最后写入 $last）—— 确认无用后改名为 $old.bak"
} else { Write-Output '  旧目录不存在' }

Write-Output ''
Write-Output '=== 3. 死配置 hideOnFullscreen ==='
$settings = if ($appdata) { Join-Path $appdata 'settings.json' } else { $null }
if ($settings -and (Test-Path $settings)) {
  $raw = Get-Content $settings -Raw
  if ($raw -match 'hideOnFullscreen') {
    Write-Output '  settings.json 含 hideOnFullscreen（代码零引用，可删；删前先备份 settings.json）'
  } else { Write-Output '  无此字段' }
}

Write-Output ''
Write-Output '=== 4. 过期调试 exe ==='
$debugExe = Join-Path $PSScriptRoot '..\src-tauri\target\debug\focus-island.exe'
$appVersion = (Get-Content (Join-Path $PSScriptRoot '..\package.json') -Raw | ConvertFrom-Json).version
if (Test-Path $debugExe) {
  $item = Get-Item $debugExe
  $v = $item.VersionInfo.FileVersion
  Write-Output "  debug exe 版本 $v，构建于 $($item.LastWriteTime)（当前 $appVersion）"
  if ($v -ne $appVersion) {
    Write-Output '  —— 与当前版本不一致，属过期产物，可改名为 focus-island.exe.old'
  } else {
    Write-Output '  —— 版本一致'
  }
} else { Write-Output '  无 debug exe' }

Write-Output ''
Write-Output '=== 5. 近期 AppHang 事件 ==='
# 基线（2026-12-07 复查）：近 30 天 9 条，其中 1 条 id=1002（Application Hang）。
# 全部来自 11/14 构建的 1.8.1 老二进制，不含 fix/bubble-hang 分支的修复。
# 重新构建并观察后，新增条数应为 0。
$baseline = 9
$since = (Get-Date).AddDays(-30)
$hangs = @(Get-WinEvent -FilterHashtable @{LogName='Application'; StartTime=$since} -ErrorAction SilentlyContinue |
  Where-Object { $_.Message -match 'focus-island' -and $_.Id -in @(1001,1002) })
Write-Output "  近 30 天共 $($hangs.Count) 条（基线 $baseline）"
if ($hangs.Count -gt $baseline) {
  Write-Output "  —— 比基线多 $($hangs.Count - $baseline) 条，需复查"
} elseif ($hangs.Count -eq 0) {
  Write-Output '  —— 基线窗口内已无记录'
}
$hangs | Sort-Object TimeCreated -Descending | Select-Object -First 10 |
  ForEach-Object { Write-Output "    $($_.TimeCreated.ToString('yyyy-MM-dd HH:mm')) id=$($_.Id)" }
