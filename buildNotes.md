# Build Notes

## 2026-11-02 (~18:55) - v0.1.0 - Fixed Debug Settings "You must install .NET" - Claude Opus 5.5, default reasoning; Debug

### Agent
- Meta: Claude Opus 5.5; default reasoning; Debug; completed
- Version: 0.1.0
- ERROR: `.run.ps1` Settings showed "You must install or update .NET" with .NET 10.0.14 installed. Cause: July self-contained `hostfxr.dll`, `hostpolicy.dll`, `coreclr.dll` left in `x64\Debug` and `x64\Debug\WinUI3Apps` (same root cause as the 2026-10-12 installer fix); incremental builds never delete them, so the apphost ran app-local mode. `x64\Release` and `publish\build\x64` were clean.
- Added `removeStaleRuntimeHost` in `.scripts\scriptHelper.ps1`, called by `invokeFancyZonesBuild` after every successful build: removes those three files from the output root and `WinUI3Apps`, throws if removal fails.
- Removed the six stale files from `x64\Debug` (user approved) by running the new function.
- Verification: helper parses; stale files gone; probe started `x64\Debug\WinUI3Apps\PowerToys.Settings.exe` with `COREHOST_TRACE`: "Resolved fxr [C:\Program Files\dotnet\host\fxr\10.0.14\hostfxr.dll]", "Executing as a framework-dependent app", still running after 6 s, then stopped. Probe trace deleted. Editor not launched.

### User
Scripts
- Builds now delete leftover bundled .NET files that made Settings and the layout editor ask you to install .NET.

---

## 2026-11-02 (~18:41) - v0.1.0 - Added next/previous zone hotkeys - Claude Opus 5.5, default reasoning; Implementation

### Agent
- Meta: Claude Opus 5.5; default reasoning; Implementation (imp from spitball plan `C:\Users\Foster\.config\opencode\plans\jffzZoneMoveHotkeys.md`); completed, not built
- Version: 0.1.0
- Added settings `fancyzones_zoneMoving`, `fancyzones_zoneMovingAcrossMonitors`, `fancyzones_nextZone_hotkey` (Win+Ctrl+Alt+Period), `fancyzones_prevZone_hotkey` (Win+Ctrl+Alt+Comma) in SettingsConstants.h, Settings.h/.cpp, FZConfigProperties.cs, FancyZonesViewModel.cs, FancyZonesPage.xaml (expander above Override Windows Snap), Resources.resw.
- Added `HotkeyId::NextZone`/`PrevZone` (6/7), `UpdateZoneMovingHotkeys`, `MoveWindowToAdjacentZone` in FancyZones.cpp; RegisterHotKey like layout cycling, independent of Override Windows Snap.
- Added `WindowKeyboardSnap::SnapByZoneIndex`; `SnapHotkeyBasedOnZoneNumber` takes `acrossMonitors` instead of reading `moveWindowAcrossMonitors` (existing `Snap` passes that setting, tests unchanged).
- Fixed `MoveByDirectionAndIndex` dereferencing a null layout before the null check.
- Fixed `SnapHotkeyBasedOnZoneNumber` multi-monitor loop: it only advanced inside the work-area check, so a monitor without a work area hung the thread; also returns false when the current monitor is not in the list.
- Verification: XAML and resw parse; JSON keys match between C++ and C#; scoped `git diff --check` passes; touched files keep their line endings. Not compiled or run; no test added (would need a test build).
- Risk: RegisterHotKey failure (combo owned by another app) is only logged. OEM period/comma sit on different physical keys on some layouts.

### User
Window movement
- New "Move window between zones" setting with Next zone and Previous zone shortcuts (default Win+Ctrl+Alt+. and Win+Ctrl+Alt+,) moves the focused window to zone 1, 2, 3 and back.
- By default the window wraps from the last zone to zone 1 on the same monitor; a checkbox makes it continue onto the next monitor instead.
- Fixed a possible freeze when moving windows by zone number across monitors when one monitor has no zones.

---

## 2026-10-15 (~02:05) - v0.1.0 - Added per-window app zone history key - Claude Opus 5.5, default reasoning; Implementation

