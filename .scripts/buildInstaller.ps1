#requires -Version 7.0
param([Alias('h')][switch]$Help, [string]$Architecture)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'buildInstaller.ps1 [-Architecture x64|arm64]: Inno Setup installer from publish\build\<arch>, version from .version\version'; return }
. "$PSScriptRoot\scriptHelper.ps1"
Set-Location -LiteralPath $repoRoot
$targetArchitecture = getArchitecture @($Architecture)
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue)?.Source
if (-not $iscc) { $iscc = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe' }
if (-not (Test-Path -LiteralPath $iscc)) { throw "Inno Setup compiler not found: $iscc" }
$isccDefines = @(
    "/DAppVersion=$versionContents"
    "/DAppPublisher=$appPublisher"
    "/DAppURL=$appURL"
    "/DSetupIconFile=$iconIco"
    "/DWizardImageFile=$wizardLargePng"
    "/DWizardSmallImageFile=$wizardSmallPng"
    "/DLicenseFile=$licenseFile"
)
if (-not $targetArchitecture) { deleteDir $installerOutput }
New-Item -ItemType Directory -Path $installerOutput -Force | Out-Null
foreach ($target in (getBuildTargets $targetArchitecture)) {
    $exe = "$($target.BinFolder)\$productExeName"
    if (-not (Test-Path -LiteralPath $exe)) { throw "Missing publish output: $exe. Run build.ps1 first." }
    Write-Host "--- building $projectName $($target.Architecture) installer v$versionContents... ---"
    runNativeCommand $iscc (@($isccDefines) + "/DArch=$($target.Architecture)" + "/DBinDir=$($target.BinFolder)" + $installerScript) "Installer build $($target.Architecture)"
    if (-not (Test-Path -LiteralPath $target.InstallerPath -PathType Leaf)) { throw "Installer not found: $($target.InstallerPath)" }
    Write-Host "Installer: $($target.InstallerPath)"
}
closeOut 0
