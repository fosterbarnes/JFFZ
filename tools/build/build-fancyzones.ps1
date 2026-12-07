param (
    [string]$Platform = 'x64',
    [string]$Configuration = 'Release',
    [string]$Version = '0.0.1.0',
    [switch]$SkipInstaller,
    [ValidateSet('All', 'Settings', 'Editor', 'Native')][string]$Only = 'All',
    [switch]$SkipRestore
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path $PSScriptRoot -Parent | Split-Path -Parent
$script:RepoRoot = $repoRoot
. (Join-Path $PSScriptRoot 'build-common.ps1')
if (-not (Ensure-VsDevEnvironment)) {
    exit 1
}

$projectGroups = [ordered]@{
    Native = @(
        'src\modules\fancyzones\FancyZonesLib\FancyZonesLib.vcxproj',
        'src\modules\fancyzones\FancyZonesModuleInterface\FancyZonesModuleInterface.vcxproj',
        'src\modules\fancyzones\FancyZones\FancyZones.vcxproj',
        'src\runner\runner.vcxproj'
    )
    Editor = @('src\modules\fancyzones\editor\FancyZonesEditor\FancyZonesEditor.csproj')
    Settings = @('src\settings-ui\Settings.UI\PowerToys.Settings.csproj')
}
$projects = @(foreach ($component in $projectGroups.Keys) {
    if ($Only -eq 'All' -or $Only -eq $component) { $projectGroups[$component] }
})
$extraArgs = "/p:FancyZonesStandalone=true /p:SpectreMitigation=false /p:SolutionDir=$repoRoot\"
foreach ($project in $projects) {
    if (-not $SkipRestore) {
        RunMSBuild $project "/t:restore /p:RestorePackagesConfig=true $extraArgs" $Platform $Configuration
    }
    RunMSBuild $project "/m $extraArgs" $Platform $Configuration
}

if (-not $SkipInstaller -and $Only -eq 'All') {
    $installer = Join-Path $repoRoot 'installer\FancyZonesSetup\FancyZonesInstaller.wixproj'
    $installerArgs = @()
    if ($SkipRestore) { $installerArgs += '--no-restore' }
    dotnet build $installer -p:Version=$Version -p:Platform=$Platform -p:Configuration=$Configuration @installerArgs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
exit 0
