# Changelog

## 0.3.3

### Fixed
- Keep combo box dropdown scrollbars in the expected application theme by styling the dropdown as a list box.
- Replace the white focus rectangle on dark task dialog command buttons with a theme-colored focus outline.
- Connect selected tabs visually to their pages by removing the page-facing border.

### Improved
- Expand the interactive showcase and update the controls demo and documentation.
- Refresh the IDE options screenshot and clarify the light gray tab option in the documentation.

## 0.3.2

### Fixed
- Fix a `COLORREF` type mismatch that prevented LazDarkRuntime from compiling with FPC 3.3.1.
- Align selected list box text with native Win32 item positioning, including DPI scaling, horizontal scrolling and right-to-left layouts.

## 0.3.1

### Improved
- Move the experimental light form editor command to the top of the LazDark IDE menu for easier access.

## 0.3.0

### Added
- Light gray tab style with neutral selection and hover colors.
- Tab style selector in the IDE with Default, Accented and Light gray options; runtime selection through visual options.

### Improved
- Shared raised selected-tab geometry for accented and light gray tabs, using DPI-aware system edge metrics while preserving native item layout.
- Buffered tab painting, border alignment, text and icon positioning, and clipping around overflow buttons.
- Bounded per-DPI theme-handle caching and device-context DPI detection.
- Standard list box selection contrast with a blue focused selection and a neutral gray inactive selection, without changing list box styles or native scrollbar handling.
- Default to LazDark rendering for main menu dropdowns and context menus, with independent native rendering opt-ins.

### Fixed
- Prevent selected tab faces from extending into the page area.
- Guard control callbacks and refreshes against destruction and window handle recreation; remove subclasses before restoring control properties.
- Restore native theme interception slots when dark rendering is disabled, without overwriting other hooks; retain failed restorations for retry.
- Improve Windows 10 caption attribute fallback, list box theme capability checks and high-contrast handling.
- Request trackbar item custom-draw notifications on Windows 10 while preserving native selection ranges; correct progress bar state comparisons.

## 0.2.6

### Added
- Independent options for main menu dropdowns and right-click context menus in the IDE and TLazDark component. Native rendering remains preferred by default when supported.

### Improved
- Extended native Windows 11 dark menu rendering to main menu dropdowns and submenus, preserving custom application drawing.
- Used a single native dark scrollbar renderer for list boxes when available and cached validated scrollbar themes per DPI.
- Buffered task dialog painting and repaired panel outlines in bitmap memory.

### Fixed
- Kept fallback list box scrollbars dark during native mouse tracking.
- Preserved dark list box selection colors with the Win32 renderer.

### Other
- Extended regression checks for independent menu rendering settings, menu restoration and task dialog repainting.
- Added the LazDark icon and version badges to the README documentation.

## 0.2.5

- Darkened progress bar tracks and applied the theme accent to the fill while retaining native marquee animation.
- Removed progress bar glow overlays.
- Fixed dark list box scrollbars and font dialog edge painting.
- Prevented repeated theme refreshes in the form designer.
- Removed the black outline around dark task dialog panels.
- Added documentation in Simplified Chinese, Russian, French and German.

## 0.2.0

### Added
- Experimental light form editor with runtime switching from the LazDark menu.
- Optional bold checkbox marks.
- Optional light teal Object Inspector text.
- Optional lighter form designer grid dots, enabled by default.
- Options to hide the menu divider, use a lighter menu bar and remove the status bar background.
- Windows 10 compatibility setting, enabled by default.
- Online Package Manager (OPM) update support.
- Editor color scheme installation script.
- Package compatibility with non-Win32 widgetsets, without dark mode rendering.

### Improved
- Native Windows 11 control and context menu rendering.
- Windows 10 checkbox and radio button rendering with antialiased glyphs.
- Scrollbar rendering and reduced flickering.
- Native tree view and VirtualTreeView expansion glyphs.
- Toolbar split buttons, dropdown arrows, separators and selection backgrounds.
- Status bar rendering, including owner-drawn panels and resize grips.
- IDE settings layout and LazDark menu organization.
- Selected tab accent enabled by default.
- Modern file and folder dialogs now retain Windows styling.

### Fixed
- White scrollbars during scrolling on Windows 10.
- Scrollbar initialization and flickering before runtime theme switching.
- Incorrect scrollbar junction colors.
- Theme updates for open dialogs and temporarily hidden scrollbars.
- Group box caption backgrounds.
- Cached system pen colors after theme switching.
- Cached `TBitBtn` captions after theme switching.
- Popup menu backgrounds during opening animations.
- Task dialog radio button rendering.
- Component palette text and menu designer arrows.
- Source editor gutter separator colors.
- Showcase startup and designer loading.

### Other
- Extended component and runtime checks.
- Updated documentation, showcase and screenshots.

## 0.1.0

- Dark mode for Lazarus Win32 applications and the IDE, with System, Light and Dark modes.
- `TLazDark` component and Pascal API.
- Native and custom rendering by control group.
- Optional tab and edit accents, rounded toolbar highlights, flat bevels and the original LazDark palette.
- Separate LazDark editor color scheme.
