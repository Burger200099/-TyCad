unit consts;

{$mode ObjFPC}{$H+}

interface

uses Graphics;


const
  lAppName     = 'TyCAD Electrical';
  lTarget      = {$IFDEF CPU86} 'x86'; {$ELSE} {$IFDEF CPUAMD64} 'x64'; {$ELSE} {$IFDEF CPUX64} 'x64'; {$ELSE}
   {$IFDEF CPUX86_64} 'x64'; {$ELSE} {$IFDEF CPUARM} '32-bit ARM'; {$ELSE} {$IFDEF CPU64} '64-bit ARM'; {$ENDIF}
   {$ENDIF} {$ENDIF} {$ENDIF} {$ENDIF} {$ENDIF}
//  lCopyright   = lAppName + ' ' + lTarget + ' © Copyright 2022-2026' + sLineBreak + 'Eric Hoffman, HPL Software';
  lVerMajor    = 26;  //year
  lVerMinor    = 10;  //month
  lVerRev      = 4;  //day



  sLineBreak = //AnsiString(#13#10);
               {$IFDEF LINUX} AnsiChar(#10); {$ENDIF}
               {$IFDEF MSWINDOWS} AnsiString(#13#10); {$ENDIF}
               {$IFDEF ANDROID} AnsiChar(#10); {$ENDIF}

  lCopyright = 'This program is a derivative of TinyCAD, which is licensed under the' + sLineBreak +
               'GNU Lesser General Public License (LGPL), version 2.1.' + sLineBreak + sLineBreak +
               'TyCAD Electrical Copyright © 2026 Eric Hoffman' + sLineBreak + sLineBreak +
               'This software includes translations of TinyCAD source. A copy of the' + sLineBreak +
               'LGPL license is included with this distribution/software.';



{*********** status bar percentages **********************}
const
  StatusBarWidth: array [0..5] of integer = (290, 140, 170, -1, 70, 15); // in px
  StatusBarScale: array [0..4] of byte = (25, 15, 23, 48, 4);  // in percentages

{*********** the Properties panels of the ribbon (TfrmMain.BuildEditors) **********************}
const
  TOOLPROP_BASE = 1000;      // the Tag of a tool property's editor is this plus its index (a selection's editors have the index alone)
  PropLeft = 5;              // the Properties panel: the first editor starts 5 pixels from its left
  PropTop = 5;               // ... and the first row starts 5 pixels from the top
  PropGap = 20;              // between one property (column) and the next
  PropPairGap = 8;           // between a property's caption and its editor
  PropRowsPerColumn = 2;     // properties are placed two to a column: one in the first row, one in the second
  PropRowHeight = 36;        // the height of a row: an editor or caption shorter than this is centred on the middle of the row
  PropRowStep = 51;          // from the top of one row to the top of the next (the second row starts at 56)
  PropCaptionPad = 4;        // added to the width of a caption's text, so the colon is not cut off
  PropCaptionHeightPad = 2;  // added to the height of a caption's text
  PropEditHeight = 28;       // the height of every editor except the check box
  PropTextWidth = 134;       // the width of a text box (TEdit)
  PropNumWidth = 60;         // the width of a number box (TSpinEdit and TFloatSpinEdit)
  PropComboWidth = 134;      // the width of a drop-down list
  PropLineStyleExtra = 60;   // a line style drop-down is as wide as the pictures of the line styles plus this (room for the arrow)
  PropCheckWidth = 30;       // the width of a check box (it has no caption of its own: the caption is the label before it)
  PropCheckHeight = 24;      // ... and its height
  PropColorWidth = 60;       // the width of a color button
  PropColorBorder = 2;       // the border round the color shown in a color button
  PropColorSwatch = 16;      // the size of the square of color in a color button
  PropIntMin = -100000;      // the smallest whole number a number box takes (the object clamps it to what suits the property)
  PropIntMax = 100000;       // ... and the largest
  PropIntStep = 1;           // how much an arrow of a whole number box changes it
  PropFloatMin = -100000;    // the smallest fractional number a number box takes
  PropFloatMax = 100000;     // ... and the largest
  PropFloatStep = 0.1;       // how much an arrow of a fractional number box changes it
  PropFloatDecimals = 3;     // decimals shown in a fractional number box
  PropSpinDelay = 600;       // milliseconds after the last change in a number box before it is applied (typing 12 does not apply 1 on the way; an arrow applies by itself)
  { the order a button for a direction goes through (clockwise), and the first picture of the directions in the image list of the frame that has the button (Up is that one, Right the next ...) }
  PropDirRotation = 'Up|Right|Down|Left';
  PropDirGlyph = 5;


  // Registry Keys and values
  REG_HPLSOFT_KEY = 'SOFTWARE\HPL Software\TyCAD Electrical';
  REG_AUTOSTRINGS = 'AutoComplete';
  REG_SETTINGS    = 'Settings';
  REG_MODE        = 'Mode';

type
  TRibbonTheme = record
    HeaderColor: TColor;
    HoverColor: TColor;
    SelectedColor: TColor;
    TextColor: TColor;
    SelectedTextColor: TColor;
    ContentColor: TColor;
    ContentTextColor: TColor;
  end;

  TLDTheme = (themeLight, themeDark);

const
  // TColor hexadecimal format: $00BBGGRR
  RibbonThemes: array[0..1] of TRibbonTheme = (
    // 0: Light
    (
      HeaderColor:       $009A572B;
      HoverColor:        $00B16F41;
      SelectedColor:     $00FFFFFF;
      TextColor:         $00FFFFFF;
      SelectedTextColor: $009A572B;
      ContentColor:      $00FFFFFF;
      ContentTextColor:  $00202020
    ),
    // 1: Dark
    (
      HeaderColor:       $00202020;
      HoverColor:        $003E3E3E;
      SelectedColor:     $002D2D2D;
      TextColor:         $00DCDCDC;
      SelectedTextColor: $00F5AF6E;
      ContentColor:      $002D2D2D;
      ContentTextColor:  $00DCDCDC
    )
  );

  GridSizeMM: array[0..6] of integer = (500, 1000, 1270, 2000, 2540, 5000, 10000);  // divided by 1000

{*********** program settings **********************}
{ Every setting of the program that is kept between runs is a field of ProgramSettings. USettings saves and loads
  them with TRegistry under HKEY_CURRENT_USER\REG_HPLSOFT_KEY, each field as a value of its own. }
const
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
  REG_ERC = 'ERC';                  // the design rules check: which checks are on, as a WORD (default 0xffff)
  REG_ANNOTATE_TYPE = 'Annotate.type';          // Generate Symbol References: which references (0 all, 1 un-numbered, 2 matching), default 1
  REG_ANNOTATE_SHEETS = 'Annotate.allsheets';   // ... and whether it covers all the sheets, default on
  REG_PRINT_SCALE = 'PrintScaleFactor';         // Print: the scale, per cent, kept as text ("%lg"), default 100
  REG_DARK_MODE = 'DarkMode';                   // the ribbon theme: dark (1) or light (0, the default)
  REG_BITMAP_TYPE = 'BitmapType';               // Export Image (TinyCAD's own names): 0 colour PNG, 1 black and white PNG, 2 colour SVG, 3 black and white SVG (TinyCAD: 2 and 3 are metafiles)
  REG_BITMAP_SCALING = 'BitmapScaling';         // ... the scale of a PNG, per cent, 1 to 1000, default 100
  REG_BITMAP_ROTATION = 'BitmapRotation';       // ... a PNG turned a quarter turn, default off
  REG_NEWDOC_PAPER = 'NewDocPaper';             // New Document: the paper size last chosen (its name in the paper table), default ISO A4
  REG_NEWDOC_LANDSCAPE = 'NewDocLandscape';     // ... and whether it was landscape, default on
  REG_PRINT_BANDW = 'PrintBandW';               // ... and whether it prints in black and white, default off
  REG_LIBRARY = 'Library';          // the symbol libraries in use: Library1 ... in order (TinyCAD keeps one comma separated value, "Libraries"; a path may hold a comma)
  LIBRARY_MAX = 100;                // how many libraries are remembered
  SESSION_MAX = 20;                 // how many designs are remembered
type
  TProgramSettings = record
    MRUFiles: array[0..MRU_COUNT - 1] of String;   // recently used files, newest first; unused entries are empty
    { the Options dialog: what a new design starts with (a design that is opened keeps what its file says where the file says it) }
    ShowGrid, SnapGrid: Boolean;
    GridMm: Double;                    // the grid spacing in millimetres
    Units: Integer;                    // 0 millimetres, 1 inches
    AutoDrag, AutoSnap, AutoJunction: Boolean;
    AutoSnapRange: Integer;            // how close counts as on a pin, in design units
    AutoSaveMinutes: Integer;          // 1 to 60 minutes between automatic saves; 0 for none
    ShowPosition: Boolean;             // the Position bar (pointer position, snap and grid size) is shown
    ReopenDesigns: Boolean;            // open the designs that were open last time when the program starts (an addition: TinyCAD does not)
    SessionFiles: array[0..SESSION_MAX - 1] of String;   // the files of the designs that were open when the program was last closed, in order; unused entries are empty
    LibraryFiles: array[0..LIBRARY_MAX - 1] of String;   // the symbol libraries in use (full paths of .TCLib files) in the order they were added; unused entries are empty
    SessionActive: Integer;            // which of them (from 1) was showing; 0 for none
    BomType: Integer;                  // the parts list dialog remembers its choices: 0 text file, 1 CSV file, 2 spreadsheet compatible CSV file
    BomHierarchical, BomPrefix, BomAllSheets, BomAllAttrs: Boolean;
    NetType: Integer;                  // the PCB export dialog remembers its format (0 TinyCAD, 1 PADS-PCB, 2 PADS-PCB-WITH-VALUE, 3 Eagle SCR, 4 Protel, 5 gEDA PCB, 6 XML)
    NetPrefix: Boolean;                // ... and the sheet-number prefix choice
    ErcWord: Integer;                  // the design rules check dialog's choices as TinyCAD's WORD (bit 0 duplicated references ... bit 10 unassigned reference designators); 65535 = all on
    AnnotateType: Integer;             // Generate Symbol References: 0 all references, 1 un-numbered, 2 matching
    AnnotateAllSheets: Boolean;        // ... and all the sheets
    PrintScale: Double;                // Print: the scale, per cent (100 = the sheet at its real size)
    PrintBandW: Boolean;               // ... and whether it prints everything in black
    ExportType: Integer;               // Export Image: the kind of file, 0 to 3 (see REG_BITMAP_TYPE)
    ExportScale: Integer;              // ... the scale of a PNG, per cent
    ExportRotate: Boolean;             // ... and whether a PNG is turned a quarter turn
    DarkMode: Boolean;                 // the window is in the dark theme (False: light)
    NewDocPaper: String;               // New Document: the paper size chosen last time (a name from the paper table); the dialog starts on it
    NewDocLandscape: Boolean;          // ... and its orientation
  end;
var
  ProgramSettings: TProgramSettings;

implementation

end.
