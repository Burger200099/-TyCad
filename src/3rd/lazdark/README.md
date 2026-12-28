**English** | [简体中文](translations/README.zh-CN.md) | [Русский](translations/README.ru.md) | [Français](translations/README.fr.md) | [Deutsch](translations/README.de.md)

# LazDark ![LazDark icon](docs/TLazDark.png)
![Stars](https://img.shields.io/github/stars/senecovian/LazDark?style=flat-square&color=7656B8)
![Version](https://img.shields.io/badge/version-0.3.3-5965B3?style=flat-square)
![Language](https://img.shields.io/badge/language-Object%20Pascal-426B9A?style=flat-square)
![License](https://img.shields.io/badge/license-LGPL%202.1%2B%20with%20linking%20exception-6550A4?style=flat-square)

Native dark mode for the Lazarus IDE and LCL applications on Windows inspired by the Fluent design.<br>
Give your existing Lazarus applications a dark mode without redesigning your forms or replacing your controls.

![The controls demo running on Windows 11](docs/showcase.png)

## Why LazDark?

- **Native Windows controls.** Windows still handles input, focus, scrolling and keyboard navigation. LazDark changes the appearance rather than replacing the controls.

- **Dark mode throughout the application.** Menus, scrollbars, combo box popups, tree views, grids, toolbars, message dialogs and task dialogs are covered alongside ordinary buttons and text fields.

- **Live switching.** Follow the Windows app theme or switch between light and dark while the application is running. Newly created and recreated controls are styled automatically.

- **Control over rendering.** Use native dark styles, compatibility drawing or a mixture of both. Choose which control families use native styles in your own applications.

- **One component or a few lines of Pascal.** Add dark mode to an existing project using `TLazDark` or the runtime API. No IDE rebuild is needed if you only use the API.

- **Windows 10 and 11.** Supports both 32-bit and 64-bit Win32 LCL applications and respects Windows high contrast settings.

#### The IDE and your applications have independent appearance settings.

## Getting started

- Lazarus 4.0+ and Free Pascal 3.2.2+
- Windows 10 version 1809 or later, or Windows 11
- LCL **Win32** widgetset

Keep the source folder where Lazarus can find it. For applications, enable **Common Controls v6** in the project manifest.

---

### Install the IDE package

1. In **Package > Open Package File (.lpk)**, open [lazdarkruntime.lpk](lazdarkruntime.lpk) and click **Compile**.
2. Open [design/lazdarkdsgn.lpk](design/lazdarkdsgn.lpk) and choose **Use > Install**. Let Lazarus rebuild and restart.
3. Open **Tools > Options > Environment > LazDark**, choose **System**, **Light** or **Dark** and click **Apply**.

### Add dark mode to an application

With the IDE package installed, drop one **TLazDark** from the **LazDark** palette onto the main form or the first auto-created data module. Accept the **LazDarkRuntime** dependency if prompted.

Set **Mode**, **Renderer** and **VisualOptions** in the Object Inspector. One component controls the appearance of the entire application.

---

### Use the runtime without rebuilding the IDE

Compile [lazdarkruntime.lpk](lazdarkruntime.lpk) and add **LazDarkRuntime** to the project's required packages in Project Inspector. In your `.lpr` file, place `LazDark` immediately after `Interfaces` and initialize it before `Application.Initialize`.

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem); // In place of dmSystem you can also use dmDark or dmLight
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

To switch modes at runtime, call any of the following on the LCL main thread:

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```
For more information read the [documentation](DOCUMENTATION.md)

## Renderers

| Renderer | Behavior |
| --- | --- |
| Default | Prefers native dark styles, with custom spin arrows and accented tabs. |
| Native | Requests native dark styles for every supported control family. |
| Win32 | Uses compatibility drawing and older Windows styles. |

Native dark styles vary by Windows version. LazDark falls back to compatible drawing when they are unavailable.

In applications, you can mix renderers by control family. For example, prefer native styles except for tabs and input fields:

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs]);
```

## Visual options

Customize tab and edit accents, toolbar highlights, bevels, checkbox marks, menu and status bar colors. On Windows 11, you can also set window corners, border colors and title bar colors through the runtime or component.

![LazDark settings in Lazarus](docs/lazdark-options.png)

See the [visual options reference](DOCUMENTATION.md#visual-options) for all settings.

## Editor colors

The matching [Object Pascal color scheme](editor/LazDark.xml) can also be installed without the IDE package.

1. Run [editor/install.bat](editor/install.bat). It copies the scheme into `%LOCALAPPDATA%\lazarus\userschemes`, replacing any previous copy.
2. Restart Lazarus and open **Tools > Options > Editor > Display > Colors**.
3. Select **ObjectPascal**, choose **LazDark** and click **Apply**.

For a custom Lazarus configuration directory, see the [editor color scheme instructions](DOCUMENTATION.md#editor-color-scheme).

## Documentation and project status

- [Documentation](DOCUMENTATION.md) - installation, Pascal API, component properties, renderers and control coverage.
- [Rendering and compatibility](PARITY.md) - supported configurations, limitations and regression tests.
- [Changelog](CHANGELOG.md) - version history.

> [!NOTE]
> LazDark is under active development. Custom painted controls, third-party IDE panes and some Windows visual styles may still need additional work.

## Acknowledgments

Special thanks to [zamtmn](https://github.com/zamtmn), the creator of [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle), and its contributors. Their work on dark mode for Lazarus inspired me to create LazDark.

## License

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[LGPL 2.1 or later with a linking exception](LICENSE) · [Third-party notices](THIRD-PARTY-NOTICES.md)
