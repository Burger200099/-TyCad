// SPDX-License-Identifier: LGPL-2.1-or-later
{ The program's settings: TAppSettings holds every setting that is kept between runs (the options a new design starts with, the recently used
  files, the libraries and designs to open again, the window's place, the theme ...) and loads and saves them with TRegistry under
  HKEY_CURRENT_USER\REG_HPLSOFT_KEY (Software\HPL Software\TyCAD Electrical), each setting as a value of its own. On systems without a registry the
  FPC Registry unit keeps the same keys and values in a file in the user's configuration folder. The one object, AppSettings, is made by the
  program (tycad.lpr) before any window, and loaded by the main window when it is made.

  It also does the settings' side of what the main window used to do itself: putting the window where it was left (RememberWindow / RestoreWindow),
  the options new designs start with (ApplyEditDefaults), the designs and libraries to open again (SetSession, SessionToOpen, SetLibraryFiles,
  PartsFilesToOpen) and the theme.

  A failure to read or write the registry is never an error for the program: it simply starts with the defaults or carries on without saving.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UAppSettings;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Registry, Forms, Controls, consts, UDrawTypes, UResources, UPrint, UDrawingObjects;

const
  { Registry keys and values }
  REG_HPLSOFT_KEY = 'SOFTWARE\HPL Software\TyCAD Electrical';
  REG_AUTOSTRINGS = 'AutoComplete';
  REG_SETTINGS    = 'Settings';
  REG_MODE        = 'Mode';

  MRU_COUNT = 4;          // how many recently used files are remembered
  REG_MRU   = 'MRU';      // their values are MRU1 ... MRU4 (the newest is MRU1)
  { the options, under the names TinyCAD gives them in its own registry key }
  REG_SHOWGRID = 'ShowGrid';
  REG_SNAPGRID = 'SnapGrid';
  REG_GRID = 'Grid';                // the grid spacing in millimetres, as text
  REG_UNITS = 'Units';              // 0 millimetres, 1 inches
  REG_AUTODRAG = 'AutoDrag';
  REG_AUTOSNAP = 'AutoSnap';
  REG_AUTOJUNC = 'AutoJunc';
  REG_AUTOSNAPRANGE = 'AutoDragRange';   // (TinyCAD's own name for the auto-snap range)
  REG_AUTOSAVE = 'AutoSave';        // minutes between automatic saves; 0 for none
  REG_SHOWPOSITION = 'ShowPosition';  // the Position bar is shown
  REG_SHOWTEXTALIGN = 'ShowTextAlignment';  // alignment lines between text objects while one is moved
  REG_SHOWMOUSEBARS = 'ShowMouseBars';        // the bars through the pointer
  REG_SHOWPOSBARS = 'ShowPositionBars';      // the bars through the origin of a moving object
  REG_PARTSOPEN = 'PartsOpenFiles';       // the parts libraries open in the Parts tab, separated by |, opened again at start
  REG_PARTSRECENT = 'PartsRecentFiles';   // the parts libraries opened lately, separated by |, newest first
  REG_PARTSICON = 'PartsIconSize';        // the side of the pictures in the Parts tab list, in pixels
  REG_PARTSFILE = 'PartsFile';            // the parts library that was open last, opened again at start
  REG_SYMDELNOWARN = 'PartSymbolDeleteNoWarn';   // the person asked not to be asked before a part symbol is deleted
  REG_PARTSWARNING = 'PartsWarningOff';   // the person asked not to be warned that a part from a parts library breaks TinyCAD compatibility
  REG_RULERUNITS = 'RulerUnits';           // the units of the rulers round the drawing area: 0 mm, 1 inches, -1 the units of the sheet
  REG_SHOWVIEWRULERS = 'ShowViewRulers';  // the rulers round the drawing area are shown
  REG_SYMFONTNAME = 'SymbolFontName';      // the symbol font of Options > Fonts
  REG_SYMFONTPOINTS = 'SymbolFontPoints';
  REG_SYMFONTBOLD = 'SymbolFontBold';
  REG_SYMFONTITALIC = 'SymbolFontItalic';
  REG_TEXTFONTNAME = 'TextFontName';      // the default text font of Options > Fonts (text and wire labels of a new design)
  REG_TEXTFONTPOINTS = 'TextFontPoints';
  REG_TEXTFONTBOLD = 'TextFontBold';
  REG_TEXTFONTITALIC = 'TextFontItalic';
  REG_NEWSHEETBORDER = 'NewSheetBorder';   // Options > Sheets: what a new design's sheet starts with
  REG_NEWSHEETRULERS = 'NewSheetRulers';
  REG_NEWSHEETCOLS = 'NewSheetCols';
  REG_NEWSHEETROWS = 'NewSheetRows';
  REG_NEWSHEETMARGIN = 'NewSheetMarginMm';
  REG_REOPEN = 'ReopenDesigns';     // open again the designs that were open when the program was last closed
  REG_SESSION = 'Session';          // their files are Session1 ... (in the order they were open)
  REG_SESSIONACTIVE = 'SessionActive';    // the number (from 1) among them of the one that was showing
  REG_BOMTYPE = 'BOMNetlist';       // the parts list dialog (TinyCAD's own names): the file format, 0 text, 1 CSV, 2 spreadsheet CSV
  REG_BOMHIER = 'BOMHierarchical';  // include all hierarchical links
  REG_BOMPREFIX = 'BOMPrefixNetlist';    // prefix symbol references with the sheet number
  REG_BOMSHEETS = 'BOMAllSheets';   // include all sheets
  REG_BOMATTRS = 'BOMAllAttrs';     // include all attribute information
  REG_NETTYPE = 'Netlist';          // the PCB export dialog (TinyCAD's own names): the format, 0 TinyCAD ... 6 XML
  REG_NETPREFIX = 'PrefixNetlist';  // prefix symbol references with the sheet number
  REG_PARTCHECK = 'PartCheck';              // the parts check of the design rules check: on or off, default on
  REG_PARTCHECKUNRES = 'PartCheck.unresolved';   // a part with no product chosen: 0 not reported, 1 warning, 2 error; default 1
  REG_PARTCHECKOVER = 'PartCheck.oversized';     // report a product larger than required (information), default on
  REG_ERC = 'ERC';                  // the design rules check: which checks are on, as a WORD (default 0xffff)
  REG_ANNOTATE_TYPE = 'Annotate.type';          // Generate Symbol References: which references (0 all, 1 un-numbered, 2 matching), default 1
  REG_ANNOTATE_SHEETS = 'Annotate.allsheets';   // ... and whether it covers all the sheets, default on
  REG_PRINT_SCALE = 'PrintScaleFactor';         // Print: the scale, per cent, kept as text ("%lg"), default 100
  REG_DARK_MODE = 'DarkMode';                   // the ribbon theme: dark (1) or light (0, the default)
  REG_BITMAP_TYPE = 'BitmapType';               // Export Image (TinyCAD's own names): 0 colour PNG, 1 black and white PNG, 2 colour SVG, 3 black and white SVG (TinyCAD: 2 and 3 are metafiles)
  REG_BITMAP_SCALING = 'BitmapScaling';         // ... the scale of a PNG, per cent, 1 to 1000, default 100
  REG_BITMAP_ROTATION = 'BitmapRotation';       // ... a PNG turned a quarter turn, default off
  REG_NEWDOC_PAPER = 'NewDocPaper';             // New Document: the paper size last chosen (its name in the paper table), default ISO A4
  REG_WIN_LEFT = 'WindowLeft';                  // the main window as it was left: its place and size (restored, when it was maximized) ...
  REG_WIN_TOP = 'WindowTop';
  REG_WIN_WIDTH = 'WindowWidth';
  REG_WIN_HEIGHT = 'WindowHeight';
  REG_WIN_MAXIMIZED = 'WindowMaximized';        // ... whether it was maximized
  REG_SPLIT_LEFT = 'LeftPanelWidth';            // ... the width of the library panel (the splitter between it and the sheet)
  REG_SPLIT_PREVIEW = 'PreviewHeight';          // ... the height of the symbol preview in that panel (its splitter)
  REG_NEWDOC_LANDSCAPE = 'NewDocLandscape';     // ... and whether it was landscape, default on
  REG_PRINT_CENTER = 'PrintCenter';              // Print: whether the sheet is centred on the page, default off
  REG_PRINT_NOSYMFIELDS = 'PrintNoSymFields';    // Print: whether the fields of the symbols (reference, name, values) are left off the printout, default off
  REG_PRINT_NOSYMTEXT = 'PrintNoSymText';        // Print: whether symbol text is left off the printout, default off
  REG_PRINT_BANDW = 'PrintBandW';               // ... and whether it prints in black and white, default off
  REG_LIBRARY = 'Library';          // the symbol libraries in use: Library1 ... in order (TinyCAD keeps one comma separated value, "Libraries"; a path may hold a comma)
  LIBRARY_MAX = 100;                // how many libraries are remembered
  SESSION_MAX = 20;                 // how many designs are remembered
  REG_TABLE_LEFT = 'TableEditorLeft';           // the table editor's window (Ftable): its place and size as it was left
  REG_TABLE_TOP = 'TableEditorTop';
  REG_TABLE_WIDTH = 'TableEditorWidth';
  REG_TABLE_HEIGHT = 'TableEditorHeight';

type
  { TAppSettings }

  TAppSettings = class
  private
    FHold: Integer;              // Hold / Release nesting: while above 0, Save only marks the settings to be saved
    FPending: Boolean;           // a Save asked for while held
    FFinal: Boolean;             // SaveFinal was called: the program is closing, later saves are not wanted
    FWrites: Integer;            // how many times the registry was written (tests)
  public
    MRUFiles: array[0..MRU_COUNT - 1] of String;   // recently used files, newest first; unused entries are empty
    { the Options dialog: what a new design starts with (a design that is opened keeps what its file says where the file says it) }
    ShowGrid, SnapGrid: Boolean;
    GridMm: Double;                    // the grid spacing in millimetres
    Units: Integer;                    // 0 millimetres, 1 inches
    AutoDrag, AutoSnap, AutoJunction: Boolean;
    AutoSnapRange: Integer;            // how close counts as on a pin, in design units
    AutoSaveMinutes: Integer;          // 1 to 60 minutes between automatic saves; 0 for none
    ShowTextAlignment: Boolean;        // View > Show Text Alignment
    ShowPositionBars: Boolean;         // View > Show Position Bars
    ShowMouseBars: Boolean;            // View > Show Mouse Position Bars
    ShowPosition: Boolean;             // the Position bar (pointer position, snap and grid size) is shown
    PartsOpenFiles: String;            // the parts libraries open in the Parts tab (| between the file names)
    PartsRecentFiles: String;          // the parts libraries opened lately (| between the file names, newest first)
    PartsIconSize: Integer;            // the side of the pictures in the Parts tab list (16 to 64)
    LastPartsFile: String;             // the parts library file that was open last ('' for none)
    PartsWarningOff: Boolean;          // do not warn before the first part of a parts library is placed
    SymDeleteNoWarn: Boolean;          // the parts library editor deletes a part symbol without asking first
    RulerUnits: Integer;               // the units of those rulers: UNITS_MM (0), UNITS_INCHES (1), or -1 = the same as the sheet's units (until one is chosen)
    ShowViewRulers: Boolean;           // the rulers along the top and left of the drawing area are shown
    SymbolFontName: String;            // Options > Fonts: the font of the text of symbols (TinyCAD's pin font), what a new design starts with
    SymbolFontPoints: Integer;         // ... its size in points
    SymbolFontBold, SymbolFontItalic: Boolean;
    TextFontName: String;              // Options > Fonts: the default text font (text and wire labels), applied when a design is made (at start-up), not to the design that is open
    TextFontPoints: Integer;           // ... its size in points
    TextFontBold, TextFontItalic: Boolean;
    NewSheetBorder, NewSheetRulers: Boolean;   // Options > Sheets: a new design's sheet has a border / rulers
    NewSheetCols, NewSheetRows: Integer;       // ... the number of columns (1 to 26) and of rows (1 to 26, shown as the letter A to Z) of the rulers
    NewSheetMarginMm: Double;                  // ... the distance of the border from the edge of the page, millimetres
    ReopenDesigns: Boolean;            // open the designs that were open last time when the program starts (an addition: TinyCAD does not)
    SessionFiles: array[0..SESSION_MAX - 1] of String;   // the files of the designs that were open when the program was last closed, in order; unused entries are empty
    LibraryFiles: array[0..LIBRARY_MAX - 1] of String;   // the symbol libraries in use (full paths of .TCLib files) in the order they were added; unused entries are empty
    SessionActive: Integer;            // which of them (from 1) was showing; 0 for none
    BomType: Integer;                  // the parts list dialog remembers its choices: 0 text file, 1 CSV file, 2 spreadsheet compatible CSV file
    BomHierarchical, BomPrefix, BomAllSheets, BomAllAttrs: Boolean;
    NetType: Integer;                  // the PCB export dialog remembers its format (0 TinyCAD, 1 PADS-PCB, 2 PADS-PCB-WITH-VALUE, 3 Eagle SCR, 4 Protel, 5 gEDA PCB, 6 XML)
    NetPrefix: Boolean;                // ... and the sheet-number prefix choice
    PartCheck: Boolean;                // the parts check (chosen products against what the parts require) is part of the design rules check
    PartCheckUnresolved: Integer;      // ... a part with no product chosen: 0 not reported, 1 warning, 2 error
    PartCheckOversized: Boolean;       // ... a product larger than required is reported (information)
    ErcWord: Integer;                  // the design rules check dialog's choices as TinyCAD's WORD (bit 0 duplicated references ... bit 10 unassigned reference designators); 65535 = all on
    AnnotateType: Integer;             // Generate Symbol References: 0 all references, 1 un-numbered, 2 matching
    AnnotateAllSheets: Boolean;        // ... and all the sheets
    PrintScale: Double;                // Print: the scale, per cent (100 = the sheet at its real size)
    PrintCenter: Boolean;              // Print: the sheet is centred on the page instead of printed from the corner
    PrintNoSymFields: Boolean;         // ... and whether the fields of the symbols are left off
    PrintNoSymText: Boolean;           // ... and whether symbol text (reference notes of the designer) is left off
    PrintBandW: Boolean;               // ... and whether it prints everything in black
    ExportType: Integer;               // Export Image: the kind of file, 0 to 3 (see REG_BITMAP_TYPE)
    ExportScale: Integer;              // ... the scale of a PNG, per cent
    ExportRotate: Boolean;             // ... and whether a PNG is turned a quarter turn
    DarkMode: Boolean;                 // the window is in the dark theme (False: light)
    NewDocPaper: String;               // New Document: the paper size chosen last time (a name from the paper table); the dialog starts on it
    NewDocLandscape: Boolean;          // ... and its orientation
    WinWidth, WinHeight: Integer;      // the main window when it was closed (restored size); 0 when none is kept
    WinLeft, WinTop: Integer;          // ... and its place on the screen
    WinMaximized: Boolean;             // ... and whether it was maximized
    SplitLeftWidth: Integer;           // the library panel's width in pixels; 0 when none is kept
    SplitPreviewHeight: Integer;       // the symbol preview's height in pixels; 0 when none is kept
    TableLeft, TableTop, TableWidth, TableHeight: Integer;   // the table editor's window as it was left; TableWidth 0 when none is kept
    constructor Create;
    { puts every setting at its default (no recently used files ...) }
    procedure SetDefaults;
    { reads the settings from the registry, starting from the defaults }
    procedure Load;
    { writes every setting to the registry (while held: only notes that it is to be done; after SaveFinal: nothing) }
    procedure Save;
    { Hold ... Release: the saves asked for in between are done once, at the Release (nested holds count) }
    procedure Hold;
    procedure Release;
    { the last save of the run (the program is closing): saves, and every Save after it does nothing, so the windows and panels that are taken down
      afterwards (closing their libraries, hiding) do not write their emptied state over what was kept }
    procedure SaveFinal;
    { how many times Save wrote the registry this run (a test counts them) }
    property Writes: Integer read FWrites;
    { ---- the recently used files ---- }
    procedure MRUAdd(const FileName: String);
    procedure MRURemove(const FileName: String);
    function MRUCount: Integer;
    function MRUFile(Index: Integer): String;
    { the place for a window kept as Saved, on the work areas Works, at least MinW x MinH: True when it can go there (see the implementation) }
    class function FitSavedWindow(const Saved: TRect; const Works: array of TRect; MinW, MinH: Integer; out Fit: TRect): Boolean;
    { ---- the main window ---- }
    { keeps the form's place and size (its restored ones when it is maximized), whether it is maximized, and the widths of its two splitters }
    procedure RememberWindow(AForm: TForm; ALeftWidth, APreviewHeight: Integer);
    { puts the form where it was left (on a screen that is still there) and gives the left panel and the preview their kept sizes }
    procedure RestoreWindow(AForm: TForm; ALeftPanel, APreview: TControl);
    { the options new designs start with (UDrawingObjects.EditDefaults) from the settings }
    procedure ApplyEditDefaults;
    { the designs open when the program closes (their files, in order) and which of them (from 0) was showing; kept only when ReopenDesigns is on }
    procedure SetSession(const Files: array of String; ActiveIndex: Integer);
    { the designs to open again at start (none when ReopenDesigns is off) and the one to show }
    function SessionToOpen(out ActiveFile: String): TStringArray;
    { the symbol libraries in use, in order }
    procedure SetLibraryFiles(const Files: array of String);
    { the parts libraries to open at start: the ones open when the program closed (else the last one) }
    function PartsFilesToOpen: TStringArray;
    { the theme: DarkMode as a TLDTheme }
    function GetTheme: TLDTheme;
    procedure SetTheme(ATheme: TLDTheme);
    property Theme: TLDTheme read GetTheme write SetTheme;
  end;

var
  { where the settings live; a test can point it somewhere else }
  SettingsRegistryKey: String = REG_HPLSOFT_KEY;
  { the program's settings (made by tycad.lpr before any window; a test driver makes its own) }
  AppSettings: TAppSettings = nil;

implementation

var
  DotSettings: TFormatSettings;

{ ===========================================================================
  TAppSettings.SetDefaults  (procedure)
  Parameters:  none
  Notes:
    Puts every setting at its default: no recently used files.
  =========================================================================== }
procedure TAppSettings.SetDefaults;
var
  i: Integer;
begin
  for i := 0 to MRU_COUNT - 1 do
    MRUFiles[i] := '';
  for i := 0 to SESSION_MAX - 1 do
    SessionFiles[i] := '';
  for i := 0 to LIBRARY_MAX - 1 do
    LibraryFiles[i] := '';
  with Self do
  begin
    SymbolFontName := DEFAULT_FONT;        // the pin font TinyCAD starts with: 10 design units high, upright
    SymbolFontPoints := 8;
    SymbolFontBold := False;
    SymbolFontItalic := False;
    TextFontName := DEFAULT_FONT;          // the text font TinyCAD starts with: 13 design units high (10 points), upright
    TextFontPoints := 10;
    TextFontBold := False;
    TextFontItalic := False;
    NewSheetBorder := True;                // a new sheet has a border 6.35 mm (a quarter inch) from the edge, no rulers, seven columns and five rows (what New Document always gave)
    NewSheetRulers := False;
    NewSheetCols := 7;
    NewSheetRows := 5;
    NewSheetMarginMm := 6.35;
    ReopenDesigns := False;                // the designs are not opened again unless that is asked for in Options
    SessionActive := 0;
    BomType := 0;
    BomHierarchical := False;
    BomPrefix := False;
    BomAllSheets := False;
    BomAllAttrs := False;
    NetType := 0;
    NetPrefix := False;
    PartCheck := True;
    PartCheckUnresolved := 1;
    PartCheckOversized := True;
    ErcWord := $FFFF;                      // every check is on to begin with
    AnnotateType := 1;                     // un-numbered references
    AnnotateAllSheets := True;
    PrintScale := PRINT_DEFAULT_SCALE;
    PrintBandW := False;
    PrintNoSymText := False;
    PrintNoSymFields := False;
    PrintCenter := False;
    DarkMode := False;
    NewDocPaper := 'ISO A4';
    NewDocLandscape := True;
    WinWidth := 0;      // nothing kept: the window starts as designed
    WinHeight := 0;
    WinLeft := 0;
    WinTop := 0;
    WinMaximized := False;
    SplitLeftWidth := 0;
    SplitPreviewHeight := 0;
    ExportType := 0;
    ExportScale := 100;
    ExportRotate := False;
    ShowGrid := True;
    SnapGrid := True;
    GridMm := 2.0;
    Units := 0;
    AutoDrag := True;
    AutoSnap := True;
    AutoJunction := True;
    AutoSnapRange := 15;
    AutoSaveMinutes := 10;                 // TinyCAD saves a copy every ten minutes unless it is turned off
    ShowTextAlignment := False;
    ShowPositionBars := False;
    ShowMouseBars := False;
    ShowPosition := True;                  // the Position bar is shown to begin with
    LastPartsFile := '';
    PartsIconSize := 24;
    PartsOpenFiles := '';
    PartsRecentFiles := '';
    PartsWarningOff := False;              // the warning about parts is shown until the person turns it off
    SymDeleteNoWarn := False;              // deleting a part symbol asks first until the person turns it off
    RulerUnits := -1;                      // the rulers use the sheet's units until the person chooses
    ShowViewRulers := True;                // so are the rulers round the drawing area (TinyCAD shows them)
    TableLeft := 0;      // the table editor starts where its form puts it
    TableTop := 0;
    TableWidth := 0;
    TableHeight := 0;
  end;
  for i := UC_WIRE to UC_NOTETEXT_TEXT do
    UserColorOverride[i] := -1;
end;

{ ===========================================================================
  TAppSettings.FitSavedWindow  (class function)
  Parameters:
    const Saved: TRect
    const Works: array of TRect
    MinW: Integer - whole number
    MinH: Integer - whole number
    out Fit: TRect - out: set by the call
  Returns:
    Boolean
  Notes:
    The size is raised to MinW x MinH and cut down to the work area the window is mostly on. The
    window can go where it was when the top strip of it (the title bar, 30 pixels high) overlaps
    a work area by 100 pixels or more, so a monitor that has been unplugged does not leave the
    window out of reach. When it cannot, Fit is at 0, 0 with that size.
  =========================================================================== }
class function TAppSettings.FitSavedWindow(const Saved: TRect; const Works: array of TRect; MinW, MinH: Integer; out Fit: TRect): Boolean;
var
  i, W, H, Best, BestArea, A: Integer;
  Strip, Isect: TRect;
begin
  W := Saved.Right - Saved.Left;
  H := Saved.Bottom - Saved.Top;
  if W < MinW then
    W := MinW;
  if H < MinH then
    H := MinH;
  Fit := Rect(0, 0, W, H);
  Result := False;
  Best := -1;
  BestArea := 0;
  Strip := Rect(Saved.Left, Saved.Top, Saved.Left + W, Saved.Top + 30);
  for i := 0 to High(Works) do
    if IntersectRect(Isect, Strip, Works[i]) and (Isect.Right - Isect.Left >= 100) then
    begin
      A := (Isect.Right - Isect.Left) * (Isect.Bottom - Isect.Top);
      if A > BestArea then
      begin
        BestArea := A;
        Best := i;
      end;
    end;
  if Best < 0 then
    Exit;
  if W > Works[Best].Right - Works[Best].Left then
    W := Works[Best].Right - Works[Best].Left;
  if H > Works[Best].Bottom - Works[Best].Top then
    H := Works[Best].Bottom - Works[Best].Top;
  Fit := Rect(Saved.Left, Saved.Top, Saved.Left + W, Saved.Top + H);
  Result := True;
end;

{ ===========================================================================
  ReadIntSafe  (function)
  Parameters:
    R: TRegistry - the XML reader, positioned on this element
    const Name: String - the name
    Default: Integer - whole number
  Returns:
    Integer
  Notes:
    Reads a number whether it was stored as a number or as text, and never fails: a value that
    is the wrong kind of thing, or text that is not a number, gives the default, so one damaged
    value cannot take the others with it.
  =========================================================================== }
function ReadIntSafe(R: TRegistry; const Name: String; Default: Integer): Integer;
begin
  Result := Default;
  try
    if not R.ValueExists(Name) then
      Exit;
    case R.GetDataType(Name) of
      rdInteger: Result := R.ReadInteger(Name);
      rdString, rdExpandString: Result := StrToIntDef(Trim(R.ReadString(Name)), Default);
    end;
  except
    Result := Default;
  end;
end;

{ ===========================================================================
  ReadBoolSafe  (function)
  Parameters:
    R: TRegistry - the open registry key
    const Name: String - the value's name
    Default: Boolean - what to give if it is not there
  Returns:
    Boolean - the value
  Notes:
    Reads a yes/no value from the registry; the default if it is missing or cannot be read.
  =========================================================================== }
function ReadBoolSafe(R: TRegistry; const Name: String; Default: Boolean): Boolean;
begin
  Result := ReadIntSafe(R, Name, Ord(Default)) <> 0;
end;

{ ===========================================================================
  ReadTextSafe  (function)
  Parameters:
    R: TRegistry - the open registry key
    const Name: String - the value's name
    const Default: String - what to give if it is not there
  Returns:
    String - the text
  Notes:
    Reads a text value from the registry; the default if it is missing or cannot be read.
  =========================================================================== }
function ReadTextSafe(R: TRegistry; const Name: String; const Default: String): String;
begin
  Result := Default;
  try
    if R.ValueExists(Name) then
      Result := R.ReadString(Name);
  except
    Result := Default;
  end;
end;

{ ===========================================================================
  TAppSettings.Load  (procedure)
  Parameters:  none
  Notes:
    Reads the settings from the registry into the settings, starting from the defaults, so a
    value that is missing (the first run, or a new setting) keeps its default. The recently used
    files are read from MRU1 to MRU4 and packed to the front if any entry was empty. Any
    registry error leaves the defaults.
  =========================================================================== }
procedure TAppSettings.Load;
var
  R: TRegistry;
  i, n: Integer;
  S: String;
begin
  SetDefaults;
  try
    R := TRegistry.Create;
    try
      R.RootKey := HKEY_CURRENT_USER;
      if R.OpenKeyReadOnly(SettingsRegistryKey) then
      begin
        n := 0;
        for i := 1 to MRU_COUNT do
          if R.ValueExists(REG_MRU + IntToStr(i)) then
          begin
            S := ReadTextSafe(R, REG_MRU + IntToStr(i), '');
            if S <> '' then
            begin
              MRUFiles[n] := S;
              Inc(n);
            end;
          end;
        { the designs that were open: Session1 ... in order, packed to the front, and which of them was showing }
        n := 0;
        for i := 1 to SESSION_MAX do
          if R.ValueExists(REG_SESSION + IntToStr(i)) then
          begin
            S := ReadTextSafe(R, REG_SESSION + IntToStr(i), '');
            if S <> '' then
            begin
              SessionFiles[n] := S;
              Inc(n);
            end;
          end;
        { the symbol libraries in use: Library1 ... in order, packed to the front }
        n := 0;
        for i := 1 to LIBRARY_MAX do
          if R.ValueExists(REG_LIBRARY + IntToStr(i)) then
          begin
            S := ReadTextSafe(R, REG_LIBRARY + IntToStr(i), '');
            if S <> '' then
            begin
              LibraryFiles[n] := S;
              Inc(n);
            end;
          end;
        { the options: a value that is missing keeps its default }
        with Self do
        begin
          ShowGrid := ReadBoolSafe(R, REG_SHOWGRID, ShowGrid);
          SnapGrid := ReadBoolSafe(R, REG_SNAPGRID, SnapGrid);
          GridMm := StrToFloatDef(Trim(ReadTextSafe(R, REG_GRID, '')), GridMm, DotSettings);
          Units := ReadIntSafe(R, REG_UNITS, Units);
          AutoDrag := ReadBoolSafe(R, REG_AUTODRAG, AutoDrag);
          AutoSnap := ReadBoolSafe(R, REG_AUTOSNAP, AutoSnap);
          AutoJunction := ReadBoolSafe(R, REG_AUTOJUNC, AutoJunction);
          AutoSnapRange := ReadIntSafe(R, REG_AUTOSNAPRANGE, AutoSnapRange);
          AutoSaveMinutes := ReadIntSafe(R, REG_AUTOSAVE, AutoSaveMinutes);
          ShowPosition := ReadBoolSafe(R, REG_SHOWPOSITION, ShowPosition);
          ShowTextAlignment := ReadBoolSafe(R, REG_SHOWTEXTALIGN, ShowTextAlignment);
          ShowPositionBars := ReadBoolSafe(R, REG_SHOWPOSBARS, ShowPositionBars);
          ShowMouseBars := ReadBoolSafe(R, REG_SHOWMOUSEBARS, ShowMouseBars);
          LastPartsFile := ReadTextSafe(R, REG_PARTSFILE, LastPartsFile);
          PartsOpenFiles := ReadTextSafe(R, REG_PARTSOPEN, PartsOpenFiles);
          PartsRecentFiles := ReadTextSafe(R, REG_PARTSRECENT, PartsRecentFiles);
          PartsIconSize := ReadIntSafe(R, REG_PARTSICON, PartsIconSize);
          if (PartsIconSize < 16) or (PartsIconSize > 64) then
            PartsIconSize := 24;
          PartsWarningOff := ReadBoolSafe(R, REG_PARTSWARNING, PartsWarningOff);
          SymDeleteNoWarn := ReadBoolSafe(R, REG_SYMDELNOWARN, SymDeleteNoWarn);
          RulerUnits := ReadIntSafe(R, REG_RULERUNITS, RulerUnits);
          if (RulerUnits < -1) or (RulerUnits > 1) then
            RulerUnits := -1;
          ShowViewRulers := ReadBoolSafe(R, REG_SHOWVIEWRULERS, ShowViewRulers);
          ReopenDesigns := ReadBoolSafe(R, REG_REOPEN, ReopenDesigns);
          SymbolFontName := ReadTextSafe(R, REG_SYMFONTNAME, SymbolFontName);
          SymbolFontPoints := ReadIntSafe(R, REG_SYMFONTPOINTS, SymbolFontPoints);
          SymbolFontBold := ReadBoolSafe(R, REG_SYMFONTBOLD, SymbolFontBold);
          SymbolFontItalic := ReadBoolSafe(R, REG_SYMFONTITALIC, SymbolFontItalic);
          TextFontName := ReadTextSafe(R, REG_TEXTFONTNAME, TextFontName);
          TextFontPoints := ReadIntSafe(R, REG_TEXTFONTPOINTS, TextFontPoints);
          TextFontBold := ReadBoolSafe(R, REG_TEXTFONTBOLD, TextFontBold);
          TextFontItalic := ReadBoolSafe(R, REG_TEXTFONTITALIC, TextFontItalic);
          NewSheetBorder := ReadBoolSafe(R, REG_NEWSHEETBORDER, NewSheetBorder);
          NewSheetRulers := ReadBoolSafe(R, REG_NEWSHEETRULERS, NewSheetRulers);
          NewSheetCols := ReadIntSafe(R, REG_NEWSHEETCOLS, NewSheetCols);
          NewSheetRows := ReadIntSafe(R, REG_NEWSHEETROWS, NewSheetRows);
          NewSheetMarginMm := StrToFloatDef(Trim(ReadTextSafe(R, REG_NEWSHEETMARGIN, '')), NewSheetMarginMm, DotSettings);
          SessionActive := ReadIntSafe(R, REG_SESSIONACTIVE, SessionActive);
          BomType := ReadIntSafe(R, REG_BOMTYPE, BomType);
          BomHierarchical := ReadBoolSafe(R, REG_BOMHIER, BomHierarchical);
          BomPrefix := ReadBoolSafe(R, REG_BOMPREFIX, BomPrefix);
          BomAllSheets := ReadBoolSafe(R, REG_BOMSHEETS, BomAllSheets);
          BomAllAttrs := ReadBoolSafe(R, REG_BOMATTRS, BomAllAttrs);
          NetType := ReadIntSafe(R, REG_NETTYPE, NetType);
          NetPrefix := ReadBoolSafe(R, REG_NETPREFIX, NetPrefix);
          PartCheck := ReadBoolSafe(R, REG_PARTCHECK, PartCheck);
          PartCheckUnresolved := ReadIntSafe(R, REG_PARTCHECKUNRES, PartCheckUnresolved);
          if (PartCheckUnresolved < 0) or (PartCheckUnresolved > 2) then
            PartCheckUnresolved := 1;
          PartCheckOversized := ReadBoolSafe(R, REG_PARTCHECKOVER, PartCheckOversized);
          ErcWord := ReadIntSafe(R, REG_ERC, ErcWord) and $FFFF;      // (WORD) of the value, as TinyCAD reads it
          AnnotateType := ReadIntSafe(R, REG_ANNOTATE_TYPE, AnnotateType);
          AnnotateAllSheets := ReadBoolSafe(R, REG_ANNOTATE_SHEETS, AnnotateAllSheets);
          if (AnnotateType < 0) or (AnnotateType > 2) then
            AnnotateType := 1;
          PrintBandW := ReadBoolSafe(R, REG_PRINT_BANDW, PrintBandW);
          PrintNoSymText := ReadBoolSafe(R, REG_PRINT_NOSYMTEXT, PrintNoSymText);
          PrintNoSymFields := ReadBoolSafe(R, REG_PRINT_NOSYMFIELDS, PrintNoSymFields);
          PrintCenter := ReadBoolSafe(R, REG_PRINT_CENTER, PrintCenter);
          DarkMode := ReadBoolSafe(R, REG_DARK_MODE, DarkMode);
          NewDocPaper := Trim(ReadTextSafe(R, REG_NEWDOC_PAPER, NewDocPaper));
          if NewDocPaper = '' then
            NewDocPaper := 'ISO A4';
          NewDocLandscape := ReadBoolSafe(R, REG_NEWDOC_LANDSCAPE, NewDocLandscape);
          WinLeft := ReadIntSafe(R, REG_WIN_LEFT, WinLeft);
          WinTop := ReadIntSafe(R, REG_WIN_TOP, WinTop);
          WinWidth := ReadIntSafe(R, REG_WIN_WIDTH, WinWidth);
          WinHeight := ReadIntSafe(R, REG_WIN_HEIGHT, WinHeight);
          WinMaximized := ReadBoolSafe(R, REG_WIN_MAXIMIZED, WinMaximized);
          SplitLeftWidth := ReadIntSafe(R, REG_SPLIT_LEFT, SplitLeftWidth);
          SplitPreviewHeight := ReadIntSafe(R, REG_SPLIT_PREVIEW, SplitPreviewHeight);
          ExportType := ReadIntSafe(R, REG_BITMAP_TYPE, ExportType);
          ExportScale := ReadIntSafe(R, REG_BITMAP_SCALING, ExportScale);
          ExportRotate := ReadBoolSafe(R, REG_BITMAP_ROTATION, ExportRotate);
          if (ExportType < 0) or (ExportType > 3) then
            ExportType := 0;
          if (ExportScale < 1) or (ExportScale > 1000) then
            ExportScale := 100;
          { the scale is kept as text, as TinyCAD's GetDouble reads it (atof); a missing value, or one that is no use, is the default }
          if R.ValueExists(REG_PRINT_SCALE) then
          begin
            try
              PrintScale := PrintScaleValue(R.ReadString(REG_PRINT_SCALE));
            except
              PrintScale := PRINT_DEFAULT_SCALE;
            end;
          end;
          if (PrintScale <= 0) or (PrintScale > PRINT_MAX_SCALE) then
            PrintScale := PRINT_DEFAULT_SCALE;     // (a scale of 0 would fail printing)
          if (BomType < 0) or (BomType > 2) then
            BomType := 0;
          if (NetType < 0) or (NetType > 6) then
            NetType := 0;
          { what could not be right is put right: a grid has a size, the units are one of the two, the interval is 0 or 1 to 60 minutes }
          if GridMm <= 0 then
            GridMm := 2.0;
          if (Units < 0) or (Units > 1) then
            Units := 0;
          if AutoSnapRange < 1 then
            AutoSnapRange := 15;
          if (NewSheetCols < 1) or (NewSheetCols > 26) then
            NewSheetCols := 7;
          if (NewSheetRows < 1) or (NewSheetRows > 26) then
            NewSheetRows := 5;
          if (NewSheetMarginMm < 0) or (NewSheetMarginMm > 100) then
            NewSheetMarginMm := 6.35;
          if AutoSaveMinutes < 0 then
            AutoSaveMinutes := 0;
          if AutoSaveMinutes > 60 then
            AutoSaveMinutes := 60;
        end;
        { the colors the user has changed (only those are kept, as TinyCAD does) }
        for i := UC_WIRE to UC_NOTETEXT_TEXT do
          if R.ValueExists(TUserColors.TagNameOf(i)) then
            UserColorOverride[i] := Int64(Cardinal(ReadIntSafe(R, TUserColors.TagNameOf(i), 0)) and $FFFFFF);
        { the table editor's window (none kept: TableWidth 0) }
        if R.ValueExists(REG_TABLE_WIDTH) then
        begin
          TableLeft := ReadIntSafe(R, REG_TABLE_LEFT, 0);
          TableTop := ReadIntSafe(R, REG_TABLE_TOP, 0);
          TableWidth := ReadIntSafe(R, REG_TABLE_WIDTH, 0);
          TableHeight := ReadIntSafe(R, REG_TABLE_HEIGHT, 0);
        end;
        R.CloseKey;
      end;
    finally
      R.Free;
    end;
  except
    SetDefaults;
  end;
end;

{ ===========================================================================
  TAppSettings.Save  (procedure)
  Parameters:  none
  Notes:
    Writes every field of the settings to the registry, creating the key if it is not there:
    the recently used files as MRU1 to MRU4 (a value is deleted when its entry is empty). A
    registry error is ignored.
  =========================================================================== }
procedure TAppSettings.Save;
var
  R: TRegistry;
  i, n: Integer;
  Name: String;
begin
  if FFinal then
    Exit;     { (the program is closing: what was kept by SaveFinal stays) }
  if FHold > 0 then
  begin
    FPending := True;
    Exit;     { (Release saves once) }
  end;
  Inc(FWrites);
  try
    R := TRegistry.Create;
    try
      R.RootKey := HKEY_CURRENT_USER;
      if R.OpenKey(SettingsRegistryKey, True) then
      begin
        for i := 0 to MRU_COUNT - 1 do
        begin
          Name := REG_MRU + IntToStr(i + 1);
          if MRUFiles[i] <> '' then
            R.WriteString(Name, MRUFiles[i])
          else if R.ValueExists(Name) then
            R.DeleteValue(Name);
        end;
        with Self do
        begin
          R.WriteBool(REG_SHOWGRID, ShowGrid);
          R.WriteBool(REG_SNAPGRID, SnapGrid);
          R.WriteString(REG_GRID, FloatToStr(GridMm, DotSettings));
          R.WriteInteger(REG_UNITS, Units);
          R.WriteBool(REG_AUTODRAG, AutoDrag);
          R.WriteBool(REG_AUTOSNAP, AutoSnap);
          R.WriteBool(REG_AUTOJUNC, AutoJunction);
          R.WriteInteger(REG_AUTOSNAPRANGE, AutoSnapRange);
          R.WriteInteger(REG_AUTOSAVE, AutoSaveMinutes);
          R.WriteBool(REG_SHOWPOSITION, ShowPosition);
          R.WriteBool(REG_SHOWTEXTALIGN, ShowTextAlignment);
          R.WriteBool(REG_SHOWPOSBARS, ShowPositionBars);
          R.WriteBool(REG_SHOWMOUSEBARS, ShowMouseBars);
          R.WriteString(REG_PARTSFILE, LastPartsFile);
          R.WriteString(REG_PARTSOPEN, PartsOpenFiles);
          R.WriteString(REG_PARTSRECENT, PartsRecentFiles);
          R.WriteInteger(REG_PARTSICON, PartsIconSize);
          R.WriteBool(REG_PARTSWARNING, PartsWarningOff);
          R.WriteBool(REG_SYMDELNOWARN, SymDeleteNoWarn);
          R.WriteInteger(REG_RULERUNITS, RulerUnits);
          R.WriteBool(REG_SHOWVIEWRULERS, ShowViewRulers);
          R.WriteBool(REG_REOPEN, ReopenDesigns);
          R.WriteString(REG_SYMFONTNAME, SymbolFontName);
          R.WriteInteger(REG_SYMFONTPOINTS, SymbolFontPoints);
          R.WriteBool(REG_SYMFONTBOLD, SymbolFontBold);
          R.WriteBool(REG_SYMFONTITALIC, SymbolFontItalic);
          R.WriteString(REG_TEXTFONTNAME, TextFontName);
          R.WriteInteger(REG_TEXTFONTPOINTS, TextFontPoints);
          R.WriteBool(REG_TEXTFONTBOLD, TextFontBold);
          R.WriteBool(REG_TEXTFONTITALIC, TextFontItalic);
          R.WriteBool(REG_NEWSHEETBORDER, NewSheetBorder);
          R.WriteBool(REG_NEWSHEETRULERS, NewSheetRulers);
          R.WriteInteger(REG_NEWSHEETCOLS, NewSheetCols);
          R.WriteInteger(REG_NEWSHEETROWS, NewSheetRows);
          R.WriteString(REG_NEWSHEETMARGIN, FloatToStr(NewSheetMarginMm, DotSettings));
          R.WriteInteger(REG_BOMTYPE, BomType);
          R.WriteBool(REG_BOMHIER, BomHierarchical);
          R.WriteBool(REG_BOMPREFIX, BomPrefix);
          R.WriteBool(REG_BOMSHEETS, BomAllSheets);
          R.WriteBool(REG_BOMATTRS, BomAllAttrs);
          R.WriteInteger(REG_NETTYPE, NetType);
          R.WriteBool(REG_NETPREFIX, NetPrefix);
          R.WriteBool(REG_PARTCHECK, PartCheck);
          R.WriteInteger(REG_PARTCHECKUNRES, PartCheckUnresolved);
          R.WriteBool(REG_PARTCHECKOVER, PartCheckOversized);
          R.WriteInteger(REG_ERC, ErcWord);
          R.WriteInteger(REG_ANNOTATE_TYPE, AnnotateType);
          R.WriteBool(REG_ANNOTATE_SHEETS, AnnotateAllSheets);
          R.WriteBool(REG_PRINT_BANDW, PrintBandW);
          R.WriteBool(REG_PRINT_NOSYMTEXT, PrintNoSymText);
          R.WriteBool(REG_PRINT_NOSYMFIELDS, PrintNoSymFields);
          R.WriteBool(REG_PRINT_CENTER, PrintCenter);
          R.WriteBool(REG_DARK_MODE, DarkMode);
          R.WriteString(REG_NEWDOC_PAPER, NewDocPaper);
          R.WriteBool(REG_NEWDOC_LANDSCAPE, NewDocLandscape);
          R.WriteInteger(REG_WIN_LEFT, WinLeft);
          R.WriteInteger(REG_WIN_TOP, WinTop);
          R.WriteInteger(REG_WIN_WIDTH, WinWidth);
          R.WriteInteger(REG_WIN_HEIGHT, WinHeight);
          R.WriteBool(REG_WIN_MAXIMIZED, WinMaximized);
          R.WriteInteger(REG_SPLIT_LEFT, SplitLeftWidth);
          R.WriteInteger(REG_SPLIT_PREVIEW, SplitPreviewHeight);
          R.WriteInteger(REG_BITMAP_TYPE, ExportType);
          R.WriteInteger(REG_BITMAP_SCALING, ExportScale);
          R.WriteBool(REG_BITMAP_ROTATION, ExportRotate);
          R.WriteString(REG_PRINT_SCALE, FormatCG(PrintScale, 6, 0));      // (printf "%lg")
        end;
        { the designs that were open: written packed to the front, and the values of the slots no longer used taken away }
        n := 0;
        for i := 0 to SESSION_MAX - 1 do
          if SessionFiles[i] <> '' then
          begin
            Inc(n);
            R.WriteString(REG_SESSION + IntToStr(n), SessionFiles[i]);
          end;
        for i := n + 1 to SESSION_MAX do
          if R.ValueExists(REG_SESSION + IntToStr(i)) then
            R.DeleteValue(REG_SESSION + IntToStr(i));
        if (n > 0) and (SessionActive > 0) then
          R.WriteInteger(REG_SESSIONACTIVE, SessionActive)
        else if R.ValueExists(REG_SESSIONACTIVE) then
          R.DeleteValue(REG_SESSIONACTIVE);
        { the symbol libraries in use, packed to the front, the values of the slots no longer used taken away }
        n := 0;
        for i := 0 to LIBRARY_MAX - 1 do
          if LibraryFiles[i] <> '' then
          begin
            Inc(n);
            R.WriteString(REG_LIBRARY + IntToStr(n), LibraryFiles[i]);
          end;
        for i := n + 1 to LIBRARY_MAX do
          if R.ValueExists(REG_LIBRARY + IntToStr(i)) then
            R.DeleteValue(REG_LIBRARY + IntToStr(i));
        for i := UC_WIRE to UC_NOTETEXT_TEXT do
        begin
          Name := TUserColors.TagNameOf(i);
          if UserColorOverride[i] >= 0 then
            R.WriteInteger(Name, Integer(UserColorOverride[i]))
          else if R.ValueExists(Name) then
            R.DeleteValue(Name);
        end;
        if TableWidth > 0 then
        begin
          R.WriteInteger(REG_TABLE_LEFT, TableLeft);
          R.WriteInteger(REG_TABLE_TOP, TableTop);
          R.WriteInteger(REG_TABLE_WIDTH, TableWidth);
          R.WriteInteger(REG_TABLE_HEIGHT, TableHeight);
        end;
        R.CloseKey;
      end;
    finally
      R.Free;
    end;
  except
    { not being able to save the settings is not worth stopping the program for }
  end;
end;

{ ===========================================================================
  TAppSettings.MRUCount  (function)
  Parameters:  none
  Returns:
    Integer - a number from 0 to MRU_COUNT (4)
  Notes:
    How many recently used files there are.
  =========================================================================== }
function TAppSettings.MRUCount: Integer;
begin
  Result := 0;
  while (Result < MRU_COUNT) and (MRUFiles[Result] <> '') do
    Inc(Result);
end;

{ ===========================================================================
  TAppSettings.MRUFile  (function)
  Parameters:
    Index: Integer - position in the list, 0 for the newest
  Returns:
    String - its full name, or empty if there is none at that place
  Notes:
    One of the recently used files.
  =========================================================================== }
function TAppSettings.MRUFile(Index: Integer): String;
begin
  if (Index >= 0) and (Index < MRU_COUNT) then
    Result := MRUFiles[Index]
  else
    Result := '';
end;

{ ===========================================================================
  TAppSettings.MRURemove  (procedure)
  Parameters:
    const FileName: String - path of the file
  Notes:
    Takes a file out of the recently used list (names are compared as the system compares file
    names) and closes the gap. Does nothing if it is not there.
  =========================================================================== }
procedure TAppSettings.MRURemove(const FileName: String);
var
  i, n: Integer;
  Keep: array[0..MRU_COUNT - 1] of String;
begin
  n := 0;
  for i := 0 to MRU_COUNT - 1 do
    if (MRUFiles[i] <> '') and (not SameFileName(MRUFiles[i], ExpandFileName(FileName))) then
    begin
      Keep[n] := MRUFiles[i];
      Inc(n);
    end;
  for i := 0 to MRU_COUNT - 1 do
    if i < n then
      MRUFiles[i] := Keep[i]
    else
      MRUFiles[i] := '';
end;

{ ===========================================================================
  TAppSettings.MRUAdd  (procedure)
  Parameters:
    const FileName: String - path of the file
  Notes:
    Puts a file at the top of the recently used list. If it was in the list it moves up instead
    of being listed twice; the oldest file drops off the end when the list is full. A file
    without a name is ignored.
  =========================================================================== }
procedure TAppSettings.MRUAdd(const FileName: String);
var
  i: Integer;
  Full: String;
begin
  if Trim(FileName) = '' then
    Exit;
  Full := ExpandFileName(FileName);
  MRURemove(Full);
  for i := MRU_COUNT - 1 downto 1 do
    MRUFiles[i] := MRUFiles[i - 1];
  MRUFiles[0] := Full;
end;

{ ===========================================================================
  TAppSettings.Create  (constructor)
  Notes:
    Starts with the defaults (Load reads what was kept).
  =========================================================================== }
constructor TAppSettings.Create;
begin
  inherited Create;
  SetDefaults;
end;

{ ===========================================================================
  TAppSettings.RememberWindow  (procedure)
  Parameters:
    AForm: TForm - the main window
    ALeftWidth, APreviewHeight: Integer - the library panel's width and its preview's height (pixels)
  Notes:
    A maximized (or minimized) window keeps its restored place and size, so it comes back to them when it is restored.
  =========================================================================== }
procedure TAppSettings.RememberWindow(AForm: TForm; ALeftWidth, APreviewHeight: Integer);
begin
  WinMaximized := AForm.WindowState = wsMaximized;
  if AForm.WindowState = wsNormal then
  begin
    WinLeft := AForm.Left;
    WinTop := AForm.Top;
    WinWidth := AForm.Width;
    WinHeight := AForm.Height;
  end
  else
  begin
    WinLeft := AForm.RestoredLeft;
    WinTop := AForm.RestoredTop;
    WinWidth := AForm.RestoredWidth;
    WinHeight := AForm.RestoredHeight;
  end;
  SplitLeftWidth := ALeftWidth;
  SplitPreviewHeight := APreviewHeight;
end;

{ ===========================================================================
  TAppSettings.RestoreWindow  (procedure)
  Parameters:
    AForm: TForm - the main window
    ALeftPanel, APreview: TControl - the library panel (its width) and its preview (its height)
  Notes:
    The window goes where it was left when that is still on a screen (FitSavedWindow), otherwise it keeps the designed place and the saved size; it is
    maximized when it was. The panel is kept 100 to (client width - 300) pixels wide, the preview 40 to (panel height - 100) high. Nothing is
    changed when nothing was kept.
  =========================================================================== }
procedure TAppSettings.RestoreWindow(AForm: TForm; ALeftPanel, APreview: TControl);
var
  Works: array of TRect;
  Fit: TRect;
  i: Integer;
begin
  if (WinWidth > 0) and (WinHeight > 0) then
  begin
    SetLength(Works, Screen.MonitorCount);
    for i := 0 to Screen.MonitorCount - 1 do
      Works[i] := Screen.Monitors[i].WorkareaRect;
    if FitSavedWindow(Rect(WinLeft, WinTop, WinLeft + WinWidth, WinTop + WinHeight), Works, 800, 500, Fit) then
    begin
      AForm.Position := poDesigned;
      AForm.SetBounds(Fit.Left, Fit.Top, Fit.Right - Fit.Left, Fit.Bottom - Fit.Top);
    end
    else
      AForm.SetBounds(AForm.Left, AForm.Top, Fit.Right - Fit.Left, Fit.Bottom - Fit.Top);
    if WinMaximized then
      AForm.WindowState := wsMaximized;
  end;
  if SplitLeftWidth > 0 then
    ALeftPanel.Width := Max(100, Min(SplitLeftWidth, Max(100, AForm.ClientWidth - 300)));
  if SplitPreviewHeight > 0 then
    APreview.Height := Max(40, Min(SplitPreviewHeight, Max(40, ALeftPanel.Height - 100)));
end;

{ ===========================================================================
  TAppSettings.ApplyEditDefaults  (procedure)
  Notes:
    The grid, units, auto drag / snap / junction and the symbol and text fonts of the settings become what a new design starts with.
  =========================================================================== }
procedure TAppSettings.ApplyEditDefaults;
begin
  EditDefaults.ShowGrid := ShowGrid;
  EditDefaults.SnapGrid := SnapGrid;
  EditDefaults.GridMm := GridMm;
  EditDefaults.Units := Units;
  EditDefaults.AutoDrag := AutoDrag;
  EditDefaults.AutoSnap := AutoSnap;
  EditDefaults.AutoJunction := AutoJunction;
  EditDefaults.AutoSnapRange := AutoSnapRange;
  EditDefaults.SymbolFontName := SymbolFontName;
  EditDefaults.SymbolFontPoints := SymbolFontPoints;
  EditDefaults.SymbolFontBold := SymbolFontBold;
  EditDefaults.SymbolFontItalic := SymbolFontItalic;
  EditDefaults.TextFontName := TextFontName;
  EditDefaults.TextFontPoints := TextFontPoints;
  EditDefaults.TextFontBold := TextFontBold;
  EditDefaults.TextFontItalic := TextFontItalic;
end;

{ ===========================================================================
  TAppSettings.SetSession  (procedure)
  Parameters:
    const Files: array of String - the open designs' files, in order ('' for one never saved: left out)
    ActiveIndex: Integer - which of them (from 0) was showing, -1 none
  Notes:
    Kept only when ReopenDesigns is on (else the session is cleared); at most SESSION_MAX files. Not saved here (Save does that).
  =========================================================================== }
procedure TAppSettings.SetSession(const Files: array of String; ActiveIndex: Integer);
var
  i, n: Integer;
begin
  for i := 0 to SESSION_MAX - 1 do
    SessionFiles[i] := '';
  SessionActive := 0;
  if ReopenDesigns then
  begin
    n := 0;
    for i := 0 to High(Files) do
      if (Files[i] <> '') and (n < SESSION_MAX) then
      begin
        SessionFiles[n] := Files[i];
        Inc(n);
        if i = ActiveIndex then
          SessionActive := n;
      end;
  end;
end;

{ ===========================================================================
  TAppSettings.SessionToOpen  (function)
  Parameters:
    out ActiveFile: String - the one to show ('' none)
  Returns:
    TStringArray - the designs kept by SetSession whose files are still there (none when ReopenDesigns is off)
  =========================================================================== }
function TAppSettings.SessionToOpen(out ActiveFile: String): TStringArray;
var
  i: Integer;
begin
  SetLength(Result, 0);
  ActiveFile := '';
  if ReopenDesigns then
  begin
    if (SessionActive >= 1) and (SessionActive <= SESSION_MAX) then
      ActiveFile := SessionFiles[SessionActive - 1];
    for i := 0 to SESSION_MAX - 1 do
      if (SessionFiles[i] <> '') and FileExists(SessionFiles[i]) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := SessionFiles[i];
      end;
  end;
end;

{ ===========================================================================
  TAppSettings.SetLibraryFiles  (procedure)
  Parameters:
    const Files: array of String - the symbol libraries in use, in order (at most LIBRARY_MAX are kept)
  =========================================================================== }
procedure TAppSettings.SetLibraryFiles(const Files: array of String);
var
  i: Integer;
begin
  for i := 0 to LIBRARY_MAX - 1 do
    if i <= High(Files) then
      LibraryFiles[i] := Files[i]
    else
      LibraryFiles[i] := '';
end;

{ ===========================================================================
  TAppSettings.PartsFilesToOpen  (function)
  Returns:
    TStringArray - PartsOpenFiles (| between them), else LastPartsFile; the ones that are still there, in order, with LastPartsFile last when it is
    one of them (so it is the one shown)
  =========================================================================== }
function TAppSettings.PartsFilesToOpen: TStringArray;
var
  T, Item: String;
  n: Integer;

  procedure Put(const AFile: String);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := AFile;
  end;

begin
  SetLength(Result, 0);
  T := PartsOpenFiles;
  if T = '' then
    T := LastPartsFile;
  while T <> '' do
  begin
    n := Pos('|', T);
    if n = 0 then
    begin
      Item := T;
      T := '';
    end
    else
    begin
      Item := Copy(T, 1, n - 1);
      T := Copy(T, n + 1, MaxInt);
    end;
    if (Item <> '') and FileExists(Item) then
      Put(Item);
  end;
end;

{ ===========================================================================
  TAppSettings.GetTheme  (function)
  Returns:
    TLDTheme - themeDark when DarkMode is on, else themeLight
  =========================================================================== }
function TAppSettings.GetTheme: TLDTheme;
begin
  if DarkMode then
    Result := themeDark
  else
    Result := themeLight;
end;

{ ===========================================================================
  TAppSettings.SetTheme  (procedure)
  Parameters:
    ATheme: TLDTheme - the theme to keep (as DarkMode)
  =========================================================================== }
procedure TAppSettings.SetTheme(ATheme: TLDTheme);
begin
  DarkMode := ATheme = themeDark;
end;

{ ===========================================================================
  TAppSettings.Hold  (procedure)
  Notes:
    From now until the matching Release, Save only notes that the settings are to be saved.
  =========================================================================== }
procedure TAppSettings.Hold;
begin
  Inc(FHold);
end;

{ ===========================================================================
  TAppSettings.Release  (procedure)
  Notes:
    Ends a Hold; the last Release saves once when a Save was asked for meanwhile.
  =========================================================================== }
procedure TAppSettings.Release;
begin
  if FHold > 0 then
    Dec(FHold);
  if (FHold = 0) and FPending then
  begin
    FPending := False;
    Save;
  end;
end;

{ ===========================================================================
  TAppSettings.SaveFinal  (procedure)
  Notes:
    Saves now (even when held) and stops every later save of this run.
  =========================================================================== }
procedure TAppSettings.SaveFinal;
begin
  if not FFinal then
  begin
    FHold := 0;
    FPending := False;
    Save;
    FFinal := True;
  end;
end;

initialization
  DotSettings := DefaultFormatSettings;
  DotSettings.DecimalSeparator := '.';

finalization
  { (after the windows: Application frees them before the units are finalized, and the main window saves the settings as it goes) }
  FreeAndNil(AppSettings);

end.
