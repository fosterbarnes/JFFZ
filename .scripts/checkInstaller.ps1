#requires -Version 7.0
# Exercises the Inno installer wrapper with a mocked compiler and file checks.
$ErrorActionPreference = 'Stop'
$tokens = $null
$errors = $null
$null = [System.Management.Automation.Language.Parser]::ParseFile(
    "$PSScriptRoot\buildInstaller.ps1", [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Installer script syntax errors: $errors" }

function assert([bool]$condition, [string]$message) {
    if (-not $condition) { throw $message }
}
$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$version = ([IO.File]::ReadAllText("$repoRoot\.version\version") -split '\r?\n')[0].Trim()
function ISCC.exe {
    $calls.Add($args -join ' ')
    Set-Variable LASTEXITCODE $installerExit -Scope 1
}
# Only the publish exe and installer output checks are mocked; other path checks stay real.
function Test-Path {
    param($LiteralPath, $PathType)
    if ($LiteralPath -like '*\publish\build\*\FancyZones.exe') { return $publishExists }
    if ($LiteralPath -like '*-installer.exe') { return $installerExists }
    if ($LiteralPath -eq 'ISCC.exe') { return $true }
    Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath
}
function Get-Command { [pscustomobject]@{ Source = 'ISCC.exe' } }
function deleteDir { }
function New-Item { }

$previousContext = $env:BASE_BUILD_PIPELINE
$previousLocation = Get-Location
try {
    $env:BASE_BUILD_PIPELINE = 'checkInstaller'
    foreach ($scenario in @('success', 'missingPublish', 'installerFailure', 'missingInstaller')) {
        $calls = [System.Collections.Generic.List[string]]::new()
        $publishExists = $scenario -ne 'missingPublish'
        $installerExit = $scenario -eq 'installerFailure' ? 1 : 0
        $installerExists = $scenario -ne 'missingInstaller'
        $failure = $null
        try { & "$PSScriptRoot\buildInstaller.ps1" } catch { $failure = $_ }
        assert ($env:BASE_BUILD_PIPELINE -eq 'checkInstaller') 'Pipeline context was not restored'
        if ($scenario -eq 'success') {
            assert (-not $failure) "Successful build failed: $failure"
            assert ($calls.Count -eq 2) 'Not one installer build per architecture'
            foreach ($arch in 'x64', 'arm64') {
                $call = @($calls | Where-Object { $_.Contains("/DArch=$arch ") })
                assert ($call.Count -eq 1 -and $call[0].Contains("/DAppVersion=$version ") -and
                    $call[0].Contains("\publish\build\$arch ") -and $call[0].EndsWith('JustFuckingFancyZones.installer.iss')) "Installer flags changed for ${arch}: $calls"
            }
        } else {
            $expectedError = switch ($scenario) {
                missingPublish { 'Missing publish output' }
                installerFailure { 'Installer build x64 failed' }
                missingInstaller { 'Installer not found' }
            }
            assert ($failure -and "$failure".Contains($expectedError)) "Wrong failure for ${scenario}: $failure"
            assert ($calls.Count -le 1) 'Packaging continued after a failure'
        }
    }
} finally {
    $env:BASE_BUILD_PIPELINE = $previousContext
    Set-Location -LiteralPath $previousLocation.Path
}
'Passed: installer version from .version, per-architecture defines, failure handling, and context restoration.'
