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

$productVersion = (Get-Content (Join-Path $repoRoot 'VERSION') -Raw).Trim()
if ($Version -and $Version -ne $productVersion) {
  throw '安装包版本必须与根目录 VERSION 一致。'
}
$Version = $productVersion
if ($Version -notmatch '^(\d+\.\d+\.\d+)(?:-(alpha|beta|rc)\.[1-9]\d*)?$') {
  throw 'VERSION 格式无效。'
}
$nativeVersion = $Matches[1]
if (-not $ReleaseDir) {
  $ReleaseDir = Join-Path $clientDir 'build\windows\x64\runner\Release'
}
if (-not $OutputDir) {
  $OutputDir = Join-Path $clientDir 'build\windows\installer'
}
$ReleaseDir = (Resolve-Path $ReleaseDir).Path

foreach ($required in @('qingluan.exe', 'runtime\qingluan-runtime.exe', 'runtime\package.json', 'runtime\photon_rs_bg.wasm', 'runtime\LICENSE.bun.md')) {
  if (-not (Test-Path (Join-Path $ReleaseDir $required))) {
    throw "Release 目录缺少 ${required}：$ReleaseDir"
  }
}

$exeVersion = (Get-Item (Join-Path $ReleaseDir 'qingluan.exe')).VersionInfo
$exeNativeVersion = "$($exeVersion.FileMajorPart).$($exeVersion.FileMinorPart).$($exeVersion.FileBuildPart)"
if ($exeNativeVersion -ne $nativeVersion) {
  throw "Release 文件版本 $exeNativeVersion 与 VERSION 不一致，请重新构建。"
}
Push-Location $ReleaseDir
try {
  # Runtime 使用 Windows 图形子系统；接入管道后 PowerShell 才会等待其退出。
  $runtimeVersion = (& (Join-Path $ReleaseDir 'runtime\qingluan-runtime.exe') --version | Out-String).Trim()
  if ($LASTEXITCODE -ne 0 -or $runtimeVersion -cne $Version) {
    throw "Release 内置 Runtime 版本校验失败：期望 '$Version'，实际 '$runtimeVersion'，退出码 $LASTEXITCODE。"
  }
} finally {
  Pop-Location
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
