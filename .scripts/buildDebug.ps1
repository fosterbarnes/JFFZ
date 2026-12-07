#requires -Version 7.0
param([Alias('h')][switch]$Help, [Alias('f')][switch]$Force, [string]$Architecture)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'buildDebug.ps1 [-x64|-arm64] [-Force]: full Debug build into <Platform>\Debug'; return }
. "$PSScriptRoot\scriptHelper.ps1"
Set-Location -LiteralPath $repoRoot
$target = getBuildTargets ((getArchitecture @($Architecture)) ?? (getHostArchitecture))
buildCached -Target $target -Configuration Debug -Force:$Force
closeOut 3
