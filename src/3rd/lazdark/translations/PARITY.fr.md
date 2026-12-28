[English](../PARITY.md) | **Français**

# Rendu et compatibilité

[Installation et configuration](README.fr.md#prise-en-main)

## Paramètres d'exécution

Appelez `LazDark.Initialize(Mode, NativeControls, VisualOptions, Windows10Compatibility)` avant `Application.Initialize`. Les valeurs par défaut sont `dmSystem`, `DefaultNativeControls`, `WindowsOptions` et `True`.

| Appel | Rôle |
| --- | --- |
| `SetMode(dmSystem)` | Suit Windows. Utilisez `dmLight` ou `dmDark` pour imposer un autre mode. Les paramètres de rendu restent en vigueur. |
| `GetMode` | Lit le mode demandé. |
| `IsDark` | Vérifie si la palette sombre est active. |
| `IsSupported` | Vérifie si Windows fournit les API et les styles requis. |
| `GetVisualOptions`, `SetVisualOptions` | Lit ou remplace les [options visuelles](README.fr.md#options-visuelles). |
| `SetDarkFrame(dcRound)` | Définit les coins de fenêtre sous Windows 11. Autres valeurs : `dcSystem`, `dcSquare` et `dcRoundSmall`. |

`SetDarkFrame` accepte également les couleurs de bordure, de barre de titre et du texte du titre, dans cet ordre. Sur le composant, utilisez `Corners`, `BorderColor`, `CaptionColor` et `TitleTextColor`. Laissez les couleurs à `clDefault` pour utiliser les valeurs par défaut de Windows.

[TLazDark](../src/lazdarkcomponent.pas) applique les paramètres de la fiche à la fin de son chargement. Si vous créez le composant dans le code, appelez `Apply` pour activer ses valeurs par défaut. Le libérer laisse les paramètres actuels en place. Le composant n'ajoute ni fenêtre, ni minuterie, ni rappel d'inactivité.

## Contrôles natifs

`NativeControls` accepte toute combinaison de `ncButtons`, `ncInputs`, `ncHeaders`, `ncTabs`, `ncStatusBar`, `ncScrollBars` et `ncSpinButtons`. Windows gère la saisie et le défilement dans tous les modes.

- Les [services de thème](../src/lazdarktheme.pas) reviennent au dessin Win32 lorsqu'un style sombre natif est indisponible. Les accents et les surbrillances arrondies des barres d'outils remplacent le dessin natif des parties concernées.
- Les [onglets](../src/lazdarkpaint.pas) utilisent un dessin personnalisé pour les libellés verticaux et la ligne de l'onglet sélectionné. Désactivez cette ligne pour permettre le rendu natif des onglets horizontaux.
- Les [arbres, listes et grilles](../src/lazdarkcontrols.pas) retrouvent leurs couleurs d'origine à la désactivation du mode sombre, sauf si l'application les a modifiées. LazDark ne peut pas distinguer une couleur explicitement définie à la valeur sombre temporaire.
- Les [menus](../src/lazdarkmenus.pas) conservent la navigation standard au clavier et les gestionnaires de dessin de l'application. LazDark dessine les éléments standard, les séparateurs, les coches et les flèches de sous-menu.
- Les [boîtes de dialogue](../src/lazdarkdialogpaint.pas) conservent les icônes natives, les fonctions de rappel et les valeurs de retour. Les boîtes de tâches reviennent au dessin Windows si LazDark ne peut pas lire les libellés ou le thème. Windows gère l'apparence des boîtes modernes de sélection de fichiers et de dossiers.

## Limitations

Utilisez le widgetset Win32 standard. LazDark doit être chargé avant l'initialisation de la LCL et avant le démarrage de toute minuterie LCL. D'autres remplacements du widgetset peuvent entrer en conflit avec lui.

Windows 10 (1809 et ultérieur) et Windows 11 sont pris en charge. La [prise en charge des thèmes natifs](../src/lazdarknative.pas) dépend de la build de Windows et du style visuel. Les systèmes non pris en charge et le contraste élevé utilisent l'apparence LCL standard.

Les contrôles personnalisés, les cellules à dessin personnalisé, les icônes, les extensions du Shell et les panneaux IDE tiers peuvent nécessiter leurs propres couleurs sombres. Les aperçus de police et les échantillons de couleur conservent leurs couleurs réelles.

Le [module d'exécution](../src/lazdark.pas) utilise un hook de messages sur le thread principal de la LCL pour détecter les fenêtres contextuelles et les boîtes de dialogue. Il retire le hook à la désactivation du mode sombre ou à la fermeture de l'application.

## Compilation de la démonstration

Après avoir [compilé le paquet d'exécution](README.fr.md#utiliser-lapi-sans-reconstruire-lide), exécutez ces commandes depuis la racine du dépôt.

```powershell
lazbuild --ws=win32 --build-mode=Native examples\showcase\showcase.lpi
lazbuild --ws=win32 --build-mode=Win32 examples\showcase\showcase.lpi
```

L'[application de démonstration](../examples/showcase/showcase.lpr) associe `LAZDARK_NATIVE` et `LAZDARK_WIN32` aux préférences de rendu. La compilation produit `showcase-native.exe` et `showcase-win32.exe`. Les deux configurations prennent en charge les cibles 32 et 64 bits.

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

- [componentcheck](../tests/componentcheck.lpr) vérifie le chargement des fiches, l'isolation du concepteur et le nombre de ressources GUI sur 10 000 mises à jour de propriétés.
- [runtimecheck](../tests/runtimecheck.lpr) vérifie le dessin, la recréation des handles, le focus, la sélection, le défilement et l'utilisation des ressources sur 50 changements de mode. Le code de sortie 77 signifie que le mode sombre n'était pas disponible ou que le contraste élevé était actif.
- `--dialogs` ouvre des listes combinées, un sous-menu et une boîte d'information. Exécutez le test dans une session de bureau interactive. Les vérifications de pixels supposent l'icône et la disposition standard de Windows 11. `mixed` demande les styles natifs sauf pour les onglets et les champs de saisie.

## Configurations testées

La build de développement 0.1.0 a réussi les deux vérifications standard sous Windows 11 build 26300 avec Lazarus 5.0RC1 et FPC 3.2.2, pour les cibles i386-win32 et x86_64-win64. Des builds antérieures ont également fonctionné sous Lazarus 4.0.

Windows 10 a également été vérifié manuellement avec la version 0.2.0.

Les builds Windows plus anciennes, les écrans aux DPI différents, les changements de contraste élevé à chaud, les lecteurs d'écran et la navigation complète au clavier et de droite à gauche nécessitent encore des tests plus approfondis.
