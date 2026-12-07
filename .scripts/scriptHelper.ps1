#requires -Version 7.0
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$projectName = 'JustFuckingFancyZones'
$productExeName = 'FancyZones.exe'
$buildScript = "$repoRoot\tools\build\build-fancyzones.ps1"
$installerFolder = "$repoRoot\.installer"
$installerScript = "$installerFolder\$projectName.installer.iss"
$installerOutput = "$installerFolder\Output"
$licenseFile = "$repoRoot\LICENSE"
$versionFolder = "$repoRoot\.version"
$version = "$versionFolder\version"
$versionBuild = "$versionFolder\versionBuild"
$versionTag = "$versionFolder\versionTag"
$buildNotes = "$repoRoot\buildNotes.txt"
$readme = "$repoRoot\README.md"
$publishFolder = "$repoRoot\publish"
$iconDir = "$repoRoot\.res\icon"
$iconIco = "$iconDir\icon.ico"
$wizardSmallPng = "$iconDir\installer-wizard-small.png"
$wizardLargePng = "$iconDir\installer-wizard-large.png"
$appPublisher = 'fosterbarnes'
# The GitHub repo is JFFZ; $projectName stays JustFuckingFancyZones because the installer AppId
# and asset names use it, and changing them would install beside the existing copy.
$repoName = 'JFFZ'
$appURL = "https://github.com/$appPublisher/$repoName"
$ghRepo = "$appPublisher/$repoName"
$versionContents = ([IO.File]::ReadAllText($version) -split '\r?\n')[0].Trim()
$versionTagContents = if (Test-Path -LiteralPath $versionTag) { ([IO.File]::ReadAllText($versionTag)).Trim() } else { '' }
$tag = if ($versionTagContents) { $versionTagContents } else { "v$versionContents" }
# README download buttons are shared SVGs in fosterbarnes/res/btn; the arm64 installer one is arm64.svg.
$buttonURL = 'https://raw.githubusercontent.com/fosterbarnes/res/main/btn'
# Platform is the MSBuild/output folder name (x64\, ARM64\).
$buildTargets = @(
    @{ Architecture = 'x64'; Platform = 'x64'; VsArch = 'x64'; BinFolder = "$publishFolder\build\x64"; InstallerPath = "$installerOutput\$projectName-x64-installer.exe"; InstallerButton = 'x64Installer.svg'; PortableButton = 'x64Portable.svg' }
    @{ Architecture = 'arm64'; Platform = 'ARM64'; VsArch = 'arm64'; BinFolder = "$publishFolder\build\arm64"; InstallerPath = "$installerOutput\$projectName-arm64-installer.exe"; InstallerButton = 'arm64.svg'; PortableButton = 'arm64Portable.svg' }
)
$noBom = New-Object System.Text.UTF8Encoding $false
$weztermExe = (Get-Command wezterm.exe -ErrorAction SilentlyContinue)?.Source

function readVerFile {
    param([string]$LiteralPath = $version)
    $lines = @(([IO.File]::ReadAllText($LiteralPath) -split '\r?\n' | ForEach-Object { $_.Trim() }))
    while ($lines.Count -lt 3) { $lines += '' }
    $lines
}

function writeFileNoBom {
    param([Parameter(Mandatory)][string]$LiteralPath, [Parameter(Mandatory)][string]$Content)
    [IO.File]::WriteAllText($LiteralPath, $Content, $noBom)
}

function writeVerFile {
    param(
        [Parameter(Mandatory)][string]$SemVer,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Tag,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Build
    )
    writeFileNoBom -LiteralPath $version -Content (($SemVer.Trim(), $Tag.Trim(), $Build.Trim()) -join "`n")
}

function setVerBuild {
    param([Parameter(Mandatory)][string]$Platform)
    writeFileNoBom -LiteralPath $versionBuild -Content ($Platform.Trim() + "`n")
}

