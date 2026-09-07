param (
    [string]$Platform = 'x64',
    [string]$Configuration = 'Release',
    [string]$Version = '0.0.1.0',
    [switch]$SkipInstaller
)

$repoRoot = Split-Path $PSScriptRoot -Parent | Split-Path -Parent
$script:RepoRoot = $repoRoot
. (Join-Path $PSScriptRoot 'build-common.ps1')
if (-not (Ensure-VsDevEnvironment)) {
    exit 1
}

$projects = @(
    'src\modules\fancyzones\FancyZonesLib\FancyZonesLib.vcxproj',
    'src\modules\fancyzones\FancyZonesModuleInterface\FancyZonesModuleInterface.vcxproj',
    'src\modules\fancyzones\FancyZones\FancyZones.vcxproj',
    'src\modules\fancyzones\editor\FancyZonesEditor\FancyZonesEditor.csproj',
    'src\runner\runner.vcxproj',
    'src\settings-ui\Settings.UI\PowerToys.Settings.csproj'
)
$extraArgs = "/p:FancyZonesStandalone=true /p:SpectreMitigation=false /p:SolutionDir=$repoRoot\"
foreach ($project in $projects) {
    RunMSBuild $project "/t:restore /p:RestorePackagesConfig=true $extraArgs" $Platform $Configuration
    RunMSBuild $project "/m $extraArgs" $Platform $Configuration
}

if (-not $SkipInstaller) {
    $installer = Join-Path $repoRoot 'installer\FancyZonesSetup\FancyZonesInstaller.wixproj'
    dotnet build $installer -p:Version=$Version -p:Platform=$Platform -p:Configuration=$Configuration
}
exit $LASTEXITCODE
