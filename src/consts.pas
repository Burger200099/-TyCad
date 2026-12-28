// SPDX-License-Identifier: LGPL-2.1-or-later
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
  lVerMinor    = 12;  //month
  lVerRev      = 13;  //day

  // where the printer's own properties window is put in the Print dialog: this far from the dialog's left and top edges (pixels; see osver.PrinterDlgTryPlace)
  PrinterPropertiesOffsetLeft = 30;
  PrinterPropertiesOffsetTop  = 40;

  // the strip of tabs above the open documents (UDocTabs), in pixels at 96 dpi
  ViewRulerSize    = 18;   // the thickness of the rulers round the drawing area (at 96 dpi)
  DocTabHeight     = 24;   // the tabs' height; the strip is two taller, so the current tab's top line has room
  DocTabMinWidth   = 70;
  DocTabMaxWidth   = 220;  // a longer name is cut with ...
  DocTabPadLeft    = 8;    // before the name
  DocTabGap        = 6;    // between the name and the close glyph
  DocTabPadRight   = 6;    // after the close glyph
  DocTabArrowWidth = 20;   // each of the two scroll arrows shown when the tabs do not all fit
  DocTabScrollStep = 90;   // what one click on an arrow or one turn of the mouse wheel moves the tabs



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
  StatusBarWidth: array [0..5] of integer = (290, 140, 170, -1, 35, 15); // in px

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


type
  TRibbonTheme = record
    HeaderColor: TColor;
    HoverColor: TColor;
    SelectedColor: TColor;
    TextColor: TColor;
    SelectedTextColor: TColor;
    ContentColor: TColor;
    ContentTextColor: TColor;
    SpecialColor1: TColor;
    SpecialColorHover1: TColor;
    SpecialTextColor1: TColor;
    SpecialSelectedTextColor1: TColor;
    SpecialColor2: TColor;
    SpecialColorHover2: TColor;
    SpecialTextColor2: TColor;
    SpecialSelectedTextColor2: TColor;
    SpecialColor3: TColor;
    SpecialColorHover3: TColor;
    SpecialTextColor3: TColor;
    SpecialSelectedTextColor3: TColor;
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
      ContentTextColor:  $00202020;
      // Lavender
      SpecialColor1:      $00F3E2EA;  // #EAE2F3
      SpecialColorHover1: $00EBC5D8;  // #D8C5EB
      SpecialTextColor1:  $00FFC6DC;  // #2B579A
      SpecialSelectedTextColor1: $00A55079;  // #7950A5
      // Pink-Purple
      SpecialColor2:      $00EEE2F2;  // #F2E2EE
      SpecialColorHover2: $00E0C6EA;  // #EAC6E0
      SpecialTextColor2:  $00E7BCFF;  // #802D70
      SpecialSelectedTextColor2: $00823FA1;  // #A13F82
      // Dusty Rose
      SpecialColor3:      $00E8E5F4;  // #F4E5E8
      SpecialColorHover3: $00D1CBEB;  // #EBCBD1
      SpecialTextColor3:  $00C5C5FF;   // #914A45
      SpecialSelectedTextColor3: $005C4DA3  // #A34D5C
    ),
    // 1: Dark
    (
      HeaderColor:       $00202020;
      HoverColor:        $003E3E3E;
      SelectedColor:     $002D2D2D;
      TextColor:         $00DCDCDC;
      SelectedTextColor: $00F5AF6E;
      ContentColor:      $002D2D2D;
      ContentTextColor:  $00DCDCDC;
      // Lavender
      SpecialColor1:     $00473039;  // #393047
      SpecialColorHover1: $00654354;  // #544365
      SpecialTextColor1: $00F0B9D2;  // #D2B9F0
      SpecialSelectedTextColor1: $00E09AB9;  // #B99AE0
      // Pink-Purple
      SpecialColor2:     $00402D45;  // #452D40
      SpecialColorHover2: $005D4265;  // #65425D
      SpecialTextColor2: $00DFB5F0;  // #F0B5DF
      SpecialSelectedTextColor2: $00CB9BE5;  // #E59BCB
      // Dusty Rose
      SpecialColor3:     $00373249;  // #493237
      SpecialColorHover3: $004D4569;  // #69454D
      SpecialTextColor3: $00C5BDF0;   // #F0BDC5
      SpecialSelectedTextColor3: $00AAA0E4  // #E4A0AA
    )
  );

  GridSizeMM: array[0..6] of integer = (500, 1000, 1270, 2000, 2540, 5000, 10000);  // divided by 1000

const
  { Line styles of lines, polygons, rectangles, circles and ellipses (the Windows pen style TinyCAD stores): 0 solid, 1 dash, 2 dot, 3 dash-dot, 4 dash-dot-dot, and
    LINESTYLE_DASH50, a dash with a gap as long as the dash (TyCAD only; stored as 6, which TinyCAD draws solid). It is the sixth choice of the Style list. }
  LINESTYLE_DASH50 = 6;
  { The dashes the program draws itself, each row on, off, on, off ...; DASH_PATTERN_LEN says how many entries of a row are used. Rows: 1 dash, 2 dot, 3 dash-dot,
    4 dash-dot-dot, 5 the 50 % dash.
    DASH_PATTERN_THIN, in screen pixels, is for a line one pixel wide; only row 5 is used (styles 1 to 4 of a thin line are dashed by the system, as before).
    DASH_PATTERN_WIDE, in pen widths, is for a wider line (a thick line, or any line when printing or exporting a picture).
    Larger numbers = longer dashes / more space between them. }
  DASH_PATTERN_THIN: array[1..5, 0..5] of Integer = ((5, 2, 5, 2, 5, 2), (1, 2, 1, 2, 1, 2), (5, 2, 1, 2, 5, 2), (5, 2, 1, 2, 1, 2), (8, 8, 8, 8, 8, 8));
  DASH_PATTERN_WIDE: array[1..5, 0..5] of Integer = ((5, 2, 5, 2, 5, 2), (1, 2, 1, 2, 1, 2), (5, 2, 1, 2, 5, 2), (5, 2, 1, 2, 1, 2), (4, 4, 4, 4, 4, 4));
  DASH_PATTERN_LEN: array[1..5] of Integer = (2, 2, 4, 6, 2);

implementation

end.
