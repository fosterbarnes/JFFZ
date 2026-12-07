# JFFZ

Just FancyZones, on its own (with some added stuff). Drag windows into zone layouts, snap them with the keyboard, and edit your zones, without installing a whole utility suite. Windows only.

<!-- Quick Reference -->
<table border="0">
<tbody>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/JFFZ/releases/download/v0.1.0/JustFuckingFancyZones_v0.1.0_windows-x64.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/x64Installer.svg" width="180" height="auto" alt="Windows x64 installer"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/JFFZ/releases/download/v0.1.0/JustFuckingFancyZones_v0.1.0_windows-arm64.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/arm64.svg" width="180" height="auto" alt="Windows arm64 installer"/></a></td>
</tr>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/JFFZ/releases/download/v0.1.0/JustFuckingFancyZones_v0.1.0_windows-x64.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/x64Portable.svg" width="180" height="auto" alt="Windows x64 portable ZIP"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/JFFZ/releases/download/v0.1.0/JustFuckingFancyZones_v0.1.0_windows-arm64.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/arm64Portable.svg" width="180" height="auto" alt="Windows arm64 portable ZIP"/></a></td>
</tr>
</tbody>
</table>
<!-- End Quick Reference -->

## What's added

- **Move window between zones:** Next zone and Previous zone shortcuts (default `Win+Ctrl+Alt+.` and `Win+Ctrl+Alt+,`) move the focused window to zone 1, 2, 3 and back. It wraps to zone 1 on the same monitor, or carries on to the next monitor if you tick the box.
- **Set zone number:** right-click a zone in the layout editor and pick "Set zone number". The zone that had that number takes the old one.
- **Per-window zone memory:** apps can tag each window so it returns to its own last zone, instead of every window of an app sharing one, or keep utility windows out of zone history entirely.
- **Standalone installer:** dark themed, optional Start Menu and desktop shortcuts, can launch the app when it finishes. Downloads the .NET Desktop Runtime 10 if it's missing.

## Requirements

- Windows 10 or 11, x64 or ARM64
- .NET Desktop Runtime 10 (the installer gets it for you; the portable ZIP needs it installed)

## Building

- Visual Studio 2026 with the C++ and .NET desktop workloads, PowerShell 7
- Inno Setup 6 for installers, GitHub CLI for releases

Scripts live in `.scripts\`:

- `.run.ps1`: Debug build and run (q quits, r restarts)
- `build.ps1`: Release build into `publish\build\<arch>`
- `prePush.ps1`: Release build, installer and portable ZIP for x64 and ARM64, refreshes the download buttons above
- `newVersion.ps1`: bumps `.version\version`

## Credits

Built on FancyZones from PowerToys, used under the MIT license (see [LICENSE](LICENSE)). A from-scratch rewrite is in progress separately.
