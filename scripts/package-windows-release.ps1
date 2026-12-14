$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location (Join-Path $PSScriptRoot '..')
node scripts/version.mjs --check
$version = (Get-Content VERSION -Raw).Trim()
$installer = Join-Path $env:RUNNER_TEMP 'innosetup-7.1.1-x64.exe'
$inno = Join-Path $env:RUNNER_TEMP 'inno-7.1.1'
Invoke-WebRequest -Uri 'https://github.com/jrsoftware/issrc/releases/download/is-7_1_1/innosetup-7.1.1-x64.exe' -OutFile $installer
if ((Get-FileHash -Algorithm SHA256 $installer).Hash.ToLowerInvariant() -ne '8a5a6711c3766a6e5fb74f280ba0e3551e719ce94538d901fdbd1f8f9920b3f0') {
  throw 'Inno Setup archive checksum mismatch'
}
$process = Start-Process -FilePath $installer -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CURRENTUSER', "/DIR=$inno") -PassThru -Wait
if ($process.ExitCode -ne 0 -or -not (Test-Path (Join-Path $inno 'ISCC.exe'))) {
  throw 'Inno Setup installation failed'
}
$env:PATH = "$inno;$env:PATH"
$output = Join-Path (Get-Location).Path 'release-candidate'
& ./scripts/build-windows-installer.ps1 -OutputDir $output
node scripts/release-manifest.mjs windows-x64 (Join-Path $output "Qingluan-$version-x64-setup.exe")