### Agent
- Meta: Claude Opus 5.5; default reasoning; Implementation; completed, companion to stickee per-note window memory
- Version: 0.1.0
- Added `ZonedWindowProperties::PropertyAppZoneHistoryKey` (`FancyZones_AppZoneHistoryKey`) in FancyZonesWindowProperties.h.
- Added `GetAppZoneHistoryKey` in AppZoneHistory.cpp: EXE path plus `|<atom name>` when the window publishes a global atom; empty on unreadable atom. Replaced `get_process_path_waiting_uwp` in SetAppLastZones, RemoveAppLastZone, IsAnotherWindowOfApplicationInstanceZoned, GetAppLastZoneIndexSet.
- Documented the contract in AGENTS.md "Window history protocol".
- Risk: keyed entries persist in app-zone-history.json after the publisher's item is gone.
- Verification: none run; native build and unit tests not run per user. No regression test added for keyed history.

### User
FancyZones
- Apps can tag each window with its own history key so every window returns to its own last zone instead of sharing one zone per app.

---

## 2026-10-14 (~19:56) - v0.1.0 - Added window-level app-history opt-out - GPT-6.1 Sol, Thinking; Implementation

### Agent
- Meta: GPT-6.1 Sol; Thinking; Implementation; native edits delegated to GPT-6.1 Sol low. Implemented with static-only verification requested by user.
- Version: 0.1.0
- Added `FancyZones_ExcludeFromAppZoneHistory` HWND scalar marker and predicate in FancyZonesWindowProperties; guarded all four HWND-based AppZoneHistory entry points and ignored marked handles in existing bookkeeping.
- Re-associated already-zoned marked windows by current monitor and existing zone stamps in FancyZones.cpp, preserving manual zoning/reflow without consulting another window's EXE history. Kept unmarked behavior and open-on-active-monitor settings.
- Added `AppLastZoneExcludedWindow` regression for history read/write/remove isolation, saved-file preservation, zone stamps, late marking, and native cleanup. Configured UnitTests.vcxproj to compile AppZoneHistory.cpp with UNIT_TESTS and no PCH so test operations use `test-app-zone-history.json`.
- Documented publisher timing and cleanup in AGENTS.md; companion stickee marks Settings and Explorer at SourceInitialized and removes the marker at WM_NCDESTROY.
- Verified scoped `git diff --check`, test-project XML/UNIT_TESTS isolation, protocol-name agreement, and touched-code CRLF checks. Native compilation, regression execution, and live multi-monitor/restart checks unrun per user. No builds, app launches, installations, or user-history edits.

### User
Window placement
- Apps can now keep utility windows out of shared zone history while allowing manual snapping.
- Updated stickee uses this for Settings and Note Explorer. Both apps need rebuilding and updating; live verification remains outstanding.

---

## 2026-10-12 (~16:53) - v0.1.0 - slimmer installer, .NET runtime as prerequisite - Opus 5.5, low; Implementation

### Agent
- Meta: Opus 5.5; low; Implementation; completed, app rebuild not run
- Version: 0.1.0
- Changed src/Common.SelfContained.props: SelfContained=false when FancyZonesStandalone=true (editor, Settings now framework-dependent on .NET 10).
- Kept WinAppSDK self-contained (WindowsAppSDKSelfContained=true in runner.vcxproj and PowerToys.Settings.csproj; runner uses undocked reg-free WinRT init); switching needs bootstrap work, low payoff.
- Added .installer iss PayloadExcludes (*.pdb,*.lib,*.exp,*.ilk,onnxruntime*.dll,DirectML.dll); ~224 MB .lib was shipping before.
- Added iss [Code] NextButtonClick on wpReady: if no {commonpf64}\dotnet\shared\Microsoft.WindowsDesktop.App\10.*, download aka.ms/dotnet/10.0/windowsdesktop-runtime-win-<arch>.exe and run /install /quiet /norestart (0, 1638 already installed, 3010 reboot pending are ok).
- Risk: x64\Release keeps old self-contained runtime files; build.ps1 copies the whole folder. Clean output before rebuilding.
- Fixed iss: after the runtime install, setup re-checks NeedsDesktopRuntime and aborts with a restart message if still missing; the launch-after-install entry now has Check: not NeedsDesktopRuntime (tray app launched right after the runtime install showed "You must install .NET").
- Fixed root cause of "You must install .NET" from tray: older installs left self-contained hostfxr.dll/coreclr.dll in {app}\WinUI3Apps, so the apphost used app-local mode and ignored system .NET (COREHOST_TRACE confirmed). Added [InstallDelete] for only hostfxr.dll, hostpolicy.dll, coreclr.dll in {app} and {app}\WinUI3Apps (user files untouched).
- Fixed iss: NeedsDesktopRuntime checks dotnet\x64 for the x64 build on an arm64 PC; the post-install recheck is skipped on exit 3010 so a pending reboot no longer aborts setup. Kept buildInstaller.ps1 /D args as is: PowerShell already quotes args containing spaces.
- Verification: ISCC x64 compile succeeded on old payload (236 -> 190 MB); recompiled after the final iss edits. Framework-dependent rebuild and live install not run.

