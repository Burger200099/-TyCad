# Rendering and compatibility

[Installation and setup](README.md#getting-started)

## Runtime settings

Call `LazDark.Initialize(Mode, NativeControls, VisualOptions, Windows10Compatibility)` before `Application.Initialize`. The defaults are `dmSystem`, `DefaultNativeControls`, `WindowsOptions` and `True`.

| Call | Purpose |
| --- | --- |
| `SetMode(dmSystem)` | Follow Windows. Use `dmLight` or `dmDark` to override it. Renderer settings stay in effect. |
| `GetMode` | Read the requested mode. |
| `IsDark` | Check whether the dark palette is active. |
| `IsSupported` | Check whether Windows provides the required APIs and styles. |
| `GetVisualOptions`, `SetVisualOptions` | Read or replace the [visual options](README.md#visual-options). |
| `SetDarkFrame(dcRound)` | Set Windows 11 window corners. Other values are `dcSystem`, `dcSquare` and `dcRoundSmall`. |

`SetDarkFrame` also accepts border, caption and title text colors, in that order. On the component, use `Corners`, `BorderColor`, `CaptionColor` and `TitleTextColor`. Leave colors at `clDefault` to use Windows defaults.

[TLazDark](src/lazdarkcomponent.pas) applies form settings when loading finishes. If you create the component in code, call `Apply` to activate its defaults. Freeing it leaves the current settings in place. The component adds no window, timer or idle callback.

## Native controls

`NativeControls` accepts any combination of `ncButtons`, `ncInputs`, `ncHeaders`, `ncTabs`, `ncStatusBar`, `ncScrollBars` and `ncSpinButtons`. Windows handles input and scrolling in all modes.

- [Theme services](src/lazdarktheme.pas) fall back to Win32 drawing when a native dark style is unavailable. Accents and rounded toolbar highlights override native drawing for those parts.
- [Tabs](src/lazdarkpaint.pas) use custom drawing for vertical labels and the selected tab line. Disable the line to allow native horizontal tabs.
- [Trees, lists and grids](src/lazdarkcontrols.pas) regain their original colors when dark mode ends, unless the application changed them. LazDark cannot distinguish a color set explicitly to the temporary dark value.
- [Menus](src/lazdarkmenus.pas) keep standard keyboard navigation and application draw handlers. LazDark draws standard items, separators, checks and submenu arrows.
- [Dialogs](src/lazdarkdialogpaint.pas) keep native icons, callbacks and return values. Task dialogs fall back to Windows drawing if LazDark cannot read the labels or theme. Windows handles the appearance of modern file and folder dialogs.

## Limitations

Use the stock Win32 widgetset. LazDark must load before LCL initialization and before any LCL timers start. Other widgetset replacements can conflict with it.

Windows 10 (1809 and later) and Windows 11 are supported. [Native theme support](src/lazdarknative.pas) depends on the Windows build and visual style. Unsupported systems and high contrast use the standard LCL appearance.

Custom controls, owner-drawn cells, icons, Shell extensions and third-party IDE panes may need their own dark colors. Font previews and color swatches keep their actual colors.

The [runtime](src/lazdark.pas) uses a message hook on the LCL main thread to detect popups and dialogs. It removes the hook when dark mode ends or the application exits.

## Controls demo builds

After [building the runtime package](README.md#interactive-showcase), run these commands from the repository root.

```powershell
lazbuild --ws=win32 --build-mode=Native examples\controls\controldemo.lpi
lazbuild --ws=win32 --build-mode=Win32 examples\controls\controldemo.lpi
```

The [controls demo](examples/controls/controldemo.lpr) maps `LAZDARK_NATIVE` and `LAZDARK_WIN32` to renderer preferences. The builds produce `controldemo-native.exe` and `controldemo-win32.exe`. Both support 32-bit and 64-bit targets.

## Tests

```powershell
lazbuild --ws=win32 tests\componentcheck.lpi
.\tests\componentcheck.exe
lazbuild --ws=win32 tests\runtimecheck.lpi
.\tests\runtimecheck.exe
.\tests\runtimecheck.exe --dialogs
.\tests\runtimecheck.exe --dialogs native
.\tests\runtimecheck.exe --dialogs win32
.\tests\runtimecheck.exe --dialogs mixed
```

- [componentcheck](tests/componentcheck.lpr) checks form loading, designer isolation and GUI resource counts over 10,000 property updates.
- [runtimecheck](tests/runtimecheck.lpr) checks painting, handle recreation, focus, selection, scrolling and resource use across 50 mode changes. Exit code 77 means dark mode was unavailable or high contrast was active.
- `--dialogs` opens combo lists, a submenu and an information dialog. Run it on an interactive desktop. The pixel checks assume the standard Windows 11 icon and layout. `mixed` requests native styles except for tabs and inputs.

## Tested configurations

The 0.1.0 development build passed both standard checks on Windows 11 build 26300 with Lazarus 5.0RC1 and FPC 3.2.2, targeting i386-win32 and x86_64-win64. Earlier builds also ran on Lazarus 4.0.

Windows 10 has also been checked manually with 0.2.0.

Older Windows builds, mixed-DPI displays, live high contrast changes, screen readers and full keyboard and right-to-left navigation still need broader testing.