function getHostArchitecture { $env:PROCESSOR_ARCHITECTURE -eq 'ARM64' ? 'arm64' : 'x64' }

function getArchitecture {
    param([string[]]$FlagArgs)
    $found = @()
    foreach ($arg in @($FlagArgs)) {
        if ([string]::IsNullOrWhiteSpace("$arg")) { continue }
        switch -Regex ("$arg".Trim()) {
            '(?i)^(x64|--x64|-x64|--64|-64)$' { $found += 'x64' }
            '(?i)^(arm64|--arm64|-arm64|--arm|-arm)$' { $found += 'arm64' }
            '(?i)^(--help|-h)$' { return 'help' }
            default { throw "Unknown architecture flag: $arg" }
        }
    }
    $unique = @($found | Select-Object -Unique)
    if ($unique.Count -gt 1) { throw "Conflicting architecture flags: $($unique -join ', ')" }
    if ($unique.Count -eq 1) { return $unique[0] }
    $null
}

function getBuildTargets {
    param([string]$Architecture)
    if (-not $Architecture) { return $buildTargets }
    $target = @($buildTargets | Where-Object Architecture -eq $Architecture)
    if (-not $target) { throw "No build target for architecture: $Architecture" }
    return ,$target[0]
}

function getBuildOutput {
    param([Parameter(Mandatory)][hashtable]$Target, [Parameter(Mandatory)][string]$Configuration)
    "$repoRoot\$($Target.Platform)\$Configuration"
}

function deleteDir {
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
    if (Test-Path -LiteralPath $Path) { throw "Could not remove '$Path'." }
}

function runNativeCommand {
    param([Parameter(Mandatory)][string]$FilePath, [Parameter(Mandatory)]$ArgumentList, [Parameter(Mandatory)][string]$Name)
    & $FilePath @ArgumentList
    if ($LASTEXITCODE) { throw "$Name failed (exit $LASTEXITCODE)." }
}

function writeClearedLine {
    param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][int]$PadWidth, [switch]$NoNewline)
    Write-Host "`r$Text$(' ' * [Math]::Max(0, $PadWidth - $Text.Length))" -NoNewline:$NoNewline
}

function closeOut {
    param([int]$Seconds = 5, [switch]$KeepOpen)
    if ($KeepOpen) { return }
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

function openUrl {
    param([Parameter(Mandatory)][string]$Url)
    if ([string]::IsNullOrWhiteSpace($Url)) { throw 'openUrl requires a URL.' }
    Start-Process $Url
}

function buildAssetName {
    param([Parameter(Mandatory)][ValidateSet('Installer', 'Portable')][string]$Kind, [Parameter(Mandatory)][string]$Architecture)
    $extension = if ($Kind -eq 'Installer') { 'exe' } else { 'zip' }
    "${projectName}_v${versionContents}_windows-${Architecture}.${extension}"
}

# Resolves VS 2026 C++ and the newest .NET SDK once per session; the build needs both on PATH.
function getVsEnv {
    if ($script:vsEnv) { return $script:vsEnv }
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $vsInstallPath = & $vswhere -latest -version '[18.0,19.0)' -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($vsInstallPath)) { throw 'Visual Studio 2026 with the C++ toolchain was not found.' }
    $vsInstallPath = "$vsInstallPath".Trim()
    $dotnetRoot = Split-Path -Path (Get-Command dotnet).Source -Parent
    $dotnetSdk = Get-ChildItem -LiteralPath "$dotnetRoot\sdk" -Directory |
        Sort-Object -Property @{ Expression = { [version]$_.Name } } |
        Select-Object -Last 1
    $script:vsEnv = [pscustomobject]@{
        VsDevCmd = "$vsInstallPath\Common7\Tools\VsDevCmd.bat"
        MsbuildPath = "$vsInstallPath\MSBuild\Current\Bin\amd64"
        DotnetRoot = $dotnetRoot
        DotnetSdks = "$($dotnetSdk.FullName)\Sdks"
    }
    $script:vsEnv
}