### User
Installer
- The installer is much smaller because build leftovers and unused AI components are no longer included.
- If .NET Desktop Runtime 10 is missing, the installer downloads and installs it automatically, so first install needs internet.

---

## 2026-10-12 (~16:33) - v0.1.0 - dark Inno installer with shortcuts, launch, and app-icon art - Opus 5.5, low; Implementation

### Agent
- Meta: Opus 5.5; low; Implementation; completed
- Version: 0.1.0 (bumped from 0.0.1 at user request; MSI refused to install over a newer installed copy)
- Added WiX ShortcutsDlg, desktop shortcut, exit "Launch FancyZones" checkbox, and app-icon `WixUIDialogBmp`/`WixUIBannerBmp` (`.res\icon\installer-dialog.bmp`, `installer-banner.bmp`) to `installer\FancyZonesSetup\FancyZones.wxs`. Then superseded: MSI UI cannot be fully dark.
- Switched packaging to Inno Setup like base: `.installer\JustFuckingFancyZones.installer.iss` (`WizardStyle=modern dark`, Start Menu/desktop tasks, postinstall launch `runasoriginaluser`, admin, `{autopf}\FancyZones`, AppId `JustFuckingFancyZones-<arch>`). Payload mirrors `FancyZonesPayload.wxs` (no stray exes/pdbs).
- `buildInstaller.ps1` now runs ISCC on `publish\build\<arch>`; helper `InstallerPath` -> `.installer\Output\JustFuckingFancyZones-<arch>-installer.exe`; release installer asset is `.exe`. Added `.res\icon\icon.png`, `installer-wizard-large.png` (240x459), `installer-wizard-small.png` (256). Gitignored `.installer/Output/`.
- Kept the WiX project on disk; scripts no longer use it.
- Verification: `checkInstaller.ps1` (rewritten for ISCC) and `checkFastBuild.ps1` pass; real x64 Inno compile succeeded (236 MB). Installer not run; arm64 installer not compiled.
- Risk: machines with the old FancyZones MSI installed keep it; Inno does not remove it. Uninstall the MSI first.

### User
Installer
- The installer is now dark themed and uses the FancyZones icon.
- Setup offers Start Menu and desktop shortcuts and can launch FancyZones when it finishes.
- Release downloads are now .exe installers instead of .msi.

## 2026-10-12 (~15:53) - v0.0.1 - base script import and restructure - Opus 5.5, low; Implementation

