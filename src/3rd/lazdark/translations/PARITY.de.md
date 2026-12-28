[English](../PARITY.md) | **Deutsch**

# Darstellung und Kompatibilität

[Installation und Einrichtung](README.de.md#erste-schritte)

## Laufzeiteinstellungen

Rufen Sie `LazDark.Initialize(Mode, NativeControls, VisualOptions, Windows10Compatibility)` vor `Application.Initialize` auf. Die Standardwerte sind `dmSystem`, `DefaultNativeControls`, `WindowsOptions` und `True`.

| Aufruf | Zweck |
| --- | --- |
| `SetMode(dmSystem)` | Folgt Windows. Verwenden Sie `dmLight` oder `dmDark`, um die Systemeinstellung zu überschreiben. Die Renderer-Einstellungen bleiben wirksam. |
| `GetMode` | Liest den angeforderten Modus. |
| `IsDark` | Prüft, ob die dunkle Farbpalette aktiv ist. |
| `IsSupported` | Prüft, ob Windows die benötigten APIs und Stile bereitstellt. |
| `GetVisualOptions`, `SetVisualOptions` | Liest oder ersetzt die [Darstellungsoptionen](README.de.md#darstellungsoptionen). |
| `SetDarkFrame(dcRound)` | Legt die Fensterecken unter Windows 11 fest. Weitere Werte sind `dcSystem`, `dcSquare` und `dcRoundSmall`. |

`SetDarkFrame` nimmt außerdem die Farben des Rahmens, der Titelleiste und des Titeltexts in dieser Reihenfolge entgegen. Verwenden Sie an der Komponente `Corners`, `BorderColor`, `CaptionColor` und `TitleTextColor`. Belassen Sie die Farben bei `clDefault`, um die Windows-Standardfarben zu verwenden.

[TLazDark](../src/lazdarkcomponent.pas) wendet die Formulareinstellungen nach Abschluss des Ladevorgangs an. Wenn Sie die Komponente im Code erstellen, rufen Sie `Apply` auf, um ihre Standardwerte zu aktivieren. Das Freigeben der Komponente lässt die aktuellen Einstellungen bestehen. Die Komponente fügt weder Fenster noch Timer noch Idle-Callbacks hinzu.

## Native Steuerelemente

`NativeControls` akzeptiert beliebige Kombinationen von `ncButtons`, `ncInputs`, `ncHeaders`, `ncTabs`, `ncStatusBar`, `ncScrollBars` und `ncSpinButtons`. Windows übernimmt in allen Modi die Eingabe und den Bildlauf.

- Die [Designdienste](../src/lazdarktheme.pas) greifen auf Win32-Zeichnung zurück, wenn ein nativer dunkler Stil nicht verfügbar ist. Akzente und abgerundete Symbolleistenhervorhebungen ersetzen die native Zeichnung der betreffenden Bereiche.
- [Registerkarten](../src/lazdarkpaint.pas) verwenden eigene Zeichnung für vertikale Beschriftungen und die Linie der ausgewählten Registerkarte. Deaktivieren Sie diese Linie, um native horizontale Registerkarten zu ermöglichen.
- [Baumansichten, Listen und Tabellen](../src/lazdarkcontrols.pas) erhalten beim Beenden des Dunkelmodus ihre ursprünglichen Farben zurück, sofern die Anwendung diese nicht geändert hat. LazDark kann eine Farbe, die ausdrücklich auf den temporären dunklen Farbwert gesetzt wurde, nicht davon unterscheiden.
- [Menüs](../src/lazdarkmenus.pas) behalten die standardmäßige Tastaturnavigation und die Zeichenhandler der Anwendung bei. LazDark zeichnet Standardeinträge, Trennlinien, Häkchen und Untermenüpfeile.
- [Dialoge](../src/lazdarkdialogpaint.pas) behalten native Symbole, Callbacks und Rückgabewerte bei. Aufgabendialoge greifen auf die Windows-Zeichnung zurück, wenn LazDark die Beschriftungen oder das Design nicht lesen kann. Windows übernimmt das Aussehen moderner Datei- und Ordnerdialoge.

## Einschränkungen

Verwenden Sie das unveränderte Win32-Widgetset. LazDark muss vor der LCL-Initialisierung und vor dem Start jeglicher LCL-Timer geladen werden. Andere Widgetset-Ersatzlösungen können damit in Konflikt geraten.

Windows 10 (1809 und neuer) und Windows 11 werden unterstützt. Die [Unterstützung nativer Designs](../src/lazdarknative.pas) hängt vom Windows-Build und dem visuellen Stil ab. Nicht unterstützte Systeme und hoher Kontrast verwenden die standardmäßige LCL-Darstellung.

Benutzerdefinierte Steuerelemente, selbst gezeichnete Zellen, Symbole, Shell-Erweiterungen und IDE-Bereiche von Drittanbietern können eigene dunkle Farben benötigen. Schriftvorschauen und Farbfelder behalten ihre tatsächlichen Farben.

Die [Laufzeit-Unit](../src/lazdark.pas) verwendet einen Nachrichten-Hook im LCL-Hauptthread, um Popups und Dialoge zu erkennen. Sie entfernt den Hook, wenn der Dunkelmodus beendet oder die Anwendung geschlossen wird.

## Demoanwendung erstellen

Führen Sie nach dem [Kompilieren des Laufzeitpakets](README.de.md#laufzeit-api-ohne-neuerstellung-der-ide-verwenden) die folgenden Befehle im Stammverzeichnis des Repositorys aus.

```powershell
lazbuild --ws=win32 --build-mode=Native examples\showcase\showcase.lpi
lazbuild --ws=win32 --build-mode=Win32 examples\showcase\showcase.lpi
```

Die [Demoanwendung](../examples/showcase/showcase.lpr) ordnet `LAZDARK_NATIVE` und `LAZDARK_WIN32` den Renderer-Präferenzen zu. Die Builds erzeugen `showcase-native.exe` und `showcase-win32.exe`. Beide unterstützen 32- und 64-Bit-Zielplattformen.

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

- [componentcheck](../tests/componentcheck.lpr) prüft das Laden von Formularen, die Isolation des Designers und die Anzahl der GUI-Ressourcen über 10.000 Eigenschaftsänderungen hinweg.
- [runtimecheck](../tests/runtimecheck.lpr) prüft Zeichnung, Neuerstellung von Handles, Fokus, Auswahl, Bildlauf und Ressourcennutzung über 50 Moduswechsel hinweg. Der Exitcode 77 bedeutet, dass der Dunkelmodus nicht verfügbar war oder hoher Kontrast aktiv war.
- `--dialogs` öffnet Kombinationsfeldlisten, ein Untermenü und einen Informationsdialog. Führen Sie den Test auf einem interaktiven Desktop aus. Die Pixelprüfungen setzen das Standardsymbol und Standardlayout von Windows 11 voraus. `mixed` fordert native Stile außer für Registerkarten und Eingabesteuerelemente an.

## Getestete Konfigurationen

Der Entwicklungsbuild 0.1.0 bestand beide Standardprüfungen unter Windows 11 Build 26300 mit Lazarus 5.0RC1 und FPC 3.2.2 für die Zielplattformen i386-win32 und x86_64-win64. Frühere Builds liefen auch unter Lazarus 4.0.

Windows 10 wurde ebenfalls mit Version 0.2.0 manuell geprüft.

Ältere Windows-Builds, Bildschirme mit unterschiedlichen DPI-Werten, Änderungen des hohen Kontrasts zur Laufzeit, Screenreader sowie vollständige Tastatur- und Rechts-nach-links-Navigation müssen noch umfassender getestet werden.
