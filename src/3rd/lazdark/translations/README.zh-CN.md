[English](../README.md) | **简体中文** | [Русский](README.ru.md) | [Français](README.fr.md) | [Deutsch](README.de.md)

# LazDark ![LazDark icon](../docs/TLazDark.png)
![Stars](https://img.shields.io/github/stars/senecovian/LazDark?style=flat-square&color=EAB308)
![Version](https://img.shields.io/badge/version-0.2.5-0078D4?style=flat-square)
![Language](https://img.shields.io/badge/language-Object%20Pascal-E67E22?style=flat-square)
![License](https://img.shields.io/badge/license-LGPL%202.1%2B%20with%20linking%20exception-388E3C?style=flat-square)

受 Fluent 设计启发，为 Windows 上的 Lazarus IDE 和 LCL 应用程序提供原生深色模式。<br>
无需重新设计窗体或替换控件，即可为现有的 Lazarus 应用程序添加深色模式。

![在 Windows 11 上运行的演示程序](../docs/showcase.png)

## 为什么选择 LazDark？

- **原生 Windows 控件。** 输入、焦点、滚动和键盘导航仍由 Windows 负责。LazDark 只改变控件的外观，不替换控件本身。

- **覆盖整个应用程序的深色模式。** 除普通按钮和文本输入框外，还支持菜单、滚动条、组合框下拉列表、树形视图、网格、工具栏、消息对话框和任务对话框。

- **运行时切换。** 可以跟随 Windows 应用主题，也可以在应用程序运行期间切换浅色和深色模式。新建的控件以及重新创建的控件会自动应用相应样式。

- **灵活控制渲染方式。** 可以使用原生深色样式、兼容绘制方式，或将两者结合使用。在自己的应用程序中，可以按控件类别选择是否使用原生样式。

- **一个组件或几行 Pascal 代码。** 使用 `TLazDark` 组件或运行时 API，即可为现有项目添加深色模式。仅使用 API 时，无需重新构建 IDE。

- **支持 Windows 10 和 11。** 支持使用 Win32 LCL 控件集的 32 位和 64 位应用程序，并遵循 Windows 高对比度设置。

#### IDE 与应用程序的外观设置相互独立。

## 快速入门

- Lazarus 4.0+ 和 Free Pascal 3.2.2+
- Windows 10 1809 版或更高版本，或 Windows 11
- LCL **Win32** 控件集（widgetset）

请将源代码目录保存在 Lazarus 能够找到的位置。对于应用程序，请在项目的清单（manifest）中启用 **Common Controls v6**。

---

### 安装 IDE 软件包

1. 在 **Package > Open Package File (.lpk)** 中打开 [lazdarkruntime.lpk](../lazdarkruntime.lpk)，然后单击 **Compile**。
2. 打开 [design/lazdarkdsgn.lpk](../design/lazdarkdsgn.lpk)，选择 **Use > Install**，等待 Lazarus 重新构建并重启。
3. 打开 **Tools > Options > Environment > LazDark**，选择 **System**（跟随系统）、**Light**（浅色）或 **Dark**（深色），然后单击 **Apply**。

### 为应用程序添加深色模式

安装 IDE 软件包后，从 **LazDark** 组件面板中将一个 **TLazDark** 组件放到主窗体或第一个自动创建的数据模块上。如果出现提示，请接受 **LazDarkRuntime** 依赖项。

在对象查看器（Object Inspector）中设置 **Mode**、**Renderer** 和 **VisualOptions**。一个组件即可控制整个应用程序的外观。

---

### 无需重新构建 IDE 即可使用运行时 API

编译 [lazdarkruntime.lpk](../lazdarkruntime.lpk)，在项目查看器（Project Inspector）中将 **LazDarkRuntime** 添加到项目所需的软件包列表。在 `.lpr` 文件中，将 `LazDark` 紧接在 `Interfaces` 之后，并在 `Application.Initialize` 之前完成初始化。

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem); // 也可以用 dmDark 或 dmLight 替代 dmSystem
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

如需在运行时切换模式，请在 LCL 主线程中调用以下任一方法：

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```
更多信息请参阅[文档](DOCUMENTATION.zh-CN.md)。

## 渲染器

| 渲染器 | 行为 |
| --- | --- |
| Default | 优先使用原生深色样式，微调按钮箭头采用自定义绘制，标签页带有强调线。 |
| Native | 对所有受支持的控件类别请求使用原生深色样式。 |
| Win32 | 使用兼容绘制方式和较旧的 Windows 样式。 |

原生深色样式因 Windows 版本而异。无法使用原生样式时，LazDark 会回退到兼容绘制方式。

在应用程序中，可以按控件类别混合使用不同的渲染方式。例如，除标签页和输入控件外，其他控件均优先使用原生样式：

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs]);
```

## 外观选项

可以自定义标签页和编辑框的强调效果、工具栏高亮、斜面边框、复选框勾选标记，以及菜单和状态栏的颜色。在 Windows 11 上，还可以通过运行时 API 或组件设置窗体边角、边框颜色和标题栏颜色。

![Lazarus 中的 LazDark 设置](../docs/lazdark-options.png)

完整设置请参阅[外观选项参考](DOCUMENTATION.zh-CN.md#外观选项)。

## 编辑器配色

配套的 [Object Pascal 配色方案](../editor/LazDark.xml)也可以在不安装 IDE 软件包的情况下单独安装。

1. 运行 [editor/install.bat](../editor/install.bat)。脚本会将配色方案复制到 `%LOCALAPPDATA%\lazarus\userschemes`，并覆盖之前安装的同名文件。
2. 重启 Lazarus，打开 **Tools > Options > Editor > Display > Colors**。
3. 选择 **ObjectPascal**，将配色方案设为 **LazDark**，然后单击 **Apply**。

如果使用自定义的 Lazarus 配置目录，请参阅[编辑器配色方案安装说明](DOCUMENTATION.zh-CN.md#编辑器配色方案)。

## 文档与项目状态

- [文档](DOCUMENTATION.zh-CN.md) - 安装方法、Pascal API、组件属性、渲染器和控件支持范围。
- [渲染与兼容性](PARITY.zh-CN.md) - 已支持的配置、限制和回归测试。
- [更新日志](../CHANGELOG.md) - 版本历史。

> [!NOTE]
> LazDark 仍在积极开发中。自定义绘制的控件、第三方 IDE 面板以及部分 Windows 视觉样式可能仍需进一步完善。

## 致谢

特别感谢 [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle) 的作者 [zamtmn](https://github.com/zamtmn) 及其贡献者。他们为 Lazarus 实现深色模式所做的工作，启发了我开发 LazDark。

## 许可证

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[LGPL 2.1 或更高版本（附链接例外条款）](../LICENSE) · [第三方声明](../THIRD-PARTY-NOTICES.md)
