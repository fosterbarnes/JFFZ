# Build Notes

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
