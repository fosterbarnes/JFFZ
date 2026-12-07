#requires -Version 7.0
param([Alias('h')][switch]$Help, [Alias('f')][switch]$Force, [string]$Architecture)
$ErrorActionPreference = 'Stop'
if ($Help) { Write-Host 'build.ps1 [-x64|-arm64] [-Force]: Release build, portable tree in publish\build\<arch>'; return }
. "$PSScriptRoot\scriptHelper.ps1"
Set-Location -LiteralPath $repoRoot
$targetArchitecture = getArchitecture @($Architecture)
foreach ($target in (getBuildTargets $targetArchitecture)) {
    buildCached -Target $target -Configuration Release -Force:$Force
    deleteDir $target.BinFolder
    New-Item -ItemType Directory -Path $target.BinFolder -Force | Out-Null
    Get-ChildItem -LiteralPath (getBuildOutput $target Release) -Force |
        Where-Object { $_.Extension -ne '.pdb' -and $_.Name -ne '.build-stamp.json' } |
        Copy-Item -Destination $target.BinFolder -Recurse -Force
    Copy-Item -LiteralPath $version -Destination "$($target.BinFolder)\Version" -Force
    setVerBuild $target.Architecture
    Write-Host "=== published FancyZones Release $($target.Platform) to $($target.BinFolder) ==="
}
closeOut 3
