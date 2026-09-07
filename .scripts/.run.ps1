#requires -Version 7.0
param(
    [Alias('h')][switch]$Help,
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$AppLaunchArgs
)

$ErrorActionPreference = 'Stop'

if ($Help) {
    Write-Host '.run.ps1 [-- app args...]'
    return
}

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$buildScript = Join-Path $repoRoot 'tools\build\build-fancyzones.ps1'
$appPath = Join-Path $repoRoot 'x64\Debug\FancyZones.exe'
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vsInstallPath = & $vswhere -latest -version '[18.0,19.0)' -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($vsInstallPath)) { throw 'Visual Studio 2026 with the C++ toolchain was not found.' }
$vsInstallPath = $vsInstallPath.Trim()
$vsDevCmd = Join-Path $vsInstallPath 'Common7\Tools\VsDevCmd.bat'
$msbuildPath = Join-Path $vsInstallPath 'MSBuild\Current\Bin\amd64'
$dotnetRoot = Split-Path -Path (Get-Command dotnet).Source -Parent
$dotnetSdk = Get-ChildItem -LiteralPath (Join-Path $dotnetRoot 'sdk') -Directory |
    Sort-Object -Property @{ Expression = { [version]$_.Name } } |
    Select-Object -Last 1

Set-Location -LiteralPath $repoRoot
Write-Host '=== building FancyZones Debug... ==='
$buildCommand = 'call "{0}" -arch=x64 && set "PATH={1};{2};%PATH%" && set "DOTNET_ROOT={1}" && set "DOTNET_MSBUILD_SDK_RESOLVER_CLI_DIR={1}" && set "DOTNET_MSBUILD_SDK_RESOLVER_SDKS_DIR={3}" && pwsh -NoLogo -NoProfile -File "{4}" -Platform x64 -Configuration Debug' -f `
    $vsDevCmd, $dotnetRoot, $msbuildPath, (Join-Path $dotnetSdk.FullName 'Sdks'), $buildScript
& cmd.exe /d /s /c $buildCommand
if ($LASTEXITCODE -ne 0) { throw "FancyZones Debug build failed (exit $LASTEXITCODE)." }
if (-not (Test-Path -LiteralPath $appPath)) { throw "Debug executable not found: $appPath" }

while ($true) {
    $launchArgs = @('--restartedElevated') + @($AppLaunchArgs)
    $proc = Start-Process -FilePath $appPath -ArgumentList $launchArgs -WorkingDirectory $repoRoot -NoNewWindow -PassThru
    Write-Host "=== running FancyZones Debug... === `nq = quit `nr , up arrow = restart"
    $action = $null
    while (-not $proc.HasExited) {
        Start-Sleep -Milliseconds 50
        try { if (-not [Console]::KeyAvailable) { continue } } catch { continue }
        $key = [Console]::ReadKey($true)
        if ($key.Key -eq [ConsoleKey]::R -or $key.Key -eq [ConsoleKey]::UpArrow) { $action = 'restart'; break }
        if ($key.Key -eq [ConsoleKey]::Q) { $action = 'quit'; break }
    }
    if ($action) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
    if ($action -ne 'restart') { break }
}