### Agent
- Meta: Opus 5.5; low; Implementation (imp from spitball plan `C:\Users\Foster\.config\opencode\plans\jffzBaseImport.md`); completed
- Version: 0.0.1
- Added `.scripts\scriptHelper.ps1`: shared paths, `$buildTargets` (x64 + arm64, `Platform` x64/ARM64), VS 2026 env (`getVsEnv`, `getBuildCommand`, `invokeFancyZonesBuild`), fingerprint stamp skip (`buildCached`, stamp in `<Platform>\<Config>\.build-stamp.json`), base `closeOut`, `buildAll`. Asset names `JustFuckingFancyZones_v<ver>_windows-<arch>.{msi,zip}`.
- Rewrote `.run.ps1`, `buildDebug.ps1`, `buildInstaller.ps1` on the helper; `build.ps1` replaces `buildRelease.ps1` and copies Release to `publish\build\<arch>`. `buildInstaller.ps1` no longer builds Release or takes `-Version`; reads `.version\version`, requires Release output.
- Copied from base: `push`, `agentPush`, `prePush`, `pushRelease`, `newVersion`, `updateReadme`; `.md\SCRIPTS.md`, `.md\STYLE.md`. Added `.version\version` = 0.0.1, README Quick Reference markers, gitignore `.version/versionBuild`.
- Removed `runx64.ps1` (broken: passed `-SkipInstaller`/`-SkipRestore` that `.run.ps1` does not declare) and `buildRelease.ps1`. `publish\Debug` no longer written.
- Added project rules + script table at the top of `AGENTS.md`.
- Updated `checkFastBuild.ps1` (run options, arm64 command, asset name) and `checkInstaller.ps1` (per-arch flags, version from file).
- Verification: `checkFastBuild.ps1` and `checkInstaller.ps1` pass; all `.scripts\*.ps1` parse. No real build, MSI, or push run.
- Risk: ARM64 Release build and arm64 MSI never built in this repo. Old `publish\Debug`/`publish\Release` folders left on disk until `prePush.ps1` clears `publish\`.

### User
Scripts
- Build, run, installer, version, and push scripts now follow the shared `base` layout with one helper file.
- `prePush.ps1` builds x64 and arm64 and puts an installer and portable zip for each in `publish\`.
- The app version now lives in `.version\version`; `newVersion.ps1` bumps it.
- The README has a download-buttons block that `prePush.ps1` fills in.

## 2026-10-11

- Added a Settings option to choose the modifier keys for the number-key quick layout switch: Win, Ctrl, and Alt checkboxes under "Enable quick layout switch". Default stays Win+Ctrl+Alt. At least one must stay checked, so bare number keys can never switch layouts.
- Added `fancyzones_quickLayoutSwitchModifiers` (bit flags: 1 = Win, 2 = Ctrl, 4 = Alt; default 7) in `FZConfigProperties.cs`, `ConfigDefaults.cs`, `FancyZonesViewModel.cs`, `FancyZonesPage.xaml`, `Settings.h`, and `Settings.cpp`. Values outside 1..7 are ignored on load.
- `FancyZones.cpp` quick-switch hook now requires the held Win/Ctrl/Alt state to match the setting exactly. Shift still disables quick switching, as before.
- Changed the editor (`QuickKey_Description`) and CLI (`get_hotkeys_instruction`) text to "layout switch modifier keys" instead of the hardcoded "Win + Ctrl + Alt". The text no longer shows the live combination.
- Verification: static review and a grep confirming names match across C++, C#, XAML, and resources. Not built or run; the live check is unverified.
- Not done: no Shift checkbox (the hook excludes Shift on purpose), no telemetry field for the new setting, no unit test.
- Renamed the FancyZones editor hotkey card from the shared "Activation shortcut" to "Layout editor shortcut" (new `FancyZones_EditorShortcut` resource in `Resources.resw`, card Uid and Name in `FancyZonesPage.xaml`). Other modules keep `Activation_Shortcut`.
- Fixed the empty-state "Assign shortcut" button in `ShortcutControl.xaml` showing a missing-glyph box on Windows 10: the plus icon hardcoded `Segoe Fluent Icons` (Windows 11 only) and now uses `SymbolThemeFontFamily` like the edit pencil.
- The editor row already uses the same `ShortcutControl` as the window-switching rows. It showed "Assign shortcut" because the local `fancyzones_editor_hotkey` was cleared (code 0); assigning one shows the key chips.
- Verification: static review only. Not built or run.
- Added `-SkipInstaller` to `.scripts\.run.ps1`; it passes through to `tools\build\build-fancyzones.ps1` so the run loop can skip the MSI build. Without it, `.run.ps1` still builds the installer as before.
- Added `.scripts\runx64.ps1`, a thin wrapper that calls `.run.ps1 -SkipInstaller` and forwards app arguments.
- Verification: both scripts parse with the PowerShell parser. Not run.
- Changed the top three FancyZones Settings cards (enable, Run at startup, Theme) in `FancyZonesPage.xaml` from `Padding="16,0"` to `16,4` so content no longer touches the card edges. User confirmed in a Debug run, then asked for more: now `16,7`. Rename, plus-icon fix, and `runx64.ps1` build confirmed working by the user.
- Fixed the standalone tray showing an old icon: `tray_icon.cpp` loaded `svgs\FancyZones.ico`, which only `buildDebug.ps1`/`buildRelease.ps1` copied (stale under `.run.ps1`) and the installer never shipped. It now loads `svgs\icon.ico`, the copy of `FancyZonesLib\icon.ico` that `runner.vcxproj` already deploys and the installer packages. Removed the ignored `TargetPath` from `runner.vcxproj` and the manual copies from both build scripts. Single source: `src\modules\fancyzones\FancyZonesLib\icon.ico`.
- Verification: build scripts parse; `runner.vcxproj` is valid XML. Not built or run.
- Added layout cycling: Settings > Layouts > "Cycle through layouts" toggle (default off) with Next/Previous layout shortcuts (default Win+Ctrl+Alt+PageDown/PageUp) and an "Only cycle through favorite layouts" checkbox. New settings keys `fancyzones_layoutCycling`, `fancyzones_layoutCyclingFavoritesOnly`, `fancyzones_nextLayout_hotkey`, `fancyzones_prevLayout_hotkey` (`FZConfigProperties.cs`, `FancyZonesViewModel.cs`, `FancyZonesPage.xaml`, `Settings.h/.cpp`, `SettingsConstants.h`).
- Cycle order matches the editor: templates (Blank, Focus, Columns, Rows, Grid, Priority Grid), then custom layouts in `custom-layouts.json` order (`CustomLayouts::GetLayoutOrder`, new). Blank only joins when starred. Applies to the monitor under the cursor; templates fall back to defaults when `layout-templates.json` has no entry.
- Added favorites and per-layout full shortcuts in the editor: star button on each layout card (saves immediately), "Shortcut" recorder in the edit dialog for templates and custom layouts (Backspace or the clear button removes it; Cancel restores it via `LayoutBackup`; Save takes the combo from any other layout). The digit picker label is now "Number key".
- Storage: new `layout-options` array in `layout-hotkeys.json` (`layout-id` = "{GUID}" for custom, type tag for templates; `favorite`; optional `shortcut` {win, ctrl, alt, shift, code}). Read in `LayoutHotkeys.cpp`, written by `FancyZonesEditorIO.SerializeLayoutHotkeys`. CLI set/remove hotkey commands now keep the array. Per-layout shortcuts use `RegisterHotKey` ids 100+ and re-register when the file changes.
- Refactored `ApplyQuickLayout` to share `ApplyLayoutToWorkArea`; templates applied from cycling/shortcuts get a fresh GUID like the editor writes.
- Verification: edited XAML/resx/resw parse as XML. Not built or run. Risk: native and C# compile unverified; Win-key combos the OS reserves cannot be recorded in the editor.
- Moved the entire Layouts section directly below Editor in `FancyZonesPage.xaml`. Verified source order: Editor, Layouts, Zones, Windows. Not built or run; markup reorder only.
- Final cleanup (~01:50), GPT-6.1 Sol: reviewed today's layout options, shortcut registration, editor save/cancel paths, CLI preservation, run wrapper, icon mapping, and Settings markup. Unrelated startup changes and `VERTICAL_COMPACT_GUI_PLAN.md` left untouched.
- Fixed unsaved editor shortcuts surviving Escape or window close in `MainWindow.xaml.cs`. Dialog close now restores the existing backup unless handing off to the zone editor; explicit Save clears the backup before closing.
- Fixed layout shortcut registration for missing custom layouts in `FancyZones.cpp`: resolve the layout before registering, and re-register on custom-layout file changes so deleted layouts release their keys.
- Hardened `LayoutHotkeys.cpp`: skip non-object options, accept only integer virtual-key codes 1..254 with a modifier, and commit digit mappings and layout options together after successful parsing. Null shortcuts were already handled by `json::has` checking Object type.
- Removed the unused newly added `LayoutTemplates::GetAllLayouts` accessor. Added `LayoutOptionsSkipInvalidEntries` in `LayoutHotkeysTests.Spec.cpp` covering malformed entries, favorite-only entries, invalid/unmodified codes, valid Ctrl+Alt shortcuts, preserved number keys, and file deletion.
- Verification: seven affected XML files and four PowerShell scripts parse; scoped `git diff --check` passed. No build or app launch requested. New native regression test not executed because it requires compiling the test project; layout cycling/favorites/per-layout shortcuts still need compile and runtime verification.
- Added faster development build options (~01:58): `-Only All|Settings|Editor|Native` and `-SkipRestore` in `.scripts\.run.ps1`, forwarded by the thin `.scripts\runx64.ps1` wrapper to `tools\build\build-fancyzones.ps1`. Default remains all six projects with restore; Native selects the library, module interface, module, and runner. Project-reference builds remain enabled.
- Component-only builds omit the installer. `-SkipRestore` omits explicit application restores and passes `--no-restore` to the installer when an all-project installer build is requested. Build script now stops on PowerShell errors and returns explicit success after successful builds.
- Added and ran `.scripts\checkFastBuild.ps1`: mocked-tool regression check passes for project selection, restore/installer flags, default build behavior, wrapper app arguments, and `.run.ps1` build-command forwarding. Edited scripts parse and scoped `git diff --check` passes. No actual build, app launch, or process termination performed; timing improvement unmeasured.

## 2026-09-21

- Added the existing PowerToys Dark, Light, and System application theme selector to standalone FancyZones Settings. It reuses `GeneralSettings.Theme`, applies the existing WinUI `ThemeService`, and sends the existing general-settings IPC payload; FancyZones editor and overlay theme settings remain unchanged.
- Verification: standalone Debug build and installer completed successfully with 0 errors; the build emitted existing resource-index token warnings and one existing CsWinRT warning. `git diff --check` passed. Focused unit-test execution was unavailable because `msbuild`/`vstest.console.exe` were not available on the direct shell PATH; manual GUI verification was not run.

## 2026-09-07

- Added an opt-in `FancyZonesStandalone` build variant for Runner and Settings.
- Added a separate `installer/FancyZonesSetup` WiX package with a unique product identity and FancyZones-only executable payload.
- Fixed standalone tray double-click handling so it cannot also fire the delayed single-click action.
- Verification pending: build prerequisites are not available in the current environment.

## Verification

- `dotnet restore installer\FancyZonesSetup\FancyZonesInstaller.wixproj` succeeded.
- WiX linked successfully with a temporary synthetic payload: 0 errors; temporary files were removed afterward.
- XML parsing, PowerShell syntax parsing, and `git diff --check` passed.
- The real Settings build reached C++ project references but failed because `Microsoft.Cpp.Default.props` is unavailable without Visual Studio MSBuild.
- Remaining: build the standalone native projects on a Visual Studio machine, then rebuild the installer against the real `x64\Release` payload and run it.
- The focused build wrapper now avoids unrelated solution projects and passes `SpectreMitigation=false` locally; the native build still stops because the Visual Studio ATL workload is missing (`atlstr.h`).
- Completed standalone x64 Release native and managed builds using the installed Visual Studio Community ATL toolchain and .NET SDK 10.0.303; restored `Settings.UI.XamlIndexBuilder` explicitly and corrected WiX payload paths.
- `dotnet build installer\FancyZonesSetup\FancyZonesInstaller.wixproj -p:Version=0.0.1.0 -p:Platform=x64 -p:Configuration=Release` succeeded with 0 warnings and 0 errors; MSI verification pending.
- Verified all declared payload files exist and produced `installer\FancyZonesSetup\x64\Release\FancyZonesSetup-0.0.1.0-x64.msi` (287,440,565 bytes; SHA256 `989EBC6F3986E8D9F993552F749A7368D45B11D41FA773B1A60B358203C7168D`).
- Fixed standalone tray icon loading to use the packaged `svgs\icon.ico` and added a per-user first-launch marker that opens FancyZones Settings once; the corrected full build passed with exit code 0.
- Forced installer rebuild for upgrade version `0.0.1.1`; verified payload files and MSI at `installer\FancyZonesSetup\x64\Release\FancyZonesSetup-0.0.1.1-x64.msi` (287,542,745 bytes; SHA256 `F28C7ED0FBEAEDAC84A5D66887AC462D20FA2B3DE2AC012F976E08A67BBE3F3F`).
- Runtime verification showed the installed `0.0.1.1` Runner still searched for the obsolete `svgs\FancyZones.ico`; this was an older payload than the corrected source. Rebuilt the current source as upgrade version `0.0.1.2`.
- Verified `installer\FancyZonesSetup\x64\Release\FancyZonesSetup-0.0.1.2-x64.msi` exists (287,428,163 bytes; SHA256 `A9E9FB97C8377A1F6C7E179F9BDFE884B011D7B0819DFA4EBFB5134DF2E0CABC`).
- Added `.scripts\.run.ps1` to initialize the Visual Studio/.NET build environment, build Debug FancyZones, launch `x64\Debug\FancyZones.exe`, and support `q` quit plus `r`/Up Arrow restart. Verified Debug build success, Settings launch, restart with a new process, and clean quit.
- Added standalone tray context-menu command `Open layout editor`; it signals the existing FancyZones editor event. Debug build succeeded, the editor event was available, and signaling it launched `PowerToys.FancyZonesEditor.exe`; the Debug runner then stopped cleanly.
- Added `.scripts\buildDebug.ps1` and `.scripts\buildRelease.ps1`; each builds the focused x64 FancyZones variant and copies the complete output to `publish\Debug` or `publish\Release`. Both scripts completed successfully and published runnable `FancyZones.exe` plus Settings payloads.
- Added per-configuration build stamps and `-Force`/`-f` handling to both build scripts. Verified first builds succeeded, repeated runs printed `no changes to build` without rebuilding, and `buildDebug.ps1 -f` rebuilt successfully.
- Copied `base` closeout behavior into both build scripts: successful builds and cached skips show the three-second countdown, then close the owned WezTerm pane through `wezterm cli kill-pane`; failures remain open for diagnostics. Both scripts built successfully.
- Fixed standalone Release Settings IPC rejection by disabling only the Microsoft-signature requirement under `FANCY_ZONES_STANDALONE`; directory, basename, and version checks remain active. Added `-SkipInstaller` to the focused application build path because the unrelated MSI target requires missing Display/Notifications analysis marker files. Forced Release rebuild succeeded with 0 errors, Settings connected without a rejection, and the editor event launched `PowerToys.FancyZonesEditor.exe` (PID 23364). `git diff --check` passed; GUI tray click was not automatable from the separate shell desktop session.
- Routed standalone Runner and Settings app/tray icons to `src\modules\fancyzones\FancyZonesLib\icon.ico`; the normal PowerToys icon paths remain unchanged. Release and Debug builds/publishes succeeded with 0 errors. Verified all x64 and published FancyZones/Settings icon payloads match the source SHA256 `F19C5BD8C1B4138B9857AAECD2803FB5AA672E25D5FED4F53CDA60939C7B28D5`; `git diff --check` passed.
- Updated `.config\openSidebar.json` to the renamed `C:\Users\Foster\Documents\GitHub\JustFuckingFancyZones` root. Verified all other path-sensitive project, run, build, and VS Code files resolve their root relative to the workspace or script location; JSON and PowerShell syntax checks passed.
- Fixed Debug and Release build fingerprints for an unborn Git `HEAD`; they now use an empty committed diff and continue hashing untracked project files. PowerShell parsing and no-`HEAD` fingerprint verification passed.
- Updated `.scripts\buildDebug.ps1`, `.scripts\buildRelease.ps1`, and `.scripts\.run.ps1` to discover Visual Studio 2026 (18.x) with `vswhere` and use its `VsDevCmd.bat` and MSBuild paths. Verified discovery at `C:\Program Files\Microsoft Visual Studio\18\Community` and parsed all three scripts successfully.

## 2026-10-11 (~02:16) - Release installer script - GPT-6.1 Sol, high; Implementation

### Agent
- Meta: GPT-6.1 Sol; high; Implementation; completed script, real build not run
- Version: none; installer version supplied explicitly with `-Version major.minor.patch`.
- Added `.scripts\buildInstaller.ps1`: force-builds current x64 Release using `buildRelease.ps1`, suppresses nested terminal closeout, rebuilds the WiX MSI, and copies it to `publish\Release`. Restores the previous pipeline environment even if the application build fails.
- Added and ran `.scripts\checkInstaller.ps1`: mocked build/publish success, application failure, packaging failure, missing MSI, and environment restoration pass. Quoted MSBuild flags so PowerShell mocks receive the same argument boundaries as native commands.
- Verification: PowerShell parsing and mocked regression check passed. No actual application or installer build, installation, or GitHub publication performed.
- Found local Release MSI `installer\FancyZonesSetup\x64\Release\FancyZonesSetup-0.0.1.0-x64.msi`, modified September 7; the newer October 11 MSI is Debug.

### User
Installer
- Run `.scripts\buildInstaller.ps1 -Version 0.0.2` to build a fresh Release installer in `publish\Release`.

## 2026-10-11 (~02:27) - Verified Release installer and fixed editor packaging - GPT-6.1 Sol, high; Verification

### Agent
- Meta: GPT-6.1 Sol; high; Verification; completed build and payload verification
- Version: none; explicitly built MSI version `0.0.2`.
- Ran `.scripts\buildInstaller.ps1 -Version 0.0.2` successfully. Administrative extraction revealed the editor EXE was incorrectly installed in `WinUI3Apps`, while its DLL/runtime files and the FancyZones launch path expect the install root.
- Fixed `installer\FancyZonesSetup\FancyZonesPayload.wxs` after user approval: moved `FancyZonesEditorExeComponent` into `INSTALLFOLDER`. Added a directory regression assertion to `.scripts\checkInstaller.ps1`.
- Verification: edited regression check passed; full Release application build and WiX rebuild exited 0 with 0 reported warnings/errors. Settings resource indexing emitted the previously recorded token-recognition diagnostics without failing the build. Scoped `git diff --check` passed.
- Verified published MSI version `0.0.2`, architecture `x64;1033`, and equality with the installer build output. Administrative extraction exited 0; all 1,627 packaged files match source SHA256 hashes, including the correctly located editor EXE, runner, module, Settings, and icon.
- Artifact: `publish\Release\FancyZonesSetup-0.0.2-x64.msi`, 289,680,887 bytes; SHA256 `29D9D32EB9CA7C35772604FFF08726EDA3316DFF1F61E71081991EED3389421B`.
- Retained final extraction and log under `C:\Users\Foster\AppData\Local\Temp\opencode`: `fancyZonesInstallerVerify-caed590e53b74663bc674921741079d9` and `fancyZonesInstallerVerify-ab085f6ec04942f5a154d17a39fee346.log`.
- Not tested: machine installation/upgrade and live tray/editor/Settings interactions. No installed application was changed.

### User
Installer
- Built and verified the Release 0.0.2 installer in `publish\Release`.
- Fixed the installer putting the layout editor in the wrong folder.

## 2026-10-12 (~15:15) - Set zone number in layout editor - Sonnet 5.5, default; Implementation

### Agent
- Meta: Sonnet 5.5; default; Implementation; completed code, not built
- Version: none
- Added right-click "Set zone number" menu on grid and canvas zones: `ZoneNumberMenu.cs` (shared menu, lists 1..N, current checked), `Set_Zone_Number` in `Resources.resx`/`Resources.Designer.cs`.
- Added `GridData.SwapZones` (swaps `_zones` entries, then `ZonesToModel`/`FromModel`), `GridZone.Renumber` event, `GridEditor.OnRenumber`; `GridZone` now takes `zoneCount` and ignores non-left mouse buttons so right-click no longer splits.
- Added `CanvasLayoutModel.SwapZones` and the menu in `CanvasZone` ctor. Choosing N swaps the zone with the one holding N.
- Risk: saved window-to-zone history for a renumbered layout now points at different zones.
- Rewrote `.scripts\.run.ps1` as a quick-run script: builds Debug for the current platform only (x64 or ARM64, override with `-x64`/`-arm64`), always skips the installer, skips restore when `<platform>\Debug\FancyZones.exe` exists (`-Restore` forces it), keeps `-Only` and the q/r/Up Arrow loop. Removed `-SkipInstaller`/`-SkipRestore`.
- Verification: `.run.ps1` ran end to end (6 projects, 0 errors, app launched; Settings ~23s of the build). Editor changes built as part of that run; the renumber menu itself was not exercised in the UI. Settings build prints 16 `token recognition error at '?'` lines, most likely the WinUI XAML compiler reading FontIcon glyphs in `FancyZonesPage.xaml`; harmless, not confirmed.

### User
Layout editor
- Right-click a zone and choose "Set zone number" to give it a new number; the zone that had that number takes its old one.
