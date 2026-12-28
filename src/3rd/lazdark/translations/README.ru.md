[English](../README.md) | [简体中文](README.zh-CN.md) | **Русский** | [Français](README.fr.md) | [Deutsch](README.de.md)

# LazDark ![LazDark icon](../docs/TLazDark.png)
![Stars](https://img.shields.io/github/stars/senecovian/LazDark?style=flat-square&color=EAB308)
![Version](https://img.shields.io/badge/version-0.2.5-0078D4?style=flat-square)
![Language](https://img.shields.io/badge/language-Object%20Pascal-E67E22?style=flat-square)
![License](https://img.shields.io/badge/license-LGPL%202.1%2B%20with%20linking%20exception-388E3C?style=flat-square)

Собственный тёмный режим для IDE Lazarus и LCL-приложений под Windows, вдохновлённый дизайном Fluent.<br>
Добавьте тёмный режим в существующие приложения Lazarus без переработки форм и замены элементов управления.

![Демонстрационное приложение в Windows 11](../docs/showcase.png)

## Почему LazDark?

- **Нативные элементы управления Windows.** Ввод, фокус, прокрутка и навигация с клавиатуры по-прежнему обрабатываются Windows. LazDark меняет внешний вид элементов управления, а не заменяет их.

- **Тёмный режим во всём приложении.** Помимо обычных кнопок и полей ввода, поддерживаются меню, полосы прокрутки, раскрывающиеся списки комбинированных полей, деревья, таблицы, панели инструментов, диалоги сообщений и задач.

- **Переключение на лету.** Следуйте теме приложений Windows или переключайтесь между светлым и тёмным режимами во время работы приложения. Новые и повторно создаваемые элементы управления оформляются автоматически.

- **Управление отрисовкой.** Используйте нативные тёмные стили, совместимую отрисовку или их сочетание. В своих приложениях можно выбирать, для каких групп элементов управления применять нативные стили.

- **Один компонент или несколько строк Pascal.** Добавьте тёмный режим в существующий проект с помощью `TLazDark` или API времени выполнения. Если нужен только API, пересобирать IDE не требуется.

- **Windows 10 и 11.** Поддерживаются 32- и 64-разрядные LCL-приложения с набором виджетов Win32 и учитываются настройки высокой контрастности Windows.

#### Настройки внешнего вида IDE и ваших приложений независимы друг от друга.

## Начало работы

- Lazarus 4.0+ и Free Pascal 3.2.2+
- Windows 10 версии 1809 или новее либо Windows 11
- Набор виджетов LCL **Win32**

Храните каталог исходного кода там, где Lazarus сможет его найти. Для приложений включите **Common Controls v6** в манифесте проекта.

---

### Установка пакета IDE

1. В меню **Package > Open Package File (.lpk)** откройте [lazdarkruntime.lpk](../lazdarkruntime.lpk) и нажмите **Compile**.
2. Откройте [design/lazdarkdsgn.lpk](../design/lazdarkdsgn.lpk) и выберите **Use > Install**. Дождитесь пересборки и перезапуска Lazarus.
3. Откройте **Tools > Options > Environment > LazDark**, выберите **System**, **Light** или **Dark** и нажмите **Apply**.

### Добавление тёмного режима в приложение

После установки пакета IDE поместите один компонент **TLazDark** с палитры **LazDark** на главную форму или в первый автоматически создаваемый модуль данных. Если появится запрос, подтвердите добавление зависимости **LazDarkRuntime**.

Задайте **Mode**, **Renderer** и **VisualOptions** в инспекторе объектов (Object Inspector). Один компонент управляет оформлением всего приложения.

---

### Использование API без пересборки IDE

Скомпилируйте [lazdarkruntime.lpk](../lazdarkruntime.lpk) и добавьте **LazDarkRuntime** в список требуемых пакетов в инспекторе проекта (Project Inspector). В файле `.lpr` поместите `LazDark` сразу после `Interfaces` и выполните инициализацию до `Application.Initialize`.

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem); // Вместо dmSystem можно использовать dmDark или dmLight
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

Для переключения режима во время работы приложения вызовите одну из следующих процедур в основном потоке LCL:

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```
Подробнее см. в [документации](DOCUMENTATION.ru.md).

## Способы отрисовки

| Режим отрисовки | Поведение |
| --- | --- |
| Default | Предпочитает нативные тёмные стили, со своей отрисовкой стрелок счётчиков и акцентом на вкладках. |
| Native | Запрашивает нативные тёмные стили для всех поддерживаемых групп элементов управления. |
| Win32 | Использует совместимую отрисовку и более старые стили Windows. |

Нативные тёмные стили различаются в зависимости от версии Windows. Если они недоступны, LazDark переходит на совместимую отрисовку.

В приложениях можно сочетать способы отрисовки для разных групп элементов управления. Например, предпочитать нативные стили для всех групп, кроме вкладок и полей ввода:

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs]);
```

## Визуальные параметры

Настраивайте акценты вкладок и полей ввода, подсветку панелей инструментов, фаски, отметки флажков, цвета меню и строки состояния. В Windows 11 через API или компонент также можно задавать форму углов окна, цвет рамки и заголовка.

![Настройки LazDark в Lazarus](../docs/lazdark-options.png)

Все настройки приведены в [справочнике визуальных параметров](DOCUMENTATION.ru.md#визуальные-параметры).

## Цвета редактора

Соответствующую [цветовую схему Object Pascal](../editor/LazDark.xml) можно установить и без пакета IDE.

1. Запустите [editor/install.bat](../editor/install.bat). Скрипт копирует схему в `%LOCALAPPDATA%\lazarus\userschemes`, заменяя предыдущую копию.
2. Перезапустите Lazarus и откройте **Tools > Options > Editor > Display > Colors**.
3. Выберите **ObjectPascal**, затем **LazDark** и нажмите **Apply**.

Если используется собственный каталог конфигурации Lazarus, см. [инструкции по установке цветовой схемы](DOCUMENTATION.ru.md#цветовая-схема-редактора).

## Документация и состояние проекта

- [Документация](DOCUMENTATION.ru.md) — установка, API Pascal, свойства компонента, способы отрисовки и поддерживаемые элементы управления.
- [Отрисовка и совместимость](PARITY.ru.md) — поддерживаемые конфигурации, ограничения и регрессионные тесты.
- [Журнал изменений](../CHANGELOG.md) — история версий.

> [!NOTE]
> LazDark активно развивается. Элементы управления с собственной отрисовкой, сторонние панели IDE и некоторые визуальные стили Windows могут потребовать дополнительной доработки.

## Благодарности

Особая благодарность [zamtmn](https://github.com/zamtmn), автору [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle), и участникам проекта. Их работа над тёмным режимом для Lazarus вдохновила меня на создание LazDark.

## Лицензия

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[LGPL 2.1 или более поздняя версия с исключением для компоновки](../LICENSE) · [Уведомления о сторонних проектах](../THIRD-PARTY-NOTICES.md)
