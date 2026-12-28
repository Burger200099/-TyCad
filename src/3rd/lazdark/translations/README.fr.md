[English](../README.md) | [简体中文](README.zh-CN.md) | [Русский](README.ru.md) | **Français** | [Deutsch](README.de.md)

# LazDark ![LazDark icon](../docs/TLazDark.png)
![Stars](https://img.shields.io/github/stars/senecovian/LazDark?style=flat-square&color=EAB308)
![Version](https://img.shields.io/badge/version-0.2.5-0078D4?style=flat-square)
![Language](https://img.shields.io/badge/language-Object%20Pascal-E67E22?style=flat-square)
![License](https://img.shields.io/badge/license-LGPL%202.1%2B%20with%20linking%20exception-388E3C?style=flat-square)

Mode sombre natif pour l'IDE Lazarus et les applications LCL sous Windows, inspiré du design Fluent.<br>
Ajoutez un mode sombre à vos applications Lazarus existantes sans revoir vos fiches ni remplacer vos composants visuels.

![Application de démonstration sous Windows 11](../docs/showcase.png)

## Pourquoi LazDark ?

- **Contrôles Windows natifs.** Windows continue de gérer la saisie, le focus, le défilement et la navigation au clavier. LazDark modifie l'apparence des contrôles sans les remplacer.

- **Mode sombre dans toute l'application.** Outre les boutons et les champs de saisie ordinaires, il couvre les menus, les barres de défilement, les listes déroulantes des listes combinées, les arborescences, les grilles, les barres d'outils, les boîtes de message et les boîtes de dialogue de tâches.

- **Basculement à chaud.** Suivez le thème des applications Windows ou basculez entre les modes clair et sombre en cours d'exécution. Les contrôles nouvellement créés ou recréés sont automatiquement mis en forme.

- **Maîtrise du rendu.** Utilisez les styles sombres natifs, le dessin de compatibilité ou une combinaison des deux. Choisissez les familles de contrôles qui utilisent les styles natifs dans vos applications.

- **Un composant ou quelques lignes de Pascal.** Ajoutez un mode sombre à un projet existant avec `TLazDark` ou l'API d'exécution. Il n'est pas nécessaire de reconstruire l'IDE si vous utilisez uniquement l'API.

- **Windows 10 et 11.** Compatible avec les applications LCL Win32 32 et 64 bits, et respectueux des paramètres de contraste élevé de Windows.

#### L'IDE et vos applications disposent de paramètres d'apparence indépendants.

## Prise en main

- Lazarus 4.0+ et Free Pascal 3.2.2+
- Windows 10 version 1809 ou ultérieure, ou Windows 11
- Widgetset LCL **Win32**

Conservez le dossier des sources à un emplacement accessible à Lazarus. Pour les applications, activez **Common Controls v6** dans le manifeste du projet.

---

### Installer le paquet IDE

1. Dans **Package > Open Package File (.lpk)**, ouvrez [lazdarkruntime.lpk](../lazdarkruntime.lpk) et cliquez sur **Compile**.
2. Ouvrez [design/lazdarkdsgn.lpk](../design/lazdarkdsgn.lpk) et choisissez **Use > Install**. Laissez Lazarus se reconstruire et redémarrer.
3. Ouvrez **Tools > Options > Environment > LazDark**, choisissez **System**, **Light** ou **Dark**, puis cliquez sur **Apply**.

### Ajouter le mode sombre à une application

Une fois le paquet IDE installé, déposez un composant **TLazDark** de la palette **LazDark** sur la fiche principale ou le premier module de données créé automatiquement. Acceptez la dépendance **LazDarkRuntime** si Lazarus vous le demande.

Réglez **Mode**, **Renderer** et **VisualOptions** dans l'inspecteur d'objets (Object Inspector). Un seul composant gère l'apparence de toute l'application.

---

### Utiliser l'API sans reconstruire l'IDE

Compilez [lazdarkruntime.lpk](../lazdarkruntime.lpk) et ajoutez **LazDarkRuntime** aux paquets requis du projet dans l'inspecteur de projet (Project Inspector). Dans votre fichier `.lpr`, placez `LazDark` immédiatement après `Interfaces` et initialisez-le avant `Application.Initialize`.

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem); // Vous pouvez remplacer dmSystem par dmDark ou dmLight
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

Pour changer de mode en cours d'exécution, appelez l'une des procédures suivantes depuis le thread principal de la LCL :

```pascal
LazDark.SetMode(dmDark);
LazDark.SetMode(dmLight);
LazDark.SetMode(dmSystem);
```
Pour plus de détails, consultez la [documentation](DOCUMENTATION.fr.md).

## Modes de rendu

| Mode de rendu | Comportement |
| --- | --- |
| Default | Privilégie les styles sombres natifs, avec des flèches d'incrémentation personnalisées et un accent sur les onglets. |
| Native | Demande les styles sombres natifs pour chaque famille de contrôles prise en charge. |
| Win32 | Utilise le dessin de compatibilité et les anciens styles Windows. |

Les styles sombres natifs varient selon la version de Windows. LazDark revient au dessin de compatibilité lorsqu'ils ne sont pas disponibles.

Dans les applications, vous pouvez combiner les modes de rendu par famille de contrôles. Par exemple, privilégiez les styles natifs sauf pour les onglets et les champs de saisie :

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs]);
```

## Options visuelles

Personnalisez les accents des onglets et des champs de saisie, les surbrillances des barres d'outils, les biseaux, les coches des cases à cocher et les couleurs des menus et de la barre d'état. Sous Windows 11, vous pouvez aussi régler la forme des coins de fenêtre, la couleur des bordures et de la barre de titre via l'API ou le composant.

![Paramètres de LazDark dans Lazarus](../docs/lazdark-options.png)

Consultez la [référence des options visuelles](DOCUMENTATION.fr.md#options-visuelles) pour la liste complète.

## Couleurs de l'éditeur

Le [jeu de couleurs Object Pascal](../editor/LazDark.xml) assorti peut aussi être installé sans le paquet IDE.

1. Exécutez [editor/install.bat](../editor/install.bat). Le script copie le jeu de couleurs dans `%LOCALAPPDATA%\lazarus\userschemes` en remplaçant toute copie précédente.
2. Redémarrez Lazarus et ouvrez **Tools > Options > Editor > Display > Colors**.
3. Sélectionnez **ObjectPascal**, choisissez **LazDark** et cliquez sur **Apply**.

Si vous utilisez un répertoire de configuration Lazarus personnalisé, consultez les [instructions d'installation du jeu de couleurs](DOCUMENTATION.fr.md#jeu-de-couleurs-de-léditeur).

## Documentation et état du projet

- [Documentation](DOCUMENTATION.fr.md) — installation, API Pascal, propriétés du composant, modes de rendu et contrôles pris en charge.
- [Rendu et compatibilité](PARITY.fr.md) — configurations prises en charge, limitations et tests de régression.
- [Journal des modifications](../CHANGELOG.md) — historique des versions.

> [!NOTE]
> LazDark est en cours de développement actif. Les contrôles à dessin personnalisé, les panneaux IDE tiers et certains styles visuels Windows peuvent encore nécessiter des ajustements.

## Remerciements

Un grand merci à [zamtmn](https://github.com/zamtmn), créateur de [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle), ainsi qu'aux contributeurs du projet. Leur travail sur le mode sombre de Lazarus m'a inspiré la création de LazDark.

## Licence

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[LGPL 2.1 ou ultérieure avec exception de liaison](../LICENSE) · [Mentions relatives aux tiers](../THIRD-PARTY-NOTICES.md)
