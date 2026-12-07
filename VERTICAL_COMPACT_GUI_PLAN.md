# FancyZones GUI vertical-compaction implementation plan

## Scope

This is a standalone FancyZones fork. The shipped GUI is the FancyZones Settings app, so shared Settings UI resources may be made denser without preserving the visual spacing of unrelated PowerToys modules.

Do not reset or overwrite the existing working-tree changes. In particular, preserve the current FancyZones standalone changes, the existing theme work, and the current compact-card changes already present in `App.xaml` and `FancyZonesPage.xaml`.

## Current findings

The main vertical whitespace comes from the Settings UI shell rather than the FancyZones controls:

- `src/settings-ui/Settings.UI/SettingsXAML/Controls/SettingsPageControl/SettingsPageControl.xaml`
  - outer grid `RowSpacing="24"`
  - scroll-content grid `RowSpacing="24"`
  - content presenter `Margin="0,12,0,0"`
  - scroll-content bottom padding `48`
- `src/settings-ui/Settings.UI/SettingsXAML/Controls/SettingsGroup/SettingsGroup.xaml`
  - group heading top margin `1,32,0,0`
  - items presenter top margin `0,8,0,0`
  - card-stack spacing comes from `SettingsCardSpacing`
- `src/settings-ui/Settings.UI/SettingsXAML/App.xaml`
  - `SettingsCardSpacing` is currently `2`
  - `SettingsCardPadding` is already overridden to `16,8`
  - `SettingsCardMinHeight` is already overridden to `0`
- `src/settings-ui/Settings.UI/SettingsXAML/Views/FancyZonesPage.xaml`
  - the first enable/startup/theme cards already use `MinHeight="0"` and `Padding="16,0"`

## Implementation

Make the shared shell compact for the standalone app:

### `App.xaml`

Change only the density resource:

```xml
<x:Double x:Key="SettingsCardSpacing">1</x:Double>
```

Keep `SettingsCardPadding` at `16,8` initially. Do not reduce control touch targets until the running GUI has been inspected; structural whitespace provides the safer first reduction.

### `SettingsPageControl.xaml`

Use these values:

```xml
<Grid Padding="20,0,0,0" RowSpacing="16">
```

```xml
<Grid
    Padding="0,0,20,32"
    RowSpacing="16">
```

```xml
<ContentPresenter
    Margin="0,8,0,0"
    ... />
```

The existing `PageMaxWidth`, horizontal padding, responsive layout, and scroll behavior must remain unchanged.

### `SettingsGroup.xaml`

Change the group-heading and heading-to-card gaps:

```xml
<TextBlock
    Margin="1,20,0,0"
    ... />
```

```xml
<ItemsPresenter Grid.Row="2" Margin="0,4,0,0" />
```

Keep the existing `SettingsCardSpacing` resource binding and visual states intact.

## Expected effect

The change should save approximately:

- 8 px per major group heading;
- 4 px per group heading-to-card gap;
- 16 px across the two page-level row-spacing reductions;
- 4 px from the content-panel margin;
- 16 px from the bottom padding;
- 1 px between adjacent cards instead of 2 px.

The controls themselves should retain their normal readable and accessible heights. The goal is to show more FancyZones settings rows in the same viewport, not to make controls cramped.

## Verification

1. Check the diff before editing and preserve unrelated user changes.
2. Apply the three XAML changes above.
3. Run the existing launcher:

   ```powershell
   pwsh -NoLogo -NoProfile -File .scripts\\.run.ps1
   ```

   The script builds Debug FancyZones and launches `x64\\Debug\\FancyZones.exe`.
4. Open the FancyZones Settings page and capture a before/after comparison at the same window size.
5. Verify:
   - headings remain visually distinct;
   - cards do not clip text or controls;
   - expanders still animate and scroll correctly;
   - the final settings section still has usable bottom breathing room;
   - narrow-window responsive layout still stacks correctly.
6. Run `git diff --check`.
7. Record build/UI results in `buildNotes.md`.

The launcher previously failed in the restricted shell because MSBuild could not write `src/modules/fancyzones/FancyZonesLib/build.debug.x64.trace.binlog`. If that happens again, retry from an approved/elevated filesystem context; do not interpret that access-denied error as a code or XAML failure.

## Success criteria

Claim success only if the Debug build completes and the running standalone GUI visibly fits more settings content vertically at the same window size without clipping, broken scrolling, or reduced usability. If the build succeeds but UI inspection cannot be performed, report the implementation as unverified rather than successful.
