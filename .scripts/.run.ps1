#requires -Version 7.0
param(
    [Alias('h')][switch]$Help,
    [switch]$Restore,
    [ValidateSet('All', 'Settings', 'Editor', 'Native')][string]$Only = 'All',
    [Parameter(ValueFromRemainingArguments = $true)][string[]]$AppLaunchArgs
)
$ErrorActionPreference = 'Stop'
$usage = '.run.ps1 [-x64|-arm64] [-Only All|Settings|Editor|Native] [-Restore] [-- app args...]'
if ($Help) { Write-Host $usage; return }
. "$PSScriptRoot\scriptHelper.ps1"
Set-Location -LiteralPath $repoRoot

# Debug build of the host platform (or the flag), no installer. Restore only on first build or -Restore.
$architecturePattern = '(?i)^(--x64|-x64|--64|-64|--arm64|-arm64|--arm|-arm)$'
$architecture = getArchitecture @($AppLaunchArgs | Where-Object { "$_" -match $architecturePattern })
$forward = @($AppLaunchArgs | Where-Object { "$_" -notmatch $architecturePattern })
$target = getBuildTargets ($architecture ?? (getHostArchitecture))
$appPath = "$(getBuildOutput $target Debug)\$productExeName"

try {
    Get-Process -Name 'FancyZones' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $buildOptions = "-Only $Only -SkipInstaller"
    if (-not $Restore -and (Test-Path -LiteralPath $appPath)) { $buildOptions += ' -SkipRestore' }
    Write-Host "=== building FancyZones Debug $($target.Platform) ($Only)... ==="
    invokeFancyZonesBuild -Target $target -Configuration Debug -Options $buildOptions
    setVerBuild $target.Architecture

    while ($true) {
        $proc = Start-Process -FilePath $appPath -ArgumentList (@('--restartedElevated') + $forward) -WorkingDirectory $repoRoot -NoNewWindow -PassThru
        Write-Host "=== running FancyZones Debug $($target.Platform) === `nq = quit `nr , up arrow = restart"
        $action = $null
        while (-not $proc.HasExited) {
            Start-Sleep -Milliseconds 50
            try { if (-not [Console]::KeyAvailable) { continue } } catch { continue }
            $key = [Console]::ReadKey($true)
            if ($key.Key -eq [ConsoleKey]::R -or $key.Key -eq [ConsoleKey]::UpArrow) { $action = 'restart'; break }
            if ($key.Key -eq [ConsoleKey]::Q) { $action = 'quit'; break }
        }
        if ($action) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
        if ($action -eq 'restart') { continue }
        if (-not $action -and $proc.ExitCode -ne 0) { throw "FancyZones exited with code $($proc.ExitCode)." }
        break
    }
}
catch {
    closeOut -KeepOpen
    throw
}
closeOut 0
