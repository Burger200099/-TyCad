[English](../README.md) | [简体中文](README.zh-CN.md) | [Русский](README.ru.md) | [Français](README.fr.md) | **Deutsch**

# LazDark ![LazDark icon](../docs/TLazDark.png)
![Stars](https://img.shields.io/github/stars/senecovian/LazDark?style=flat-square&color=EAB308)
![Version](https://img.shields.io/badge/version-0.2.5-0078D4?style=flat-square)
![Language](https://img.shields.io/badge/language-Object%20Pascal-E67E22?style=flat-square)
![License](https://img.shields.io/badge/license-LGPL%202.1%2B%20with%20linking%20exception-388E3C?style=flat-square)

Nativer Dunkelmodus für die Lazarus-IDE und LCL-Anwendungen unter Windows, inspiriert vom Fluent Design.<br>
Ergänzen Sie Ihre bestehenden Lazarus-Anwendungen um einen Dunkelmodus, ohne Formulare neu zu gestalten oder Steuerelemente zu ersetzen.

![Die Demoanwendung unter Windows 11](../docs/showcase.png)

## Warum LazDark?

- **Native Windows-Steuerelemente.** Windows übernimmt weiterhin Eingabe, Fokus, Bildlauf und Tastaturnavigation. LazDark ändert das Aussehen der Steuerelemente, statt sie zu ersetzen.

- **Dunkelmodus in der gesamten Anwendung.** Neben gewöhnlichen Schaltflächen und Textfeldern werden auch Menüs, Bildlaufleisten, Dropdown-Listen von Kombinationsfeldern, Baumansichten, Tabellen, Symbolleisten, Meldungsdialoge und Aufgabendialoge unterstützt.

- **Umschalten zur Laufzeit.** Folgen Sie dem Windows-App-Design oder wechseln Sie während der Ausführung zwischen hellem und dunklem Modus. Neu erstellte und erneut erzeugte Steuerelemente werden automatisch angepasst.

- **Kontrolle über die Darstellung.** Verwenden Sie native dunkle Stile, kompatible Zeichnung oder eine Mischung aus beidem. Legen Sie in Ihren Anwendungen fest, welche Steuerelementgruppen native Stile verwenden.

- **Eine Komponente oder wenige Zeilen Pascal.** Fügen Sie einem bestehenden Projekt mit `TLazDark` oder der Laufzeit-API einen Dunkelmodus hinzu. Wenn Sie nur die API verwenden, muss die IDE nicht neu erstellt werden.

- **Windows 10 und 11.** Unterstützt 32- und 64-Bit-LCL-Anwendungen mit Win32-Widgetset und berücksichtigt die Windows-Einstellungen für hohen Kontrast.

#### Die IDE und Ihre Anwendungen verfügen über unabhängige Darstellungseinstellungen.

## Erste Schritte

- Lazarus 4.0+ und Free Pascal 3.2.2+
- Windows 10 Version 1809 oder neuer beziehungsweise Windows 11
- LCL-Widgetset **Win32**

Bewahren Sie den Quellcodeordner an einem Ort auf, an dem Lazarus ihn finden kann. Aktivieren Sie für Anwendungen **Common Controls v6** im Projektmanifest.

---

### IDE-Paket installieren

1. Öffnen Sie unter **Package > Open Package File (.lpk)** die Datei [lazdarkruntime.lpk](../lazdarkruntime.lpk) und klicken Sie auf **Compile**.
2. Öffnen Sie [design/lazdarkdsgn.lpk](../design/lazdarkdsgn.lpk) und wählen Sie **Use > Install**. Lassen Sie Lazarus neu erstellen und neu starten.
3. Öffnen Sie **Tools > Options > Environment > LazDark**, wählen Sie **System**, **Light** oder **Dark** und klicken Sie auf **Apply**.

### Dunkelmodus zu einer Anwendung hinzufügen

Platzieren Sie nach der Installation des IDE-Pakets eine **TLazDark**-Komponente aus der Palette **LazDark** auf dem Hauptformular oder dem ersten automatisch erstellten Datenmodul. Bestätigen Sie bei Bedarf die Abhängigkeit von **LazDarkRuntime**.

Stellen Sie **Mode**, **Renderer** und **VisualOptions** im Objektinspektor (Object Inspector) ein. Eine Komponente steuert das Aussehen der gesamten Anwendung.

---

### Laufzeit-API ohne Neuerstellung der IDE verwenden

Kompilieren Sie [lazdarkruntime.lpk](../lazdarkruntime.lpk) und fügen Sie **LazDarkRuntime** im Projektinspektor (Project Inspector) zu den erforderlichen Paketen hinzu. Platzieren Sie in Ihrer `.lpr`-Datei `LazDark` unmittelbar nach `Interfaces` und initialisieren Sie es vor `Application.Initialize`.

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem); // Statt dmSystem können Sie auch dmDark oder dmLight verwenden
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

Um den Modus zur Laufzeit zu wechseln, rufen Sie eine der folgenden Prozeduren im LCL-Hauptthread auf:

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```
Weitere Informationen finden Sie in der [Dokumentation](DOCUMENTATION.de.md).

## Renderer

| Renderer | Verhalten |
| --- | --- |
| Default | Bevorzugt native dunkle Stile, mit eigens gezeichneten Pfeilen für Spin-Schaltflächen und hervorgehobenen Registerkarten. |
| Native | Fordert native dunkle Stile für alle unterstützten Steuerelementgruppen an. |
| Win32 | Verwendet kompatible Zeichnung und ältere Windows-Stile. |

Native dunkle Stile unterscheiden sich je nach Windows-Version. Sind sie nicht verfügbar, greift LazDark auf kompatible Zeichnung zurück.

In Anwendungen können Sie die Renderer je nach Steuerelementgruppe kombinieren. Bevorzugen Sie beispielsweise native Stile außer bei Registerkarten und Eingabefeldern:

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs]);
```

## Darstellungsoptionen

Passen Sie Akzentlinien von Registerkarten und Eingabefeldern, Hervorhebungen in Symbolleisten, abgeschrägte Rahmen, Häkchen sowie Menü- und Statusleistenfarben an. Unter Windows 11 können Sie über die Laufzeit-API oder die Komponente auch Fensterecken, Rahmenfarben und Titelleistenfarben einstellen.

![LazDark-Einstellungen in Lazarus](../docs/lazdark-options.png)

Eine vollständige Übersicht finden Sie in der [Referenz der Darstellungsoptionen](DOCUMENTATION.de.md#darstellungsoptionen).

## Editorfarben

Das passende [Object-Pascal-Farbschema](../editor/LazDark.xml) lässt sich auch ohne IDE-Paket installieren.

1. Führen Sie [editor/install.bat](../editor/install.bat) aus. Das Skript kopiert das Schema nach `%LOCALAPPDATA%\lazarus\userschemes` und ersetzt eine eventuell vorhandene Kopie.
2. Starten Sie Lazarus neu und öffnen Sie **Tools > Options > Editor > Display > Colors**.
3. Wählen Sie **ObjectPascal**, anschließend **LazDark**, und klicken Sie auf **Apply**.

Bei einem benutzerdefinierten Lazarus-Konfigurationsverzeichnis beachten Sie die [Anleitung zum Editorfarbschema](DOCUMENTATION.de.md#editorfarbschema).

## Dokumentation und Projektstatus

- [Dokumentation](DOCUMENTATION.de.md) – Installation, Pascal-API, Komponenteneigenschaften, Renderer und unterstützte Steuerelemente.
- [Darstellung und Kompatibilität](PARITY.de.md) – unterstützte Konfigurationen, Einschränkungen und Regressionstests.
- [Änderungsprotokoll](../CHANGELOG.md) – Versionsverlauf.

> [!NOTE]
> LazDark wird aktiv weiterentwickelt. Selbst gezeichnete Steuerelemente, IDE-Bereiche von Drittanbietern und einige visuelle Windows-Stile können noch Nacharbeiten erfordern.

## Danksagung

Besonderer Dank gilt [zamtmn](https://github.com/zamtmn), dem Entwickler von [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle), und allen Mitwirkenden. Ihre Arbeit am Dunkelmodus für Lazarus hat mich zur Entwicklung von LazDark inspiriert.

## Lizenz

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[LGPL 2.1 oder neuer mit Linking-Ausnahme](../LICENSE) · [Hinweise zu Drittprojekten](../THIRD-PARTY-NOTICES.md)
