---
description: 'Top-level AI contributor guidance for developing PowerToys - a collection of Windows productivity utilities'
applyTo: '**'
---

# JustFuckingFancyZones - project rules

Standalone FancyZones fork of PowerToys. These rules come from `base` and win over the PowerToys guide below where they conflict.

- No em dashes in new text. Use `-` or `:`. Scripts need PowerShell 7 (`pwsh`).
- Never build or run unless asked. Never push: `push.ps1`, `agentPush.ps1`, `pushRelease.ps1`, `git push`, and `gh release` are user-owned (`agentPush.ps1` only when the user explicitly asks).
- Version SoT: `.version\version` (line 1 semver, line 2 optional release tag; `.version\versionTag` overrides). `newVersion.ps1` bumps it; the installer and asset names read it. `.version\versionBuild` is the last built platform (ignored).
- Shared resources live in `.res\` (`.res\icon\`). The shipped icon is still `src\modules\fancyzones\FancyZonesLib\icon.ico`.
- Session history: `buildNotes.md`. Release/commit text: `buildNotes.txt` (line 1 subject, blank line, body); agents never edit it unless asked.
- Style: `.md\STYLE.md` for new files and docs; existing PowerToys C++/C# keeps its own style. Scripts: `.md\SCRIPTS.md`.

## Window history protocol

- New fork contract: Unicode HWND property `FancyZones_ExcludeFromAppZoneHistory` with
  any nonzero scalar HANDLE (publish 1, never a pointer) excludes that window from EXE
  history read/write/remove and same-process bookkeeping. Publish before first show;
  the publisher owns RemovePropW cleanup before HWND destruction.
- Manual zoning stays enabled. Restart re-association uses existing zone stamps and
  the current monitor (or the spanning work area), never another window's EXE history.
- Per-window history key: Unicode HWND property `FancyZones_AppZoneHistoryKey` holding a
  global ATOM (name up to 255 chars) keys that window's app zone history as `exePath|name`
  instead of `exePath` (`GetAppZoneHistoryKey` in `AppZoneHistory.cpp`). Publish before
  first show; the publisher removes the prop and deletes the atom before HWND destruction.
  An unreadable atom yields an empty key, so history is skipped, not shared.
  Unmarked windows and the separate open-on-active-monitor setting retain their behavior.

## Scripts (`.scripts\`)

All dot-source `scriptHelper.ps1` (paths, `$buildTargets` x64 + arm64, VS 2026 env, `closeOut`). Builds go through `tools\build\build-fancyzones.ps1` inside `VsDevCmd`.

| Script | Does |
|---|---|
| `.run.ps1 [-x64\|-arm64] [-Only ...] [-Restore]` | Debug build of host platform, run loop (q quit, r restart) |
| `buildDebug.ps1 [-arch] [-Force]` | Full Debug build into `<Platform>\Debug`, skipped when unchanged |
| `build.ps1 [-arch] [-Force]` | Release build, portable tree in `publish\build\<arch>` |
| `buildInstaller.ps1 [-arch]` | Inno Setup installer (dark, shortcuts, launch option) per arch from `publish\build\<arch>`; script `.installer\JustFuckingFancyZones.installer.iss` |
| `prePush.ps1 [-arch]` | Clears `publish\`, build + installer, writes `publish\JustFuckingFancyZones_v<ver>_windows-<arch>.{exe,zip}`, updates README buttons |
| `push.ps1`, `agentPush.ps1`, `pushRelease.ps1` | Commit/push, agent push, GitHub release of `publish\*` files |
| `newVersion.ps1`, `updateReadme.ps1` | Version bump; README Quick Reference block |
| `checkFastBuild.ps1`, `checkInstaller.ps1` | Mocked checks of build routing and installer flow; no compile |

Build outputs: `x64\<Config>\`, `ARM64\<Config>\`; installers in `.installer\Output\`. The WiX project in `installer\FancyZonesSetup\` is no longer used by the scripts.

# PowerToys - AI contributor guide

This is the top-level guidance for AI contributions to PowerToys. Keep changes atomic, follow existing patterns, and cite exact paths in PRs.

## Overview

PowerToys is a set of utilities for power users to tune and streamline their Windows experience.

| Area | Location | Description |
|------|----------|-------------|
| Runner | `src/runner/` | Main executable, tray icon, module loader, hotkey management |
| Settings UI | `src/settings-ui/` | WinUI/WPF configuration app communicating via named pipes |
| Modules | `src/modules/` | Individual PowerToys utilities (each in its own subfolder) |
| Common Libraries | `src/common/` | Shared code: logging, IPC, settings, DPI, telemetry, utilities |
| Build Tools | `tools/build/` | Build scripts and automation |
| Documentation | `doc/devdocs/` | Developer documentation |
| Installer | `installer/` | WiX-based installer projects |

For architecture details and module types, see [Architecture Overview](doc/devdocs/core/architecture.md).

## Conventions

For detailed coding conventions, see:

- [Coding Guidelines](doc/devdocs/development/guidelines.md) – Dependencies, testing, PR management
- [Coding Style](doc/devdocs/development/style.md) – Formatting, C++/C#/XAML style rules
- [Logging](doc/devdocs/development/logging.md) – C++ spdlog and C# Logger usage

### Component-specific instructions

These instruction files are automatically applied when working in their respective areas:

- [Runner & Settings UI](.github/instructions/runner-settings-ui.instructions.md) – IPC contracts, schema migrations
- [Common Libraries](.github/instructions/common-libraries.instructions.md) – ABI stability, shared code guidelines

## Build

### Prerequisites

- Visual Studio 2022 17.4+ or Visual Studio 2026
- Windows 10 1803+ (April 2018 Update or newer)
- Initialize submodules once: `git submodule update --init --recursive`

### Build commands

| Task | Command |
|------|---------|
| First build / NuGet restore | `tools\build\build-essentials.cmd` |
| Build current folder | `tools\build\build.cmd` |
| Build with options | `build.ps1 -Platform x64 -Configuration Release` |

### Build discipline

1. One terminal per operation (build → test). Do not switch or open new ones mid-flow
2. After making changes, `cd` to the project folder that changed (`.csproj`/`.vcxproj`)
3. Use scripts to build: `tools/build/build.ps1` or `tools/build/build.cmd`
4. For first build or missing NuGet packages, run `build-essentials.cmd` first
5. **Exit code 0 = success; non-zero = failure** – treat this as absolute
6. On failure, read the errors log: `build.<config>.<platform>.errors.log`
7. Do not start tests or launch Runner until the build succeeds

### Build logs

Located next to the solution/project being built:

- `build.<configuration>.<platform>.errors.log` – errors only (check this first)
- `build.<configuration>.<platform>.all.log` – full log
- `build.<configuration>.<platform>.trace.binlog` – for MSBuild Structured Log Viewer

For complete details, see [Build Guidelines](tools/build/BUILD-GUIDELINES.md).

## Tests

### Test discovery

- Find test projects by product code prefix (e.g., `FancyZones`, `AdvancedPaste`)
- Look for sibling folders or 1-2 levels up named `<Product>*UnitTests` or `<Product>*UITests`

### Running tests

1. **Build the test project first**, wait for exit code 0
2. Run via VS Test Explorer (`Ctrl+E, T`) or `vstest.console.exe` with filters
3. **Avoid `dotnet test`** in this repo – use VS Test Explorer or vstest.console.exe

### Test types

| Type | Requirements | Setup |
|------|--------------|-------|
| Unit Tests | Standard dev environment | None |
| UI Tests | WinAppDriver v1.2.1, Developer Mode | Install from [WinAppDriver releases](https://github.com/microsoft/WinAppDriver/releases/tag/v1.2.1) |
| Fuzz Tests | OneFuzz, .NET 10 | See [Fuzzing Tests](doc/devdocs/tools/fuzzingtesting.md) |

### Test discipline

1. Add or adjust tests when changing behavior
2. If tests skipped, state why (e.g., comment-only change, string rename)
3. New modules handling file I/O or user input **must** implement fuzzing tests

### Special requirements

- **Mouse Without Borders**: Requires 2+ physical computers (not VMs)
- **Multi-monitor utilities**: Test with 2+ monitors, different DPI settings

For UI test setup details, see [UI Tests](doc/devdocs/development/ui-tests.md).

## Boundaries

### Ask for clarification when

- Ambiguous spec after scanning relevant docs
- Cross-module impact (shared enum/struct) is unclear
- Security, elevation, or installer changes involved
- GPO or policy handling modifications needed

### Areas requiring extra care

| Area | Concern | Reference |
|------|---------|-----------|
| `src/common/` | ABI breaks | [Common Libraries Instructions](.github/instructions/common-libraries.instructions.md) |
| `src/runner/`, `src/settings-ui/` | IPC contracts, schema | [Runner & Settings UI Instructions](.github/instructions/runner-settings-ui.instructions.md) |
| Installer files | Release impact | Careful review required |
| Elevation/GPO logic | Security | Confirm no regression in policy handling |

### What not to do

- Don't merge incomplete features into main (use feature branches)
- Don't break IPC/JSON contracts without updating both runner and settings-ui
- Don't add noisy logs in hot paths
- Don't introduce third-party deps without PM approval and `NOTICE.md` update

## Validation Checklist

Before finishing, verify:

- [ ] Build clean with exit code 0
- [ ] Tests updated and passing locally
- [ ] No unintended ABI breaks or schema changes
- [ ] IPC contracts consistent between runner and settings-ui
- [ ] New dependencies added to `NOTICE.md`
- [ ] PR is atomic (one logical change), with issue linked

## Documentation Index

### Core architecture

- [Architecture Overview](doc/devdocs/core/architecture.md)
- [Runner](doc/devdocs/core/runner.md)
- [Settings System](doc/devdocs/core/settings/readme.md)
- [Module Interface](doc/devdocs/modules/interface.md)

### Development

- [Coding Guidelines](doc/devdocs/development/guidelines.md)
- [Coding Style](doc/devdocs/development/style.md)
- [Logging](doc/devdocs/development/logging.md)
- [UI Tests](doc/devdocs/development/ui-tests.md)
- [Fuzzing Tests](doc/devdocs/tools/fuzzingtesting.md)

### Build & tools

- [Build Guidelines](tools/build/BUILD-GUIDELINES.md)
- [Tools Overview](doc/devdocs/tools/readme.md)

### Instructions (auto-applied)

- [Runner & Settings UI](.github/instructions/runner-settings-ui.instructions.md)
- [Common Libraries](.github/instructions/common-libraries.instructions.md)
