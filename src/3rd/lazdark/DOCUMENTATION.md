# LazDark documentation

Version 0.2.6

- [Installation](#installation)
- [Pascal API](#pascal-api)
- [TLazDark component](#tlazdark-component)
- [Renderers](#renderers)
- [Visual options](#visual-options)
- [Window frames](#window-frames)
- [IDE settings](#ide-settings)
- [Control coverage](#control-coverage)
- [Examples](#examples)
- [Source layout](#source-layout)

## Installation

Requires Lazarus 4.0 or later, FPC 3.2.2 or later, and Windows 10 (1809+) or Windows 11 for dark rendering. Both 32-bit and 64-bit applications use the LCL Win32 widgetset.

| Package | Purpose |
| --- | --- |
| [LazDarkRuntime](lazdarkruntime.lpk) | Application dark mode and the Pascal API. |
| [LazDarkDsgn](design/lazdarkdsgn.lpk) | IDE dark mode and the TLazDark component palette. |

Keep the package source folder in a permanent location. Enable Common Controls v6 in the application's project manifest.

### Using the component

1. Compile `lazdarkruntime.lpk`.
2. Install `design/lazdarkdsgn.lpk` and rebuild Lazarus.
3. Drop one `TLazDark` on the main form or first auto-created data module.
4. Set its properties in the Object Inspector. Keep `Interfaces` first in the project's LCL units.

### Using Pascal

Compile the runtime package and add LazDarkRuntime to the project's required packages. No IDE rebuild is needed.

In the project file (.lpr):

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem);
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

Load LazDark immediately after Interfaces and initialize it before Application.Initialize. Use the actual unit, form class and form variable names from your project.

On non-Win32 widgetsets, the packages and API are available without LazDark rendering. The application's normal widgetset appearance is unchanged.

## Pascal API

Unit: [LazDark](src/lazdark.pas).

### Initialize

```pascal
procedure Initialize(
  Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions;
  Windows10Compatibility: Boolean = True);
```

Sets the application's mode, renderer preferences and visual options. Call before Application.Initialize at startup. Calling it again at runtime replaces those settings and updates existing windows as needed.

| Argument | Meaning |
| --- | --- |
| Mode | System, light or dark appearance. |
| NativeControls | Control families for which native dark styles are preferred. |
| Options | Visual options to enable. |
| Windows10Compatibility | Enables dark rendering on Windows 10. Defaults to True; does not affect Windows 11. |

### Modes

```pascal
TDarkMode = (dmSystem, dmLight, dmDark);
```

| Value | Behavior |
| --- | --- |
| dmSystem | Follows the Windows app theme, including changes while running. |
| dmLight | Uses the standard light appearance. |
| dmDark | Requests dark mode regardless of the Windows app theme. |

High contrast and unavailable visual styles take precedence over the requested mode.

### Appearance functions

| API | Description |
| --- | --- |
| `procedure SetMode(Mode: TDarkMode)` | Changes the mode without replacing renderer or visual preferences. |
| `function GetMode: TDarkMode` | Returns the requested mode. |
| `function IsDark: Boolean` | Returns True when dark rendering is active. |
| `function IsSupported: Boolean` | Checks whether the LazDark widgetset, required native support and Windows visual styles are available. |
| `procedure SetVisualOptions(Options: TDarkOptions)` | Replaces the visual option set, preserving mode and renderer preferences. |
| `function GetVisualOptions: TDarkOptions` | Returns the current visual option set. |
| `procedure SetTealInspectorText(Value: Boolean)` | Enables or disables the light teal replacement for maroon text in dark Object Inspector grids. |

`GetMode` and `IsDark` are different: dmDark can be requested while dark rendering is unavailable.

Call appearance-changing procedures on the LCL main thread. On Win32, calls that require the LazDark widgetset raise EInvalidOperation if made from another thread or if the widgetset was not installed.

## TLazDark component

Unit: [LazDarkComponent](src/lazdarkcomponent.pas).

`TLazDark` is a nonvisual component. Its properties apply to the entire application, not just its owner form.

| Property | Type | Default | Description |
| --- | --- | --- | --- |
| Mode | TDarkMode | dmSystem | Appearance mode. |
| Renderer | TDarkRenderer | drDefault | Renderer preference. |
| NativeControls | TNativeControls | DefaultNativeControls | Native control families, used when Renderer is drCustom. |
| VisualOptions | TDarkOptions | WindowsOptions | Enabled visual options. |
| TealInspectorText | Boolean | True | Light teal text in dark Object Inspector grids. |
| Windows10Compatibility | Boolean | True | Enables Windows 10 dark rendering. |
| Corners | TDarkCorners | dcSystem | Windows 11 window corner preference. |
| BorderColor | TColor | clDefault | Window border color. |
| CaptionColor | TColor | clDefault | Title bar background color. |
| TitleTextColor | TColor | clDefault | Title bar text color. |

Public methods:

| Method | Description |
| --- | --- |
| `constructor Create(AOwner: TComponent)` | Creates the component with its default settings. |
| `procedure Apply` | Applies appearance and frame properties. |

Properties are applied when form loading finishes and when changed at runtime. Changing properties in the form designer does not switch the IDE theme.

When creating the component in Pascal, call Apply to activate unchanged defaults. Freeing the component does not undo the applied theme. Reassigning an unchanged property does not refresh the theme.

Use one component per application. Direct Pascal API calls do not update the component's stored properties; changing a component property later can reapply its settings.

## Renderers

Renderer names are preferences. LazDark falls back to compatible Windows styles or custom drawing if the requested native dark styles are unavailable.

```pascal
TDarkRenderer = (drDefault, drNative, drWin32, drCustom);
```

| Component value | Runtime constant | Behavior |
| --- | --- | --- |
| drDefault | DefaultNativeControls | Prefers native styles except spin buttons. |
| drNative | PreferNative | Prefers native styles for all selectable families. |
| drWin32 | PreferWin32 | Uses the compatibility renderer. |
| drCustom | A TNativeControls set | Uses the selected families. |

The IDE offers Default, Native and Win32. Custom sets are available through the runtime API or TLazDark.

### Native control families

```pascal
TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs,
  ncStatusBar, ncScrollBars, ncSpinButtons);
TNativeControls = set of TNativeControl;
```

| Value | Controls |
| --- | --- |
| ncButtons | Buttons, checkboxes, radio buttons, group boxes and toolbars. |
| ncInputs | Edits, combo boxes and list boxes. |
| ncHeaders | Header controls. |
| ncTabs | Tab controls. |
| ncStatusBar | Status bars. |
| ncScrollBars | Scrollbars. |
| ncSpinButtons | Up/down and spin arrows. |

```pascal
PreferWin32 = [];
PreferNative = [Low(TNativeControl)..High(TNativeControl)];
DefaultNativeControls = [ncButtons, ncInputs, ncHeaders,
  ncTabs, ncStatusBar, ncScrollBars];
```

The LazDarkComponent unit also provides:

```pascal
function RendererControls(Renderer: TDarkRenderer;
  Custom: TNativeControls): TNativeControls;
```

Returns the corresponding native control set. Custom is used only for drCustom.

Tab and edit accents and rounded toolbar highlights take precedence over native rendering for those control families. Some controls, such as vertical tabs, retain their specialized painting regardless of the renderer.

## Visual options

```pascal
TDarkOptions = set of TDarkOption;
```

| TDarkOption value | Effect |
| --- | --- |
| doTabAccent | Draws a line along the selected tab. |
| doEditAccent | Underlines focused editable fields. |
| doRoundedTools | Rounds toolbar hover and pressed highlights. |
| doFlatBevels | Uses flat bevels instead of raised or inset shading. |
| doOriginalColors | Uses the original LazDark palette. |
| doHideMenuDivider | Hides the line below the main menu. |
| doMatchMenuBar | Uses the status bar color (#2C2C2C) for the main menu bar. |
| doNoStatusBarFill | Uses the parent background for the status bar and resize grip. |
| doBoldCheckBoxMark | Uses thicker check marks on supported checkbox rendering paths. |
| doCustomMainMenus | Uses LazDark rendering instead of native rendering for main menu dropdowns. |
| doCustomContextMenus | Uses LazDark rendering instead of native rendering for context menus. |
| doLightGrayTabs | Uses a lighter gray palette for tabs in dark mode and hides the tab accent line. |

Presets:

```pascal
WindowsOptions = [doTabAccent, doHideMenuDivider,
  doCustomMainMenus, doCustomContextMenus];
ClassicOptions = [doTabAccent, doEditAccent, doRoundedTools,
  doFlatBevels, doOriginalColors, doCustomMainMenus, doCustomContextMenus];
```

WindowsOptions is the default. An empty set disables all optional visual effects, not dark mode.

LazDark renders main menu dropdowns and right-click context menus by default. To prefer native rendering, independently uncheck the corresponding Use LazDark menu option in the IDE under Menu and status bars, or remove `doCustomMainMenus` and/or `doCustomContextMenus` from `TLazDark.VisualOptions` or the runtime options. These settings affect dropdowns, not the top-level menu bar. Native rendering still requires compatible Windows dark menu support; custom application drawing is preserved.

Standard `TListBox` selections use a high-contrast dark palette (focused blue, inactive gray) independently of native scrollbar preferences. Light mode, custom owner drawing, checklists and specialized list box descendants retain their normal rendering.

## Window frames

```pascal
TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

procedure SetDarkFrame(Corners: TDarkCorners;
  Border: TColor = clDefault;
  Caption: TColor = clDefault;
  Text: TColor = clDefault);
```

| Corner value | Meaning |
| --- | --- |
| dcSystem | Windows default. |
| dcSquare | Square corners. |
| dcRound | Rounded corners. |
| dcRoundSmall | Smaller rounded corners. |

The three color arguments set the border, title bar and title text. Use Lazarus TColor values, or clDefault to restore the Windows color.

Custom frame colors and corner preferences apply to dark windows on Windows 11. Light mode restores the system attributes. Windows 10 still supports dark title bars but ignores these additional frame preferences.

## IDE settings

Open **Tools > Options > Environment > LazDark**.

The appearance, renderer and visual options work independently of the settings on a project's TLazDark component. The **Tools > LazDark** menu provides mode and renderer switches, the experimental light form editor toggle, editor colors and the settings dialog.

| IDE option | Default | Description |
| --- | --- | --- |
| Use lighter grid dots in the form designer | On | Makes the default black grid dots lighter in dark mode. |
| Light form editor (Experimental) | Off | Uses light rendering inside the form editor while the rest of the IDE stays dark. Does not change the project's appearance settings. |
| Use light teal Object Inspector text | On | Replaces dark-mode maroon inspector text with light teal. |

IDE settings are saved in `lazdark.ini` in the active Lazarus configuration directory. Close the IDE and rename the file to reset the settings.

Default configuration:

```ini
[IDE]
Mode=System
Renderer=Default
Windows10Compatibility=1
LightDesignerGrid=1
LightFormEditor=0
TealInspectorText=1

[VisualOptions]
TabAccent=1
EditAccent=0
RoundedTools=0
FlatBevels=0
OriginalColors=0
HideMenuDivider=1
MatchMenuBar=0
NoStatusBarFill=0
BoldCheckBoxMark=0
CustomMainMenus=1
CustomContextMenus=1
```

### Editor color scheme

The syntax highlighting scheme is separate from the IDE theme. Run [editor/install.bat](editor/install.bat), restart Lazarus and select LazDark for ObjectPascal under **Tools > Options > Editor > Display > Colors**.

For a custom Lazarus configuration directory:

```bat
editor\install.bat "D:\Lazarus Config"
```

The script replaces the existing LazDark.xml in the userschemes directory.

## Control coverage

| Area | Rendering |
| --- | --- |
| Forms and basic controls | Captions, frames, panels, labels, buttons, edits, memos, combos, list boxes, checkboxes and radio buttons. |
| Common controls | Tree views, list views, headers, tooltips, progress bars, trackbars, tabs, spin buttons and status bars. |
| LCL controls | Toolbars, speed buttons, bit buttons, grids, date/time pickers, shapes and bevels. |
| Scrollbars | Native themes where available, with compatibility painting for unsupported styles and scroll corners. |
| Menus | Main menus, popup menus, separators, checks, icons and submenu arrows. |
| Dialogs | Message, task, font and color dialogs. Modern file and folder dialogs retain Windows styling. |
| IDE | Object Inspector, VirtualTreeView glyphs, component palette, menu designer and form editor. |

Runtime switching updates existing windows, system color resources and theme services. Newly created and recreated LCL handles are styled automatically. Windows and LCL retain control input, scrolling and dialog behavior.

Explicit colors, custom painting, third-party controls and images may need their own dark-mode handling. Task dialog progress bars can still use a light track. Native rendering depends on the Windows build and visual style.

## Examples

These snippets assume LazDark has been loaded and initialized.

Switch between modes:

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```

Change the renderer at runtime without changing the requested mode or visual options:

```pascal
LazDark.Initialize(LazDark.GetMode, PreferNative,
  LazDark.GetVisualOptions);
```

This uses the default value of the fourth Initialize argument. Pass your existing Windows10Compatibility setting explicitly if it differs.

Use native rendering except for input controls and tabs:

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncInputs, ncTabs]);
```

Enable bold checkbox marks and remove the selected tab accent:

```pascal
LazDark.SetVisualOptions(
  (LazDark.GetVisualOptions + [doBoldCheckBoxMark]) - [doTabAccent]);
```

Set a dark title bar color and rounded corners on Windows 11:

```pascal
LazDark.SetDarkFrame(dcRound, clDefault, RGBToColor(32, 32, 32));
```

Add Graphics to uses for the color constants and RGBToColor.

## Source layout

Applications should use the LazDark and LazDarkComponent units. The other units are implementation details.

| Unit | Purpose |
| --- | --- |
| [LazDark](src/lazdark.pas) | Public API, widgetset replacement, palette and runtime changes. |
| [LazDarkComponent](src/lazdarkcomponent.pas) | TLazDark properties and renderer selection. |
| [LazDarkNative](src/lazdarknative.pas) | Windows APIs, native theme selection and scrollbar interception. |
| [LazDarkControls](src/lazdarkcontrols.pas) | Control attachment, styling, message handling and designer context. |
| [LazDarkTheme](src/lazdarktheme.pas) | System colors, brushes and themed element drawing. |
| [LazDarkPaint](src/lazdarkpaint.pas) | Control-specific painting and indicators. |
| [LazDarkEdges](src/lazdarkedges.pas) | Scrollbars and nonclient borders. |
| [LazDarkMenus](src/lazdarkmenus.pas) | Main menu and popup menu appearance. |
| [LazDarkDialogs](src/lazdarkdialogs.pas) | Native dialog detection and styling. |
| [LazDarkDialogPaint](src/lazdarkdialogpaint.pas) | Task dialog and font dialog painting. |
| [LazDarkReg](design/lazdarkreg.pas) | IDE registration, options and design-time integration. |

See [README.md](README.md) for showcase build instructions, [PARITY.md](PARITY.md) for regression checks and compatibility notes, and [CHANGELOG.md](CHANGELOG.md) for version history.
