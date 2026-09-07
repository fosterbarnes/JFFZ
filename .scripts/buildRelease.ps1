#requires -Version 7.0
param([Alias('f')][switch]$Force)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$buildScript = Join-Path $repoRoot 'tools\build\build-fancyzones.ps1'
$buildOutput = Join-Path $repoRoot 'x64\Release'
$publishOutput = Join-Path $repoRoot 'publish\Release'
$stampPath = Join-Path $publishOutput '.build-stamp.json'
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
$weztermExe = (Get-Command wezterm.exe -ErrorAction SilentlyContinue)?.Source

function writeClearedLine {
    param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][int]$PadWidth, [switch]$NoNewline)
    Write-Host "`r$Text$(' ' * [Math]::Max(0, $PadWidth - $Text.Length))" -NoNewline:$NoNewline
}

function closeOut {
    param([int]$Seconds = 5)
    if ($env:BASE_BUILD_PIPELINE) { return }
    if ($Seconds -lt 0) { $Seconds = 0 }
    if ($Seconds -gt 0) {
        $pad = "closing after $Seconds seconds..."
        foreach ($n in $Seconds..1) {
            writeClearedLine -Text "closing after $n seconds..." -PadWidth $pad.Length -NoNewline
            Start-Sleep -Seconds 1
        }
        writeClearedLine -Text 'closing...' -PadWidth $pad.Length
    }
    $caller = $MyInvocation.PSCommandPath
    if ([string]::IsNullOrWhiteSpace($caller)) { return }
    $argv = [Environment]::GetCommandLineArgs()
    $fileArg = $null
    for ($i = 0; $i -lt $argv.Length; $i++) {
        if ("$($argv[$i])" -match '^(?i)-File$|^(?i)-f$') {
            if ($i + 1 -lt $argv.Length) { $fileArg = $argv[$i + 1] }
            break
        }
    }
    if ([string]::IsNullOrWhiteSpace($fileArg)) { return }
    try {
        $fileFull = [IO.Path]::GetFullPath($fileArg)
        $callerFull = [IO.Path]::GetFullPath($caller)
    } catch { return }
    if (-not [string]::Equals($fileFull, $callerFull, [StringComparison]::OrdinalIgnoreCase)) { return }
    try {
        if ($env:SCRIPT_OWN_PANE -and $env:WEZTERM_PANE -and $weztermExe) { & $weztermExe @('cli', 'kill-pane', '--pane-id', $env:WEZTERM_PANE) }
    } catch { }
    [Environment]::Exit(0)
}

function Get-GitOutput {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments)
    $output = & git @Arguments
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed (exit $LASTEXITCODE)." }
    $output -join "`n"
}

function Get-CodeFingerprint {
    $inputPaths = @('src', 'installer', 'tools', 'Directory.Build.props', 'Directory.Build.targets')
    $diff = if (& git rev-parse --verify HEAD 2>$null) {
        Get-GitOutput @(@('diff', 'HEAD', '--binary', '--') + $inputPaths)
    }
    else {
        ''
    }
    $untrackedArgs = @('ls-files', '--others', '--exclude-standard', '--') + $inputPaths
    $untracked = Get-GitOutput @untrackedArgs
    $untrackedHashes = foreach ($path in ($untracked -split "`n" | Where-Object { $_ })) {
        $hash = Get-FileHash -LiteralPath (Join-Path $repoRoot $path) -Algorithm SHA256
        "$path=$($hash.Hash)"
    }

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("$diff`n$($untrackedHashes -join "`n")")))
    }
    finally {
        $sha.Dispose()
    }
}

Set-Location -LiteralPath $repoRoot
$codeFingerprint = Get-CodeFingerprint
$scriptHash = (Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
$publishedExe = Join-Path $publishOutput 'FancyZones.exe'
if (-not $Force -and (Test-Path -LiteralPath $stampPath) -and (Test-Path -LiteralPath $publishedExe)) {
    try { $stamp = Get-Content -LiteralPath $stampPath -Raw | ConvertFrom-Json } catch { $stamp = $null }
    if ($stamp -and $stamp.Configuration -eq 'Release' -and $stamp.Platform -eq 'x64' -and
        $stamp.CodeFingerprint -eq $codeFingerprint -and $stamp.ScriptHash -eq $scriptHash) {
        Write-Host 'no changes to build'
        closeOut 3
        return
    }
}

Write-Host '=== building FancyZones Release... ==='
$buildCommand = 'call "{0}" -arch=x64 && set "PATH={1};{2};%PATH%" && set "DOTNET_ROOT={1}" && set "DOTNET_MSBUILD_SDK_RESOLVER_CLI_DIR={1}" && set "DOTNET_MSBUILD_SDK_RESOLVER_SDKS_DIR={3}" && pwsh -NoLogo -NoProfile -File "{4}" -Platform x64 -Configuration Release' -f `
    $vsDevCmd, $dotnetRoot, $msbuildPath, (Join-Path $dotnetSdk.FullName 'Sdks'), $buildScript
$buildCommand += ' -SkipInstaller'
& cmd.exe /d /s /c $buildCommand
if ($LASTEXITCODE -ne 0) { throw "FancyZones Release build failed (exit $LASTEXITCODE)." }
if (-not (Test-Path -LiteralPath (Join-Path $buildOutput 'FancyZones.exe'))) {
    throw "Release executable not found: $buildOutput\FancyZones.exe"
}
$iconOutput = Join-Path $buildOutput 'svgs'
New-Item -ItemType Directory -Path $iconOutput -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $repoRoot 'src\modules\fancyzones\FancyZonesLib\icon.ico') -Destination (Join-Path $iconOutput 'FancyZones.ico') -Force

New-Item -ItemType Directory -Path $publishOutput -Force | Out-Null
Get-ChildItem -LiteralPath $buildOutput -Force | Copy-Item -Destination $publishOutput -Recurse -Force
$stamp = [ordered]@{
    Configuration = 'Release'
    Platform = 'x64'
    CodeFingerprint = $codeFingerprint
    ScriptHash = $scriptHash
}
$stamp | ConvertTo-Json | Set-Content -LiteralPath $stampPath -Encoding utf8NoBOM
Write-Host "=== published FancyZones Release to $publishOutput ==="
closeOut 3
