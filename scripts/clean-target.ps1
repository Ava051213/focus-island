# 只清编译产物，绝不动源码和用户数据。
# 用法：npm run clean:target        （清 debug + release）
#       npm run clean:target -- release  （只清 release，保 debug 少等重编）
param(
    [ValidateSet('all', 'release', 'debug')]
    [string]$Profile = 'all'
)

$ErrorActionPreference = 'Stop'
$targetDir = Join-Path $PSScriptRoot '..\src-tauri\target'

if (-not (Test-Path $targetDir)) {
    Write-Output 'target 不存在，无需清理。'
    return
}

function Get-DirSize($path) {
    if (-not (Test-Path $path)) { return 0 }
    (Get-ChildItem $path -Recurse -File -Force -ErrorAction SilentlyContinue |
        Measure-Object -Sum Length).Sum
}

$before = Get-DirSize $targetDir
$freed = 0

switch ($Profile) {
    'all' {
        Remove-Item $targetDir -Recurse -Force
        $freed = $before
        Write-Output '已清理整个 target（debug + release）。'
    }
    'release' {
        foreach ($sub in 'release', 'nsis') {
            $p = Join-Path $targetDir $sub
            if (Test-Path $p) {
                $freed += Get-DirSize $p
                Remove-Item $p -Recurse -Force
            }
        }
        Write-Output '已清理 release 产物，debug 缓存保留。'
    }
    'debug' {
        $p = Join-Path $targetDir 'debug'
        if (Test-Path $p) {
            $freed = Get-DirSize $p
            Remove-Item $p -Recurse -Force
        }
        Write-Output '已清理 debug 产物，release 缓存保留。'
    }
}

Write-Output ('释放 {0:N2} GB（清理前 {1:N2} GB）' -f ($freed / 1GB), ($before / 1GB))