function getBuildCommand {
    param([Parameter(Mandatory)][hashtable]$Target, [Parameter(Mandatory)][string]$Configuration, [string]$Options = '', [Parameter(Mandatory)]$VsEnv)
    ('call "{0}" -arch={1} && set "PATH={2};{3};%PATH%" && set "DOTNET_ROOT={2}" && set "DOTNET_MSBUILD_SDK_RESOLVER_CLI_DIR={2}" && set "DOTNET_MSBUILD_SDK_RESOLVER_SDKS_DIR={4}" && pwsh -NoLogo -NoProfile -File "{5}" -Platform {6} -Configuration {7} {8}' -f
        $VsEnv.VsDevCmd, $Target.VsArch, $VsEnv.DotnetRoot, $VsEnv.MsbuildPath, $VsEnv.DotnetSdks, $buildScript, $Target.Platform, $Configuration, $Options).TrimEnd()
}

function invokeFancyZonesBuild {
    param([Parameter(Mandatory)][hashtable]$Target, [Parameter(Mandatory)][string]$Configuration, [string]$Options = '')
    $command = getBuildCommand -Target $Target -Configuration $Configuration -Options $Options -VsEnv (getVsEnv)
    & cmd.exe /d /s /c $command
    if ($LASTEXITCODE -ne 0) { throw "FancyZones $Configuration $($Target.Platform) build failed (exit $LASTEXITCODE)." }
    $output = getBuildOutput $Target $Configuration
    $exe = "$output\$productExeName"
    if (-not (Test-Path -LiteralPath $exe)) { throw "$Configuration executable not found: $exe" }
    removeStaleRuntimeHost $output
}

# Editor and Settings are framework-dependent, but incremental builds keep host files from the old
# self-contained output. A hostfxr.dll beside the exe forces app-local .NET and fails to start.
function removeStaleRuntimeHost {
    param([Parameter(Mandatory)][string]$Output)
    foreach ($dir in $Output, "$Output\WinUI3Apps") {
        foreach ($name in 'hostfxr.dll', 'hostpolicy.dll', 'coreclr.dll') {
            $path = "$dir\$name"
            if (-not (Test-Path -LiteralPath $path)) { continue }
            Remove-Item -LiteralPath $path -Force
            if (Test-Path -LiteralPath $path) { throw "Could not remove stale runtime file '$path'." }
        }
    }
}

function getGitOutput {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $output = & git @Arguments
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed (exit $LASTEXITCODE)." }
    $output -join "`n"
}

