# 构建青鸾 Windows x64 安装程序。需先执行 flutter build windows --release，
# 并安装 Inno Setup（scoop install extras/inno-setup）。
[CmdletBinding()]
param(
  [string]$Version,
  [string]$ReleaseDir,
  [string]$OutputDir
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$clientDir = Join-Path $repoRoot 'apps\client'

if (-not $Version) {
  $pubspec = Get-Content (Join-Path $clientDir 'pubspec.yaml') -Raw
  if ($pubspec -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)') {
    throw '无法从 pubspec.yaml 解析版本号。'
  }
  $Version = $Matches[1]
}
if (-not $ReleaseDir) {
  $ReleaseDir = Join-Path $clientDir 'build\windows\x64\runner\Release'
}
if (-not $OutputDir) {
  $OutputDir = Join-Path $clientDir 'build\windows\installer'
}
$ReleaseDir = (Resolve-Path $ReleaseDir).Path

foreach ($required in @('qingluan.exe', 'node.exe', 'runtime\dist\main.js')) {
  if (-not (Test-Path (Join-Path $ReleaseDir $required))) {
    throw "Release 目录缺少 ${required}：$ReleaseDir"
  }
}

$iscc = Get-Command ISCC.exe -ErrorAction SilentlyContinue
if (-not $iscc) {
  $scoopShim = Join-Path $env:USERPROFILE 'scoop\shims\iscc.exe'
  if (Test-Path $scoopShim) {
    $isccPath = $scoopShim
  } else {
    throw '未找到 ISCC.exe。请安装 Inno Setup：scoop install extras/inno-setup'
  }
} else {
  $isccPath = $iscc.Source
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$issPath = Join-Path $clientDir 'windows\installer\qingluan.iss'

& $isccPath `
  "/DAppVersion=$Version" `
  "/DReleaseDir=$ReleaseDir" `
  "/DOutputDir=$OutputDir" `
  $issPath
if ($LASTEXITCODE -ne 0) {
  throw "ISCC 构建失败，退出码 $LASTEXITCODE"
}

$setupPath = Join-Path $OutputDir "Qingluan-$Version-x64-setup.exe"
if (-not (Test-Path $setupPath)) {
  throw "未生成安装程序：$setupPath"
}
$sizeMb = [math]::Round((Get-Item $setupPath).Length / 1MB, 1)
Write-Output "安装程序：$setupPath ($sizeMb MB，未签名)"
