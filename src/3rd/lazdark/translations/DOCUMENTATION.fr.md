[English](../DOCUMENTATION.md) | **Français**

# Documentation de LazDark

Version 0.2.0

- [Installation](#installation)
- [API Pascal](#api-pascal)
- [Composant TLazDark](#composant-tlazdark)
- [Modes de rendu](#modes-de-rendu)
- [Options visuelles](#options-visuelles)
- [Cadres de fenêtre](#cadres-de-fenêtre)
- [Paramètres de l'IDE](#paramètres-de-lide)
- [Contrôles pris en charge](#contrôles-pris-en-charge)
- [Exemples](#exemples)
- [Organisation des sources](#organisation-des-sources)

## Installation

Nécessite Lazarus 4.0 ou ultérieur, FPC 3.2.2 ou ultérieur, et Windows 10 (1809+) ou Windows 11 pour le rendu sombre. Les applications 32 et 64 bits utilisent le widgetset LCL Win32.

| Paquet | Rôle |
| --- | --- |
| [LazDarkRuntime](../lazdarkruntime.lpk) | Mode sombre des applications et API Pascal. |
| [LazDarkDsgn](../design/lazdarkdsgn.lpk) | Mode sombre de l'IDE et palette du composant TLazDark. |

Conservez le dossier des sources des paquets à un emplacement permanent. Activez Common Controls v6 dans le manifeste du projet de l'application.

### Utiliser le composant

1. Compilez `lazdarkruntime.lpk`.
2. Installez `design/lazdarkdsgn.lpk` et reconstruisez Lazarus.
3. Déposez un seul `TLazDark` sur la fiche principale ou le premier module de données créé automatiquement.
4. Réglez ses propriétés dans l'inspecteur d'objets. Conservez `Interfaces` en première position parmi les unités LCL du projet.

### Utiliser Pascal

Compilez le paquet d'exécution et ajoutez LazDarkRuntime aux paquets requis du projet. Il n'est pas nécessaire de reconstruire l'IDE.

Dans le fichier projet (.lpr) :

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

Chargez LazDark immédiatement après Interfaces et initialisez-le avant Application.Initialize. Utilisez les noms d'unité, de classe de fiche et de variable de fiche propres à votre projet.

Avec les widgetsets autres que Win32, les paquets et l'API sont disponibles sans le rendu de LazDark. L'apparence habituelle de l'application reste inchangée.

## API Pascal

Unité : [LazDark](../src/lazdark.pas).

### Initialize

```pascal
procedure Initialize(
  Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions;
  Windows10Compatibility: Boolean = True);
```

Définit le mode de l'application, les préférences de rendu et les options visuelles. Appelez cette procédure avant Application.Initialize au démarrage. Un nouvel appel en cours d'exécution remplace ces paramètres et actualise les fenêtres existantes si nécessaire.

| Argument | Signification |
| --- | --- |
| Mode | Apparence système, claire ou sombre. |
| NativeControls | Familles de contrôles pour lesquelles les styles sombres natifs sont privilégiés. |
| Options | Options visuelles à activer. |
| Windows10Compatibility | Active le rendu sombre sous Windows 10. True par défaut ; sans effet sous Windows 11. |

### Modes

```pascal
TDarkMode = (dmSystem, dmLight, dmDark);
```

| Valeur | Comportement |
| --- | --- |
| dmSystem | Suit le thème des applications Windows, y compris ses changements en cours d'exécution. |
| dmLight | Utilise l'apparence claire standard. |
| dmDark | Demande le mode sombre indépendamment du thème des applications Windows. |

Le contraste élevé et l'indisponibilité des styles visuels priment sur le mode demandé.

### Fonctions de gestion de l'apparence

| API | Description |
| --- | --- |
| `procedure SetMode(Mode: TDarkMode)` | Change le mode sans remplacer les préférences de rendu ou les options visuelles. |
| `function GetMode: TDarkMode` | Renvoie le mode demandé. |
| `function IsDark: Boolean` | Renvoie True lorsque le rendu sombre est actif. |
| `function IsSupported: Boolean` | Vérifie la disponibilité du widgetset LazDark, de la prise en charge native requise et des styles visuels Windows. |
| `procedure SetVisualOptions(Options: TDarkOptions)` | Remplace l'ensemble des options visuelles en conservant le mode et les préférences de rendu. |
| `function GetVisualOptions: TDarkOptions` | Renvoie l'ensemble actuel des options visuelles. |
| `procedure SetTealInspectorText(Value: Boolean)` | Active ou désactive le remplacement du texte bordeaux par du bleu-vert clair dans les grilles de l'inspecteur d'objets en mode sombre. |

`GetMode` et `IsDark` sont distincts : dmDark peut être demandé alors que le rendu sombre n'est pas disponible.

Appelez les procédures qui modifient l'apparence depuis le thread principal de la LCL. Sous Win32, les appels nécessitant le widgetset LazDark lèvent EInvalidOperation s'ils proviennent d'un autre thread ou si le widgetset n'a pas été installé.

## Composant TLazDark

Unité : [LazDarkComponent](../src/lazdarkcomponent.pas).

`TLazDark` est un composant non visuel. Ses propriétés s'appliquent à toute l'application, pas seulement à sa fiche propriétaire.

| Propriété | Type | Défaut | Description |
| --- | --- | --- | --- |
| Mode | TDarkMode | dmSystem | Mode d'apparence. |
| Renderer | TDarkRenderer | drDefault | Préférence de rendu. |
| NativeControls | TNativeControls | DefaultNativeControls | Familles de contrôles natifs, utilisées lorsque Renderer vaut drCustom. |
| VisualOptions | TDarkOptions | WindowsOptions | Options visuelles activées. |
| TealInspectorText | Boolean | True | Texte bleu-vert clair dans les grilles de l'inspecteur d'objets en mode sombre. |
| Windows10Compatibility | Boolean | True | Active le rendu sombre sous Windows 10. |
| Corners | TDarkCorners | dcSystem | Préférence pour la forme des coins des fenêtres sous Windows 11. |
| BorderColor | TColor | clDefault | Couleur de la bordure de fenêtre. |
| CaptionColor | TColor | clDefault | Couleur de fond de la barre de titre. |
| TitleTextColor | TColor | clDefault | Couleur du texte de la barre de titre. |

Méthodes publiques :

| Méthode | Description |
| --- | --- |
| `constructor Create(AOwner: TComponent)` | Crée le composant avec ses paramètres par défaut. |
| `procedure Apply` | Applique les propriétés d'apparence et de cadre de fenêtre. |

Les propriétés sont appliquées à la fin du chargement de la fiche et lorsqu'elles sont modifiées en cours d'exécution. Modifier les propriétés dans le concepteur de fiches ne change pas le thème de l'IDE.

Lorsque vous créez le composant en Pascal, appelez Apply pour activer les valeurs par défaut laissées inchangées. Libérer le composant n'annule pas le thème appliqué. Réaffecter une valeur identique à une propriété ne rafraîchit pas le thème.

Utilisez un seul composant par application. Les appels directs à l'API Pascal ne mettent pas à jour les propriétés stockées par le composant ; modifier ensuite une de ses propriétés peut réappliquer ses paramètres.

## Modes de rendu

Les noms des modes de rendu désignent des préférences. LazDark revient aux styles Windows compatibles ou au dessin personnalisé si les styles sombres natifs demandés ne sont pas disponibles.

```pascal
TDarkRenderer = (drDefault, drNative, drWin32, drCustom);
```

| Valeur du composant | Constante d'exécution | Comportement |
| --- | --- | --- |
| drDefault | DefaultNativeControls | Privilégie les styles natifs sauf pour les boutons d'incrémentation. |
| drNative | PreferNative | Privilégie les styles natifs pour toutes les familles sélectionnables. |
| drWin32 | PreferWin32 | Utilise le rendu de compatibilité. |
| drCustom | Un ensemble TNativeControls | Utilise les familles sélectionnées. |

L'IDE propose Default, Native et Win32. Des ensembles personnalisés peuvent être utilisés via l'API d'exécution ou TLazDark.

### Familles de contrôles natifs

```pascal
TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs,
  ncStatusBar, ncScrollBars, ncSpinButtons);
TNativeControls = set of TNativeControl;
```

| Valeur | Contrôles |
| --- | --- |
| ncButtons | Boutons, cases à cocher, boutons radio, cadres de groupe et barres d'outils. |
| ncInputs | Champs de saisie, listes combinées et zones de liste. |
| ncHeaders | Contrôles d'en-tête. |
| ncTabs | Contrôles à onglets. |
| ncStatusBar | Barres d'état. |
| ncScrollBars | Barres de défilement. |
| ncSpinButtons | Boutons et flèches d'incrémentation et de décrémentation. |

```pascal
PreferWin32 = [];
PreferNative = [Low(TNativeControl)..High(TNativeControl)];
DefaultNativeControls = [ncButtons, ncInputs, ncHeaders,
  ncTabs, ncStatusBar, ncScrollBars];
```

L'unité LazDarkComponent fournit également :

```pascal
function RendererControls(Renderer: TDarkRenderer;
  Custom: TNativeControls): TNativeControls;
```

Renvoie l'ensemble de contrôles natifs correspondant. Custom n'est utilisé que pour drCustom.

Les accents des onglets et des champs de saisie ainsi que les surbrillances arrondies des barres d'outils priment sur le rendu natif de ces familles. Certains contrôles, comme les onglets verticaux, conservent leur dessin spécifique quel que soit le mode de rendu.

## Options visuelles

```pascal
TDarkOptions = set of TDarkOption;
```

| Valeur de TDarkOption | Effet |
| --- | --- |
| doTabAccent | Trace une ligne le long de l'onglet sélectionné. |
| doEditAccent | Souligne les champs modifiables qui ont le focus. |
| doRoundedTools | Arrondit les surbrillances des boutons de barre d'outils survolés ou enfoncés. |
| doFlatBevels | Utilise des biseaux plats plutôt qu'un relief en saillie ou en creux. |
| doOriginalColors | Utilise la palette d'origine de LazDark. |
| doHideMenuDivider | Masque la ligne sous le menu principal. |
| doMatchMenuBar | Applique à la barre de menus principale la couleur de la barre d'état (#2C2C2C). |
| doNoStatusBarFill | Utilise le fond du parent pour la barre d'état et la poignée de redimensionnement. |
| doBoldCheckBoxMark | Utilise des coches plus épaisses pour les modes de dessin de cases à cocher qui le permettent. |

Préréglages :

```pascal
WindowsOptions = [doTabAccent, doHideMenuDivider];
ClassicOptions = [doTabAccent, doEditAccent, doRoundedTools,
  doFlatBevels, doOriginalColors];
```

WindowsOptions est la valeur par défaut. Un ensemble vide désactive tous les effets visuels facultatifs, mais pas le mode sombre.

## Cadres de fenêtre

```pascal
TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

procedure SetDarkFrame(Corners: TDarkCorners;
  Border: TColor = clDefault;
  Caption: TColor = clDefault;
  Text: TColor = clDefault);
```

| Valeur de Corners | Signification |
| --- | --- |
| dcSystem | Valeur par défaut de Windows. |
| dcSquare | Coins carrés. |
| dcRound | Coins arrondis. |
| dcRoundSmall | Coins moins arrondis. |

Les trois arguments de couleur définissent la bordure, la barre de titre et le texte du titre. Utilisez les valeurs TColor de Lazarus ou clDefault pour rétablir la couleur Windows.

Les couleurs de cadre personnalisées et les préférences de forme des coins s'appliquent aux fenêtres sombres sous Windows 11. Le mode clair rétablit les attributs système. Windows 10 prend en charge les barres de titre sombres mais ignore ces préférences de cadre supplémentaires.

## Paramètres de l'IDE

Ouvrez **Tools > Options > Environment > LazDark**.

L'apparence, le mode de rendu et les options visuelles de l'IDE sont indépendants des paramètres du composant TLazDark d'un projet. Le menu **Tools > LazDark** permet de changer de mode et de rendu, d'activer ou désactiver l'éditeur de fiches clair expérimental, de régler les couleurs de l'éditeur et d'ouvrir la boîte de dialogue des paramètres.

| Option IDE | Défaut | Description |
| --- | --- | --- |
| Use lighter grid dots in the form designer (Points de grille plus clairs dans le concepteur de fiches) | Activé | Éclaircit les points noirs par défaut de la grille en mode sombre. |
| Light form editor (Experimental) (Éditeur de fiches clair, expérimental) | Désactivé | Utilise un rendu clair dans l'éditeur de fiches tandis que le reste de l'IDE reste sombre. Ne modifie pas les paramètres d'apparence du projet. |
| Use light teal Object Inspector text (Texte bleu-vert clair dans l'inspecteur d'objets) | Activé | Remplace le texte bordeaux de l'inspecteur en mode sombre par du bleu-vert clair. |

Les paramètres de l'IDE sont enregistrés dans `lazdark.ini`, dans le répertoire de configuration actif de Lazarus. Fermez l'IDE et renommez le fichier pour réinitialiser les paramètres.

Configuration par défaut :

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

### Jeu de couleurs de l'éditeur

Le jeu de couleurs de la coloration syntaxique est indépendant du thème de l'IDE. Exécutez [editor/install.bat](../editor/install.bat), redémarrez Lazarus et sélectionnez LazDark pour ObjectPascal dans **Tools > Options > Editor > Display > Colors**.

Pour un répertoire de configuration Lazarus personnalisé :

```bat
editor\install.bat "D:\Lazarus Config"
```

Le script remplace le fichier LazDark.xml existant dans le répertoire userschemes.

## Contrôles pris en charge

| Domaine | Rendu |
| --- | --- |
| Fiches et contrôles de base | Titres, cadres, panneaux, libellés, boutons, champs de saisie, champs multilignes, listes combinées, zones de liste, cases à cocher et boutons radio. |
| Contrôles communs | Arborescences, vues de liste, en-têtes, info-bulles, barres de progression, curseurs, onglets, boutons d'incrémentation et barres d'état. |
| Contrôles LCL | Barres d'outils, boutons SpeedButton et BitBtn, grilles, sélecteurs de date et d'heure, formes et biseaux. |
| Barres de défilement | Thèmes natifs lorsqu'ils sont disponibles, avec dessin de compatibilité pour les styles non pris en charge et les coins de défilement. |
| Menus | Menus principaux et contextuels, séparateurs, coches, icônes et flèches de sous-menu. |
| Boîtes de dialogue | Boîtes de message, de tâches, de choix de police et de couleur. Les boîtes modernes de sélection de fichiers et de dossiers conservent le style Windows. |
| IDE | Inspecteur d'objets, glyphes VirtualTreeView, palette de composants, concepteur de menus et éditeur de fiches. |

Le basculement en cours d'exécution actualise les fenêtres existantes, les ressources de couleurs système et les services de thème. Les handles LCL nouvellement créés ou recréés reçoivent automatiquement le style. Windows et la LCL continuent de gérer la saisie, le défilement et le comportement des boîtes de dialogue.

Les couleurs définies explicitement, le dessin personnalisé, les contrôles tiers et les images peuvent nécessiter une gestion spécifique du mode sombre. La piste des barres de progression des boîtes de dialogue de tâches peut rester claire. Le rendu natif dépend de la build de Windows et du style visuel.

## Exemples

Ces extraits supposent que LazDark a été chargé et initialisé.

Basculer entre les modes :

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```

Changer de mode de rendu en cours d'exécution sans modifier le mode demandé ni les options visuelles :

```pascal
LazDark.Initialize(LazDark.GetMode, PreferNative,
  LazDark.GetVisualOptions);
```

Cet appel utilise la valeur par défaut du quatrième argument d'Initialize. Passez explicitement votre paramètre Windows10Compatibility actuel s'il en diffère.

Utiliser le rendu natif sauf pour les champs de saisie et les onglets :

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncInputs, ncTabs]);
```

Activer les coches épaisses et supprimer l'accent de l'onglet sélectionné :

```pascal
LazDark.SetVisualOptions(
  (LazDark.GetVisualOptions + [doBoldCheckBoxMark]) - [doTabAccent]);
```

Définir une couleur sombre pour la barre de titre et des coins arrondis sous Windows 11 :

```pascal
LazDark.SetDarkFrame(dcRound, clDefault, RGBToColor(32, 32, 32));
```

Ajoutez Graphics à uses pour les constantes de couleur et RGBToColor.

## Organisation des sources

Les applications doivent utiliser les unités LazDark et LazDarkComponent. Les autres unités relèvent de l'implémentation interne.

| Unité | Rôle |
| --- | --- |
| [LazDark](../src/lazdark.pas) | API publique, remplacement du widgetset, palette et changements en cours d'exécution. |
| [LazDarkComponent](../src/lazdarkcomponent.pas) | Propriétés de TLazDark et sélection du mode de rendu. |
| [LazDarkNative](../src/lazdarknative.pas) | API Windows, sélection des thèmes natifs et interception des barres de défilement. |
| [LazDarkControls](../src/lazdarkcontrols.pas) | Rattachement des contrôles, mise en forme, traitement des messages et contexte du concepteur. |
| [LazDarkTheme](../src/lazdarktheme.pas) | Couleurs système, pinceaux et dessin des éléments thématiques. |
| [LazDarkPaint](../src/lazdarkpaint.pas) | Dessin propre aux contrôles et indicateurs. |
| [LazDarkEdges](../src/lazdarkedges.pas) | Barres de défilement et bordures de la zone non cliente. |
| [LazDarkMenus](../src/lazdarkmenus.pas) | Apparence des menus principaux et contextuels. |
| [LazDarkDialogs](../src/lazdarkdialogs.pas) | Détection et mise en forme des boîtes de dialogue natives. |
| [LazDarkDialogPaint](../src/lazdarkdialogpaint.pas) | Dessin des boîtes de dialogue de tâches et de police. |
| [LazDarkReg](../design/lazdarkreg.pas) | Enregistrement dans l'IDE, options et intégration à la conception. |

Consultez [PARITY.md](PARITY.fr.md#compilation-de-la-démonstration) pour compiler la démonstration, [README.md](README.fr.md) pour la prise en main, [PARITY.md](PARITY.fr.md) pour les tests de régression et la compatibilité, et [CHANGELOG.md](../CHANGELOG.md) pour l'historique des versions.
