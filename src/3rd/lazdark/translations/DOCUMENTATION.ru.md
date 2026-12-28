[English](../DOCUMENTATION.md) | **Русский**

# Документация LazDark

Версия 0.2.0

- [Установка](#установка)
- [API Pascal](#api-pascal)
- [Компонент TLazDark](#компонент-tlazdark)
- [Способы отрисовки](#способы-отрисовки)
- [Визуальные параметры](#визуальные-параметры)
- [Рамки окон](#рамки-окон)
- [Настройки IDE](#настройки-ide)
- [Поддерживаемые элементы управления](#поддерживаемые-элементы-управления)
- [Примеры](#примеры)
- [Структура исходного кода](#структура-исходного-кода)

## Установка

Требуются Lazarus 4.0 или новее, FPC 3.2.2 или новее, а для тёмной отрисовки — Windows 10 (1809+) либо Windows 11. В 32- и 64-разрядных приложениях используется набор виджетов LCL Win32.

| Пакет | Назначение |
| --- | --- |
| [LazDarkRuntime](../lazdarkruntime.lpk) | Тёмный режим приложений и API Pascal. |
| [LazDarkDsgn](../design/lazdarkdsgn.lpk) | Тёмный режим IDE и палитра компонента TLazDark. |

Храните исходные файлы пакетов в постоянном каталоге. В манифесте проекта приложения включите Common Controls v6.

### Использование компонента

1. Скомпилируйте `lazdarkruntime.lpk`.
2. Установите `design/lazdarkdsgn.lpk` и пересоберите Lazarus.
3. Поместите один `TLazDark` на главную форму или в первый автоматически создаваемый модуль данных.
4. Задайте свойства в инспекторе объектов. Оставьте `Interfaces` первым среди модулей LCL в проекте.

### Использование Pascal

Скомпилируйте пакет времени выполнения и добавьте LazDarkRuntime в список требуемых пакетов проекта. Пересборка IDE не нужна.

В файле проекта (.lpr):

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

Загружайте LazDark сразу после Interfaces и инициализируйте его до Application.Initialize. Используйте фактические имена модуля, класса формы и переменной формы из своего проекта.

Для наборов виджетов, отличных от Win32, пакеты и API доступны без отрисовки LazDark. Обычный внешний вид приложения не изменяется.

## API Pascal

Модуль: [LazDark](../src/lazdark.pas).

### Initialize

```pascal
procedure Initialize(
  Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions;
  Windows10Compatibility: Boolean = True);
```

Задаёт режим приложения, предпочтения отрисовки и визуальные параметры. При запуске вызывайте до Application.Initialize. Повторный вызов во время работы заменяет эти настройки и при необходимости обновляет существующие окна.

| Аргумент | Значение |
| --- | --- |
| Mode | Системный, светлый или тёмный режим. |
| NativeControls | Группы элементов управления, для которых предпочтительны нативные тёмные стили. |
| Options | Включаемые визуальные параметры. |
| Windows10Compatibility | Включает тёмную отрисовку в Windows 10. По умолчанию True; на Windows 11 не влияет. |

### Режимы

```pascal
TDarkMode = (dmSystem, dmLight, dmDark);
```

| Значение | Поведение |
| --- | --- |
| dmSystem | Следует теме приложений Windows, включая её изменения во время работы. |
| dmLight | Использует стандартное светлое оформление. |
| dmDark | Запрашивает тёмный режим независимо от темы приложений Windows. |

Высокая контрастность и недоступность визуальных стилей имеют приоритет над запрошенным режимом.

### Функции управления внешним видом

| API | Описание |
| --- | --- |
| `procedure SetMode(Mode: TDarkMode)` | Меняет режим, сохраняя настройки отрисовки и визуальные параметры. |
| `function GetMode: TDarkMode` | Возвращает запрошенный режим. |
| `function IsDark: Boolean` | Возвращает True, если тёмная отрисовка активна. |
| `function IsSupported: Boolean` | Проверяет доступность набора виджетов LazDark, необходимой нативной поддержки и визуальных стилей Windows. |
| `procedure SetVisualOptions(Options: TDarkOptions)` | Заменяет набор визуальных параметров, сохраняя режим и предпочтения отрисовки. |
| `function GetVisualOptions: TDarkOptions` | Возвращает текущий набор визуальных параметров. |
| `procedure SetTealInspectorText(Value: Boolean)` | Включает или отключает замену бордового текста на светло-бирюзовый в таблицах инспектора объектов в тёмном режиме. |

`GetMode` и `IsDark` — не одно и то же: режим dmDark может быть запрошен, даже если тёмная отрисовка недоступна.

Вызывайте процедуры изменения внешнего вида в основном потоке LCL. В Win32 вызовы, требующие набора виджетов LazDark, вызывают исключение EInvalidOperation при обращении из другого потока или если набор виджетов не установлен.

## Компонент TLazDark

Модуль: [LazDarkComponent](../src/lazdarkcomponent.pas).

`TLazDark` — невизуальный компонент. Его свойства действуют на всё приложение, а не только на форму-владельца.

| Свойство | Тип | По умолчанию | Описание |
| --- | --- | --- | --- |
| Mode | TDarkMode | dmSystem | Режим внешнего вида. |
| Renderer | TDarkRenderer | drDefault | Предпочтительный способ отрисовки. |
| NativeControls | TNativeControls | DefaultNativeControls | Группы нативных элементов управления; используются при Renderer = drCustom. |
| VisualOptions | TDarkOptions | WindowsOptions | Включённые визуальные параметры. |
| TealInspectorText | Boolean | True | Светло-бирюзовый текст в таблицах тёмного инспектора объектов. |
| Windows10Compatibility | Boolean | True | Включает тёмную отрисовку в Windows 10. |
| Corners | TDarkCorners | dcSystem | Предпочтительная форма углов окна в Windows 11. |
| BorderColor | TColor | clDefault | Цвет рамки окна. |
| CaptionColor | TColor | clDefault | Цвет фона заголовка окна. |
| TitleTextColor | TColor | clDefault | Цвет текста заголовка окна. |

Открытые методы:

| Метод | Описание |
| --- | --- |
| `constructor Create(AOwner: TComponent)` | Создаёт компонент с настройками по умолчанию. |
| `procedure Apply` | Применяет свойства оформления и рамки окна. |

Свойства применяются после завершения загрузки формы и при их изменении во время работы. Изменение свойств в дизайнере форм не переключает тему IDE.

При создании компонента из Pascal вызовите Apply, чтобы применить неизменённые значения по умолчанию. Освобождение компонента не отменяет применённую тему. Повторное присваивание того же значения не обновляет тему.

Используйте один компонент на приложение. Прямые вызовы API Pascal не обновляют сохранённые свойства компонента; последующее изменение его свойства может повторно применить настройки компонента.

## Способы отрисовки

Названия режимов обозначают предпочтительный способ отрисовки. Если запрошенные нативные тёмные стили недоступны, LazDark использует совместимые стили Windows или собственную отрисовку.

```pascal
TDarkRenderer = (drDefault, drNative, drWin32, drCustom);
```

| Значение компонента | Константа API | Поведение |
| --- | --- | --- |
| drDefault | DefaultNativeControls | Предпочитает нативные стили, кроме кнопок счётчиков. |
| drNative | PreferNative | Предпочитает нативные стили для всех выбираемых групп. |
| drWin32 | PreferWin32 | Использует совместимую отрисовку. |
| drCustom | Набор TNativeControls | Использует выбранные группы. |

В IDE доступны Default, Native и Win32. Произвольные наборы можно задать через API или TLazDark.

### Группы нативных элементов управления

```pascal
TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs,
  ncStatusBar, ncScrollBars, ncSpinButtons);
TNativeControls = set of TNativeControl;
```

| Значение | Элементы управления |
| --- | --- |
| ncButtons | Кнопки, флажки, переключатели, групповые рамки и панели инструментов. |
| ncInputs | Поля ввода, комбинированные поля и списки. |
| ncHeaders | Элементы управления заголовками. |
| ncTabs | Вкладки. |
| ncStatusBar | Строки состояния. |
| ncScrollBars | Полосы прокрутки. |
| ncSpinButtons | Кнопки увеличения и уменьшения значения, стрелки счётчиков. |

```pascal
PreferWin32 = [];
PreferNative = [Low(TNativeControl)..High(TNativeControl)];
DefaultNativeControls = [ncButtons, ncInputs, ncHeaders,
  ncTabs, ncStatusBar, ncScrollBars];
```

Модуль LazDarkComponent также предоставляет:

```pascal
function RendererControls(Renderer: TDarkRenderer;
  Custom: TNativeControls): TNativeControls;
```

Возвращает соответствующий набор нативных элементов управления. Custom используется только для drCustom.

Акценты вкладок и полей ввода, а также скруглённая подсветка панелей инструментов имеют приоритет над нативной отрисовкой соответствующих групп. Некоторые элементы, например вертикальные вкладки, сохраняют особую отрисовку независимо от выбранного режима.

## Визуальные параметры

```pascal
TDarkOptions = set of TDarkOption;
```

| Значение TDarkOption | Эффект |
| --- | --- |
| doTabAccent | Рисует линию вдоль выбранной вкладки. |
| doEditAccent | Подчёркивает редактируемые поля в фокусе. |
| doRoundedTools | Скругляет подсветку кнопок панели инструментов при наведении и нажатии. |
| doFlatBevels | Использует плоские фаски вместо выпуклого или утопленного оформления. |
| doOriginalColors | Использует исходную палитру LazDark. |
| doHideMenuDivider | Скрывает линию под главным меню. |
| doMatchMenuBar | Использует цвет строки состояния (#2C2C2C) для главного меню. |
| doNoStatusBarFill | Использует фон родительского элемента для строки состояния и маркера изменения размера. |
| doBoldCheckBoxMark | Использует более толстые отметки флажков там, где способ отрисовки это поддерживает. |

Предустановки:

```pascal
WindowsOptions = [doTabAccent, doHideMenuDivider];
ClassicOptions = [doTabAccent, doEditAccent, doRoundedTools,
  doFlatBevels, doOriginalColors];
```

WindowsOptions используется по умолчанию. Пустой набор отключает все дополнительные визуальные эффекты, но не тёмный режим.

## Рамки окон

```pascal
TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

procedure SetDarkFrame(Corners: TDarkCorners;
  Border: TColor = clDefault;
  Caption: TColor = clDefault;
  Text: TColor = clDefault);
```

| Значение Corners | Значение |
| --- | --- |
| dcSystem | Стандартное оформление Windows. |
| dcSquare | Прямые углы. |
| dcRound | Скруглённые углы. |
| dcRoundSmall | Углы с меньшим радиусом скругления. |

Три цветовых аргумента задают цвет рамки, заголовка и текста заголовка. Используйте значения TColor Lazarus или clDefault для восстановления системного цвета.

Пользовательские цвета рамки и параметры углов применяются к тёмным окнам в Windows 11. Светлый режим восстанавливает системные атрибуты. В Windows 10 тёмные заголовки окон поддерживаются, но дополнительные параметры рамки игнорируются.

## Настройки IDE

Откройте **Tools > Options > Environment > LazDark**.

Внешний вид, способ отрисовки и визуальные параметры IDE не зависят от настроек TLazDark в проекте. Меню **Tools > LazDark** позволяет переключать режимы и способы отрисовки, включать экспериментальный светлый редактор форм, настраивать цвета редактора и открывать диалог настроек.

| Параметр IDE | По умолчанию | Описание |
| --- | --- | --- |
| Use lighter grid dots in the form designer (Светлые точки сетки дизайнера форм) | Вкл. | Делает стандартные чёрные точки сетки светлее в тёмном режиме. |
| Light form editor (Experimental) (Светлый редактор форм, экспериментально) | Выкл. | Использует светлую отрисовку внутри редактора форм, оставляя остальную IDE тёмной. Не меняет оформление проекта. |
| Use light teal Object Inspector text (Светло-бирюзовый текст инспектора объектов) | Вкл. | Заменяет бордовый текст инспектора в тёмном режиме на светло-бирюзовый. |

Настройки IDE сохраняются в файле `lazdark.ini` в активном каталоге конфигурации Lazarus. Для сброса закройте IDE и переименуйте файл.

Конфигурация по умолчанию:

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

### Цветовая схема редактора

Схема подсветки синтаксиса не зависит от темы IDE. Запустите [editor/install.bat](../editor/install.bat), перезапустите Lazarus и выберите LazDark для ObjectPascal в **Tools > Options > Editor > Display > Colors**.

Для собственного каталога конфигурации Lazarus:

```bat
editor\install.bat "D:\Lazarus Config"
```

Скрипт заменяет существующий LazDark.xml в каталоге userschemes.

## Поддерживаемые элементы управления

| Группа | Отрисовка |
| --- | --- |
| Формы и основные элементы | Заголовки, рамки, панели, надписи, кнопки, поля ввода, многострочные поля, комбинированные поля, списки, флажки и переключатели. |
| Стандартные элементы | Деревья, списковые представления, заголовки, подсказки, индикаторы выполнения, ползунки, вкладки, счётчики и строки состояния. |
| Элементы LCL | Панели инструментов, кнопки SpeedButton и BitBtn, таблицы, поля выбора даты и времени, фигуры и фаски. |
| Полосы прокрутки | Нативные темы, если доступны; совместимая отрисовка неподдерживаемых стилей и углов между полосами. |
| Меню | Главное и контекстные меню, разделители, отметки, значки и стрелки подменю. |
| Диалоги | Диалоги сообщений, задач, выбора шрифта и цвета. Современные диалоги выбора файлов и папок сохраняют оформление Windows. |
| IDE | Инспектор объектов, значки VirtualTreeView, палитра компонентов, дизайнер меню и редактор форм. |

Переключение во время работы обновляет существующие окна, ресурсы системных цветов и службы тем. Новые и повторно создаваемые дескрипторы LCL оформляются автоматически. Ввод, прокрутка и поведение диалогов остаются под управлением Windows и LCL.

Явно заданные цвета, собственная отрисовка, сторонние элементы управления и изображения могут потребовать отдельной обработки тёмного режима. Дорожки индикаторов выполнения в диалогах задач могут оставаться светлыми. Нативная отрисовка зависит от сборки Windows и визуального стиля.

## Примеры

В этих примерах предполагается, что LazDark уже загружен и инициализирован.

Переключение режимов:

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```

Изменение способа отрисовки во время работы без изменения запрошенного режима или визуальных параметров:

```pascal
LazDark.Initialize(LazDark.GetMode, PreferNative,
  LazDark.GetVisualOptions);
```

Здесь используется значение четвёртого аргумента Initialize по умолчанию. Если текущая настройка Windows10Compatibility отличается, передайте её явно.

Нативная отрисовка для всех групп, кроме полей ввода и вкладок:

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncInputs, ncTabs]);
```

Включение жирных отметок флажков и отключение акцента выбранной вкладки:

```pascal
LazDark.SetVisualOptions(
  (LazDark.GetVisualOptions + [doBoldCheckBoxMark]) - [doTabAccent]);
```

Установка тёмного цвета заголовка и скруглённых углов в Windows 11:

```pascal
LazDark.SetDarkFrame(dcRound, clDefault, RGBToColor(32, 32, 32));
```

Добавьте Graphics в uses для доступа к цветовым константам и RGBToColor.

## Структура исходного кода

В приложениях следует использовать модули LazDark и LazDarkComponent. Остальные модули относятся к внутренней реализации.

| Модуль | Назначение |
| --- | --- |
| [LazDark](../src/lazdark.pas) | Публичный API, замена набора виджетов, палитра и изменения во время работы. |
| [LazDarkComponent](../src/lazdarkcomponent.pas) | Свойства TLazDark и выбор способа отрисовки. |
| [LazDarkNative](../src/lazdarknative.pas) | API Windows, выбор нативной темы и перехват полос прокрутки. |
| [LazDarkControls](../src/lazdarkcontrols.pas) | Подключение элементов управления, оформление, обработка сообщений и контекст дизайнера. |
| [LazDarkTheme](../src/lazdarktheme.pas) | Системные цвета, кисти и отрисовка тематических элементов. |
| [LazDarkPaint](../src/lazdarkpaint.pas) | Отрисовка отдельных типов элементов управления и индикаторов. |
| [LazDarkEdges](../src/lazdarkedges.pas) | Полосы прокрутки и рамки неклиентской области. |
| [LazDarkMenus](../src/lazdarkmenus.pas) | Оформление главного и контекстных меню. |
| [LazDarkDialogs](../src/lazdarkdialogs.pas) | Обнаружение и оформление нативных диалогов. |
| [LazDarkDialogPaint](../src/lazdarkdialogpaint.pas) | Отрисовка диалогов задач и выбора шрифта. |
| [LazDarkReg](../design/lazdarkreg.pas) | Регистрация в IDE, настройки и интеграция на этапе проектирования. |

Инструкции по сборке демонстрационного приложения см. в [PARITY.md](PARITY.ru.md#сборка-демонстрационного-приложения), начало работы — в [README.md](README.ru.md), регрессионные проверки и сведения о совместимости — в [PARITY.md](PARITY.ru.md), историю версий — в [CHANGELOG.md](../CHANGELOG.md).
