#requires -Version 7.0
# Checks build routing with mocked tools. Does not compile, launch, or stop the app.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Path $PSScriptRoot -Parent

function readScriptAst([string]$path) {
    $tokens = $null
    $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
    if ($errors.Count) { throw "PowerShell syntax errors in ${path}: $errors" }
    return $ast
}

function assert([bool]$condition, [string]$message) {
    if (-not $condition) { throw $message }
}

$buildAst = readScriptAst "$repoRoot\tools\build\build-fancyzones.ps1"
$runAst = readScriptAst "$PSScriptRoot\.run.ps1"

# Execute the actual selection/build loop without toolchain setup or the final process exit.
$start = $buildAst.EndBlock.Statements | Where-Object {
    $_ -is [System.Management.Automation.Language.AssignmentStatementAst] -and
    $_.Left.Extent.Text -eq '$projectGroups'
}
$body = $buildAst.EndBlock.Statements | Where-Object {
    $_.Extent.StartOffset -ge $start.Extent.StartOffset -and
    $_ -isnot [System.Management.Automation.Language.ExitStatementAst]
} | ForEach-Object { $_.Extent.Text }
$build = [scriptblock]::Create($buildAst.ParamBlock.Extent.Text + "`n" + ($body -join "`n"))

function RunMSBuild($project, $arguments, $platform, $configuration) {
    $calls.Add([pscustomobject]@{
        Project = $project; Arguments = $arguments; Platform = $platform; Configuration = $configuration
    })
}

function dotnet {
    $installerCalls.Add(($args -join ' '))
    Set-Variable -Name LASTEXITCODE -Value 0 -Scope 1
}

$expected = @{
    All = @('FancyZonesLib.vcxproj', 'FancyZonesModuleInterface.vcxproj', 'FancyZones.vcxproj',
        'runner.vcxproj', 'FancyZonesEditor.csproj', 'PowerToys.Settings.csproj')
    Native = @('FancyZonesLib.vcxproj', 'FancyZonesModuleInterface.vcxproj', 'FancyZones.vcxproj', 'runner.vcxproj')
    Editor = @('FancyZonesEditor.csproj')
    Settings = @('PowerToys.Settings.csproj')
}
foreach ($only in $expected.Keys) {
    foreach ($skipRestore in @($false, $true)) {
        $calls = [System.Collections.Generic.List[object]]::new()
        $installerCalls = [System.Collections.Generic.List[string]]::new()
        & $build -Only $only -SkipRestore:$skipRestore -Platform x64 -Configuration Debug
        $buildCalls = @($calls | Where-Object { $_.Arguments -notmatch '/t:restore' })
        $restoreCalls = @($calls | Where-Object { $_.Arguments -match '/t:restore' })
        $names = @($buildCalls | ForEach-Object { Split-Path -Path $_.Project -Leaf })
        assert (($names -join ',') -eq ($expected[$only] -join ',')) "Wrong project selection for $only"
        assert ($restoreCalls.Count -eq ($skipRestore ? 0 : $names.Count)) "Wrong restore count for $only"
        assert ($installerCalls.Count -eq ($only -eq 'All' ? 1 : 0)) "Wrong installer selection for $only"
        foreach ($call in $calls) {
            assert ($call.Platform -eq 'x64' -and $call.Configuration -eq 'Debug') 'Build platform/configuration changed'
            assert ($call.Arguments.Contains('/p:FancyZonesStandalone=true')) 'Standalone build property missing'
        }
        if ($only -eq 'All') {
            assert ($installerCalls[0].Contains('--no-restore') -eq $skipRestore) 'Installer restore flag missing'
        }
    }
}
$calls.Clear()
$installerCalls.Clear()
& $build -SkipInstaller
assert ($installerCalls.Count -eq 0) 'SkipInstaller did not skip the installer'
assert ($calls.Count -eq 12) 'Default build no longer restores/builds all six projects'

# Check the real .run.ps1 build options and the helper's cmd.exe command without invoking cmd.exe.
$try = $runAst.Find({ $args[0] -is [System.Management.Automation.Language.TryStatementAst] }, $true)
$body = $try.Body.Statements | Where-Object { $_.Extent.Text -match '^(\$buildOptions|if .*\$buildOptions)' } |
    ForEach-Object { $_.Extent.Text }
$options = foreach ($case in @(@{ Restore = $false; Exists = $true }, @{ Restore = $true; Exists = $true }, @{ Restore = $false; Exists = $false })) {
    $Only = 'Settings'
    $Restore = $case.Restore
    $appPath = $case.Exists ? $PSCommandPath : "$repoRoot\missing.exe"
    & ([scriptblock]::Create(($body -join "`n") + "`nreturn `$buildOptions"))
}
assert ($options[0] -eq '-Only Settings -SkipInstaller -SkipRestore') "Run script lost build flags: $($options[0])"
assert ($options[1] -eq '-Only Settings -SkipInstaller') 'Restore did not force a restore'
assert ($options[2] -eq '-Only Settings -SkipInstaller') 'First build skipped restore'

. "$PSScriptRoot\scriptHelper.ps1"
$vsEnv = [pscustomobject]@{ VsDevCmd = 'C:\VS tools\VsDevCmd.bat'; MsbuildPath = 'C:\MSBuild'; DotnetRoot = 'C:\dotnet'; DotnetSdks = 'C:\dotnet\sdk\10\Sdks' }
$arm = getBuildTargets 'arm64'
$command = getBuildCommand -Target $arm -Configuration Debug -Options $options[0] -VsEnv $vsEnv
assert ($command.StartsWith('call "C:\VS tools\VsDevCmd.bat" -arch=arm64 && ')) "Wrong VS arch: $command"
assert ($command.EndsWith('-Platform ARM64 -Configuration Debug -Only Settings -SkipInstaller -SkipRestore')) "Wrong build command: $command"
assert ((getBuildOutput $arm Release) -eq "$repoRoot\ARM64\Release") 'Wrong ARM64 output folder'
assert ((getArchitecture @('-arm')) -eq 'arm64' -and (getArchitecture @('x64')) -eq 'x64' -and -not (getArchitecture @())) 'Architecture flags changed'
assert ((buildAssetName -Kind Installer -Architecture x64) -eq "JustFuckingFancyZones_v${versionContents}_windows-x64.exe") 'Wrong installer asset name'
'Passed: project selection, restore/installer flags, run options, and build command routing.'
