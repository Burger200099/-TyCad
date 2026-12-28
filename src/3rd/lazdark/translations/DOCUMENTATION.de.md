[English](../DOCUMENTATION.md) | **Deutsch**

# LazDark-Dokumentation

Version 0.2.0

- [Installation](#installation)
- [Pascal-API](#pascal-api)
- [TLazDark-Komponente](#tlazdark-komponente)
- [Renderer](#renderer)
- [Darstellungsoptionen](#darstellungsoptionen)
- [Fensterrahmen](#fensterrahmen)
- [IDE-Einstellungen](#ide-einstellungen)
- [Unterstützte Steuerelemente](#unterstützte-steuerelemente)
- [Beispiele](#beispiele)
- [Quellcodestruktur](#quellcodestruktur)

## Installation

Erforderlich sind Lazarus 4.0 oder neuer, FPC 3.2.2 oder neuer sowie für die dunkle Darstellung Windows 10 (1809+) oder Windows 11. Sowohl 32- als auch 64-Bit-Anwendungen verwenden das LCL-Widgetset Win32.

| Paket | Zweck |
| --- | --- |
| [LazDarkRuntime](../lazdarkruntime.lpk) | Dunkelmodus für Anwendungen und Pascal-API. |
| [LazDarkDsgn](../design/lazdarkdsgn.lpk) | Dunkelmodus der IDE und TLazDark-Komponentenpalette. |

Bewahren Sie den Quellcodeordner der Pakete an einem festen Ort auf. Aktivieren Sie Common Controls v6 im Projektmanifest der Anwendung.

### Komponente verwenden

1. Kompilieren Sie `lazdarkruntime.lpk`.
2. Installieren Sie `design/lazdarkdsgn.lpk` und erstellen Sie Lazarus neu.
3. Platzieren Sie eine `TLazDark`-Komponente auf dem Hauptformular oder dem ersten automatisch erstellten Datenmodul.
4. Stellen Sie die Eigenschaften im Objektinspektor ein. Belassen Sie `Interfaces` an erster Stelle unter den LCL-Units des Projekts.

### Pascal verwenden

Kompilieren Sie das Laufzeitpaket und fügen Sie LazDarkRuntime zu den erforderlichen Paketen des Projekts hinzu. Die IDE muss nicht neu erstellt werden.

In der Projektdatei (.lpr):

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

Laden Sie LazDark unmittelbar nach Interfaces und initialisieren Sie es vor Application.Initialize. Verwenden Sie die tatsächlichen Namen der Unit, der Formularklasse und der Formularvariablen Ihres Projekts.

Bei anderen Widgetsets als Win32 stehen die Pakete und die API ohne LazDark-Darstellung zur Verfügung. Das übliche Aussehen des Widgetsets bleibt unverändert.

## Pascal-API

Unit: [LazDark](../src/lazdark.pas).

### Initialize

```pascal
procedure Initialize(
  Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions;
  Windows10Compatibility: Boolean = True);
```

Legt den Modus der Anwendung, Renderer-Präferenzen und Darstellungsoptionen fest. Rufen Sie die Prozedur beim Start vor Application.Initialize auf. Ein erneuter Aufruf zur Laufzeit ersetzt diese Einstellungen und aktualisiert vorhandene Fenster nach Bedarf.

| Parameter | Bedeutung |
| --- | --- |
| Mode | Systemabhängiges, helles oder dunkles Aussehen. |
| NativeControls | Steuerelementgruppen, für die native dunkle Stile bevorzugt werden. |
| Options | Zu aktivierende Darstellungsoptionen. |
| Windows10Compatibility | Aktiviert die dunkle Darstellung unter Windows 10. Standardmäßig True; ohne Auswirkung auf Windows 11. |

### Modi

```pascal
TDarkMode = (dmSystem, dmLight, dmDark);
```

| Wert | Verhalten |
| --- | --- |
| dmSystem | Folgt dem Windows-App-Design, auch bei Änderungen zur Laufzeit. |
| dmLight | Verwendet das standardmäßige helle Aussehen. |
| dmDark | Fordert unabhängig vom Windows-App-Design den Dunkelmodus an. |

Hoher Kontrast und nicht verfügbare visuelle Stile haben Vorrang vor dem angeforderten Modus.

### Funktionen zur Darstellungssteuerung

| API | Beschreibung |
| --- | --- |
| `procedure SetMode(Mode: TDarkMode)` | Ändert den Modus, ohne Renderer- oder Darstellungspräferenzen zu ersetzen. |
| `function GetMode: TDarkMode` | Gibt den angeforderten Modus zurück. |
| `function IsDark: Boolean` | Gibt True zurück, wenn die dunkle Darstellung aktiv ist. |
| `function IsSupported: Boolean` | Prüft, ob das LazDark-Widgetset, die erforderliche native Unterstützung und die visuellen Windows-Stile verfügbar sind. |
| `procedure SetVisualOptions(Options: TDarkOptions)` | Ersetzt die Menge der Darstellungsoptionen und behält Modus sowie Renderer-Präferenzen bei. |
| `function GetVisualOptions: TDarkOptions` | Gibt die aktuelle Menge der Darstellungsoptionen zurück. |
| `procedure SetTealInspectorText(Value: Boolean)` | Aktiviert oder deaktiviert den Ersatz von dunkelrotem Text durch helltürkisen Text in den Tabellen des dunklen Objektinspektors. |

`GetMode` und `IsDark` sind nicht dasselbe: dmDark kann angefordert sein, obwohl die dunkle Darstellung nicht verfügbar ist.

Rufen Sie Prozeduren, die das Aussehen ändern, im LCL-Hauptthread auf. Unter Win32 lösen Aufrufe, die das LazDark-Widgetset benötigen, EInvalidOperation aus, wenn sie aus einem anderen Thread erfolgen oder das Widgetset nicht installiert wurde.

## TLazDark-Komponente

Unit: [LazDarkComponent](../src/lazdarkcomponent.pas).

`TLazDark` ist eine nichtvisuelle Komponente. Ihre Eigenschaften gelten für die gesamte Anwendung, nicht nur für das Formular, dem sie gehört.

| Eigenschaft | Typ | Standardwert | Beschreibung |
| --- | --- | --- | --- |
| Mode | TDarkMode | dmSystem | Darstellungsmodus. |
| Renderer | TDarkRenderer | drDefault | Renderer-Präferenz. |
| NativeControls | TNativeControls | DefaultNativeControls | Native Steuerelementgruppen; wird verwendet, wenn Renderer den Wert drCustom hat. |
| VisualOptions | TDarkOptions | WindowsOptions | Aktivierte Darstellungsoptionen. |
| TealInspectorText | Boolean | True | Helltürkiser Text in den Tabellen des dunklen Objektinspektors. |
| Windows10Compatibility | Boolean | True | Aktiviert die dunkle Darstellung unter Windows 10. |
| Corners | TDarkCorners | dcSystem | Bevorzugte Form der Fensterecken unter Windows 11. |
| BorderColor | TColor | clDefault | Farbe des Fensterrahmens. |
| CaptionColor | TColor | clDefault | Hintergrundfarbe der Titelleiste. |
| TitleTextColor | TColor | clDefault | Textfarbe der Titelleiste. |

Öffentliche Methoden:

| Methode | Beschreibung |
| --- | --- |
| `constructor Create(AOwner: TComponent)` | Erstellt die Komponente mit ihren Standardeinstellungen. |
| `procedure Apply` | Wendet Darstellungs- und Fensterrahmeneigenschaften an. |

Die Eigenschaften werden nach Abschluss des Formularladens und bei Änderungen zur Laufzeit angewendet. Änderungen im Formulardesigner wechseln nicht das IDE-Design.

Wenn Sie die Komponente in Pascal erstellen, rufen Sie Apply auf, um unveränderte Standardwerte zu aktivieren. Das Freigeben der Komponente macht das angewendete Design nicht rückgängig. Die erneute Zuweisung eines unveränderten Werts aktualisiert das Design nicht.

Verwenden Sie eine Komponente pro Anwendung. Direkte Aufrufe der Pascal-API aktualisieren die gespeicherten Komponenteneigenschaften nicht; eine spätere Änderung einer Eigenschaft kann die Einstellungen der Komponente erneut anwenden.

## Renderer

Die Renderer-Namen geben Präferenzen an. Sind die angeforderten nativen dunklen Stile nicht verfügbar, greift LazDark auf kompatible Windows-Stile oder eigene Zeichnung zurück.

```pascal
TDarkRenderer = (drDefault, drNative, drWin32, drCustom);
```

| Komponentenwert | Laufzeitkonstante | Verhalten |
| --- | --- | --- |
| drDefault | DefaultNativeControls | Bevorzugt native Stile außer bei Spin-Schaltflächen. |
| drNative | PreferNative | Bevorzugt native Stile für alle auswählbaren Gruppen. |
| drWin32 | PreferWin32 | Verwendet den Kompatibilitätsrenderer. |
| drCustom | Eine TNativeControls-Menge | Verwendet die ausgewählten Gruppen. |

Die IDE bietet Default, Native und Win32 an. Benutzerdefinierte Mengen stehen über die Laufzeit-API oder TLazDark zur Verfügung.

### Native Steuerelementgruppen

```pascal
TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs,
  ncStatusBar, ncScrollBars, ncSpinButtons);
TNativeControls = set of TNativeControl;
```

| Wert | Steuerelemente |
| --- | --- |
| ncButtons | Schaltflächen, Kontrollkästchen, Optionsfelder, Gruppenfelder und Symbolleisten. |
| ncInputs | Eingabefelder, Kombinationsfelder und Listenfelder. |
| ncHeaders | Kopfzeilen-Steuerelemente. |
| ncTabs | Registerkarten-Steuerelemente. |
| ncStatusBar | Statusleisten. |
| ncScrollBars | Bildlaufleisten. |
| ncSpinButtons | Aufwärts-/Abwärts- und Spin-Pfeile. |

```pascal
PreferWin32 = [];
PreferNative = [Low(TNativeControl)..High(TNativeControl)];
DefaultNativeControls = [ncButtons, ncInputs, ncHeaders,
  ncTabs, ncStatusBar, ncScrollBars];
```

Die Unit LazDarkComponent stellt außerdem folgende Funktion bereit:

```pascal
function RendererControls(Renderer: TDarkRenderer;
  Custom: TNativeControls): TNativeControls;
```

Gibt die entsprechende Menge nativer Steuerelementgruppen zurück. Custom wird nur bei drCustom verwendet.

Akzentlinien von Registerkarten und Eingabefeldern sowie abgerundete Hervorhebungen in Symbolleisten haben Vorrang vor der nativen Darstellung der jeweiligen Gruppen. Manche Steuerelemente, etwa vertikale Registerkarten, behalten unabhängig vom Renderer ihre spezielle Zeichnung bei.

## Darstellungsoptionen

```pascal
TDarkOptions = set of TDarkOption;
```

| TDarkOption-Wert | Wirkung |
| --- | --- |
| doTabAccent | Zeichnet eine Linie entlang der ausgewählten Registerkarte. |
| doEditAccent | Unterstreicht bearbeitbare Eingabefelder, die den Fokus haben. |
| doRoundedTools | Rundet die Hervorhebungen von Symbolleistenschaltflächen beim Überfahren und Drücken ab. |
| doFlatBevels | Verwendet flache statt erhabener oder vertiefter Rahmen. |
| doOriginalColors | Verwendet die ursprüngliche LazDark-Farbpalette. |
| doHideMenuDivider | Blendet die Linie unter dem Hauptmenü aus. |
| doMatchMenuBar | Verwendet die Farbe der Statusleiste (#2C2C2C) für die Hauptmenüleiste. |
| doNoStatusBarFill | Verwendet den Hintergrund des übergeordneten Steuerelements für die Statusleiste und den Größenänderungsgriff. |
| doBoldCheckBoxMark | Verwendet kräftigere Häkchen bei den Darstellungsverfahren für Kontrollkästchen, die dies unterstützen. |

Voreinstellungen:

```pascal
WindowsOptions = [doTabAccent, doHideMenuDivider];
ClassicOptions = [doTabAccent, doEditAccent, doRoundedTools,
  doFlatBevels, doOriginalColors];
```

WindowsOptions ist die Standardeinstellung. Eine leere Menge deaktiviert alle optionalen visuellen Effekte, nicht den Dunkelmodus.

## Fensterrahmen

```pascal
TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

procedure SetDarkFrame(Corners: TDarkCorners;
  Border: TColor = clDefault;
  Caption: TColor = clDefault;
  Text: TColor = clDefault);
```

| Wert für Fensterecken | Bedeutung |
| --- | --- |
| dcSystem | Windows-Standardeinstellung. |
| dcSquare | Rechtwinklige Ecken. |
| dcRound | Abgerundete Ecken. |
| dcRoundSmall | Ecken mit kleinerem Rundungsradius. |

Die drei Farbparameter legen Rahmenfarbe, Titelleistenfarbe und Titeltextfarbe fest. Verwenden Sie TColor-Werte von Lazarus oder clDefault, um die Windows-Farbe wiederherzustellen.

Benutzerdefinierte Rahmenfarben und Eckeneinstellungen gelten für dunkle Fenster unter Windows 11. Der helle Modus stellt die Systemattribute wieder her. Windows 10 unterstützt weiterhin dunkle Titelleisten, ignoriert jedoch diese zusätzlichen Rahmeneinstellungen.

## IDE-Einstellungen

Öffnen Sie **Tools > Options > Environment > LazDark**.

Aussehen, Renderer und Darstellungsoptionen der IDE sind unabhängig von den Einstellungen der TLazDark-Komponente eines Projekts. Das Menü **Tools > LazDark** bietet den Wechsel von Modus und Renderer, den experimentellen Schalter für den hellen Formulareditor, Editorfarben und den Einstellungsdialog.

| IDE-Option | Standard | Beschreibung |
| --- | --- | --- |
| Use lighter grid dots in the form designer (Hellere Rasterpunkte im Formulardesigner) | Ein | Hellt die standardmäßig schwarzen Rasterpunkte im Dunkelmodus auf. |
| Light form editor (Experimental) (Heller Formulareditor, experimentell) | Aus | Verwendet im Formulareditor eine helle Darstellung, während die übrige IDE dunkel bleibt. Ändert die Darstellungseinstellungen des Projekts nicht. |
| Use light teal Object Inspector text (Helltürkiser Text im Objektinspektor) | Ein | Ersetzt dunkelroten Inspektortext im Dunkelmodus durch helltürkisen Text. |

IDE-Einstellungen werden in `lazdark.ini` im aktiven Lazarus-Konfigurationsverzeichnis gespeichert. Schließen Sie die IDE und benennen Sie die Datei um, um die Einstellungen zurückzusetzen.

Standardkonfiguration:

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

### Editorfarbschema

Das Farbschema für die Syntaxhervorhebung ist unabhängig vom IDE-Design. Führen Sie [editor/install.bat](../editor/install.bat) aus, starten Sie Lazarus neu und wählen Sie unter **Tools > Options > Editor > Display > Colors** LazDark für ObjectPascal aus.

Für ein benutzerdefiniertes Lazarus-Konfigurationsverzeichnis:

```bat
editor\install.bat "D:\Lazarus Config"
```

Das Skript ersetzt die vorhandene LazDark.xml im Verzeichnis userschemes.

## Unterstützte Steuerelemente

| Bereich | Darstellung |
| --- | --- |
| Formulare und grundlegende Steuerelemente | Titel, Rahmen, Panels, Beschriftungen, Schaltflächen, Eingabefelder, mehrzeilige Textfelder, Kombinationsfelder, Listenfelder, Kontrollkästchen und Optionsfelder. |
| Standard-Steuerelemente | Baumansichten, Listenansichten, Kopfzeilen, Tooltips, Fortschrittsanzeigen, Schieberegler, Registerkarten, Spin-Schaltflächen und Statusleisten. |
| LCL-Steuerelemente | Symbolleisten, SpeedButton- und BitBtn-Schaltflächen, Tabellen, Datum-/Uhrzeitauswahl, Formen und abgeschrägte Rahmen. |
| Bildlaufleisten | Native Designs, sofern verfügbar, mit kompatibler Zeichnung für nicht unterstützte Stile und die Ecken zwischen Bildlaufleisten. |
| Menüs | Hauptmenüs, Kontextmenüs, Trennlinien, Häkchen, Symbole und Untermenüpfeile. |
| Dialoge | Meldungs-, Aufgaben-, Schrift- und Farbdialoge. Moderne Datei- und Ordnerdialoge behalten das Windows-Design bei. |
| IDE | Objektinspektor, VirtualTreeView-Symbole, Komponentenpalette, Menüdesigner und Formulareditor. |

Beim Umschalten zur Laufzeit werden vorhandene Fenster, Systemfarbressourcen und Designdienste aktualisiert. Neu erstellte und erneut erzeugte LCL-Handles werden automatisch angepasst. Windows und LCL behalten die Kontrolle über Eingabe, Bildlauf und Dialogverhalten.

Explizite Farben, eigene Zeichnung, Steuerelemente von Drittanbietern und Bilder können eine gesonderte Behandlung des Dunkelmodus erfordern. Der Hintergrund von Fortschrittsanzeigen in Aufgabendialogen kann weiterhin hell sein. Die native Darstellung hängt vom Windows-Build und dem visuellen Stil ab.

## Beispiele

Die folgenden Ausschnitte setzen voraus, dass LazDark geladen und initialisiert wurde.

Zwischen Modi wechseln:

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```

Renderer zur Laufzeit ändern, ohne den angeforderten Modus oder die Darstellungsoptionen zu ändern:

```pascal
LazDark.Initialize(LazDark.GetMode, PreferNative,
  LazDark.GetVisualOptions);
```

Dabei wird der Standardwert des vierten Initialize-Parameters verwendet. Übergeben Sie Ihre bisherige Windows10Compatibility-Einstellung ausdrücklich, wenn sie davon abweicht.

Native Darstellung außer bei Eingabesteuerelementen und Registerkarten verwenden:

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncInputs, ncTabs]);
```

Kräftigere Häkchen aktivieren und die Akzentlinie der ausgewählten Registerkarte entfernen:

```pascal
LazDark.SetVisualOptions(
  (LazDark.GetVisualOptions + [doBoldCheckBoxMark]) - [doTabAccent]);
```

Eine dunkle Titelleistenfarbe und abgerundete Ecken unter Windows 11 einstellen:

```pascal
LazDark.SetDarkFrame(dcRound, clDefault, RGBToColor(32, 32, 32));
```

Fügen Sie Graphics zu uses hinzu, um die Farbkonstanten und RGBToColor zu verwenden.

## Quellcodestruktur

Anwendungen sollten die Units LazDark und LazDarkComponent verwenden. Die übrigen Units gehören zur internen Implementierung.

| Unit | Zweck |
| --- | --- |
| [LazDark](../src/lazdark.pas) | Öffentliche API, Widgetset-Ersatz, Farbpalette und Änderungen zur Laufzeit. |
| [LazDarkComponent](../src/lazdarkcomponent.pas) | TLazDark-Eigenschaften und Renderer-Auswahl. |
| [LazDarkNative](../src/lazdarknative.pas) | Windows-APIs, native Designauswahl und Abfangen von Bildlaufleisten. |
| [LazDarkControls](../src/lazdarkcontrols.pas) | Anbindung und Darstellung von Steuerelementen, Nachrichtenverarbeitung und Designerkontext. |
| [LazDarkTheme](../src/lazdarktheme.pas) | Systemfarben, Pinsel und Zeichnung von Designelementen. |
| [LazDarkPaint](../src/lazdarkpaint.pas) | Steuerelementspezifische Zeichnung und Anzeigemarkierungen. |
| [LazDarkEdges](../src/lazdarkedges.pas) | Bildlaufleisten und Rahmen des Nicht-Clientbereichs. |
| [LazDarkMenus](../src/lazdarkmenus.pas) | Aussehen von Haupt- und Kontextmenüs. |
| [LazDarkDialogs](../src/lazdarkdialogs.pas) | Erkennung und Darstellung nativer Dialoge. |
| [LazDarkDialogPaint](../src/lazdarkdialogpaint.pas) | Zeichnung von Aufgaben- und Schriftdialogen. |
| [LazDarkReg](../design/lazdarkreg.pas) | IDE-Registrierung, Optionen und Entwurfszeitintegration. |

Anleitungen zum Erstellen der Demo finden Sie in [PARITY.md](PARITY.de.md#demoanwendung-erstellen), die ersten Schritte in [README.md](README.de.md), Regressionstests und Kompatibilitätshinweise in [PARITY.md](PARITY.de.md) und den Versionsverlauf in [CHANGELOG.md](../CHANGELOG.md).