# Hash of uncommitted build inputs plus this helper, so an unchanged tree skips a slow no-op MSBuild run.
function getCodeFingerprint {
    $inputPaths = @('src', 'installer', 'tools', 'Directory.Build.props', 'Directory.Build.targets')
    $diff = if (& git rev-parse --verify HEAD 2>$null) { getGitOutput (@('diff', 'HEAD', '--binary', '--') + $inputPaths) } else { '' }
    $untracked = getGitOutput (@('ls-files', '--others', '--exclude-standard', '--') + $inputPaths)
    $untrackedHashes = foreach ($path in ($untracked -split "`n" | Where-Object { $_ })) {
        "$path=$((Get-FileHash -LiteralPath "$repoRoot\$path" -Algorithm SHA256).Hash)"
    }
    $helperHash = (Get-FileHash -LiteralPath "$PSScriptRoot\scriptHelper.ps1" -Algorithm SHA256).Hash
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("$diff`n$($untrackedHashes -join "`n")`n$helperHash"))) }
    finally { $sha.Dispose() }
}

# Full build of one target, skipped when the stamp beside its output matches the current tree.
function buildCached {
    param([Parameter(Mandatory)][hashtable]$Target, [Parameter(Mandatory)][string]$Configuration, [switch]$Force)
    $output = getBuildOutput $Target $Configuration
    $stampPath = "$output\.build-stamp.json"
    $fingerprint = getCodeFingerprint
    if (-not $Force -and (Test-Path -LiteralPath $stampPath) -and (Test-Path -LiteralPath "$output\$productExeName")) {
        try { $stamp = Get-Content -LiteralPath $stampPath -Raw | ConvertFrom-Json } catch { $stamp = $null }
        if ($stamp -and $stamp.CodeFingerprint -eq $fingerprint) {
            Write-Host "no changes to build ($Configuration $($Target.Platform))"
            return
        }
    }
    Write-Host "=== building FancyZones $Configuration $($Target.Platform)... ==="
    invokeFancyZonesBuild -Target $Target -Configuration $Configuration -Options '-SkipInstaller'
    writeFileNoBom -LiteralPath $stampPath -Content (@{ CodeFingerprint = $fingerprint } | ConvertTo-Json)
}

function buildAll {
    param([string]$Architecture)
    $previousPipeline = $env:BASE_BUILD_PIPELINE
    try {
        $env:BASE_BUILD_PIPELINE = '1'
        deleteDir $publishFolder
        $params = @{}; if ($Architecture) { $params.Architecture = $Architecture }
        & "$PSScriptRoot\build.ps1" @params
        & "$PSScriptRoot\buildInstaller.ps1" @params
        foreach ($target in (getBuildTargets $Architecture)) {
            Compress-Archive -Path "$($target.BinFolder)\*" -DestinationPath "$publishFolder\$(buildAssetName -Kind Portable -Architecture $target.Architecture)" -Force
            Copy-Item -LiteralPath $target.InstallerPath -Destination "$publishFolder\$(buildAssetName -Kind Installer -Architecture $target.Architecture)" -Force
        }
        & "$PSScriptRoot\updateReadme.ps1"
    } finally {
        $env:BASE_BUILD_PIPELINE = $previousPipeline
    }
}

# 'published' when the GitHub release for $tag exists, 'unpublished' when it does not.
function getReleaseState {
    & gh release view $tag --repo $ghRepo --json tagName 2>$null | Out-Null
    if ($LASTEXITCODE) { 'unpublished' } else { 'published' }
}

# True when buildNotes.txt holds a new message: line 1 is set and differs from the last commit's
# subject. The file is local (gitignored), so its line 1 is compared instead of a git diff.
function testBuildNotesChanged {
    if (-not (Test-Path -LiteralPath $buildNotes)) { return $false }
    $subject = "$(Get-Content -LiteralPath $buildNotes -TotalCount 1)".Trim()
    $last = (& git -C $repoRoot log -1 --format=%s | Out-String).Trim()
    if ($LASTEXITCODE) { throw "git log failed (exit $LASTEXITCODE)." }
    [bool]$subject -and $subject -ne $last
}

# buildNotes.md entries stamped after the last commit. The file is gitignored, so match
# "## yyyy-MM-dd (~HH:mm)" headings anywhere; that stamp sorts as text.
function getNewBuildNotesEntries {
    $notesMd = "$repoRoot\buildNotes.md"
    if (-not (Test-Path -LiteralPath $notesMd)) { return @() }
    $head = (& git -C $repoRoot log -1 --format=%cd --date=format-local:'%Y-%m-%d (~%H:%M)' | Out-String).Trim()
    if ($LASTEXITCODE) { throw "git log failed (exit $LASTEXITCODE)." }
    $entries = [Collections.Generic.List[string]]::new()
    $inNew = $false
    foreach ($line in [IO.File]::ReadAllLines($notesMd)) {
        if ($line.StartsWith('## ')) {
            $inNew = $line -match '^## (\d{4}-\d{2}-\d{2} \(~\d{2}:\d{2}\))' -and [string]::CompareOrdinal($Matches[1], $head) -gt 0
        } elseif ($line -eq '---') {
            $inNew = $false
        }
        if ($inNew) { $entries.Add($line) }
    }
    @($entries)
}

Set-Location -LiteralPath $repoRoot
