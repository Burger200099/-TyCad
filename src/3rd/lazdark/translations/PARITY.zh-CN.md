[English](../PARITY.md) | **简体中文**

# 渲染与兼容性

[安装与配置](README.zh-CN.md#快速入门)

## 运行时设置

在 `Application.Initialize` 之前调用 `LazDark.Initialize(Mode, NativeControls, VisualOptions, Windows10Compatibility)`。各参数默认值依次为 `dmSystem`、`DefaultNativeControls`、`WindowsOptions` 和 `True`。

| 调用 | 用途 |
| --- | --- |
| `SetMode(dmSystem)` | 跟随 Windows 主题。使用 `dmLight` 或 `dmDark` 可覆盖系统设置。渲染器设置保持不变。 |
| `GetMode` | 读取所请求的模式。 |
| `IsDark` | 检查深色配色是否已生效。 |
| `IsSupported` | 检查 Windows 是否提供所需的 API 和样式。 |
| `GetVisualOptions`、`SetVisualOptions` | 读取或替换[外观选项](README.zh-CN.md#外观选项)。 |
| `SetDarkFrame(dcRound)` | 设置 Windows 11 窗体边角样式。其他可选值为 `dcSystem`、`dcSquare` 和 `dcRoundSmall`。 |

`SetDarkFrame` 还可依次接收边框、标题栏和标题文字的颜色参数。在组件中使用 `Corners`、`BorderColor`、`CaptionColor` 和 `TitleTextColor` 属性。颜色保持为 `clDefault` 时，使用 Windows 默认颜色。

窗体加载完成时，[TLazDark](../src/lazdarkcomponent.pas) 会应用窗体设置。如果通过代码创建组件，请调用 `Apply` 使默认设置生效。释放组件后，当前设置仍然有效。该组件不会额外创建窗口、定时器或空闲事件回调。

## 原生控件

`NativeControls` 接受 `ncButtons`、`ncInputs`、`ncHeaders`、`ncTabs`、`ncStatusBar`、`ncScrollBars` 和 `ncSpinButtons` 的任意组合。无论采用哪种模式，输入和滚动均由 Windows 处理。

- 原生深色样式不可用时，[主题服务](../src/lazdarktheme.pas)会回退到 Win32 绘制方式。强调效果和工具栏圆角高亮会覆盖相应部分的原生绘制。
- [标签页](../src/lazdarkpaint.pas)的垂直文字和选中标签页的强调线采用自定义绘制。关闭强调线后，水平标签页可以使用原生样式。
- 深色模式结束后，[树形视图、列表及网格](../src/lazdarkcontrols.pas)会恢复原有颜色，除非应用程序修改过这些颜色。如果应用程序显式将某个颜色设为深色模式下临时使用的颜色值，LazDark 无法区分这两种情况。
- [菜单](../src/lazdarkmenus.pas)保留标准键盘导航及应用程序自己的绘制处理程序。LazDark 负责绘制标准菜单项、分隔线、勾选标记和子菜单箭头。
- [对话框](../src/lazdarkdialogpaint.pas)保留原生图标、回调及返回值。如果 LazDark 无法读取任务对话框的标签或主题信息，则回退到 Windows 自身的绘制方式。现代文件和文件夹对话框的外观由 Windows 负责。

## 限制

请使用标准 Win32 控件集。LazDark 必须在 LCL 初始化之前加载，并且要早于所有 LCL 定时器的启动。其他控件集替换方案可能与 LazDark 冲突。

支持 Windows 10（1809 版及以上）和 Windows 11。[原生主题支持](../src/lazdarknative.pas)取决于 Windows 内部版本和视觉样式。不受支持的系统及高对比度模式使用标准 LCL 外观。

自定义控件、自绘单元格、图标、Shell 扩展和第三方 IDE 面板可能需要自行设置深色配色。字体预览和色块保留其实际颜色。

[运行时单元](../src/lazdark.pas)在 LCL 主线程上使用消息钩子检测弹出窗口和对话框。深色模式结束或应用程序退出时会移除该钩子。

## 构建演示程序

[编译运行时软件包](README.zh-CN.md#无需重新构建-ide-即可使用运行时-api)后，在仓库根目录运行以下命令。

```powershell
lazbuild --ws=win32 --build-mode=Native examples\showcase\showcase.lpi
lazbuild --ws=win32 --build-mode=Win32 examples\showcase\showcase.lpi
```

[演示程序](../examples/showcase/showcase.lpr)将 `LAZDARK_NATIVE` 和 `LAZDARK_WIN32` 映射到相应的渲染器偏好。构建后生成 `showcase-native.exe` 和 `showcase-win32.exe`。两种构建模式均支持 32 位和 64 位目标平台。

## 测试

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

- [componentcheck](../tests/componentcheck.lpr) 检查窗体加载、设计器隔离，以及 10,000 次属性更新过程中的 GUI 资源数量。
- [runtimecheck](../tests/runtimecheck.lpr) 检查 50 次模式切换过程中的绘制、句柄重建、焦点、选中状态、滚动和资源使用情况。退出代码 77 表示深色模式不可用或高对比度模式已启用。
- `--dialogs` 会打开组合框下拉列表、一个子菜单和一个信息对话框。请在可交互的桌面环境中运行。像素检查以 Windows 11 的标准图标和布局为前提。`mixed` 请求对标签页和输入控件以外的控件使用原生样式。

## 已测试的配置

0.1.0 开发版在 Windows 11 内部版本 26300 上通过了两项标准检查，使用 Lazarus 5.0RC1 和 FPC 3.2.2，目标平台为 i386-win32 和 x86_64-win64。较早的版本也曾在 Lazarus 4.0 上运行。

0.2.0 版也已在 Windows 10 上进行手动检查。

较早的 Windows 内部版本、混合 DPI 显示器、运行时高对比度切换、屏幕阅读器，以及完整的键盘导航和从右向左的导航仍需更广泛的测试。
