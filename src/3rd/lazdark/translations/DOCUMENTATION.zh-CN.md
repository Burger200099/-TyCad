[English](../DOCUMENTATION.md) | **简体中文**

# LazDark 文档

版本 0.2.0

- [安装](#安装)
- [Pascal API](#pascal-api)
- [TLazDark 组件](#tlazdark-组件)
- [渲染器](#渲染器)
- [外观选项](#外观选项)
- [窗体边框](#窗体边框)
- [IDE 设置](#ide-设置)
- [控件支持范围](#控件支持范围)
- [示例](#示例)
- [源代码结构](#源代码结构)

## 安装

需要 Lazarus 4.0 或更高版本、FPC 3.2.2 或更高版本。深色渲染需要 Windows 10（1809 版及以上）或 Windows 11。32 位和 64 位应用程序均使用 LCL Win32 控件集（widgetset）。

| 软件包 | 用途 |
| --- | --- |
| [LazDarkRuntime](../lazdarkruntime.lpk) | 应用程序深色模式及 Pascal API。 |
| [LazDarkDsgn](../design/lazdarkdsgn.lpk) | IDE 深色模式及 TLazDark 组件面板。 |

请将软件包的源代码目录保存在固定位置，并在应用程序的项目清单（manifest）中启用 Common Controls v6。

### 使用组件

1. 编译 `lazdarkruntime.lpk`。
2. 安装 `design/lazdarkdsgn.lpk`，并重新构建 Lazarus。
3. 将一个 `TLazDark` 组件放到主窗体或第一个自动创建的数据模块上。
4. 在对象查看器（Object Inspector）中设置组件属性。确保 `Interfaces` 在项目使用的 LCL 单元中排在首位。

### 使用 Pascal 代码

编译运行时软件包，将 LazDarkRuntime 添加到项目所需的软件包列表。无需重新构建 IDE。

在项目文件（.lpr）中：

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

将 LazDark 紧接在 Interfaces 之后加载，并在 Application.Initialize 之前完成初始化。请使用自己项目中实际的单元名、窗体类名和窗体变量名。

在非 Win32 控件集上，软件包和 API 仍然可用，但不提供 LazDark 渲染。应用程序保留其控件集的正常外观。

## Pascal API

单元：[LazDark](../src/lazdark.pas)。

### Initialize

```pascal
procedure Initialize(
  Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions;
  Windows10Compatibility: Boolean = True);
```

设置应用程序的外观模式、渲染器偏好和外观选项。启动时应在 Application.Initialize 之前调用。运行期间再次调用会替换这些设置，并根据需要更新现有窗口。

| 参数 | 含义 |
| --- | --- |
| Mode | 跟随系统、浅色或深色模式。 |
| NativeControls | 优先使用原生深色样式的控件类别。 |
| Options | 要启用的外观选项。 |
| Windows10Compatibility | 启用 Windows 10 上的深色渲染。默认为 True；不影响 Windows 11。 |

### 外观模式

```pascal
TDarkMode = (dmSystem, dmLight, dmDark);
```

| 值 | 行为 |
| --- | --- |
| dmSystem | 跟随 Windows 应用主题，包括运行期间的主题变化。 |
| dmLight | 使用标准浅色外观。 |
| dmDark | 不论 Windows 当前使用哪种应用主题，均请求使用深色模式。 |

高对比度设置优先于所请求的模式；所需视觉样式不可用时，也不会强制应用该模式。

### 外观相关函数和过程

| API | 说明 |
| --- | --- |
| `procedure SetMode(Mode: TDarkMode)` | 切换模式，保留渲染器和外观选项。 |
| `function GetMode: TDarkMode` | 返回所请求的模式。 |
| `function IsDark: Boolean` | 深色渲染处于启用状态时返回 True。 |
| `function IsSupported: Boolean` | 检查 LazDark 控件集、所需的原生支持及 Windows 视觉样式是否可用。 |
| `procedure SetVisualOptions(Options: TDarkOptions)` | 替换外观选项集合，保留模式和渲染器偏好。 |
| `function GetVisualOptions: TDarkOptions` | 返回当前外观选项集合。 |
| `procedure SetTealInspectorText(Value: Boolean)` | 控制是否将深色对象查看器网格中的暗红色文字替换为浅青绿色。 |

`GetMode` 和 `IsDark` 的含义不同：即使深色渲染不可用，也可以请求 dmDark 模式。

请在 LCL 主线程中调用会改变外观的过程。在 Win32 上，如果从其他线程调用需要 LazDark 控件集的 API，或尚未安装该控件集，此类调用将抛出 EInvalidOperation 异常。

## TLazDark 组件

单元：[LazDarkComponent](../src/lazdarkcomponent.pas)。

`TLazDark` 是一个非可视组件。它的属性适用于整个应用程序，而不仅限于拥有该组件的窗体。

| 属性 | 类型 | 默认值 | 说明 |
| --- | --- | --- | --- |
| Mode | TDarkMode | dmSystem | 外观模式。 |
| Renderer | TDarkRenderer | drDefault | 渲染器偏好。 |
| NativeControls | TNativeControls | DefaultNativeControls | Renderer 为 drCustom 时使用原生样式的控件类别。 |
| VisualOptions | TDarkOptions | WindowsOptions | 已启用的外观选项。 |
| TealInspectorText | Boolean | True | 深色对象查看器网格中的浅青绿色文字。 |
| Windows10Compatibility | Boolean | True | 启用 Windows 10 深色渲染。 |
| Corners | TDarkCorners | dcSystem | Windows 11 窗体边角样式。 |
| BorderColor | TColor | clDefault | 窗体边框颜色。 |
| CaptionColor | TColor | clDefault | 标题栏背景色。 |
| TitleTextColor | TColor | clDefault | 标题栏文字颜色。 |

公开方法：

| 方法 | 说明 |
| --- | --- |
| `constructor Create(AOwner: TComponent)` | 使用默认设置创建组件。 |
| `procedure Apply` | 应用外观和窗体边框属性。 |

窗体加载完成后，以及运行期间属性发生变化时，组件会应用这些属性。在窗体设计器中修改属性不会切换 IDE 主题。

通过 Pascal 代码创建组件时，如果未修改默认属性，请调用 Apply 使默认设置生效。释放组件不会撤销已应用的主题。将属性重新赋为相同的值也不会刷新主题。

每个应用程序只使用一个组件。直接调用 Pascal API 不会更新组件中保存的属性值；之后修改组件属性时，可能会重新应用组件自身的设置。

## 渲染器

渲染器名称表示优先采用的渲染方式。所请求的原生深色样式不可用时，LazDark 会回退到兼容的 Windows 样式或自定义绘制。

```pascal
TDarkRenderer = (drDefault, drNative, drWin32, drCustom);
```

| 组件属性值 | 运行时常量 | 行为 |
| --- | --- | --- |
| drDefault | DefaultNativeControls | 除微调按钮外，优先使用原生样式。 |
| drNative | PreferNative | 所有可选控件类别均优先使用原生样式。 |
| drWin32 | PreferWin32 | 使用兼容渲染器。 |
| drCustom | 一个 TNativeControls 集合 | 对所选控件类别使用原生样式。 |

IDE 提供 Default、Native 和 Win32 三种选项。自定义集合可通过运行时 API 或 TLazDark 使用。

### 原生控件类别

```pascal
TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs,
  ncStatusBar, ncScrollBars, ncSpinButtons);
TNativeControls = set of TNativeControl;
```

| 值 | 控件 |
| --- | --- |
| ncButtons | 按钮、复选框、单选按钮、分组框和工具栏。 |
| ncInputs | 编辑框、组合框和列表框。 |
| ncHeaders | 表头控件。 |
| ncTabs | 标签页控件。 |
| ncStatusBar | 状态栏。 |
| ncScrollBars | 滚动条。 |
| ncSpinButtons | 上下调节按钮及微调箭头。 |

```pascal
PreferWin32 = [];
PreferNative = [Low(TNativeControl)..High(TNativeControl)];
DefaultNativeControls = [ncButtons, ncInputs, ncHeaders,
  ncTabs, ncStatusBar, ncScrollBars];
```

LazDarkComponent 单元还提供：

```pascal
function RendererControls(Renderer: TDarkRenderer;
  Custom: TNativeControls): TNativeControls;
```

返回对应的原生控件集合。Custom 仅在 Renderer 为 drCustom 时使用。

标签页和编辑框的强调效果、工具栏的圆角高亮均优先于相应控件类别的原生渲染。某些控件（如垂直排列的标签页）无论使用何种渲染器，都会保留其专用绘制方式。

## 外观选项

```pascal
TDarkOptions = set of TDarkOption;
```

| TDarkOption 值 | 效果 |
| --- | --- |
| doTabAccent | 沿选中的标签页绘制一条强调线。 |
| doEditAccent | 在获得焦点的可编辑输入框下方绘制强调线。 |
| doRoundedTools | 工具栏按钮悬停和按下时使用圆角高亮背景。 |
| doFlatBevels | 使用平面斜面边框，替代凸起或凹陷的立体阴影效果。 |
| doOriginalColors | 使用 LazDark 最初的配色。 |
| doHideMenuDivider | 隐藏主菜单下方的分隔线。 |
| doMatchMenuBar | 主菜单栏使用与状态栏相同的颜色（#2C2C2C）。 |
| doNoStatusBarFill | 状态栏和窗口大小调整手柄使用父控件的背景。 |
| doBoldCheckBoxMark | 在支持该选项的复选框绘制方式中使用更粗的勾选标记。 |

预设：

```pascal
WindowsOptions = [doTabAccent, doHideMenuDivider];
ClassicOptions = [doTabAccent, doEditAccent, doRoundedTools,
  doFlatBevels, doOriginalColors];
```

默认使用 WindowsOptions。空集合会禁用所有可选的视觉效果，但不会关闭深色模式。

## 窗体边框

```pascal
TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

procedure SetDarkFrame(Corners: TDarkCorners;
  Border: TColor = clDefault;
  Caption: TColor = clDefault;
  Text: TColor = clDefault);
```

| 边角值 | 含义 |
| --- | --- |
| dcSystem | Windows 默认样式。 |
| dcSquare | 直角。 |
| dcRound | 圆角。 |
| dcRoundSmall | 小圆角。 |

三个颜色参数分别设置边框、标题栏和标题文字的颜色。请使用 Lazarus 的 TColor 值，或使用 clDefault 恢复 Windows 默认颜色。

自定义边框颜色和边角设置适用于 Windows 11 上的深色窗口。切换到浅色模式时会恢复系统属性。Windows 10 仍支持深色标题栏，但会忽略这些额外的边框设置。

## IDE 设置

打开 **Tools > Options > Environment > LazDark**。

IDE 的外观模式、渲染器和外观选项独立于项目中 TLazDark 组件的设置。**Tools > LazDark** 菜单提供模式和渲染器切换、实验性的浅色窗体编辑器开关、编辑器配色设置以及设置对话框入口。

| IDE 选项 | 默认状态 | 说明 |
| --- | --- | --- |
| Use lighter grid dots in the form designer（使用较浅的窗体设计器网格点） | 开启 | 在深色模式下将默认的黑色网格点调亮。 |
| Light form editor (Experimental)（浅色窗体编辑器，实验性） | 关闭 | 窗体编辑器内部使用浅色渲染，IDE 其余部分保持深色。不改变项目的外观设置。 |
| Use light teal Object Inspector text（对象查看器使用浅青绿色文字） | 开启 | 将深色模式下对象查看器的暗红色文字替换为浅青绿色。 |

IDE 设置保存在当前 Lazarus 配置目录中的 `lazdark.ini` 文件内。如需重置设置，请关闭 IDE 并重命名该文件。

默认配置：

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
```

### 编辑器配色方案

语法高亮配色方案独立于 IDE 主题。运行 [editor/install.bat](../editor/install.bat)，重启 Lazarus，然后在 **Tools > Options > Editor > Display > Colors** 中为 ObjectPascal 选择 LazDark 配色方案。

如果使用自定义的 Lazarus 配置目录：

```bat
editor\install.bat "D:\Lazarus Config"
```

脚本会覆盖 userschemes 目录中已有的 LazDark.xml 文件。

## 控件支持范围

| 类别 | 渲染范围 |
| --- | --- |
| 窗体及基本控件 | 标题栏、边框、面板、标签、按钮、编辑框、多行文本框、组合框、列表框、复选框和单选按钮。 |
| 通用控件 | 树形视图、列表视图、表头、工具提示、进度条、滑块、标签页、微调按钮和状态栏。 |
| LCL 控件 | 工具栏、快捷按钮（SpeedButton）、位图按钮（BitBtn）、网格、日期和时间选择器、图形控件及斜面边框。 |
| 滚动条 | 在可用时使用原生主题，不支持的样式及滚动条交汇处采用兼容绘制。 |
| 菜单 | 主菜单、弹出菜单、分隔线、勾选标记、图标和子菜单箭头。 |
| 对话框 | 消息、任务、字体和颜色对话框。现代文件和文件夹对话框保留 Windows 自身的样式。 |
| IDE | 对象查看器、VirtualTreeView 图形标记、组件面板、菜单设计器和窗体编辑器。 |

运行时切换会更新现有窗口、系统颜色资源及主题服务。新建或重新创建的 LCL 控件句柄会自动应用样式。控件的输入、滚动以及对话框行为仍由 Windows 和 LCL 负责。

显式设置的颜色、自定义绘制、第三方控件和图片可能需要单独处理深色模式。任务对话框中的进度条轨道仍可能为浅色。原生渲染效果取决于 Windows 内部版本和视觉样式。

## 示例

以下代码片段假定 LazDark 已加载并完成初始化。

切换模式：

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```

在运行时更换渲染器，同时保留所请求的模式和外观选项：

```pascal
LazDark.Initialize(LazDark.GetMode, PreferNative,
  LazDark.GetVisualOptions);
```

这里使用了 Initialize 第四个参数的默认值。如果当前的 Windows10Compatibility 设置与默认值不同，请显式传入该设置。

除输入控件和标签页外，其他控件均使用原生渲染：

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncInputs, ncTabs]);
```

启用加粗的复选框勾选标记，并移除选中标签页的强调线：

```pascal
LazDark.SetVisualOptions(
  (LazDark.GetVisualOptions + [doBoldCheckBoxMark]) - [doTabAccent]);
```

在 Windows 11 上设置深色标题栏和圆角窗体：

```pascal
LazDark.SetDarkFrame(dcRound, clDefault, RGBToColor(32, 32, 32));
```

如需使用颜色常量和 RGBToColor，请在 uses 中添加 Graphics 单元。

## 源代码结构

应用程序应使用 LazDark 和 LazDarkComponent 单元。其余单元属于内部实现。

| 单元 | 用途 |
| --- | --- |
| [LazDark](../src/lazdark.pas) | 公开 API、控件集替换、配色及运行时切换。 |
| [LazDarkComponent](../src/lazdarkcomponent.pas) | TLazDark 属性及渲染器选择。 |
| [LazDarkNative](../src/lazdarknative.pas) | Windows API、原生主题选择及滚动条拦截。 |
| [LazDarkControls](../src/lazdarkcontrols.pas) | 控件挂接、样式设置、消息处理及设计器上下文。 |
| [LazDarkTheme](../src/lazdarktheme.pas) | 系统颜色、画刷及主题元素绘制。 |
| [LazDarkPaint](../src/lazdarkpaint.pas) | 各类控件的专用绘制及指示标记。 |
| [LazDarkEdges](../src/lazdarkedges.pas) | 滚动条及非客户区边框。 |
| [LazDarkMenus](../src/lazdarkmenus.pas) | 主菜单及弹出菜单外观。 |
| [LazDarkDialogs](../src/lazdarkdialogs.pas) | 原生对话框检测及样式设置。 |
| [LazDarkDialogPaint](../src/lazdarkdialogpaint.pas) | 任务对话框及字体对话框绘制。 |
| [LazDarkReg](../design/lazdarkreg.pas) | IDE 注册、选项及设计时集成。 |

有关演示程序的构建方法，请参阅[渲染与兼容性](PARITY.zh-CN.md#构建演示程序)；项目入门说明见 [README](README.zh-CN.md)，回归检查和兼容性说明见 [PARITY](PARITY.zh-CN.md)，版本历史见[更新日志](../CHANGELOG.md)。
