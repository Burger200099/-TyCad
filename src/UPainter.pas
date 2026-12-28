// SPDX-License-Identifier: LGPL-2.1-or-later
{ Draws a design sheet onto a TCanvas. This is the "Paint" half of the TinyCAD object classes,
  rewritten for the LCL canvas. Everything is positioned with the same TTransform the C++ code
  uses (zoom, origin, and the rotate/mirror/scale set up for a placed symbol), so symbols are drawn
  exactly where the data layer's geometry says they are.

  Fidelity notes: pin and power-symbol shapes, hatch patterns and note-text wrapping are close
  approximations of TinyCAD's, not pixel copies; text is drawn with whatever font the platform has
  in place of the named one (the data layer still measures text with its Arial-like metrics so
  that geometry matches the saved files).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UPainter;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Math, Types, UDPoint, UDrawTypes, UGeometry, UResources,
  IntfGraphics, FPImage, LazUTF8, UDrawingObjects, UTable, USymbols, UDesign, UPaper, UImageLoad, URevisions, UTitleBlock, UOrient, UBlockLayout, UBlockImage, UCustomFields, UEnclosure, USubpanel, UTermStrip;

{ The width in pixels of a grid dot: one screen pixel in the 1 px grid mode, else as many as the zoom is hundreds of per cent (at least 1) }
function GridDotSize(Zoom: Double; OnePx: Boolean): Integer;

type
  TPxArray = array of TPoint;      // points in pixels

  TSchematicPainter = class
  private
    FCanvas: TCanvas;
    FT: TTransform;
    FOpts: TDocOptionsBase;
    FSel: Boolean;
    FSelColor: TColor;
    FSkipStencils: Boolean;
    FPageW, FPageH: Integer;
    FPrinting, FAllBlack, FHideSymbolText, FHideSymbolFields: Boolean;
    FForceColor: Boolean;
    FFontOverride: TFontResource;      // a font to use instead of the font number (details block text with a font of its own); nil normally
    FCurSheet: TDesignSheet;       // the sheet being painted (PaintSheet / PaintObjects): an enclosure cover's drawing is read into its tables
    FTextRects: array of TRect;    // while a cover is drawn: where its texts went (screen), so a dimension's length is put where it covers none of them
    FPenW, FPenDash: Integer;      // the width in pixels and the style (0 solid .. 4, LINESTYLE_DASH50) the last SetPen asked for
    FForcedColor: Cardinal;
    function Px(const D: TDPoint): TPoint;
    function Dist(D: Double): Integer;
    function Col(C: Cardinal): TColor;
    procedure SetPen(Color: Cardinal; Thickness: Double; PenStyle: Integer);
    procedure Ln(const A, B: TDPoint);
    procedure DashedLn(const P1, P2: TPoint);
    function DashedPen: Boolean;
    procedure DashedPath(const Pts: array of TPoint; Closed: Boolean);
    procedure EllipsePath(L, T, R, B: Integer; out Pts: TPxArray);
    procedure RoundRectPath(L, T, R, B, Rad: Integer; out Pts: TPxArray);
    procedure Poly(const Pts: array of TPoint; Closed: Boolean);
    procedure FillBrush(FillNumber: Integer);
    procedure SetFont(FontNumber: Integer; Color: Cardinal; out ScreenHeight: Integer);
    procedure TextBox(const Str: String; const A, B: TDPoint; Rotated: Boolean; FontNumber: Integer; Color: Cardinal);
    procedure TextAt(const Str: String; const Anchor: TDPoint; Rotated: Boolean; FontNumber: Integer; Color: Cardinal);
    procedure TextAtTurn(const Str: String; const Anchor: TDPoint; Turn: Integer; FontNumber: Integer; Color: Cardinal);
    procedure PaintLine(O: TDrawLine);
    procedure ArrowHead(const Tip: TDPoint; Ux, Uy: Double);
    function MinDotRadius: Integer;
    procedure PaintJunction(O: TDrawJunction);
    procedure PaintNoConnect(O: TDrawNoConnect);
    procedure PaintError(O: TDrawError);
    procedure PaintSquare(O: TDrawSquare);
    procedure PaintPolygon(O: TDrawPolygon);
    procedure TextDir(const Str: String; const Anchor: TDPoint; Dir: Integer; FontNumber: Integer; Color: Cardinal);
    procedure AttachBox(const P: TDPoint);
    procedure PaintText(O: TDrawText);
    procedure PaintLabel(O: TDrawLabel);
    procedure PaintPower(O: TDrawPower);
    procedure PaintPin(O: TDrawPin);
    procedure PaintNote(O: TDrawNoteText);
    function WrapText(const S: String; Width: Integer): TStringList;
    procedure PaintMethod(O: TDrawMethod);
    procedure PaintHierarchicalSymbol(O: TDrawHierarchicalSymbol);
    procedure PaintLadder(O: TDrawLadder);
    procedure PaintRungGrid(O: TDrawRungGrid);
    procedure PaintBusSlash(O: TDrawBusSlash);
    procedure PaintRuler(O: TDrawRuler);
    procedure PaintMeasure(O: TDrawMeasure);
    procedure PaintCloud(O: TDrawCloud);
    procedure PaintTable(O: TDrawTable);
    procedure PaintEnclCover(O: TDrawEnclCover);
    procedure PaintSubpanel(O: TDrawSubpanel);
    procedure PaintDinRail(O: TDrawDinRail);
    procedure PaintTermStrip(O: TDrawTermStrip);
    function ReadDrawing(const ADrawing: String; out Ref: TDRect): TDrawingList;
    procedure PaintFitted(Objs: TDrawingList; const Ref, R: TDRect);
    { text of a height in design units (it grows with the zoom): HA 0 left, 1 centre, 2 right of P; VA 0 top, 1 middle, 2 bottom }
    procedure EnclMeasures(O: TDrawEnclCover);
    procedure EnclDrawing(O: TDrawEnclCover);
    function EnclDrawingLoad(O: TDrawEnclCover): Boolean;
    function EnclDrawn(O: TDrawEnclCover; Ob: TDrawingObject): Boolean;
    procedure ArcText(const S: String; const Centre: TDPoint; R, H: Double; Top: Boolean);
    procedure EnclText(const S: String; const P: TDPoint; H: Double; HA, VA: Integer; Color: Cardinal; Bold: Boolean; MaxW: Double = 0);
    procedure PaintRefText(O: TDrawRefText);
  private
    FOnePxDots: Boolean;
  public
    constructor Create(ACanvas: TCanvas; ATransform: TTransform);
    procedure PaintObject(Obj: TDrawingObject; Selected: Boolean);
    procedure PaintSheet(Sheet: TDesignSheet; Selected: TList);
    procedure PaintObjects(Sheet: TDesignSheet; Objects: TList);
    { The paper, its shadow, the border rectangle and a dot grid; the sheet's own objects are not drawn }
    procedure PaintPage(Sheet: TDesignSheet; ShowGrid: Boolean; const Viewport: TRect;
      const AFileName: String = ''; const ASheetsText: String = ''; const ADocNoText: String = '');
    procedure PaintTitleBlock(Sheet: TDesignSheet; const AFileName, ASheetsText, ADocNoText: String);
    procedure PaintExtendedBlock(Sheet: TDesignSheet);
    procedure PaintBlockLayout(Sheet: TDesignSheet; const AFileName, ASheetsText, ADocNoText: String);
    procedure PaintRulers(Sheet: TDesignSheet);
    procedure PaintPolygonHandles(Pg: TDrawPolygon);
    procedure PaintLineHandles(L: TDrawingObject);
    procedure PaintMetaFile(O: TDrawMetaFile);
    procedure PaintStencil(O: TDrawStencil);
    function ContextOrient: TOrient;
    procedure PaintResizeHandles(O: TDrawingObject; HandleSize: Double);
    procedure PaintGroupHandles(const B: TDRect; HandleSize: Double);
    procedure PaintErrorMarker(const P: TDPoint; Selected: Boolean);
    procedure PaintOriginMarker(const P: TDPoint; Chosen: Boolean = False);
    procedure DetailsText(Sheet: TDesignSheet; const Str: String; X, Y: Double; Centre, Vertical: Boolean; FontNumber: Integer; MaxWidth: Double = 0; Font: TFontResource = nil; Turn: Integer = 0; MidEllipsis: Boolean = False);
    property Transform: TTransform read FT;
    { when set, lines are drawn in this color instead of their own (the wire being drawn is red until it is confirmed) }
    procedure ForceLineColor(AColor: Cardinal);
    { drawing for a printer: no paper, shadow or grid, and no construction objects }
    { stencils (pictures laid on the sheet to draw over) are not part of the design: printing and exporting leave them out }
    property SkipStencils: Boolean read FSkipStencils write FSkipStencils;
    property Printing: Boolean read FPrinting write FPrinting;
    { True: the grid dots are one screen pixel at any zoom (for fine work on a symbol); False: as many pixels as the zoom is hundreds of per cent }
    property OnePxDots: Boolean read FOnePxDots write FOnePxDots;
    { every color drawn black (white fills stay white), as TinyCAD's "Print in black and white" }
    property AllBlack: Boolean read FAllBlack write FAllBlack;
    { True: symbol text objects (the designer's notes) are not drawn: the Print window's "Do not print symbol text" }
    property HideSymbolText: Boolean read FHideSymbolText write FHideSymbolText;
    { True: the fields of the symbols (reference, name, values) are not drawn: the Print window's "Do not print symbol fields" }
    property HideSymbolFields: Boolean read FHideSymbolFields write FHideSymbolFields;
  end;

implementation


uses UStrings, consts, UXMLReader;

{ ===========================================================================
  GridDotSize  (function)
  Parameters:
    Zoom: Double - number
    OnePx: Boolean - flag
  Returns:
    Integer
  Notes:
    TinyCAD draws a dot as many pixels wide as the zoom is whole hundreds of per cent; here it is two thirds of that (4 pixels at 600%), drawn round. The 1 px
    grid mode keeps it one pixel at any zoom, so the dots stay small when working close up on
    wire and pin alignment. It changes how the grid is drawn only, not the grid spacing or where
    things snap.
  =========================================================================== }
function GridDotSize(Zoom: Double; OnePx: Boolean): Integer;
begin
  if OnePx then
    Result := 1
  else
    Result := Max(1, Round(Zoom * 0.66));
end;

const
  cRULER_GUIDE = $C8C8C8;   // RGB(200,200,200) as in color.h
  cRULER_CLK = $808080;
  POWER_SIZE = 14;
  JUNCTION_R = 3;
  CONNECT_R = 4;

{ ===========================================================================
  TSchematicPainter.Create  (constructor)
  Parameters:
    ACanvas: TCanvas - the canvas to draw on
    ATransform: TTransform - converts design units to pixels; the painter does not own it
  Notes:
    Creates a painter that draws onto a canvas through a screen transform (zoom and origin).
  =========================================================================== }
constructor TSchematicPainter.Create(ACanvas: TCanvas; ATransform: TTransform);
begin
  inherited Create;
  FCanvas := ACanvas;
  FT := ATransform;
  FSelColor := TColor($0080FF); // orange (BGR)
end;

{ ===========================================================================
  TSchematicPainter.Px  (function)
  Parameters:
    const D: TDPoint - design point
  Returns:
    TPoint - the pixel position
  Notes:
    Converts a design point to a pixel position with the current transform.
  =========================================================================== }
function TSchematicPainter.Px(const D: TDPoint): TPoint;
begin
  Result := FT.Scale(D);
end;

{ ===========================================================================
  TSchematicPainter.Dist  (function)
  Parameters:
    D: Double - length in design units
  Returns:
    Integer - the length in pixels
  Notes:
    Converts a length in design units to pixels at the current zoom.
  =========================================================================== }
function TSchematicPainter.Dist(D: Double): Integer;
begin
  Result := Round(D * FT.GetZoomFactor);
end;

{ ===========================================================================
  TSchematicPainter.Col  (function)
  Parameters:
    C: Cardinal - the object's own color (Windows 0x00BBGGRR)
  Returns:
    TColor - the canvas color
  Notes:
    The color to draw with: the given color, or the orange selection color while drawing a
    selected object.
  =========================================================================== }
function TSchematicPainter.Col(C: Cardinal): TColor;
begin
  if FAllBlack then
    Result := clBlack
  else if FSel then
    Result := FSelColor
  else
    Result := TColor(C and $FFFFFF);
end;

{ ===========================================================================
  TSchematicPainter.SetPen  (procedure)
  Parameters:
    Color: Cardinal - pen color
    Thickness: Double - thickness in design units
    PenStyle: Integer - 0 solid, 1 dash, 2 dot, 3 dash-dot, 4 dash-dot-dot
  Notes:
    Sets the canvas pen from a color, thickness in design units and Windows dash style. The pen
    is at least 1 pixel wide; dashed styles only show on 1 pixel pens, as on Windows.
  =========================================================================== }
procedure TSchematicPainter.SetPen(Color: Cardinal; Thickness: Double; PenStyle: Integer);
var
  W: Integer;
begin
  { as TinyCAD's CContext::SelectPen: a pen of width 1 is one pixel at every zoom (wires, and the lines, polygons, circles and rectangles of the usual width), only
    a wider pen grows with the zoom - and on a printout or an exported picture (FPrinting) every pen does }
  if (Thickness > 1) or FPrinting then
    W := Max(1, Round(Thickness * FT.GetZoomFactor))
  else
    W := 1;
  FCanvas.Pen.Color := Col(Color);
  FCanvas.Pen.Width := W;
  FPenW := W; FPenDash := PenStyle;
  { Windows pen styles: 0 solid, 1 dash, 2 dot, 3 dash-dot, 4 dash-dot-dot (dashes need a 1 px pen) }
  if (W > 1) or (PenStyle = 0) then
    FCanvas.Pen.Style := psSolid
  else
    case PenStyle of
      1: FCanvas.Pen.Style := psDash;
      2: FCanvas.Pen.Style := psDot;
      3: FCanvas.Pen.Style := psDashDot;
      4: FCanvas.Pen.Style := psDashDotDot;
      { LINESTYLE_DASH50 is drawn by DashedPath, never by the system }
    else
      FCanvas.Pen.Style := psSolid;
    end;
end;

{ ===========================================================================
  TSchematicPainter.DashedLn  (procedure)
  Parameters:
    const P1: TPoint
    const P2: TPoint
  Notes:
    Draws a dashed, dotted, dash-dot or dash-dot-dot line with a pen wider than one pixel, which
    the system draws solid: the dashes are laid end to end along the line with the pen's width,
    each dash or gap from the patterns of consts.pas (DASH_PATTERN_THIN in pixels for a one pixel line, DASH_PATTERN_WIDE in pen widths); the 50 % dash at any width.
  =========================================================================== }
procedure TSchematicPainter.DashedLn(const P1, P2: TPoint);
begin
  DashedPath([P1, P2], False);
end;

{ ===========================================================================
  TSchematicPainter.DashedPen  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    True when the program draws the dashes itself (DashedPath, with the patterns of consts.pas): a dashed pen wider than a pixel, which the system draws
    solid, and the 50 % dash (LINESTYLE_DASH50) at any width, which the system has not got. Rectangles, ellipses and polygons are outlined with DashedPath then.
  =========================================================================== }
function TSchematicPainter.DashedPen: Boolean;
begin
  Result := ((FPenW > 1) and (FPenDash in [1..4])) or (FPenDash = LINESTYLE_DASH50);
end;

{ ===========================================================================
  TSchematicPainter.DashedPath  (procedure)
  Parameters:
    const Pts: array of TPoint
    Closed: Boolean - flag
  Notes:
    Draws the path with the pen's dash style the way DashedLn draws a line, but the pattern runs
    on from one side to the next round the corners instead of starting again on each.
  =========================================================================== }
procedure TSchematicPainter.DashedPath(const Pts: array of TPoint; Closed: Boolean);
var
  i, n, K, Unit_, Row: Integer;
  A, B: TPoint;
  Len, Pos, SegLen, Dx, Dy, Left: Double;
  Ink: Boolean;

  { the length of entry k of the pattern, in pixels: a one pixel line uses the pixel pattern, a wider one the pattern in pen widths (consts.pas) }
  function Step(k: Integer): Double;
  begin
    if FPenW <= 1 then
      Result := DASH_PATTERN_THIN[Row, k]
    else
      Result := DASH_PATTERN_WIDE[Row, k] * Unit_;
  end;

begin
  n := Length(Pts);
  if n >= 2 then
  begin
    Unit_ := Max(1, FPenW);
    if FPenDash = LINESTYLE_DASH50 then
      Row := 5
    else
      Row := FPenDash;
    FCanvas.Pen.Style := psSolid;
    K := 0;
    Ink := True;
    Left := Step(0);      // what is left of the dash or gap being drawn
    if Closed then
      Inc(n);
    for i := 0 to n - 2 do
    begin
      A := Pts[i];
      B := Pts[(i + 1) mod Length(Pts)];
      Dx := B.x - A.x;
      Dy := B.y - A.y;
      Len := Sqrt(Dx * Dx + Dy * Dy);
      if Len < 1 then
        Continue;
      Dx := Dx / Len;
      Dy := Dy / Len;
      Pos := 0;
      while Pos < Len do
      begin
        SegLen := Left;
        if Pos + SegLen > Len then
          SegLen := Len - Pos;
        if Ink then
        begin
          FCanvas.MoveTo(A.x + Round(Dx * Pos), A.y + Round(Dy * Pos));
          FCanvas.LineTo(A.x + Round(Dx * (Pos + SegLen)), A.y + Round(Dy * (Pos + SegLen)));
        end;
        Pos := Pos + SegLen;
        Left := Left - SegLen;
        if Left <= 0.0001 then
        begin
          K := (K + 1) mod DASH_PATTERN_LEN[Row];
          Ink := not Ink;
          Left := Step(K);
        end;
      end;
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.EllipsePath  (procedure)
  Parameters:
    L: Integer - whole number
    T: Integer - whole number
    R: Integer - the XML reader, positioned on this element
    B: Integer - a point, in design units
    out Pts: TPxArray - out: set by the call
  Notes:
    A closed outline of straight pieces, enough of them to look round at this size.
  =========================================================================== }
procedure TSchematicPainter.EllipsePath(L, T, R, B: Integer; out Pts: TPxArray);
var
  i, n: Integer;
  Cx, Cy, Rx, Ry: Double;
begin
  Cx := (L + R) / 2; Cy := (T + B) / 2;
  Rx := (R - L) / 2; Ry := (B - T) / 2;
  n := Max(24, Round(Pi * (Rx + Ry) / 3));
  SetLength(Pts, n);
  for i := 0 to n - 1 do
  begin
    Pts[i].x := Round(Cx + Rx * Cos(2 * Pi * i / n));
    Pts[i].y := Round(Cy + Ry * Sin(2 * Pi * i / n));
  end;
end;

{ ===========================================================================
  TSchematicPainter.RoundRectPath  (procedure)
  Parameters:
    L: Integer - whole number
    T: Integer - whole number
    R: Integer - the XML reader, positioned on this element
    B: Integer - a point, in design units
    Rad: Integer - whole number
    out Pts: TPxArray - out: set by the call
  Notes:
    A closed outline: straight sides and a quarter circle of 6 pieces on each corner. A radius
    too big for the box is made smaller.
  =========================================================================== }
procedure TSchematicPainter.RoundRectPath(L, T, R, B, Rad: Integer; out Pts: TPxArray);
var
  c, k, n: Integer;
  Cx, Cy: array[0..3] of Integer;
  Ang: Double;
begin
  Rad := Max(0, Min(Rad, Min((R - L) div 2, (B - T) div 2)));
  { centres of the corners: top left, top right, bottom right, bottom left }
  Cx[0] := L + Rad; Cy[0] := T + Rad;
  Cx[1] := R - Rad; Cy[1] := T + Rad;
  Cx[2] := R - Rad; Cy[2] := B - Rad;
  Cx[3] := L + Rad; Cy[3] := B - Rad;
  SetLength(Pts, 28);
  n := 0;
  for c := 0 to 3 do
    for k := 0 to 6 do
    begin
      Ang := Pi * (180 + 90 * c + 15 * k) / 180;
      Pts[n].x := Cx[c] + Round(Rad * Cos(Ang));
      Pts[n].y := Cy[c] + Round(Rad * Sin(Ang));
      Inc(n);
    end;
end;

{ ===========================================================================
  TSchematicPainter.Ln  (procedure)
  Parameters:
    const A: TDPoint - start
    const B: TDPoint - end
  Notes:
    Draws a line between two design points, including its last pixel (which LineTo leaves out).
  =========================================================================== }
procedure TSchematicPainter.Ln(const A, B: TDPoint);
var
  P1, P2: TPoint;
begin
  P1 := Px(A);
  P2 := Px(B);
  if DashedPen then
    DashedLn(P1, P2)       // (the dashes are drawn one by one, with the patterns of consts.pas)
  else
  begin
    FCanvas.MoveTo(P1.x, P1.y);
    FCanvas.LineTo(P2.x, P2.y);
    FCanvas.Pixels[P2.x, P2.y] := FCanvas.Pen.Color; // LineTo leaves out the last pixel
  end;
end;

{ ===========================================================================
  TSchematicPainter.Poly  (procedure)
  Parameters:
    const Pts: array of TPoint - the points in pixels
    Closed: Boolean - True for a closed polygon
  Notes:
    Draws a polyline, or a closed polygon with the current brush.
  =========================================================================== }
procedure TSchematicPainter.Poly(const Pts: array of TPoint; Closed: Boolean);
begin
  if Length(Pts) < 2 then
    Exit;
  if Closed then
    FCanvas.Polygon(Pts)
  else
    FCanvas.Polyline(Pts);
end;

{ ===========================================================================
  TSchematicPainter.FillBrush  (procedure)
  Parameters:
    FillNumber: Integer - whole number
  Notes:
    Fill style number -> brush. Index -1 = none, 0 = solid, 1.. = hatch patterns (Windows HS_*)
  =========================================================================== }
procedure TSchematicPainter.FillBrush(FillNumber: Integer);
var
  F: TFillStyleResource;
begin
  F := FOpts.Fills.Get(FillNumber) as TFillStyleResource;
  if F.Index < 0 then
    FCanvas.Brush.Style := bsClear
  else
  begin
    FCanvas.Brush.Color := TColor(F.Color and $FFFFFF);   // a fill keeps its own color when selected
    if FAllBlack and ((F.Color and $FFFFFF) <> $FFFFFF) then
      FCanvas.Brush.Color := clBlack;   // (CContext::SelectBrush: all but white)
    case F.Index of
      0: FCanvas.Brush.Style := bsSolid;
      1: FCanvas.Brush.Style := bsHorizontal;
      2: FCanvas.Brush.Style := bsVertical;
      3: FCanvas.Brush.Style := bsFDiagonal;
      4: FCanvas.Brush.Style := bsBDiagonal;
      5: FCanvas.Brush.Style := bsCross;
      6: FCanvas.Brush.Style := bsDiagCross;
    else
      FCanvas.Brush.Style := bsSolid;
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.SetFont  (procedure)
  Parameters:
    FontNumber: Integer - font resource number
    Color: Cardinal - text color
    out ScreenHeight: Integer - set to the font height in pixels
  Notes:
    Selects a font resource on the canvas, scaled to the zoom (name, bold, italic, underline) in
    the given color with a transparent background.
  =========================================================================== }
procedure TSchematicPainter.SetFont(FontNumber: Integer; Color: Cardinal; out ScreenHeight: Integer);
var
  F: TFontResource;
begin
  if FFontOverride <> nil then
    F := FFontOverride
  else
    F := FOpts.Fonts.Get(FontNumber) as TFontResource;
  ScreenHeight := Max(2, Round(Abs(F.Height) * FT.GetZoomFactor));
  FCanvas.Font.Name := F.FaceName;
  FCanvas.Font.Height := -ScreenHeight;
  FCanvas.Font.Color := Col(Color);
  FCanvas.Font.Orientation := 0;
  FCanvas.Font.Style := [];
  if F.Weight >= 700 then
    FCanvas.Font.Style := FCanvas.Font.Style + [fsBold];
  if F.Italic <> 0 then
    FCanvas.Font.Style := FCanvas.Font.Style + [fsItalic];
  if F.Underline <> 0 then
    FCanvas.Font.Style := FCanvas.Font.Style + [fsUnderline];
  FCanvas.Brush.Style := bsClear;
end;

{ ===========================================================================
  TSchematicPainter.TextBox  (procedure)
  Parameters:
    const Str: String - the text
    const A: TDPoint - a point, in design units
    const B: TDPoint - a point, in design units
    Rotated: Boolean - flag
    FontNumber: Integer - whole number
    Color: Cardinal
  Notes:
    Text inside a design-space box. Normal text sits in the box; rotated text reads upwards.
  =========================================================================== }
procedure TSchematicPainter.TextBox(const Str: String; const A, B: TDPoint; Rotated: Boolean;
  FontNumber: Integer; Color: Cardinal);
var
  P1, P2: TPoint;
  L, T, Bm, H: Integer;
  S: String;
begin
  S := StringReplace(Str, '`', '', [rfReplaceAll]);
  if S = '' then
    Exit;
  P1 := Px(A);
  P2 := Px(B);
  L := Min(P1.x, P2.x);
  T := Min(P1.y, P2.y);
  Bm := Max(P1.y, P2.y);
  SetFont(FontNumber, Color, H);
  if Rotated then
  begin
    FCanvas.Font.Orientation := 900;
    FCanvas.TextOut(L, Bm, S);
  end
  else
    FCanvas.TextOut(L, T, S);
  FCanvas.Font.Orientation := 0;
end;

{ Text anchored at a point: bottom-left for normal text; for rotated text the point is the start
  (bottom) and the right-hand edge of the line. }

{ ===========================================================================
  TSchematicPainter.TextAt  (procedure)
  Parameters:
    const Str: String - the text
    const Anchor: TDPoint - the anchor point
    Rotated: Boolean - True to read upwards
    FontNumber: Integer - font resource number
    Color: Cardinal - text color
  Notes:
    Draws text anchored at a point: normal text sits above the anchor, rotated text reads
    upwards beside it. A backquote in the text (TinyCAD's overbar mark) is dropped.
  =========================================================================== }
procedure TSchematicPainter.TextAt(const Str: String; const Anchor: TDPoint; Rotated: Boolean;
  FontNumber: Integer; Color: Cardinal);
begin
  TextAtTurn(Str, Anchor, Ord(Rotated), FontNumber, Color);
end;

{ Text anchored at its bottom left (in its own reading direction), the line turned Turn quarter turns counter-clockwise. }
procedure TSchematicPainter.TextAtTurn(const Str: String; const Anchor: TDPoint; Turn: Integer;
  FontNumber: Integer; Color: Cardinal);
var
  P: TPoint;
  H: Integer;
  S: String;
begin
  S := StringReplace(Str, '`', '', [rfReplaceAll]);
  if S = '' then
    Exit;
  P := Px(Anchor);
  SetFont(FontNumber, Color, H);
  H := FCanvas.TextHeight('Ag');
  { the letters' bottom edge runs through the anchor; the corner TextOut wants is one text height away from it, against the cell's down direction }
  case Turn of
    1: begin FCanvas.Font.Orientation := 900;  FCanvas.TextOut(P.x - H, P.y, S); end;
    2: begin FCanvas.Font.Orientation := 1800; FCanvas.TextOut(P.x, P.y + H, S); end;
    3: begin FCanvas.Font.Orientation := 2700; FCanvas.TextOut(P.x + H, P.y, S); end;
  else
    FCanvas.TextOut(P.x, P.y - H, S);
  end;
  FCanvas.Font.Orientation := 0;
end;

{ ===========================================================================
  TSchematicPainter.ForceLineColor  (procedure)
  Parameters:
    AColor: Cardinal
  Notes:
    From now on every line this painter draws has this color, with its own thickness. Used to
    show the wire or bus being drawn (red in TinyCAD) before it is confirmed.
  =========================================================================== }
procedure TSchematicPainter.ForceLineColor(AColor: Cardinal);
begin
  FForceColor := True;
  FForcedColor := AColor;
end;

{ ===========================================================================
  TSchematicPainter.PaintLine  (procedure)
  Parameters:
    O: TDrawLine - the line object
  Notes:
    Draws a wire, bus or line. Objects using the default style take the sheet's wire or bus
    color.
  =========================================================================== }
procedure TSchematicPainter.PaintLine(O: TDrawLine);
var
  St: TLineStyleResource;
  C: Cardinal;
  T: Double;
  Ps: Integer;
begin
  St := FOpts.Styles.Get(O.Style) as TLineStyleResource;
  C := St.Color; T := St.Thickness; Ps := St.Style;
  if O.UseDefaultStyle then
    case O.Kind of
      xBus: begin
        C := FOpts.Colors.Get(UC_BUS);
        T := 3;
        Ps := 0;
      end;
      xWire: begin
        C := FOpts.Colors.Get(UC_WIRE);
        Ps := 0;
      end;
    end;
  if FForceColor then
    C := FForcedColor;
  SetPen(C, T, Ps);
  Ln(O.PointA, O.PointB);
  if (O.Kind = xArrow) and (Hypot(O.PointB.x - O.PointA.x, O.PointB.y - O.PointA.y) > 0.001) then
    ArrowHead(O.PointB, (O.PointB.x - O.PointA.x) / Hypot(O.PointB.x - O.PointA.x, O.PointB.y - O.PointA.y),
              (O.PointB.y - O.PointA.y) / Hypot(O.PointB.x - O.PointA.x, O.PointB.y - O.PointA.y));
end;

{ ===========================================================================
  TSchematicPainter.ArrowHead  (procedure)
  Parameters:
    const Tip: TDPoint - the point of the arrow
    Ux, Uy: Double - the unit vector the arrow points along
  Notes:
    Draws the two barbs of an arrow head (8 units long, 0.45 radian either side of the shaft) in the pen as it is. The Arrow tool and the arrow from a moved Measure A-B
    text to its ruler both use it, so they look alike.
  =========================================================================== }
procedure TSchematicPainter.ArrowHead(const Tip: TDPoint; Ux, Uy: Double);
var
  i: Integer;
begin
  for i := -1 to 1 do
    if i <> 0 then
      Ln(Tip, DPoint(Tip.x - (Ux * Cos(0.45) - i * Uy * Sin(0.45)) * 8, Tip.y - (Uy * Cos(0.45) + i * Ux * Sin(0.45)) * 8));
end;

{ ===========================================================================
  TSchematicPainter.MinDotRadius  (function)
  Returns:
    Integer - the smallest radius, in pixels, a dot (junction, circle end) is drawn with
  Notes:
    2 on screen so a dot stays visible when zoomed out; 1 when printing, exporting or previewing,
    where the page is scaled down and a fixed minimum would make the dots far too big.
  =========================================================================== }
function TSchematicPainter.MinDotRadius: Integer;
begin
  if FPrinting then
    Result := 1
  else
    Result := 2;
end;

{ ===========================================================================
  TSchematicPainter.PaintJunction  (procedure)
  Parameters:
    O: TDrawJunction - the junction
  Notes:
    Draws the junction dot in the junction color.
    Notes: on screen the dot is never smaller than 2 pixels; on a printout, an export or the print
    preview (FPrinting) it is true to scale (at least 1 pixel), or it would swell on a reduced page.
  =========================================================================== }
procedure TSchematicPainter.PaintJunction(O: TDrawJunction);
var
  P: TPoint;
  R: Integer;
begin
  P := Px(O.PointA);
  R := Max(MinDotRadius, Dist(JUNCTION_R));
  FCanvas.Pen.Style := psSolid;
  FCanvas.Pen.Width := 1;
  FCanvas.Pen.Color := Col(FOpts.Colors.Get(UC_JUNCTION));
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := Col(FOpts.Colors.Get(UC_JUNCTION));
  FCanvas.Ellipse(P.x - R, P.y - R, P.x + R + 1, P.y + R + 1);
  FCanvas.Brush.Style := bsClear;
end;

{ ===========================================================================
  TSchematicPainter.PaintNoConnect  (procedure)
  Parameters:
    O: TDrawNoConnect - the no-connect
  Notes:
    Draws the no-connect cross.
  =========================================================================== }
procedure TSchematicPainter.PaintNoConnect(O: TDrawNoConnect);
var
  P: TPoint;
  R: Integer;
begin
  P := Px(O.PointA);
  R := Max(3, Dist(CONNECT_R));
  SetPen(FOpts.Colors.Get(UC_NOCONNECT), 1, 0);
  FCanvas.MoveTo(P.x - R, P.y - R); FCanvas.LineTo(P.x + R + 1, P.y + R + 1);
  FCanvas.MoveTo(P.x - R, P.y + R); FCanvas.LineTo(P.x + R + 1, P.y - R - 1);
end;

{ ===========================================================================
  TSchematicPainter.PaintError  (procedure)
  Parameters:
    O: TDrawError - the design rules check marker
  Notes:
    Draws the marker as CDrawError::Paint does: an empty circle of radius 6 with a 5 unit pen,
    dark red (127,0,0), or in the bus color when it is the selected marker.
  =========================================================================== }
procedure TSchematicPainter.PaintError(O: TDrawError);
var
  A, B: TPoint;
begin
  if FSel then
    SetPen(FOpts.Colors.Get(UC_BUS), 5, 0)
  else
    SetPen($00007F, 5, 0);
  FCanvas.Brush.Style := bsClear;
  A := Px(DPoint(O.PointA.x - 6, O.PointA.y - 6));
  B := Px(DPoint(O.PointA.x + 6, O.PointA.y + 6));
  FCanvas.Ellipse(Min(A.x, B.x), Min(A.y, B.y), Max(A.x, B.x) + 1, Max(A.y, B.y) + 1);
end;

{ ===========================================================================
  TSchematicPainter.PaintSquare  (procedure)
  Parameters:
    O: TDrawSquare - the shape
  Notes:
    Draws a rectangle or ellipse with its line style and fill.
  =========================================================================== }
procedure TSchematicPainter.PaintSquare(O: TDrawSquare);
var
  St: TLineStyleResource;
  P1, P2: TPoint;
  L, T, R, B: Integer;
  Pts: TPxArray;
  Dashed: Boolean;
begin
  St := FOpts.Styles.Get(O.Style) as TLineStyleResource;
  SetPen(St.Color, St.Thickness, St.Style);
  FillBrush(O.Fill);
  P1 := Px(O.PointA);
  P2 := Px(O.PointB);
  Dashed := DashedPen;
  if Dashed then
    FCanvas.Pen.Style := psClear;      // the fill first, then the outline in dashes (a wide pen is solid to the system)
  if O.IsSquare then
    FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1)
  else
    FCanvas.Ellipse(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
  FCanvas.Brush.Style := bsClear;
  if Dashed then
  begin
    L := Min(P1.x, P2.x); T := Min(P1.y, P2.y); R := Max(P1.x, P2.x); B := Max(P1.y, P2.y);
    if O.IsSquare then
      DashedPath([Point(L, T), Point(R, T), Point(R, B), Point(L, B)], True)
    else
    begin
      EllipsePath(L, T, R, B, Pts);
      DashedPath(Pts, True);
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintPolygon  (procedure)
  Parameters:
    O: TDrawPolygon - the polygon
  Notes:
    Draws a polygon or arc from its flattened outline, filled when it has a fill, closed when
    marked closed.
  =========================================================================== }
procedure TSchematicPainter.PaintPolygon(O: TDrawPolygon);
var
  St: TLineStyleResource;
  Pts: array of TPoint;
  i: Integer;
  Filled: Boolean;
  F: TFillStyleResource;
  Dashed: Boolean;
begin
  if Length(O.Points) < 2 then
    Exit;
  St := FOpts.Styles.Get(O.Style) as TLineStyleResource;
  SetPen(St.Color, St.Thickness, St.Style);
  SetLength(Pts, Length(O.Points));
  for i := 0 to High(O.Points) do
    Pts[i] := Px(DPoint(O.Points[i].x + O.PointA.x, O.Points[i].y + O.PointA.y));
  F := FOpts.Fills.Get(O.Fill) as TFillStyleResource;
  Filled := F.Index >= 0;
  Dashed := DashedPen;      // (a wide pen is solid to the system: the outline is drawn in dashes after the fill)
  if Filled then
  begin
    FillBrush(O.Fill);
    if Dashed then
      FCanvas.Pen.Style := psClear;
    FCanvas.Polygon(Pts);
    FCanvas.Brush.Style := bsClear;
    if Dashed then
      DashedPath(Pts, True);
  end
  else if Dashed then
    DashedPath(Pts, O.Close <> 0)
  else
  begin
    FCanvas.Polyline(Pts);
    if O.Close <> 0 then
      FCanvas.Line(Pts[High(Pts)].x, Pts[High(Pts)].y, Pts[0].x, Pts[0].y);
  end;
end;

{ ===========================================================================
  TSchematicPainter.TextDir  (procedure)
  Parameters:
    const Str: String - the text
    const Anchor: TDPoint - a point, in design units
    Dir: Integer - whole number
    FontNumber: Integer - whole number
    Color: Cardinal
  Notes:
    Draws text that starts or ends at its attachment point (the corner of its box that the
    object is placed by). Up reads upwards (rotated 90 degrees counterclockwise from the
    horizontal) and starts at the anchor; Down reads downwards (rotated 90 degrees clockwise)
    and also starts at the anchor; Right reads left to right starting at the anchor; Left also
    reads left to right but ends at the anchor. The rotated cases keep the glyph cell to the
    left of the anchor, as the box of the object is laid out. A backquote (overbar mark) is
    dropped.
  =========================================================================== }
procedure TSchematicPainter.TextDir(const Str: String; const Anchor: TDPoint; Dir: Integer;
  FontNumber: Integer; Color: Cardinal);
var
  P: TPoint;
  H, W: Integer;
  S: String;
begin
  S := StringReplace(Str, '`', '', [rfReplaceAll]);
  if S = '' then
    Exit;
  P := Px(Anchor);
  SetFont(FontNumber, Color, H);
  H := FCanvas.TextHeight('Ag');
  W := FCanvas.TextWidth(S);
  case FT.RotateDir(Dir) of
    0: begin
      FCanvas.Font.Orientation := 900;
      FCanvas.TextOut(P.x - H, P.y, S);
    end;
    1: begin
      FCanvas.Font.Orientation := 2700;
      FCanvas.TextOut(P.x, P.y, S);
    end;
    2: FCanvas.TextOut(P.x - W, P.y - H, S);
  else
    FCanvas.TextOut(P.x, P.y - H, S);
  end;
  FCanvas.Font.Orientation := 0;
end;

{ ===========================================================================
  TSchematicPainter.AttachBox  (procedure)
  Parameters:
    const P: TDPoint - a point, in design units
  Notes:
    The little red square TinyCAD draws on the point a text or label is attached to (4 design
    units across, centred on the point, not filled), always red.
  =========================================================================== }
procedure TSchematicPainter.AttachBox(const P: TDPoint);
var
  A, B: TPoint;
  WasSel: Boolean;
begin
  A := Px(DPoint(P.x - 2, P.y - 2));
  B := Px(DPoint(P.x + 2, P.y + 2));
  WasSel := FSel;
  FSel := False;                       // the box is red also on a selected object (which is otherwise drawn in the selection colour)
  SetPen(cRED, 1, 0);
  FSel := WasSel;
  FCanvas.Brush.Style := bsClear;
  FCanvas.Rectangle(Min(A.x, B.x), Min(A.y, B.y), Max(A.x, B.x) + 1, Max(A.y, B.y) + 1);
end;

{ ===========================================================================
  TSchematicPainter.PaintText  (procedure)
  Parameters:
    O: TDrawText - the text object
  Notes:
    Draws a text object in its box, upright or rotated.
  =========================================================================== }
procedure TSchematicPainter.PaintText(O: TDrawText);
begin
  TextDir(O.Str, O.PointA, O.Dir, O.FontStyle, O.FontColor);
  if FSel and (O.Kind <> xBusNameEx) then
    AttachBox(O.PointA);
end;

{ ===========================================================================
  TSchematicPainter.PaintLabel  (procedure)
  Parameters:
    O: TDrawLabel - the label
  Notes:
    Draws a wire label: its text, plus an outline for input and output labels.
  =========================================================================== }
procedure TSchematicPainter.PaintLabel(O: TDrawLabel);
var
  Sz: TDSize;
  A, B: TDPoint;
  Ad, Sp, ISp, OSp: Double;
  IsIn, IsOut: Boolean;
begin
  if O.LabelStyle = label_normal then
    TextDir(O.Str, O.PointA, O.Dir, O.FontStyle, O.FontColor)
  else
  begin
    Sz := FOpts.TextExtent(O.Str, O.FontStyle);
    A := O.PointA;
    B := O.PointB;
    Ad := Sz.cy;
    Sp := Sz.cy / 5;
    IsIn := O.LabelStyle in [label_in, label_io];
    IsOut := O.LabelStyle in [label_out, label_io];
    ISp := 0; OSp := 0;
    case O.Dir of
      0, 3: begin if IsIn then
        ISp := -Ad; if IsOut then
        OSp := -Ad; end;
    else
      begin if IsIn then
        ISp := Ad; if IsOut then
        OSp := Ad; end;
    end;
    SetPen(O.FontColor, 1, 0);
    { the two long sides }
    case O.Dir of
      0, 1: begin
              Ln(DPoint(B.x, A.y + OSp), DPoint(B.x, B.y - ISp));
              Ln(DPoint(A.x, A.y + OSp), DPoint(A.x, B.y - ISp));
            end;
      2:    begin
              Ln(DPoint(B.x - OSp, B.y), DPoint(A.x + ISp, B.y));
              Ln(DPoint(B.x - OSp, A.y), DPoint(A.x + ISp, A.y));
            end;
    else
      begin
        Ln(DPoint(A.x - OSp, B.y), DPoint(B.x + ISp, B.y));
        Ln(DPoint(A.x - OSp, A.y), DPoint(B.x + ISp, A.y));
      end;
    end;
    { the input end: an arrowhead, or a flat side }
    case O.Dir of
      0: if IsIn then begin
           Ln(DPoint(A.x, B.y + Ad), DPoint(A.x - Ad / 2, B.y));
           Ln(DPoint(A.x - Ad / 2, B.y), DPoint(B.x, B.y + Ad));
         end else
           Ln(DPoint(A.x, B.y), DPoint(B.x, B.y));
      1: if IsIn then begin
           Ln(DPoint(A.x, B.y - Ad), DPoint(A.x - Ad / 2, B.y));
           Ln(DPoint(A.x - Ad / 2, B.y), DPoint(B.x, B.y - Ad));
         end else
           Ln(DPoint(A.x, B.y), DPoint(B.x, B.y));
      2: if IsIn then begin
           Ln(DPoint(A.x + Ad, B.y), DPoint(A.x, A.y - Ad / 2));
           Ln(DPoint(A.x, A.y - Ad / 2), DPoint(A.x + Ad, A.y));
         end else
           Ln(DPoint(A.x, A.y), DPoint(A.x, B.y));
    else
      if IsIn then begin
        Ln(DPoint(B.x - Ad, A.y), DPoint(B.x, A.y - Ad / 2));
        Ln(DPoint(B.x, A.y - Ad / 2), DPoint(B.x - Ad, B.y));
      end else
        Ln(DPoint(B.x, A.y), DPoint(B.x, B.y));
    end;
    { the output end }
    case O.Dir of
      0: if IsOut then begin
           Ln(DPoint(A.x, A.y - Ad), DPoint(A.x - Ad / 2, A.y));
           Ln(DPoint(A.x - Ad / 2, A.y), DPoint(B.x, A.y - Ad));
         end else
           Ln(DPoint(A.x, A.y), DPoint(B.x, A.y));
      1: if IsOut then begin
           Ln(DPoint(A.x, A.y + Ad), DPoint(A.x - Ad / 2, A.y));
           Ln(DPoint(A.x - Ad / 2, A.y), DPoint(B.x, A.y + Ad));
         end else
           Ln(DPoint(A.x, A.y), DPoint(B.x, A.y));
      2: if IsOut then begin
           Ln(DPoint(B.x - Ad, B.y), DPoint(B.x, A.y - Ad / 2));
           Ln(DPoint(B.x, A.y - Ad / 2), DPoint(B.x - Ad, A.y));
         end else
           Ln(DPoint(B.x, A.y), DPoint(B.x, B.y));
    else
      if IsOut then begin
        Ln(DPoint(A.x + Ad, A.y), DPoint(A.x, A.y - Ad / 2));
        Ln(DPoint(A.x, A.y - Ad / 2), DPoint(A.x + Ad, B.y));
      end else
        Ln(DPoint(A.x, A.y), DPoint(A.x, B.y));
    end;
    { the text, inset from the output end (or by the spacing at a flat end) }
    if OSp = 0 then
    begin
      if O.Dir in [0, 3] then
        OSp := -Sp
      else
        OSp := Sp;
    end;
    case O.Dir of
      0, 1: TextDir(O.Str, DPoint(A.x, A.y + OSp), O.Dir, O.FontStyle, O.FontColor);
      2:    TextDir(O.Str, DPoint(B.x - OSp, A.y), O.Dir, O.FontStyle, O.FontColor);
    else
      TextDir(O.Str, DPoint(A.x - OSp, A.y), O.Dir, O.FontStyle, O.FontColor);
    end;
  end;
  if DPointHasValue(O.ActivePoint) then
    AttachBox(O.ActivePoint);
end;

{ ===========================================================================
  TSchematicPainter.PaintPower  (procedure)
  Parameters:
    O: TDrawPower - the power symbol
  Notes:
    Draws a power symbol: the stem, the symbol (bar, circle, wave, arrow or earth) and its text.
  =========================================================================== }
procedure TSchematicPainter.PaintPower(O: TDrawPower);
var
  A, E, D: TDPoint;
  Pa, Pe: TPoint;
  R, k: Integer;
  Perp: TDPoint;
begin
  A := O.PointA;
  case O.Dir of
    0: E := DPoint(A.x, A.y - POWER_SIZE);
    1: E := DPoint(A.x, A.y + POWER_SIZE);
    2: E := DPoint(A.x - POWER_SIZE, A.y);
  else
    E := DPoint(A.x + POWER_SIZE, A.y);
  end;
  SetPen(FOpts.Colors.Get(UC_POWER), 1, 0);
  Ln(A, E);
  Pa := Px(A); Pe := Px(E);
  { direction of the stem, as a unit vector, and the one across it }
  D := DPoint(Sign(E.x - A.x), Sign(E.y - A.y));
  Perp := DPoint(D.y, D.x);
  FCanvas.Brush.Style := bsClear;
  case O.Which of
    0: Ln(DPoint(E.x - Perp.x * 5, E.y - Perp.y * 5), DPoint(E.x + Perp.x * 5, E.y + Perp.y * 5)); // bar
    1: begin                                                                                         // circle
         R := Max(MinDotRadius, Dist(4));
         FCanvas.Ellipse(Pe.x - R, Pe.y - R, Pe.x + R + 1, Pe.y + R + 1);
       end;
    2: begin                                                                                         // wave
         Ln(DPoint(E.x - Perp.x * 5, E.y - Perp.y * 5), DPoint(E.x - Perp.x * 2.5 + D.x * 3, E.y - Perp.y * 2.5 + D.y * 3));
         Ln(DPoint(E.x - Perp.x * 2.5 + D.x * 3, E.y - Perp.y * 2.5 + D.y * 3), DPoint(E.x, E.y));
         Ln(DPoint(E.x, E.y), DPoint(E.x + Perp.x * 2.5 - D.x * 3, E.y + Perp.y * 2.5 - D.y * 3));
         Ln(DPoint(E.x + Perp.x * 2.5 - D.x * 3, E.y + Perp.y * 2.5 - D.y * 3), DPoint(E.x + Perp.x * 5, E.y + Perp.y * 5));
       end;
    3: begin                                                                                         // arrow
         Ln(DPoint(E.x - Perp.x * 4, E.y - Perp.y * 4), DPoint(E.x + D.x * 5, E.y + D.y * 5));
         Ln(DPoint(E.x + Perp.x * 4, E.y + Perp.y * 4), DPoint(E.x + D.x * 5, E.y + D.y * 5));
         Ln(DPoint(E.x - Perp.x * 4, E.y - Perp.y * 4), DPoint(E.x + Perp.x * 4, E.y + Perp.y * 4));
       end;
    4: for k := 0 to 2 do                                                                            // earth
         Ln(DPoint(E.x + D.x * k * 2.5 - Perp.x * (6 - 2 * k), E.y + D.y * k * 2.5 - Perp.y * (6 - 2 * k)),
            DPoint(E.x + D.x * k * 2.5 + Perp.x * (6 - 2 * k), E.y + D.y * k * 2.5 + Perp.y * (6 - 2 * k)));
  end;
  { the label }
  if O.Str <> '' then
    TextBox(O.Str, DPoint(O.TextPos.x, O.TextEnd.y), DPoint(O.TextEnd.x, O.TextPos.y), False, fPIN, FOpts.Colors.Get(UC_POWER));
end;

{ ===========================================================================
  TSchematicPainter.PaintPin  (procedure)
  Parameters:
    O: TDrawPin - the pin
  Notes:
    Draws a pin of a symbol: the line (with a dot or a clock triangle when set), a cross for a
    not-connected pin, and the pin name and number according to what is shown. Hidden pins are
    not drawn.
  =========================================================================== }
procedure TSchematicPainter.PaintPin(O: TDrawPin);
var
  L: TPinLayout;
  Mid: TDPoint;
  Pm, P1, P2, P3: TPoint;
  R, Rot: Integer;
  Rotated, WasSel: Boolean;
  Color: Cardinal;
begin
  if O.IsInvisible then
    Exit;
  if (O.Which = 5) then
    Exit; // hidden pins are not drawn on a design
  Rot := FT.GetRotMir;
  L := O.DetermineLayout(Rot);
  if O.IsPower then
    Color := FOpts.Colors.Get(UC_HIDDEN_PIN)
  else
    Color := FOpts.Colors.Get(UC_PIN);
  SetPen(Color, 1, 0);
  FCanvas.Brush.Style := bsClear;
  if O.Which = 6 then
  begin
    { a cross at the connection point }
    P1 := Px(O.PointA);
    R := Max(3, Dist(4));
    FCanvas.MoveTo(P1.x - R, P1.y - R); FCanvas.LineTo(P1.x + R + 1, P1.y + R + 1);
    FCanvas.MoveTo(P1.x - R, P1.y + R); FCanvas.LineTo(P1.x + R + 1, P1.y - R - 1);
  end
  else
  begin
    Ln(O.PointA, L.Pa);
    Mid := DPoint((L.Pa.x + L.Pd.x) / 2, (L.Pa.y + L.Pd.y) / 2);
    if (O.Which and 1) <> 0 then   // dot
    begin
      Pm := Px(Mid);
      R := Max(2, Dist(Hypot(L.Pd.x - L.Pa.x, L.Pd.y - L.Pa.y) / 2));
      FCanvas.Ellipse(Pm.x - R, Pm.y - R, Pm.x + R + 1, Pm.y + R + 1);
    end
    else
      Ln(L.Pa, L.Pd);
    if (O.Which and 2) <> 0 then   // clock triangle
    begin
      P1 := Px(L.Pb); P2 := Px(L.Pc); P3 := Px(L.Pa);
      FCanvas.Polyline([P1, P3, P2]);
    end;
  end;
  { the name and the number (the layout says where; dir 0/1 pins read upwards) }
  Rotated := L.Dr < 2;
  if (O.Show and 1) <> 0 then
    TextAt(O.Str, L.Pta, Rotated, fPIN, Color);
  if (O.Show and 2) <> 0 then
    TextAt(O.Number, L.Ptb, Rotated, fPIN, Color);
  { the "hot spot": a very light gray square (2 design units across) on the connection end of the pin, on the screen but not on a printout or an
    exported picture (CDrawPin::Paint; it helps to see where a wire will join and which way a pin points) }
  if not FPrinting then
  begin
    WasSel := FSel;
    FSel := False;                       // light gray also on a chosen symbol, as AttachBox is red
    SetPen(TColor($D0D0D0), 1, 0);
    FSel := WasSel;
    FCanvas.Brush.Style := bsClear;
    P1 := Px(DPoint(O.PointA.x - 1, O.PointA.y - 1));
    P2 := Px(DPoint(O.PointA.x + 1, O.PointA.y + 1));
    FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
  end;
end;

{ ===========================================================================
  TSchematicPainter.WrapText  (function)
  Parameters:
    const S: String - text
    Width: Integer - whole number
  Returns:
    TStringList
  Notes:
    Breaks the text at the line breaks and then at the spaces so that no line is wider than
    Width, as DrawTextEx with DT_WORDBREAK does for a note; a word wider than the width is
    broken between letters. A line that is empty stays as an empty line.
  =========================================================================== }
function TSchematicPainter.WrapText(const S: String; Width: Integer): TStringList;
var
  Paras: TStringList;
  p, k: Integer;
  Cur, Word, Test, Lead: String;
begin
  Result := TStringList.Create;
  Paras := TStringList.Create;
  try
    Paras.Text := S;
    for p := 0 to Paras.Count - 1 do
    begin
      Cur := '';
      Test := Paras[p];
      { the spaces a line starts with (a tab makes four) are kept: they indent the line }
      k := 0;
      while (k < Length(Test)) and (Test[k + 1] = ' ') do
        Inc(k);
      Lead := Copy(Test, 1, k);
      Test := Copy(Test, k + 1, MaxInt);
      while Test <> '' do
      begin
        k := Pos(' ', Test);
        if k = 0 then
        begin
          Word := Test; Test := '';
        end
        else
        begin
          Word := Copy(Test, 1, k - 1); Test := Copy(Test, k + 1, MaxInt);
        end;
        if (Cur <> '') and (FCanvas.TextWidth(Cur + ' ' + Word) > Width) then
        begin
          Result.Add(Cur);
          Cur := '';
        end;
        if Cur <> '' then
          Cur := Cur + ' ' + Word
        else
          Cur := Lead + Word;
        Lead := '';
        while (Length(Cur) > 1) and (FCanvas.TextWidth(Cur) > Width) do
        begin
          { a single word that is too wide: as many letters as fit, the rest goes on }
          k := Length(Cur) - 1;
          while (k > 1) and (FCanvas.TextWidth(Copy(Cur, 1, k)) > Width) do
            Dec(k);
          Result.Add(Copy(Cur, 1, k));
          Cur := Copy(Cur, k + 1, MaxInt);
        end;
      end;
      Result.Add(Cur);
    end;
  finally
    Paras.Free;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintNote  (procedure)
  Parameters:
    O: TDrawNoteText - the note
  Notes:
    Draws a note: its rectangle (square, rounded or none), fill and text one line per line
    break. Word wrapping is not done yet.
  =========================================================================== }
procedure TSchematicPainter.PaintNote(O: TDrawNoteText);
var
  St: TLineStyleResource;
  P1, P2: TPoint;
  L, T, R, B, H, Inset: Integer;
  NoteBox: TRect;
  Pts: TPxArray;
  Dashed: Boolean;
  Lines: TStringList;
  LineH, Y, i, Dir: Integer;
begin
  St := FOpts.Styles.Get(O.Style) as TLineStyleResource;
  SetPen(St.Color, St.Thickness, St.Style);
  FillBrush(O.Fill);
  P1 := Px(O.PointA);
  P2 := Px(O.PointB);
  L := Min(P1.x, P2.x); R := Max(P1.x, P2.x); T := Min(P1.y, P2.y); B := Max(P1.y, P2.y);
  Dashed := DashedPen and (O.BorderStyle <> BS_NoBorder);
  if (O.BorderStyle = BS_NoBorder) or Dashed then
    FCanvas.Pen.Style := psClear;      // (dashed: the fill first, then the outline in dashes, a wide pen being solid to the system)
  if O.BorderStyle = BS_RoundedRectangle then
    FCanvas.RoundRect(L, T, R + 1, B + 1, 8, 8)
  else
    FCanvas.Rectangle(L, T, R + 1, B + 1);
  if Dashed then
  begin
    if O.BorderStyle = BS_RoundedRectangle then
    begin
      RoundRectPath(L, T, R, B, 4, Pts);
      DashedPath(Pts, True);
    end
    else
      DashedPath([Point(L, T), Point(R, T), Point(R, B), Point(L, B)], True);
  end;
  FCanvas.Brush.Style := bsClear;
  { the text is wrapped at the words to the width of the box, inside a margin of 3 units, as CDrawNoteText::Paint does
    (DrawTextEx with DT_WORDBREAK); the margin is not used if the box is too small for it }
  Inset := Abs(Px(DPoint(3, 3)).x - Px(DPoint(0, 0)).x);
  NoteBox := Rect(L + Inset, T + Inset, R - Inset, B - Inset);
  if (NoteBox.Right <= NoteBox.Left) or (NoteBox.Bottom <= NoteBox.Top) then
    NoteBox := Rect(L, T, R, B);
  SetFont(O.FontStyle, O.FontColor, H);
  Dir := FT.RotateDir(O.Dir);      { 0 reads up, 1 down, 2 upside down, 3 (the usual) across }
  if Dir in [0, 1] then
    Lines := WrapText(StringReplace(StringReplace(O.Str, '`', '', [rfReplaceAll]), #9, '    ', [rfReplaceAll]), NoteBox.Bottom - NoteBox.Top)
  else
    Lines := WrapText(StringReplace(StringReplace(O.Str, '`', '', [rfReplaceAll]), #9, '    ', [rfReplaceAll]), NoteBox.Right - NoteBox.Left);      // (a tab is four spaces)
  try
    LineH := FCanvas.TextHeight('Ag');
    if Dir = 3 then
    begin
      Y := NoteBox.Top;
      for i := 0 to Lines.Count - 1 do
      begin
        FCanvas.TextRect(NoteBox, NoteBox.Left, Y, Lines[i]);      // (clipped to the box)
        Inc(Y, LineH);
      end;
    end
    else
    begin
      { turned text: each line is its own line of letters turned with the font (Orientation), the lines following each other across the box; one that would start outside the box is not drawn }
      case Dir of
        0: FCanvas.Font.Orientation := 900;
        1: FCanvas.Font.Orientation := 2700;
      else
        FCanvas.Font.Orientation := 1800;
      end;
      for i := 0 to Lines.Count - 1 do
        case Dir of
          0: if NoteBox.Left + (i + 1) * LineH <= NoteBox.Right + 1 then
               FCanvas.TextOut(NoteBox.Left + i * LineH, NoteBox.Bottom, Lines[i]);
          1: if NoteBox.Right - (i + 1) * LineH >= NoteBox.Left - 1 then
               FCanvas.TextOut(NoteBox.Right - i * LineH, NoteBox.Top, Lines[i]);
        else
          if NoteBox.Bottom - (i + 1) * LineH >= NoteBox.Top - 1 then
            FCanvas.TextOut(NoteBox.Right, NoteBox.Bottom - i * LineH, Lines[i]);
        end;
      FCanvas.Font.Orientation := 0;
    end;
  finally
    Lines.Free;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintBusSlash  (procedure)
  Parameters:
    O: TDrawBusSlash - the bus slash
  Notes:
    Draws a bus slash as a thick bus-colored line.
  =========================================================================== }
procedure TSchematicPainter.PaintBusSlash(O: TDrawBusSlash);
begin
  SetPen(FOpts.Colors.Get(UC_BUS), 2, 0);
  Ln(O.PointA, O.PointB);
end;

{ ===========================================================================
  TSchematicPainter.PaintMethod  (procedure)
  Parameters:
    O: TDrawMethod - the placed symbol
  Notes:
    Draws a placed symbol: its drawing through a transform that applies its position, rotation,
    mirror and scale, then its reference, name and other field texts.
  =========================================================================== }
procedure TSchematicPainter.PaintMethod(O: TDrawMethod);
var
  Tr, OldOrigin: TDPoint;
  Objs: TDrawingList;
  i, fi: Integer;
  OldSx, OldSy: Double;
  Sx, Sy: Double;
  Txt: String;
begin
  O.ExtractSymbol(Tr, Objs);
  { like CDrawMethod::Paint: scale for this placement, then draw the symbol's own objects through a
    transform that applies the symbol's position, rotation and mirror }
  FT.GetScaling(O.Rotate, OldSx, OldSy);
  FT.SetScaling(O.Rotate, O.ScalingX, O.ScalingY);
  OldOrigin := FT.SetTRM(O.PointA, Tr, O.Rotate);
  for i := 0 to Objs.Count - 1 do
    PaintObject(Objs[i], FSel);
  FT.SetScaling(O.Rotate, OldSx, OldSy);
  FT.EndTRM(OldOrigin);
  { the field texts (reference, name, values) }
  for fi := 0 to High(O.Fields) do
    if (O.Fields[fi].Show <> 0) and (not FHideSymbolFields) then
    begin
      Txt := O.GetDecoratedField(fi);
      TextAt(Txt, DPoint(O.Fields[fi].Position.x + O.PointA.x, O.Fields[fi].Position.y + O.PointA.y + 0),
             False, fPIN, FOpts.Colors.Get(UC_PIN));
    end;
end;

{ ===========================================================================
  TSchematicPainter.PaintHierarchicalSymbol  (procedure)
  Parameters:
    O: TDrawHierarchicalSymbol
  Notes:
    CDrawHierarchicalSymbol::Paint: the design's drawing and the fields, then, when the design
    gave no drawing, a black box from the placement point to the far corner.
  =========================================================================== }
procedure TSchematicPainter.PaintHierarchicalSymbol(O: TDrawHierarchicalSymbol);
var
  P1, P2: TPoint;
begin
  PaintMethod(O);
  if not O.IsNoSymbol then
    Exit;
  SetPen(0, 0, PS_SOLID);
  FCanvas.Brush.Style := bsClear;
  P1 := Px(O.PointA);
  P2 := Px(O.PointB);
  FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
end;

{ ===========================================================================
  TSchematicPainter.PaintLadder  (procedure)
  Parameters:
    O: TDrawLadder - the ladder
  Notes:
    Draws ladder rails: the two rails, the bus labels above them and the line numbers beside
    them (thinned out when the lines are closer than the text height). When selected, outlines
    the rails' rectangle.
  =========================================================================== }
procedure TSchematicPainter.PaintLadder(O: TDrawLadder);
var
  R: TDRect;
  P1, P2: TPoint;
begin
  { the two rails }
  SetPen(O.LineColor, O.LineWidth, 0);
  Ln(DPoint(O.RailLeft, O.RailTop), DPoint(O.RailLeft, O.RailBottom));
  Ln(DPoint(O.RailRight, O.RailTop), DPoint(O.RailRight, O.RailBottom));
  { bus labels above the rails }
  R := O.LeftLabelBox;
  TextBox(O.LeftWire, DPoint(R.Left, R.Top), DPoint(R.Right, R.Bottom), False, O.FontStyle, O.FontColor);
  R := O.RightLabelBox;
  TextBox(O.RightWire, DPoint(R.Left, R.Top), DPoint(R.Right, R.Bottom), False, O.FontStyle, O.FontColor);
  if O.BottomText then
  begin
    R := O.LeftBottomBox;
    TextBox(O.LeftWire, DPoint(R.Left, R.Top), DPoint(R.Right, R.Bottom), False, O.FontStyle, O.FontColor);
    R := O.RightBottomBox;
    TextBox(O.RightWire, DPoint(R.Left, R.Top), DPoint(R.Right, R.Bottom), False, O.FontStyle, O.FontColor);
  end;
  { when selected, outline the rails' rectangle so the object is visible as one thing }
  if FSel then
  begin
    P1 := Px(DPoint(O.RailLeft, O.RailTop));
    P2 := Px(DPoint(O.RailRight, O.RailBottom));
    FCanvas.Pen.Style := psDot;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := FSelColor;
    FCanvas.Brush.Style := bsClear;
    FCanvas.Rectangle(P1.x, P1.y, P2.x + 1, P2.y + 1);
    FCanvas.Pen.Style := psSolid;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintRungGrid  (procedure)
  Parameters:
    O: TDrawRungGrid
  Notes:
    Draws the rung numbers, each centred in its cell of the number column, and the row height in
    mm above the column (when that is on). The rest of the spreadsheet is invisible; when the
    grid is selected its columns are outlined with dots and the row boundaries marked so it can
    be seen.
  =========================================================================== }
procedure TSchematicPainter.PaintRungGrid(O: TDrawRungGrid);
var
  Pg, Row, N: Integer;
  C: TDRect;
  Sz: TDSize;
  S: String;
  P1, P2: TPoint;
  H: TDRect;
begin
  for Pg := 0 to O.Pages - 1 do
  begin
    for Row := 0 to O.Rows - 1 do
    begin
      C := O.CellRect(Pg, Row);
      S := IntToStr(O.NumberAt(Pg, Row));
      Sz := FOpts.TextExtent(S, O.FontStyle);
      { centred in the cell }
      TextBox(S, DPoint((C.Left + C.Right - Sz.cx) / 2, (C.Top + C.Bottom - Sz.cy) / 2),
        DPoint((C.Left + C.Right + Sz.cx) / 2, (C.Top + C.Bottom + Sz.cy) / 2), False, O.FontStyle, O.FontColor);
    end;
    if O.ShowRowHeight then
    begin
      H := O.HeightTextBox(Pg);
      TextBox(O.HeightText, DPoint(H.Left, H.Top), DPoint(H.Right, H.Bottom), False, O.FontStyle, O.FontColor);
    end;
  end;
  if FSel then
  begin
    FCanvas.Pen.Style := psDot;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := FSelColor;
    FCanvas.Brush.Style := bsClear;
    for Pg := 0 to O.Pages - 1 do
      for N := 0 to 1 do
      begin
        C := O.ColumnRect(Pg, N);
        P1 := Px(DPoint(C.Left, C.Top));
        P2 := Px(DPoint(C.Right, C.Bottom));
        FCanvas.Rectangle(P1.x, P1.y, P2.x + 1, P2.y + 1);
      end;
    for Pg := 0 to O.Pages - 1 do
      for Row := 1 to O.Rows - 1 do
      begin
        C := O.CellRect(Pg, Row);
        P1 := Px(DPoint(C.Left, C.Top));
        P2 := Px(DPoint(C.Right, C.Top));
        FCanvas.MoveTo(P1.x, P1.y);
        FCanvas.LineTo(P2.x, P2.y);
      end;
    FCanvas.Pen.Style := psSolid;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintRuler  (procedure)
  Parameters:
    O: TDrawRuler - the ruler
  Notes:
    Draws a guide ruler as a dotted line across the sheet with its position in millimetres.
  =========================================================================== }
procedure TSchematicPainter.PaintRuler(O: TDrawRuler);
var
  P1, P2: TDPoint;
  Pos: Double;
  Txt: String;
  Fs: TFormatSettings;
begin
  Fs := DefaultFormatSettings;
  Fs.DecimalSeparator := '.';
  if FSel then
    SetPen(cRULER_CLK, 1, 0)
  else
    SetPen(cRULER_GUIDE, 1, 2);
  if O.Horizontal <> 0 then
  begin
    P1 := DPoint(-200, O.PointA.y);
    P2 := DPoint(FPageW + 200, O.PointA.y);
    Pos := O.PointA.y;
  end
  else
  begin
    P1 := DPoint(O.PointA.x, -200);
    P2 := DPoint(O.PointA.x, FPageH + 200);
    Pos := O.PointA.x;
  end;
  { dotted needs a 1 pixel pen }
  FCanvas.Pen.Width := 1;
  FCanvas.Pen.Style := psDot;
  Ln(P1, P2);
  Txt := FormatFloat('0.0', Pos / 5.0, Fs) + ' mm';
  if O.Horizontal <> 0 then
    TextAt(Txt, DPoint(0, O.PointA.y - 1), False, fPIN, cRULER_GUIDE)
  else
    TextAt(Txt, DPoint(O.PointA.x + 11, 0), True, fPIN, cRULER_GUIDE);
end;

{ ===========================================================================
  TSchematicPainter.PaintMeasure  (procedure)
  Parameters:
    O: TDrawMeasure - the measure
  Notes:
    Draws a measuring ruler: the line, end stops, graduations at a spacing that suits the zoom,
    and the distance beside the middle.
  =========================================================================== }
procedure TSchematicPainter.PaintMeasure(O: TDrawMeasure);
var
  Len, Ux, Uy, Nx, Ny, Step, T, Tk: Double;
  Zm: Double;
  P: TDPoint;
  Mid: TPoint;
  Txt: String;
  H, Cnt, i: Integer;
  Ang: Integer;
  Th, Ex, Ey, Tw, Tht, Cx, Cy, Mx, My, Dl, Ax, Ay: Double;
begin
  SetPen(O.LineColor, O.LineWidth, 0);
  Ln(O.PointA, O.PointB);
  Len := Hypot(O.PointB.x - O.PointA.x, O.PointB.y - O.PointA.y);
  if Len < 0.001 then
    Exit;
  Ux := (O.PointB.x - O.PointA.x) / Len; Uy := (O.PointB.y - O.PointA.y) / Len;
  Nx := -Uy; Ny := Ux;
  { end stops }
  Ln(DPoint(O.PointA.x - Nx * 6, O.PointA.y - Ny * 6), DPoint(O.PointA.x + Nx * 6, O.PointA.y + Ny * 6));
  Ln(DPoint(O.PointB.x - Nx * 6, O.PointB.y - Ny * 6), DPoint(O.PointB.x + Nx * 6, O.PointB.y + Ny * 6));
  { graduations: a nice step (1, 2, 5, 10 ... of the chosen unit) that is at least ~6 pixels apart }
  if O.Ticks <> 0 then
  begin
    Zm := FT.GetZoomFactor;
    if O.UnitMode >= 1 then
      Step := 25.4 * 5 / 16
    else
      Step := 5.0;   // 1/16 inch or 1 mm, in internal units
    while Step * Zm < 6 do
      Step := Step * 2;
    T := Step; Cnt := 0;
    while (T < Len) and (Cnt < 2000) do
    begin
      Inc(Cnt);
      if Cnt mod 5 = 0 then
        Tk := 4
      else
        Tk := 2.5;
      P := DPoint(O.PointA.x + Ux * T, O.PointA.y + Uy * T);
      Ln(DPoint(P.x - Nx * Tk, P.y - Ny * Tk), DPoint(P.x + Nx * Tk, P.y + Ny * Tk));
      T := T + Step;
    end;
  end;
  { the distance, beside the middle of the line }
  Txt := O.DisplayText;
  SetFont(O.FontStyle, O.FontColor, H);
  Zm := Max(FT.GetZoomFactor, 0.0001);
  Ang := Round(ArcTan2(-(O.PointB.y - O.PointA.y), O.PointB.x - O.PointA.x) * 1800 / Pi);
  if (Ang > 900) then
    Ang := Ang - 1800;
  if (Ang < -900) then
    Ang := Ang + 1800;
  { the text box is turned with the line; its centre is where it sits beside the middle of the line (centred on it), plus the offset the user has dragged it by }
  Th := Ang * Pi / 1800;
  Ex := Cos(Th); Ey := -Sin(Th);
  Tw := FCanvas.TextWidth(Txt); Tht := FCanvas.TextHeight(Txt);
  Cx := (O.PointA.x + O.PointB.x) / 2 + Nx * 9 + ((-Ey) * Tht / 2) / Zm + O.TextOff.x;
  Cy := (O.PointA.y + O.PointB.y) / 2 + Ny * 9 + (Ex * Tht / 2) / Zm + O.TextOff.y;
  O.TextC := DPoint(Cx, Cy);
  O.TextEx := DPoint(Ex, Ey);
  O.TextHW := Tw / 2 / Zm; O.TextHH := Tht / 2 / Zm;
  O.TextShown := True;
  { moved further than MEASURE_TEXT_FAR: an arrow from the text to the middle of the ruler, kept MEASURE_ARROW_GAP away from each }
  Mx := (O.PointA.x + O.PointB.x) / 2; My := (O.PointA.y + O.PointB.y) / 2;
  Dl := Hypot(Mx - Cx, My - Cy);
  if (Hypot(O.TextOff.x, O.TextOff.y) > MEASURE_TEXT_FAR) and (Dl > 2 * MEASURE_ARROW_GAP + 1) then
  begin
    Ux := (Mx - Cx) / Dl; Uy := (My - Cy) / Dl;
    Ax := Mx - Ux * MEASURE_ARROW_GAP; Ay := My - Uy * MEASURE_ARROW_GAP;
    Ln(DPoint(Cx + Ux * MEASURE_ARROW_GAP, Cy + Uy * MEASURE_ARROW_GAP), DPoint(Ax, Ay));
    ArrowHead(DPoint(Ax, Ay), Ux, Uy);
  end;
  Mid := Px(DPoint(Cx - (Ex * Tw / 2 + (-Ey) * Tht / 2) / Zm, Cy - (Ey * Tw / 2 + Ex * Tht / 2) / Zm));
  FCanvas.Font.Orientation := Ang;
  FCanvas.TextOut(Mid.x, Mid.y, Txt);
  FCanvas.Font.Orientation := 0;
end;

{ ===========================================================================
  TSchematicPainter.PaintTable  (procedure)
  Parameters:
    O: TDrawTable - the table
  Notes:
    Draws the grid (solid or dashed lines round every cell, none when hidden) and the text of each cell in the table's font, from the top left of the cell.
  =========================================================================== }
procedure TSchematicPainter.PaintTable(O: TDrawTable);
var
  ColW, RowH: TTableSizes;
  L, T, X, Y, Tot: Double;
  r, c, r0, H: Integer;
  P: TPoint;
begin
  O.Fit;
  O.Layout(ColW, RowH);
  r0 := O.FirstRow;
  L := Min(O.PointA.x, O.PointB.x); T := Min(O.PointA.y, O.PointB.y);
  if O.GridStyle <> 2 then
  begin
    SetPen(O.FontColor, 1, O.GridStyle);
    Y := T; Tot := 0;
    for c := 0 to High(ColW) do Tot := Tot + ColW[c];
    for r := 0 to Length(RowH) do
    begin
      Ln(DPoint(L, Y), DPoint(L + Tot, Y));
      if r <= High(RowH) then Y := Y + RowH[r];
    end;
    X := L;
    for c := 0 to Length(ColW) do
    begin
      Ln(DPoint(X, T), DPoint(X, Y));
      if c <= High(ColW) then X := X + ColW[c];
    end;
  end;
  SetFont(O.FontStyle, O.FontColor, H);
  FCanvas.Brush.Style := bsClear;
  Y := T;
  for r := r0 to O.Rows - 1 do
  begin
    X := L;
    for c := 0 to O.Cols - 1 do
    begin
      if O.Cells[r][c] <> '' then
      begin
        P := Px(DPoint(X + TABLE_PAD, Y + TABLE_PAD));
        FCanvas.TextOut(P.x, P.y, O.Cells[r][c]);
      end;
      X := X + ColW[c];
    end;
    Y := Y + RowH[r - r0];
  end;
end;

{ ===========================================================================
  TSchematicPainter.EnclText  (procedure)
  Parameters:
    const S: String - the text; const P: TDPoint - where; H: Double - its height, design units
    HA, VA: Integer - how it sits on P (0 left / top, 1 centre / middle, 2 right / bottom)
    Color: Cardinal; Bold: Boolean
    MaxW: Double - the widest it may be, design units (0: any width)
  Notes:
    A plain sans-serif text that keeps its size on the sheet at any zoom (the cover's rulers, names and sizes). A text wider than MaxW is drawn smaller, so
    it fits (the text of a legend plate or a label keeps inside it).
  =========================================================================== }
procedure TSchematicPainter.EnclText(const S: String; const P: TDPoint; H: Double; HA, VA: Integer; Color: Cardinal; Bold: Boolean; MaxW: Double);
var
  Q: TPoint;
  W, Ht, MaxPx: Integer;
begin
  if S <> '' then
  begin
    FCanvas.Font.Name := 'Arial';
    FCanvas.Font.Orientation := 0;
    FCanvas.Font.Height := -Max(1, Round(H * FT.GetZoomFactor));
    if Bold then
      FCanvas.Font.Style := [fsBold]
    else
      FCanvas.Font.Style := [];
    FCanvas.Font.Color := Col(Color);
    FCanvas.Brush.Style := bsClear;
    W := FCanvas.TextWidth(S);
    MaxPx := Round(MaxW * FT.GetZoomFactor * 0.95);      { (a little room: a font's widths do not shrink exactly with its height) }
    if (MaxW > 0) and (W > MaxPx) and (W > 0) then
    begin
      FCanvas.Font.Height := -Max(1, Trunc(Abs(FCanvas.Font.Height) * MaxPx / W));
      W := FCanvas.TextWidth(S);
    end;
    Ht := FCanvas.TextHeight(S);
    Q := Px(P);
    Q.x := Q.x - (W * HA) div 2;
    Q.y := Q.y - (Ht * VA) div 2;
    FCanvas.TextOut(Q.x, Q.y, S);
    SetLength(FTextRects, Length(FTextRects) + 1);
    FTextRects[High(FTextRects)] := Rect(Q.x, Q.y, Q.x + W, Q.y + Ht);
  end;
end;

{ ===========================================================================
  TSchematicPainter.EnclDrawn  (function)
  Parameters:
    O: TDrawEnclCover; Ob: TDrawingObject - an object of its drawing
  Returns:
    Boolean - False for an object whose middle (a text: its place) lies more than 3 % outside the cover's edge (DrawRef): it is not drawn
  =========================================================================== }
function TSchematicPainter.EnclDrawn(O: TDrawEnclCover; Ob: TDrawingObject): Boolean;
begin
  Result := O.DrawKeeps(Ob);
end;

{ ===========================================================================
  TSchematicPainter.EnclDrawingLoad  (function)
  Parameters:
    O: TDrawEnclCover - a cover with a Drawing
  Returns:
    Boolean - True when there is a drawing to draw (DrawObjs, DrawRef and DrawExt are set)
  Notes:
    The first time, the drawing (a symbol's TinyCAD XML) is read into objects, its fonts, styles and fills joining the sheet's tables as a library
    symbol's do; its cover's edge is found (the largest rectangle, else the box round every object), then the box round what is drawn (DrawExt: the hinges
    and latches that stand out past the edge; the rulers go outside it).
  =========================================================================== }
function TSchematicPainter.EnclDrawingLoad(O: TDrawEnclCover): Boolean;
var
  MS: TMemoryStream;
  R: TXMLReader;
  Tag: String;
  i: Integer;
  Ob: TDrawingObject;
  Area, Best: Double;
  First: Boolean;
  Pa, Pb: TDPoint;
begin
  if (O.DrawObjs = nil) and (FCurSheet <> nil) then
  begin
    O.DrawObjs := TDrawingList.Create;
    MS := TMemoryStream.Create;
    try
      MS.WriteBuffer(O.Drawing[1], Length(O.Drawing));
      MS.Position := 0;
      try
        R := TXMLReader.Create(MS);
        try
          if R.NextTag(Tag) and (Tag = 'TinyCAD') then
            FCurSheet.LoadXMLInto(R, O.DrawObjs, True, False);
        finally
          R.Free;
        end;
      except
        on Exception do
          O.DrawObjs.Clear;       { (a drawing that cannot be read draws nothing) }
      end;
    finally
      MS.Free;
    end;
    { the cover's edge in the drawing }
    Best := 0;
    First := True;
    for i := 0 to O.DrawObjs.Count - 1 do
    begin
      Ob := O.DrawObjs[i];
      if (Ob is TDrawSquare) and TDrawSquare(Ob).IsSquare then
      begin
        Area := Abs(Ob.PointB.x - Ob.PointA.x) * Abs(Ob.PointB.y - Ob.PointA.y);
        if Area > Best then
        begin
          Best := Area;
          O.DrawRef := DRect(Min(Ob.PointA.x, Ob.PointB.x), Min(Ob.PointA.y, Ob.PointB.y), Max(Ob.PointA.x, Ob.PointB.x), Max(Ob.PointA.y, Ob.PointB.y));
        end;
      end;
      if Best = 0 then
      begin
        if First then
          O.DrawRef := DRect(Min(Ob.PointA.x, Ob.PointB.x), Min(Ob.PointA.y, Ob.PointB.y), Max(Ob.PointA.x, Ob.PointB.x), Max(Ob.PointA.y, Ob.PointB.y))
        else
          O.DrawRef := DRect(Min(O.DrawRef.Left, Min(Ob.PointA.x, Ob.PointB.x)), Min(O.DrawRef.Top, Min(Ob.PointA.y, Ob.PointB.y)),
            Max(O.DrawRef.Right, Max(Ob.PointA.x, Ob.PointB.x)), Max(O.DrawRef.Bottom, Max(Ob.PointA.y, Ob.PointB.y)));
        First := False;
      end;
    end;
    { what is drawn reaches this far (a text: its place) }
    O.DrawExt := O.DrawRef;
    for i := 0 to O.DrawObjs.Count - 1 do
    begin
      Ob := O.DrawObjs[i];
      if EnclDrawn(O, Ob) then
      begin
        Pa := Ob.PointA;
        Pb := Ob.PointB;
        if Ob is TDrawText then
          Pb := Pa;
        O.DrawExt := DRect(Min(O.DrawExt.Left, Min(Pa.x, Pb.x)), Min(O.DrawExt.Top, Min(Pa.y, Pb.y)), Max(O.DrawExt.Right, Max(Pa.x, Pb.x)),
          Max(O.DrawExt.Bottom, Max(Pa.y, Pb.y)));
      end;
    end;
  end;
  Result := (O.DrawObjs <> nil) and (O.DrawObjs.Count > 0) and (O.DrawRef.Right - O.DrawRef.Left > 0) and (O.DrawRef.Bottom - O.DrawRef.Top > 0);
end;

{ ===========================================================================
  TSchematicPainter.EnclDrawing  (procedure)
  Parameters:
    O: TDrawEnclCover - a cover with a Drawing
  Notes:
    The drawing (EnclDrawingLoad) with its edge fitted to the cover (each way on its own, so the drawing's outline lies on the cover's), through that
    scale and place (mirrored in the back view); the objects EnclDrawn leaves out (the drawing's own dimensions and notes) are not drawn.
  =========================================================================== }
procedure TSchematicPainter.EnclDrawing(O: TDrawEnclCover);
var
  i: Integer;
  Ob: TDrawingObject;
  Sx, Sy: Double;
  CR: TDRect;
  OldOrigin: TDPoint;
  OldSx, OldSy: Double;
begin
  if EnclDrawingLoad(O) then
  begin
    CR := O.CoverRect;
    Sx := (CR.Right - CR.Left) / (O.DrawRef.Right - O.DrawRef.Left);
    Sy := (CR.Bottom - CR.Top) / (O.DrawRef.Bottom - O.DrawRef.Top);
    FT.GetScaling(0, OldSx, OldSy);
    FT.SetScaling(0, Sx * OldSx, Sy * OldSy);
    { sheet = drawing * scale + origin: the edge's top left on the cover's (its top right, mirrored, in the back view) }
    if O.BackView then
      OldOrigin := FT.SetTRM(DPoint((CR.Right + O.DrawRef.Left * Sx) * OldSx, (CR.Top - O.DrawRef.Top * Sy) * OldSy), DPoint(0, 0), 4)
    else
      OldOrigin := FT.SetTRM(DPoint((CR.Left - O.DrawRef.Left * Sx) * OldSx, (CR.Top - O.DrawRef.Top * Sy) * OldSy), DPoint(0, 0), 0);
    try
      for i := 0 to O.DrawObjs.Count - 1 do
      begin
        Ob := O.DrawObjs[i];
        if EnclDrawn(O, Ob) then
          PaintObject(Ob, False);
      end;
    finally
      FT.SetScaling(0, OldSx, OldSy);
      FT.EndTRM(OldOrigin);
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.EnclMeasures  (procedure)
  Parameters:
    O: TDrawEnclCover - the cover
  Notes:
    Each dimension of the cover (TDrawEnclCover.Measures) as on a drawing: a dotted extension line from the centre of each penetration (or hardware) it
    measures to a little past the dimension line, the dimension line solid with a filled arrow at each end, and its length in the cover's units over it
    (a vertical one turned, read from the right), put where it covers no other text (DimLabel). An end on the edge of the cover has no extension line: the
    arrow touches the edge. The chains of one row or column share one line (TDrawEnclCover.Measures).
  =========================================================================== }
procedure TSchematicPainter.EnclMeasures(O: TDrawEnclCover);
const
  ARROW_L = 7;          // the arrow's length on the sheet (design units: 1.4 mm)
  ARROW_W = 2.2;        // half its width
  OVER = 6;             // how far an extension line goes past the dimension line (design units)
  TXT = 14;             // the height of the length (2.8 mm on the sheet)
var
  Ms: TEnclMeasureArray;
  k: Integer;
  A, B, E1, E2: TDPoint;
  Dir, Sx: Double;

  procedure Arrow(const Tip: TDPoint; Dx, Dy: Double);
  var
    Pts: array[0..2] of TPoint;
  begin
    Pts[0] := Px(Tip);
    Pts[1] := Px(DPoint(Tip.x + Dx * ARROW_L - Dy * ARROW_W, Tip.y + Dy * ARROW_L + Dx * ARROW_W));
    Pts[2] := Px(DPoint(Tip.x + Dx * ARROW_L + Dy * ARROW_W, Tip.y + Dy * ARROW_L - Dx * ARROW_W));
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := FCanvas.Pen.Color;
    FCanvas.Polygon(Pts);
    FCanvas.Brush.Style := bsClear;
  end;

  { the length of a dimension from A to B (sheet): over a horizontal one, left of a vertical one (turned a quarter turn left); at the middle, or, when
    that would cover a text already drawn, at the first of a few other places along the line or on its other side that covers none (the middle when none
    is free) }
  procedure DimLabel(const T: String; const A, B: TDPoint; AHorz: Boolean);
  const
    TS: array[0..4] of Double = (0.5, 0.3, 0.7, 0.15, 0.85);
  var
    Pa, Pb: TPoint;
    W_, H_, n, Side: Integer;
    Cx, Cy: Integer;
    Rc, Found: TRect;
    Ok: Boolean;

    function Free(const Rr: TRect): Boolean;
    var
      q: Integer;
      Dummy: TRect;
    begin
      Result := True;
      for q := 0 to High(FTextRects) do
        if IntersectRect(Dummy, Rr, FTextRects[q]) then
          Result := False;
    end;

    function RectAt(Tt: Double; ASide: Integer): TRect;
    begin
      Cx := Round(Pa.x + (Pb.x - Pa.x) * Tt);
      Cy := Round(Pa.y + (Pb.y - Pa.y) * Tt);
      if AHorz then
      begin
        if ASide = 0 then
          Result := Rect(Cx - W_ div 2, Cy - H_ - 1, Cx + W_ - W_ div 2, Cy - 1)
        else
          Result := Rect(Cx - W_ div 2, Cy + 1, Cx + W_ - W_ div 2, Cy + 1 + H_);
      end
      else
      begin
        if ASide = 0 then
          Result := Rect(Cx - H_ - 1, Cy - W_ div 2, Cx - 1, Cy + W_ - W_ div 2)
        else
          Result := Rect(Cx + 1, Cy - W_ div 2, Cx + 1 + H_, Cy + W_ - W_ div 2);
      end;
    end;

  begin
    Pa := Px(A);
    Pb := Px(B);
    FCanvas.Font.Name := 'Arial';
    FCanvas.Font.Style := [];
    FCanvas.Font.Height := -Max(1, Round(TXT * FT.GetZoomFactor));
    FCanvas.Font.Color := Col(0);
    FCanvas.Font.Orientation := 0;
    FCanvas.Brush.Style := bsClear;
    W_ := FCanvas.TextWidth(T);
    H_ := FCanvas.TextHeight(T);
    Found := RectAt(0.5, 0);
    Ok := False;
    for Side := 0 to 1 do
      for n := 0 to High(TS) do
        if not Ok then
        begin
          Rc := RectAt(TS[n], Side);
          if Free(Rc) then
          begin
            Found := Rc;
            Ok := True;
          end;
        end;
    if AHorz then
      FCanvas.TextOut(Found.Left, Found.Top, T)
    else
    begin
      { (turned text: TextOut's point is the turned text's own top left, which is the bottom left of the box it fills) }
      FCanvas.Font.Orientation := 900;
      FCanvas.TextOut(Found.Left, Found.Bottom, T);
      FCanvas.Font.Orientation := 0;
    end;
    SetLength(FTextRects, Length(FTextRects) + 1);
    FTextRects[High(FTextRects)] := Found;
  end;

begin
  Ms := O.Measures;
  for k := 0 to High(Ms) do
  begin
    if Ms[k].Horizontal then
    begin
      A := O.ToSheet(Ms[k].P1.x, Ms[k].Level);
      B := O.ToSheet(Ms[k].P2.x, Ms[k].Level);
      E1 := O.ToSheet(Ms[k].P1.x, Ms[k].P1.y);
      E2 := O.ToSheet(Ms[k].P2.x, Ms[k].P2.y);
      if A.y < E2.y then
        Dir := -1
      else
        Dir := 1;
      SetPen(RGB(0, 0, 0), 1, 2);
      if Ms[k].Ext1 then
        Ln(E1, DPoint(A.x, A.y + Dir * OVER));
      if Ms[k].Ext2 then
        Ln(E2, DPoint(B.x, B.y + Dir * OVER));
      SetPen(RGB(0, 0, 0), 1, 0);
      Ln(A, B);
      { the arrows point outwards to the ends (the back view may have swapped the ends) }
      if A.x < B.x then
        Sx := 1
      else
        Sx := -1;
      Arrow(A, Sx, 0);
      Arrow(B, -Sx, 0);
      DimLabel(O.FmtLen(Ms[k].Value), A, B, True);
    end
    else
    begin
      A := O.ToSheet(Ms[k].Level, Ms[k].P1.y);
      B := O.ToSheet(Ms[k].Level, Ms[k].P2.y);
      E1 := O.ToSheet(Ms[k].P1.x, Ms[k].P1.y);
      E2 := O.ToSheet(Ms[k].P2.x, Ms[k].P2.y);
      if A.x < E2.x then
        Dir := -1
      else
        Dir := 1;
      SetPen(RGB(0, 0, 0), 1, 2);
      if Ms[k].Ext1 then
        Ln(E1, DPoint(A.x + Dir * OVER, A.y));
      if Ms[k].Ext2 then
        Ln(E2, DPoint(B.x + Dir * OVER, B.y));
      SetPen(RGB(0, 0, 0), 1, 0);
      Ln(A, B);
      Arrow(A, 0, 1);
      Arrow(B, 0, -1);
      { the length turned a quarter turn left, on the outer side of the line }
      DimLabel(O.FmtLen(Ms[k].Value), A, B, False);
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.ArcText  (procedure)
  Parameters:
    const S: String - the text; const Centre: TDPoint - the centre of the circle; R: Double - the radius of the middle of the letters; H: Double - their
    height (design units); Top: Boolean - True: along the top of the circle, read left to right with the letters' tops outwards; False: along the bottom,
    read left to right with the letters' tops towards the centre
  Notes:
    The emergency stop ring's EMERGENCY and STOP: each letter is drawn on its own, turned to the circle, centred on the middle of the text's arc.
  =========================================================================== }
procedure TSchematicPainter.ArcText(const S: String; const Centre: TDPoint; R, H: Double; Top: Boolean);
var
  C: TPoint;
  Rp, Span, A, Wc, Hc, Ox, Oy, Cx, Cy, Rot: Double;
  k: Integer;
  Ch: String;
begin
  C := Px(Centre);
  Rp := R * FT.GetZoomFactor;
  if (S <> '') and (Rp >= 2) then
  begin
    FCanvas.Font.Name := 'Arial';
    FCanvas.Font.Style := [fsBold];
    FCanvas.Font.Height := -Max(1, Round(H * FT.GetZoomFactor));
    FCanvas.Font.Color := Col(0);
    FCanvas.Brush.Style := bsClear;
    { the angle the whole text takes: the letters' widths along the arc, with a little room between them }
    FCanvas.Font.Orientation := 0;
    Span := 0;
    for k := 1 to Length(S) do
      Span := Span + FCanvas.TextWidth(S[k]) * 1.08 / Rp;
    A := -Span / 2;
    for k := 1 to Length(S) do
    begin
      Ch := S[k];
      FCanvas.Font.Orientation := 0;
      Wc := FCanvas.TextWidth(Ch);
      Hc := FCanvas.TextHeight(Ch);
      A := A + Wc * 1.08 / Rp / 2;
      { the middle of the letter on the circle; the letter turned by Rot clockwise (on the top: its angle from the top, on the bottom: minus its angle from
        the bottom, so it reads left to right) }
      if Top then
      begin
        Cx := C.x + Rp * Sin(A);
        Cy := C.y - Rp * Cos(A);
        Rot := A;
      end
      else
      begin
        Cx := C.x + Rp * Sin(A);
        Cy := C.y + Rp * Cos(A);
        Rot := -A;
      end;
      FCanvas.Font.Orientation := -Round(Rot * 1800 / Pi);
      { TextOut puts the top left corner of the turned letter at the point: back from the middle by half the letter, turned }
      Ox := Wc / 2 * Cos(Rot) - Hc / 2 * Sin(Rot);
      Oy := Wc / 2 * Sin(Rot) + Hc / 2 * Cos(Rot);
      FCanvas.TextOut(Round(Cx - Ox), Round(Cy - Oy), Ch);
      A := A + Wc * 1.08 / Rp / 2;
    end;
    FCanvas.Font.Orientation := 0;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintSubpanel  (procedure)
  Parameters:
    O: TDrawSubpanel - the subpanel
  Notes:
    J64. The plate at the sheet's scale: with the enclosure's subpanel symbol, that drawing fitted to the plate (its largest rectangle on the plate's
    edge, each way on its own, as the cover's drawing); else the plate's edge, the usable area inside it dashed and the four mounting holes. The
    enclosure's name in small letters at the top left, inside.
  =========================================================================== }
procedure TSchematicPainter.PaintSubpanel(O: TDrawSubpanel);
var
  R: TDRect;
  P1, P2: TPoint;
  Cx, Cy, Hw, Hh, Hr: Double;
  ix, iy, i: Integer;
  MS: TMemoryStream;
  Rd: TXMLReader;
  Tag: String;
  Ob: TDrawingObject;
  Area, Best, Sx, Sy, OldSx, OldSy: Double;
  OldOrigin: TDPoint;
  Drawn: Boolean;

  procedure Rect_(const A, B: TDPoint; Round_: Boolean);
  begin
    P1 := Px(A);
    P2 := Px(B);
    FCanvas.Brush.Style := bsClear;
    if Round_ then
      FCanvas.Ellipse(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1)
    else
      FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
  end;

begin
  R := O.PlateRect;
  Drawn := False;
  { the subpanel symbol: read once into objects, its plate's edge the largest rectangle (else all of it) }
  if (O.Drawing <> '') and (O.DrawObjs = nil) and (FCurSheet <> nil) then
  begin
    O.DrawObjs := TDrawingList.Create;
    MS := TMemoryStream.Create;
    try
      MS.WriteBuffer(O.Drawing[1], Length(O.Drawing));
      MS.Position := 0;
      try
        Rd := TXMLReader.Create(MS);
        try
          if Rd.NextTag(Tag) and (Tag = 'TinyCAD') then
            FCurSheet.LoadXMLInto(Rd, O.DrawObjs, True, False);
        finally
          Rd.Free;
        end;
      except
        on Exception do
          O.DrawObjs.Clear;       { (a drawing that cannot be read draws nothing) }
      end;
    finally
      MS.Free;
    end;
    Best := 0;
    for i := 0 to O.DrawObjs.Count - 1 do
    begin
      Ob := O.DrawObjs[i];
      if (Ob is TDrawSquare) and TDrawSquare(Ob).IsSquare then
      begin
        Area := Abs(Ob.PointB.x - Ob.PointA.x) * Abs(Ob.PointB.y - Ob.PointA.y);
        if Area > Best then
        begin
          Best := Area;
          O.DrawRef := DRect(Min(Ob.PointA.x, Ob.PointB.x), Min(Ob.PointA.y, Ob.PointB.y), Max(Ob.PointA.x, Ob.PointB.x), Max(Ob.PointA.y, Ob.PointB.y));
        end;
      end;
    end;
    if Best = 0 then
      for i := 0 to O.DrawObjs.Count - 1 do
      begin
        Ob := O.DrawObjs[i];
        if i = 0 then
          O.DrawRef := DRect(Min(Ob.PointA.x, Ob.PointB.x), Min(Ob.PointA.y, Ob.PointB.y), Max(Ob.PointA.x, Ob.PointB.x), Max(Ob.PointA.y, Ob.PointB.y))
        else
          O.DrawRef := DRect(Min(O.DrawRef.Left, Min(Ob.PointA.x, Ob.PointB.x)), Min(O.DrawRef.Top, Min(Ob.PointA.y, Ob.PointB.y)),
            Max(O.DrawRef.Right, Max(Ob.PointA.x, Ob.PointB.x)), Max(O.DrawRef.Bottom, Max(Ob.PointA.y, Ob.PointB.y)));
      end;
  end;
  if (O.DrawObjs <> nil) and (O.DrawObjs.Count > 0) and (O.DrawRef.Right > O.DrawRef.Left) and (O.DrawRef.Bottom > O.DrawRef.Top) then
  begin
    Sx := (R.Right - R.Left) / (O.DrawRef.Right - O.DrawRef.Left);
    Sy := (R.Bottom - R.Top) / (O.DrawRef.Bottom - O.DrawRef.Top);
    FT.GetScaling(0, OldSx, OldSy);
    FT.SetScaling(0, Sx * OldSx, Sy * OldSy);
    OldOrigin := FT.SetTRM(DPoint((R.Left - O.DrawRef.Left * Sx) * OldSx, (R.Top - O.DrawRef.Top * Sy) * OldSy), DPoint(0, 0), 0);
    try
      for i := 0 to O.DrawObjs.Count - 1 do
        PaintObject(O.DrawObjs[i], False);
    finally
      FT.SetScaling(0, OldSx, OldSy);
      FT.EndTRM(OldOrigin);
    end;
    Drawn := True;
  end;
  if not Drawn then
  begin
    { the plate, the usable area (dashed) and the mounting holes }
    SetPen(RGB(0, 0, 0), 2, 0);
    Rect_(DPoint(R.Left, R.Top), DPoint(R.Right, R.Bottom), False);
    Cx := O.PlateW / 2;
    Cy := O.PlateH / 2;
    if (O.UsableW > 0) and (O.UsableH > 0) then
    begin
      SetPen(RGB(110, 110, 110), 1, 1);
      Rect_(O.ToSheet(Cx - O.UsableW / 2, Cy - O.UsableH / 2), O.ToSheet(Cx + O.UsableW / 2, Cy + O.UsableH / 2), False);
    end;
    if (O.HoleX > 0) and (O.HoleY > 0) and (O.HoleD > 0) then
    begin
      SetPen(RGB(0, 0, 0), 1, 0);
      Hw := O.HoleX / 2;
      Hh := O.HoleY / 2;
      Hr := O.HoleD / 2;
      for ix := -1 to 1 do
        for iy := -1 to 1 do
          if (ix <> 0) and (iy <> 0) then
            Rect_(O.ToSheet(Cx + ix * Hw - Hr, Cy + iy * Hh - Hr), O.ToSheet(Cx + ix * Hw + Hr, Cy + iy * Hh + Hr), True);
    end;
  end;
  if O.EnclName <> '' then
  begin
    P1 := Px(DPoint(R.Left + 4, R.Top + 3));
    FCanvas.Font.Height := -Max(8, Round(10 * FT.GetZoomFactor));
    FCanvas.Font.Color := Col(RGB(90, 90, 90));
    FCanvas.Brush.Style := bsClear;
    FCanvas.TextOut(P1.x, P1.y, O.EnclName);
  end;
end;

{ ===========================================================================
  TSchematicPainter.ReadDrawing  (function)
  Parameters:
    const ADrawing: String - a drawing (TinyCAD XML, as a footprint is kept)
    out Ref: TDRect - the rectangle all its objects take
  Returns:
    TDrawingList - its objects (empty when it cannot be read; the caller owns it)
  =========================================================================== }
function TSchematicPainter.ReadDrawing(const ADrawing: String; out Ref: TDRect): TDrawingList;
var
  MS: TMemoryStream;
  Rd: TXMLReader;
  Tag: String;
  i: Integer;
  Ob: TDrawingObject;
begin
  Result := TDrawingList.Create;
  Ref := DRect(0, 0, 0, 0);
  if (ADrawing <> '') and (FCurSheet <> nil) then
  begin
    MS := TMemoryStream.Create;
    try
      MS.WriteBuffer(ADrawing[1], Length(ADrawing));
      MS.Position := 0;
      try
        Rd := TXMLReader.Create(MS);
        try
          if Rd.NextTag(Tag) and (Tag = 'TinyCAD') then
            FCurSheet.LoadXMLInto(Rd, Result, True, False);
        finally
          Rd.Free;
        end;
      except
        on Exception do
          Result.Clear;       { (a drawing that cannot be read draws nothing) }
      end;
    finally
      MS.Free;
    end;
  end;
  for i := 0 to Result.Count - 1 do
  begin
    Ob := Result[i];
    if i = 0 then
      Ref := DRect(Min(Ob.PointA.x, Ob.PointB.x), Min(Ob.PointA.y, Ob.PointB.y), Max(Ob.PointA.x, Ob.PointB.x), Max(Ob.PointA.y, Ob.PointB.y))
    else
      Ref := DRect(Min(Ref.Left, Min(Ob.PointA.x, Ob.PointB.x)), Min(Ref.Top, Min(Ob.PointA.y, Ob.PointB.y)),
        Max(Ref.Right, Max(Ob.PointA.x, Ob.PointB.x)), Max(Ref.Bottom, Max(Ob.PointA.y, Ob.PointB.y)));
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintFitted  (procedure)
  Parameters:
    Objs: TDrawingList - a drawing's objects; const Ref: TDRect - the rectangle they take; const R: TDRect - where they go on the sheet
  Notes:
    The objects drawn stretched (each way on its own) so Ref fills R.
  =========================================================================== }
procedure TSchematicPainter.PaintFitted(Objs: TDrawingList; const Ref, R: TDRect);
var
  Sx, Sy, OldSx, OldSy: Double;
  OldOrigin: TDPoint;
  i: Integer;
begin
  if (Objs <> nil) and (Objs.Count > 0) and (Ref.Right > Ref.Left) and (Ref.Bottom > Ref.Top) then
  begin
    Sx := (R.Right - R.Left) / (Ref.Right - Ref.Left);
    Sy := (R.Bottom - R.Top) / (Ref.Bottom - Ref.Top);
    FT.GetScaling(0, OldSx, OldSy);
    FT.SetScaling(0, Sx * OldSx, Sy * OldSy);
    OldOrigin := FT.SetTRM(DPoint((R.Left - Ref.Left * Sx) * OldSx, (R.Top - Ref.Top * Sy) * OldSy), DPoint(0, 0), 0);
    try
      for i := 0 to Objs.Count - 1 do
        PaintObject(Objs[i], False);
    finally
      FT.SetScaling(0, OldSx, OldSy);
      FT.EndTRM(OldOrigin);
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintTermStrip  (procedure)
  Parameters:
    O: TDrawTermStrip - the terminal blocks on a rail
  Notes:
    J67. Each block is its product's footprint fitted to its place on the rail (turned a quarter turn on a rail across the page; the footprints are drawn
    for a rail down the page); a block with no footprint is its outline crossed. A space is a dotted outline as wide as the widest block.
  =========================================================================== }
procedure TSchematicPainter.PaintTermStrip(O: TDrawTermStrip);
var
  i, k: Integer;
  R: TDRect;
  F: TTermFootprint;
  P1, P2: TPoint;
  Turned: Boolean;
  C: TDrawingObject;
begin
  Turned := not O.RailVertical;
  for i := 0 to High(O.Items) do
  begin
    R := O.ItemRect(i);
    P1 := Px(DPoint(R.Left, R.Top));
    P2 := Px(DPoint(R.Right, R.Bottom));
    if O.Items[i].Kind = TB_SPACE then
    begin
      SetPen(RGB(150, 150, 150), 1, 2);
      FCanvas.Brush.Style := bsClear;
      FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
    end
    else
    begin
      { (a block hides the rail behind it) }
      FCanvas.Brush.Style := bsSolid;
      FCanvas.Brush.Color := Col(RGB(255, 255, 255));
      FCanvas.Pen.Style := psClear;
      FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
      FCanvas.Pen.Style := psSolid;
      FCanvas.Brush.Style := bsClear;
      F := O.FootprintOf(ItemKey(O.Items[i]));
      if (F <> nil) and (F.Objs = nil) then
      begin
        F.Objs := ReadDrawing(F.Drawing, F.Ref);
        F.TurnedObjs := TDrawingList.Create;
        for k := 0 to F.Objs.Count - 1 do
        begin
          C := F.Objs[k].Clone;
          C.RotateAbout(DPoint(0, 0), 3);
          F.TurnedObjs.Add(C);
        end;
        F.TurnedRef := DRect(-F.Ref.Bottom, F.Ref.Left, -F.Ref.Top, F.Ref.Right);
      end;
      if (F <> nil) and (F.Objs.Count > 0) then
      begin
        if Turned then
          PaintFitted(F.TurnedObjs, F.TurnedRef, R)
        else
          PaintFitted(F.Objs, F.Ref, R);
      end
      else
      begin
        SetPen(RGB(0, 0, 0), 1, 0);
        FCanvas.Brush.Style := bsClear;
        FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
        FCanvas.Line(P1.x, P1.y, P2.x, P2.y);
        FCanvas.Line(P1.x, P2.y, P2.x, P1.y);
      end;
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintDinRail  (procedure)
  Parameters:
    O: TDrawDinRail - the rail
  Notes:
    J64. Seen from the front at the sheet's scale: its edges and folds as lines along it (RailProfileInfo), the two ends across it, and with Slotted the
    long slots down its middle at the profile's pitch, centred on its length (only whole slots).
  =========================================================================== }
procedure TSchematicPainter.PaintDinRail(O: TDrawDinRail);
var
  Inf: TRailProfileInfo;
  L, Half, C0, Along: Double;
  i, N: Integer;
  P1, P2, Q1, Q2: TPoint;
  Rp: Integer;
begin
  Inf := RailProfileInfo(O.Profile);
  L := O.LengthMm;
  Half := Inf.Width / 2;
  SetPen(RGB(0, 0, 0), 1, 0);
  FCanvas.Brush.Style := bsClear;
  for i := 0 to 5 do
  begin
    P1 := Px(O.ToSheet(0, Inf.Lines[i] - Half));
    P2 := Px(O.ToSheet(L, Inf.Lines[i] - Half));
    FCanvas.Line(P1.x, P1.y, P2.x, P2.y);
  end;
  P1 := Px(O.ToSheet(0, -Half));
  P2 := Px(O.ToSheet(0, Half));
  FCanvas.Line(P1.x, P1.y, P2.x, P2.y);
  P1 := Px(O.ToSheet(L, -Half));
  P2 := Px(O.ToSheet(L, Half));
  FCanvas.Line(P1.x, P1.y, P2.x, P2.y);
  if O.Slotted and (Inf.Pitch > 0) and (L >= Inf.SlotL + 2) then
  begin
    N := Floor((L - Inf.SlotL - 2) / Inf.Pitch) + 1;
    C0 := (L - (N - 1) * Inf.Pitch) / 2;
    for i := 0 to N - 1 do
    begin
      Along := C0 + i * Inf.Pitch;
      Q1 := Px(O.ToSheet(Along - Inf.SlotL / 2, -Inf.SlotW / 2));
      Q2 := Px(O.ToSheet(Along + Inf.SlotL / 2, Inf.SlotW / 2));
      Rp := Max(1, Min(Abs(Q2.x - Q1.x), Abs(Q2.y - Q1.y)));
      FCanvas.RoundRect(Min(Q1.x, Q2.x), Min(Q1.y, Q2.y), Max(Q1.x, Q2.x) + 1, Max(Q1.y, Q2.y) + 1, Rp, Rp);
    end;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintEnclCover  (procedure)
  Parameters:
    O: TDrawEnclCover - the cover
  Notes:
    The cover (grey in the layout, white in the stencil) with its rulers along the top and the left in the cover's units, the hardware already on it dashed with
    its name, and the penetrations: in the layout the face of each device in its colour with its name above it; in the stencil the cutout with a centre cross,
    the name, the size and the position from the top left corner. On the screen the chosen penetration is marked blue with its spacing (TEnclDimArray).
  =========================================================================== }
procedure TSchematicPainter.PaintEnclCover(O: TDrawEnclCover);
const
  TH = 11;                  // the height of the ruler numbers, names and sizes: 2.2 mm on the sheet
  SEL_COLOR = $C06000;       // the chosen penetration and its spacing (BGR: a blue)
var
  R: TDRect;
  S, V, Step, Minor, Y0, X0, W, H, Fw, Fh, Out_L, Out_T: Double;
  i, k: Integer;
  A, B, C: TDPoint;
  P1, P2: TPoint;
  Dims: TEnclDimArray;
  Steps: array of Double;
  Txt: String;
  WasSel: Boolean;
  Lt, Pt, Ph, Pw, Lh, Ed, Ri, Band, NameUp, Pl, Pr, Pb, Ex, Eu, Edn: Double;
  TxtCol: Cardinal;
  Rad: Double;
  N: Integer;

  { the sheet x of a ruler value: from the left edge, or from the right edge in the back view (the cover is seen from behind) }
  function RX(Val: Double): Double;
  begin
    if O.BackView then
      Result := R.Right - Val * S
    else
      Result := R.Left + Val * S;
  end;

  procedure Box(const L, T, Rt, Bt: TDPoint; Round_: Boolean; Fill: Boolean; FillColor: Cardinal);
  begin
    P1 := Px(L);
    P2 := Px(DPoint(Rt.x, Bt.y));
    if Fill then
    begin
      FCanvas.Brush.Style := bsSolid;
      if FAllBlack then
        FCanvas.Brush.Color := clWhite      { (a black and white print: the faces are left white) }
      else
        FCanvas.Brush.Color := TColor(FillColor and $FFFFFF);
    end
    else
      FCanvas.Brush.Style := bsClear;
    if Round_ then
      FCanvas.Ellipse(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1)
    else
      FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
    FCanvas.Brush.Style := bsClear;
  end;

  { a rectangle with rounded corners (Rad design units; 0 square) from corner A to corner B, filled or not }
  procedure RoundBox(const A, B: TDPoint; Rad: Double; Fill: Boolean; FillColor: Cardinal);
  var
    Q1, Q2: TPoint;
    Rp: Integer;
  begin
    Q1 := Px(A);
    Q2 := Px(B);
    Rp := Max(1, Round(2 * Rad * FT.GetZoomFactor));
    if Fill then
    begin
      FCanvas.Brush.Style := bsSolid;
      if FAllBlack then
        FCanvas.Brush.Color := clWhite
      else
        FCanvas.Brush.Color := TColor(FillColor and $FFFFFF);
    end
    else
      FCanvas.Brush.Style := bsClear;
    if Rad <= 0 then
      FCanvas.Rectangle(Min(Q1.x, Q2.x), Min(Q1.y, Q2.y), Max(Q1.x, Q2.x) + 1, Max(Q1.y, Q2.y) + 1)
    else
      FCanvas.RoundRect(Min(Q1.x, Q2.x), Min(Q1.y, Q2.y), Max(Q1.x, Q2.x) + 1, Max(Q1.y, Q2.y) + 1, Rp, Rp);
    FCanvas.Brush.Style := bsClear;
  end;

  { a centred shape of W x H cover units at the cover point (Cx, Cy) }
  procedure Shape(Cx, Cy, Sw, Sh: Double; Round_, Fill: Boolean; FillColor: Cardinal);
  begin
    Box(O.ToSheet(Cx - Sw / 2, Cy - Sh / 2), DPoint(0, 0), O.ToSheet(Cx + Sw / 2, Cy + Sh / 2), O.ToSheet(Cx + Sw / 2, Cy + Sh / 2), Round_, Fill, FillColor);
  end;

  { ===========================================================================
    RotaryHandle  (nested procedure)
    Parameters:
      Pi_: Integer - a rotary disconnect penetration (PEN_ROTSQ or PEN_ROTPISTOL); F: Double - its face, cover units
    Notes:
      J56. The handle as it looks at OFF, in the layout: a square plate (its colour) with a round red knob and a bar across it, a screw in the middle and
      the O window at the left; or a round plate with a pistol grip hanging down from its centre (red, a white pointer on it). The handle is red on a
      yellow plate, black on any other colour.
    =========================================================================== }
  procedure RotaryHandle(Pi_: Integer; F: Double);
  var
    Cx, Cy, Hr, Gr, L, An: Double;
    Hc, Hd: Cardinal;
    Pts: array of TPoint;
    j, M: Integer;

    procedure PutPt(X, Y: Double);
    begin
      Pts[M] := Px(O.ToSheet(X, Y));
      Inc(M);
    end;

  begin
    Cx := O.Pens[Pi_].X;
    Cy := O.Pens[Pi_].Y;
    if O.Pens[Pi_].Color = $30D0E0 then
    begin
      Hc := RGB(215, 35, 35);
      Hd := RGB(170, 20, 20);
    end
    else
    begin
      Hc := RGB(45, 45, 45);
      Hd := RGB(20, 20, 20);
    end;
    SetPen(RGB(40, 40, 40), 1, 0);
    if O.Pens[Pi_].Kind = PEN_ROTSQ then
    begin
      { the plate, the knob, the bar across it, the O window at its left, the screw }
      RoundBox(O.ToSheet(Cx - F / 2, Cy - F / 2), O.ToSheet(Cx + F / 2, Cy + F / 2), F * 0.05, True, O.Pens[Pi_].Color);
      Shape(Cx, Cy, F * 0.86, F * 0.86, True, True, Hc);
      Shape(Cx - F * 0.36, Cy, F * 0.09, F * 0.16, False, True, O.Pens[Pi_].Color);
      EnclText('O', O.ToSheet(Cx - F * 0.36, Cy), F * 0.11 * O.Scale, 1, 1, RGB(0, 0, 0), True);
      RoundBox(O.ToSheet(Cx - F * 0.29, Cy - F * 0.11), O.ToSheet(Cx + F * 0.47, Cy + F * 0.11), F * 0.04, True, Hd);
      Shape(Cx, Cy, F * 0.07, F * 0.07, True, True, RGB(200, 200, 200));
    end
    else
    begin
      { the round plate, then the grip as one outline: half a circle round the centre (upwards), down to the end of the grip and half a circle round
        that end }
      Shape(Cx, Cy, F, F, True, True, O.Pens[Pi_].Color);
      Hr := F * 0.31;
      Gr := F * 0.17;
      L := O.PistolReach(Pi_) - Gr;
      SetLength(Pts, 2 * 13);
      M := 0;
      for j := 0 to 12 do
      begin
        An := Pi + j * Pi / 12;
        PutPt(Cx + Hr * Cos(An), Cy + Hr * Sin(An));
      end;
      for j := 0 to 12 do
      begin
        An := j * Pi / 12;
        PutPt(Cx + Gr * Cos(An), Cy + L + Gr * Sin(An));
      end;
      if FAllBlack then
        FCanvas.Brush.Color := clWhite
      else
        FCanvas.Brush.Color := TColor(Hc and $FFFFFF);
      FCanvas.Brush.Style := bsSolid;
      FCanvas.Polygon(Pts);
      FCanvas.Brush.Style := bsClear;
      { the white pointer along the grip, with its cross at the end }
      SetPen(RGB(120, 120, 120), 1, 0);
      Shape(Cx, Cy + L * 0.45, F * 0.06, L * 0.8, False, True, RGB(245, 245, 245));
      Shape(Cx, Cy + L * 0.85, F * 0.22, F * 0.06, False, True, RGB(245, 245, 245));
    end;
  end;

begin
  { a chosen cover is drawn in its own colours (its handles show that it is chosen): a cover all in the selection colour would hide its devices }
  WasSel := FSel;
  FSel := False;
  SetLength(FTextRects, 0);
  R := O.CoverRect;
  S := O.Scale;
  { the cover }
  SetPen(RGB(0, 0, 0), 2, 0);
  if O.Display = ENCL_LAYOUT then
    Box(DPoint(R.Left, R.Top), DPoint(0, 0), DPoint(R.Right, R.Bottom), DPoint(R.Right, R.Bottom), False, True, RGB(228, 228, 228))
  else
    Box(DPoint(R.Left, R.Top), DPoint(0, 0), DPoint(R.Right, R.Bottom), DPoint(R.Right, R.Bottom), False, False, 0);
  { the rulers: the major step is the first that leaves 7 mm between its numbers }
  if O.Units = ENCL_UNIT_MM then
    Steps := [10, 20, 50, 100, 200, 500, 1000]
  else
    Steps := [1, 2, 3, 6, 12, 24, 48];
  Step := Steps[High(Steps)];
  for k := High(Steps) downto 0 do
    if Steps[k] * S >= 35 then
      Step := Steps[k];
  if O.Units = ENCL_UNIT_MM then
    Minor := 10
  else
    Minor := 1;
  if Minor * S < 4 then
    Minor := Step;
  SetPen(RGB(0, 0, 0), 1, 0);
  { the rulers lie just outside the enclosure's drawing when it stands out past the cover's edge (hinges, latches); they still count from the edge }
  Out_L := 0;
  Out_T := 0;
  if (O.Drawing <> '') and EnclDrawingLoad(O) then
  begin
    if O.BackView then
      Out_L := Max(0, (O.DrawExt.Right - O.DrawRef.Right) * (R.Right - R.Left) / (O.DrawRef.Right - O.DrawRef.Left))
    else
      Out_L := Max(0, (O.DrawRef.Left - O.DrawExt.Left) * (R.Right - R.Left) / (O.DrawRef.Right - O.DrawRef.Left));
    Out_T := Max(0, (O.DrawRef.Top - O.DrawExt.Top) * (R.Bottom - R.Top) / (O.DrawRef.Bottom - O.DrawRef.Top));
  end;
  Y0 := R.Top - Out_T - ENCL_BAND * 0.3;
  X0 := R.Left - Out_L - ENCL_BAND * 0.3;
  Ln(DPoint(R.Left, Y0), DPoint(R.Right, Y0));
  Ln(DPoint(X0, R.Top), DPoint(X0, R.Bottom));
  V := 0;
  while V <= O.CoverW + 0.0001 do
  begin
    if Abs(V / Step - System.Round(V / Step)) < 0.0001 then
    begin
      Ln(DPoint(RX(V), Y0 - 6), DPoint(RX(V), Y0));
      EnclText(FloatToStr(System.Round(V * 100) / 100), DPoint(RX(V), Y0 - 7), TH, 1, 2, RGB(0, 0, 0), False);
    end
    else
      Ln(DPoint(RX(V), Y0 - 3), DPoint(RX(V), Y0));
    V := V + Minor;
  end;
  V := 0;
  while V <= O.CoverH + 0.0001 do
  begin
    if Abs(V / Step - System.Round(V / Step)) < 0.0001 then
    begin
      Ln(DPoint(X0 - 6, R.Top + V * S), DPoint(X0, R.Top + V * S));
      if O.CoverH - V >= Step * 0.3 then
        EnclText(FloatToStr(System.Round(V * 100) / 100), DPoint(X0 - 7, R.Top + V * S), TH, 2, 1, RGB(0, 0, 0), False);
    end
    else
      Ln(DPoint(X0 - 3, R.Top + V * S), DPoint(X0, R.Top + V * S));
    V := V + Minor;
  end;
  { the whole width and height at the ends of the rulers, and the units in the corner }
  Ln(DPoint(R.Right, Y0 - 6), DPoint(R.Right, Y0));
  Ln(DPoint(X0 - 6, R.Bottom), DPoint(X0, R.Bottom));
  EnclText(O.FmtLen(O.CoverW) + ' ' + O.UnitName, DPoint(R.Right + 3, Y0), TH, 0, 1, RGB(0, 0, 160), True);
  EnclText(O.FmtLen(O.CoverH) + ' ' + O.UnitName, DPoint(X0 - 7, R.Bottom + 2), TH, 2, 0, RGB(0, 0, 160), True);
  if O.BackView then
    EnclText(O.EnclName + '  ' + rsEnclBackView, DPoint(R.Left, R.Bottom + 3), TH, 0, 0, RGB(0, 0, 0), False)
  else
    EnclText(O.EnclName, DPoint(R.Left, R.Bottom + 3), TH, 0, 0, RGB(0, 0, 0), False);
  { the enclosure's own drawing (its panel symbol), on the cover }
  if O.Drawing <> '' then
    EnclDrawing(O);
  { the hardware already on the cover }
  for i := 0 to High(O.Hardware) do
  begin
    SetPen(RGB(90, 90, 90), 1, 1);
    Shape(O.Hardware[i].X, O.Hardware[i].Y, O.Hardware[i].W, O.Hardware[i].H, O.Hardware[i].Shape = HW_ROUND, False, 0);
    EnclText(O.Hardware[i].Name, O.ToSheet(O.Hardware[i].X, O.Hardware[i].Y + O.Hardware[i].H / 2), TH * 0.9, 1, 0, RGB(90, 90, 90), False);
  end;
  { the penetrations }
  for i := 0 to High(O.Pens) do
  begin
    C := O.ToSheet(O.Pens[i].X, O.Pens[i].Y);
    O.PenCut(i, W, H);
    O.PenFace(i, Fw, Fh);
    { the legend plate above the device's face: as wide as the face (30 mm at least), its lines in it; dashed on the stencil (it is not cut) }
    Ph := O.LegendHeight(i);
    NameUp := Fh / 2;        { how far above the centre the name goes (above the plate or the ring when there is one) }
    if Ph > 0 then
    begin
      Pw := Max(Fw, 30 / O.UnitMm);
      Pt := O.Pens[i].Y - Fh / 2 - 2 / O.UnitMm - Ph;
      if O.Display = ENCL_LAYOUT then
      begin
        SetPen(RGB(40, 40, 40), 1, 0);
        Shape(O.Pens[i].X, Pt + Ph / 2, Pw, Ph, False, True, RGB(250, 250, 250));
      end
      else
      begin
        SetPen(RGB(0, 0, 0), 1, 1);
        Shape(O.Pens[i].X, Pt + Ph / 2, Pw, Ph, False, False, 0);
      end;
      { each line in its own band of the plate (the first 10 mm, the others 6 mm): at most the ruler's size and 60 % of its band high, and smaller still when
        it is wider than the plate (2 mm kept clear at each end) }
      for k := 0 to Min(O.Pens[i].Legend, LEGEND_MAX) - 1 do
      begin
        if k = 0 then
        begin
          Lt := Pt + 5 / O.UnitMm;
          Lh := 10 / O.UnitMm * S;
        end
        else
        begin
          Lt := Pt + (10 + 6 * k - 3) / O.UnitMm;
          Lh := 6 / O.UnitMm * S;
        end;
        EnclText(O.Pens[i].Lines[k], O.ToSheet(O.Pens[i].X, Lt), Min(TH * 0.9, Lh * 0.6), 1, 1, RGB(0, 0, 0), k = 0, (Pw - 4 / O.UnitMm) * S);
      end;
      NameUp := Fh / 2 + Ph + 2 / O.UnitMm;
    end;
    { the legend plate of a 16, 22 or 30 mm device: a plate round it (rounded corners for 16 and 22 mm, square for 30 mm), black with white letters in the layout,
      its lines above the device's face, from the top, each made smaller when it is wider than the plate. On the stencil its outline, dashed, with its
      lines in black }
    if O.LegendAround(i) then
    begin
      O.PlateAround(i, Pl, Pt, Pr, Pb);
      if O.Pens[i].Kind = PEN_30 then
        Rad := 0
      else
        Rad := PLATE22_RADIUS / O.UnitMm * S;
      if O.Display = ENCL_LAYOUT then
      begin
        SetPen(RGB(90, 90, 90), 1, 0);
        RoundBox(O.ToSheet(Pl, Pt), O.ToSheet(Pr, Pb), Rad, True, RGB(25, 25, 25));
        TxtCol := RGB(255, 255, 255);
      end
      else
      begin
        SetPen(RGB(0, 0, 0), 1, 1);
        RoundBox(O.ToSheet(Pl, Pt), O.ToSheet(Pr, Pb), Rad, False, 0);
        TxtCol := RGB(0, 0, 0);
      end;
      N := Min(O.Pens[i].Legend, LEGEND_MAX);
      { the text room: from 2 mm under the top to 1 mm over the device's face, three bands; fewer lines are centred in it }
      Lh := ((O.Pens[i].Y - Max(Fw, W) / 2 - 1 / O.UnitMm) - (Pt + 2 / O.UnitMm)) / LEGEND_MAX;
      Lt := Pt + 2 / O.UnitMm + (LEGEND_MAX - N) * Lh / 2 + Lh / 2;
      for k := 0 to N - 1 do
      begin
        EnclText(O.Pens[i].Lines[k], O.ToSheet(O.Pens[i].X, Lt), Lh * S * 0.8, 1, 1, TxtCol, True, (Pr - Pl - 4 / O.UnitMm) * S);
        Lt := Lt + Lh;
      end;
      NameUp := Max(NameUp, O.Pens[i].Y - Pt);
    end;
    { the emergency stop ring round the device: yellow with EMERGENCY along the top and STOP along the bottom, the letters in the band between the device's
      face and the ring's edge, as high as half of it; dashed on the stencil (it is not cut) }
    Ed := O.EStopDiameter(i);
    if Ed > 0 then
    begin
      if O.Display = ENCL_LAYOUT then
      begin
        SetPen(RGB(40, 40, 40), 1, 0);
        Shape(O.Pens[i].X, O.Pens[i].Y, Ed, Ed, True, True, RGB(255, 210, 0));
        NameUp := Max(NameUp, Ed / 2);
        Ri := Max(Fw, W) / 2;
        Band := (Ed / 2 - Ri) * S;
        if Band > 0 then
        begin
          ArcText('EMERGENCY', C, Ri * S + Band / 2, Band * 0.5, True);
          ArcText('STOP', C, Ri * S + Band / 2, Band * 0.5, False);
        end;
      end
      else
      begin
        { (on the stencil the ring dashed, its words in black, round the cutout) }
        SetPen(RGB(0, 0, 0), 1, 1);
        Shape(O.Pens[i].X, O.Pens[i].Y, Ed, Ed, True, False, 0);
        Ri := Max(Fw, W) / 2;
        Band := (Ed / 2 - Ri) * S;
        if Band > 0 then
        begin
          ArcText('EMERGENCY', C, Ri * S + Band / 2, Band * 0.5, True);
          ArcText('STOP', C, Ri * S + Band / 2, Band * 0.5, False);
        end;
      end;
    end;
    if O.PenIsLabel(i) then
    begin
      { a label: its face with its text in it on the layout; its outline, dashed, with its size and place on the stencil (nothing is cut) }
      if O.Display = ENCL_LAYOUT then
      begin
        SetPen(RGB(40, 40, 40), 1, 0);
        Shape(O.Pens[i].X, O.Pens[i].Y, W, H, False, True, O.Pens[i].Color);
        { the name and the lines that have text, one band each down the label, each made smaller when it is wider than the label }
        N := 1;
        for k := 0 to LEGEND_MAX - 1 do
          if O.Pens[i].Lines[k] <> '' then
            Inc(N);
        Lh := H * S / N;
        Lt := C.y - H * S / 2 + Lh / 2;
        EnclText(O.Pens[i].Name, DPoint(C.x, Lt), Min(TH, Lh * 0.7), 1, 1, RGB(0, 0, 0), True, W * S * 0.92);
        for k := 0 to LEGEND_MAX - 1 do
          if O.Pens[i].Lines[k] <> '' then
          begin
            Lt := Lt + Lh;
            EnclText(O.Pens[i].Lines[k], DPoint(C.x, Lt), Min(TH * 0.9, Lh * 0.6), 1, 1, RGB(0, 0, 0), False, W * S * 0.92);
          end;
      end
      else
      begin
        SetPen(RGB(0, 0, 0), 1, 1);
        Shape(O.Pens[i].X, O.Pens[i].Y, W, H, False, False, 0);
        EnclText(O.Pens[i].Name, C, TH, 1, 2, RGB(0, 0, 0), True);
        EnclText(O.PenSizeText(i), C, TH * 0.9, 1, 0, RGB(0, 0, 0), False);
        EnclText('X ' + O.FmtLen(O.Pens[i].X) + '  Y ' + O.FmtLen(O.Pens[i].Y), DPoint(C.x, C.y + TH * 1.1), TH * 0.9, 1, 0, RGB(160, 0, 0), False);
      end;
    end
    else if O.Display = ENCL_LAYOUT then
    begin
      SetPen(RGB(40, 40, 40), 1, 0);
      if O.Pens[i].Kind in [PEN_ROTSQ, PEN_ROTPISTOL] then
        RotaryHandle(i, Fw)
      else if O.PenRound(i) then
      begin
        Shape(O.Pens[i].X, O.Pens[i].Y, Fw, Fw, True, True, RGB(200, 200, 200));
        Shape(O.Pens[i].X, O.Pens[i].Y, Fw * 0.72, Fw * 0.72, True, True, O.Pens[i].Color);
      end
      else if O.Pens[i].Kind in [PEN_DIN16, PEN_DIN8, PEN_DIN4] then
      begin
        Shape(O.Pens[i].X, O.Pens[i].Y, Fw, Fh, False, True, O.Pens[i].Color);
        Shape(O.Pens[i].X, O.Pens[i].Y - Fh * 0.12, Fw * 0.8, Fh * 0.45, False, True, RGB(150, 190, 150));
      end
      else
        Shape(O.Pens[i].X, O.Pens[i].Y, Fw, Fh, False, True, O.Pens[i].Color);
      EnclText(O.Pens[i].Name, O.ToSheet(O.Pens[i].X, O.Pens[i].Y - NameUp), TH, 1, 2, RGB(0, 0, 0), True);
    end
    else
    begin
      SetPen(RGB(0, 0, 0), 1, 0);
      Shape(O.Pens[i].X, O.Pens[i].Y, W, H, O.PenRound(i), False, 0);
      { (J56: a rotary handle's plate dashed round its shaft hole: the room it takes on the door; the pistol's grip as a dashed line down) }
      if O.Pens[i].Kind = PEN_ROTSQ then
      begin
        SetPen(RGB(0, 0, 0), 1, 1);
        Shape(O.Pens[i].X, O.Pens[i].Y, Fw, Fh, False, False, 0);
        SetPen(RGB(0, 0, 0), 1, 0);
      end
      else if O.Pens[i].Kind = PEN_ROTPISTOL then
      begin
        SetPen(RGB(0, 0, 0), 1, 1);
        Shape(O.Pens[i].X, O.Pens[i].Y, Fw, Fw, True, False, 0);
        Ln(O.ToSheet(O.Pens[i].X, O.Pens[i].Y + Fw / 2), O.ToSheet(O.Pens[i].X, O.Pens[i].Y + O.PistolReach(i)));
        SetPen(RGB(0, 0, 0), 1, 0);
      end;
      A := O.ToSheet(O.Pens[i].X - W * 0.75, O.Pens[i].Y);
      B := O.ToSheet(O.Pens[i].X + W * 0.75, O.Pens[i].Y);
      Ln(A, B);
      A := O.ToSheet(O.Pens[i].X, O.Pens[i].Y - H * 0.75);
      B := O.ToSheet(O.Pens[i].X, O.Pens[i].Y + H * 0.75);
      Ln(A, B);
      { the name, size and place under the cross, or under the legend plate or emergency stop ring round it }
      O.PenExtent(i, Ex, Eu, Edn);
      if O.LegendAround(i) or (O.EStopDiameter(i) > 0) or (O.Pens[i].Kind in [PEN_ROTSQ, PEN_ROTPISTOL]) then
        A := O.ToSheet(O.Pens[i].X, O.Pens[i].Y + Edn + 1 / O.UnitMm)
      else
        A := O.ToSheet(O.Pens[i].X, O.Pens[i].Y + H * 0.75);
      EnclText(O.Pens[i].Name, A, TH, 1, 0, RGB(0, 0, 0), True);
      EnclText(O.PenSizeText(i), DPoint(A.x, A.y + TH * 1.2), TH * 0.9, 1, 0, RGB(0, 0, 0), False);
      EnclText('X ' + O.FmtLen(O.Pens[i].X) + '  Y ' + O.FmtLen(O.Pens[i].Y), DPoint(A.x, A.y + TH * 2.3), TH * 0.9, 1, 0, RGB(160, 0, 0), False);
    end;
    { the chosen penetration (on the screen only): a blue frame and its spacing }
    if (i = O.SelPen) and not FPrinting then
    begin
      SetPen(SEL_COLOR, 1, 0);
      O.PenExtent(i, Ex, Eu, Edn);
      Shape(O.Pens[i].X, O.Pens[i].Y + (Edn - Eu) / 2, 2 * Ex + 4 / S, Eu + Edn + 4 / S, False, False, 0);
      if O.ShowDims then
        SetLength(Dims, 0)
      else
        Dims := O.Spacing(i);
      SetPen(SEL_COLOR, 1, 1);
      for k := 0 to High(Dims) do
        if Dims[k].Value > 0.0001 then
        begin
          Ln(Dims[k].A, Dims[k].B);
          Txt := O.FmtLen(Dims[k].Value);
          if Dims[k].Horizontal then
          begin
            Ln(DPoint(Dims[k].A.x, Dims[k].A.y - 4), DPoint(Dims[k].A.x, Dims[k].A.y + 4));
            Ln(DPoint(Dims[k].B.x, Dims[k].B.y - 4), DPoint(Dims[k].B.x, Dims[k].B.y + 4));
            EnclText(Txt, DPoint((Dims[k].A.x + Dims[k].B.x) / 2, Dims[k].A.y - 2), TH, 1, 2, SEL_COLOR, True);
          end
          else
          begin
            Ln(DPoint(Dims[k].A.x - 4, Dims[k].A.y), DPoint(Dims[k].A.x + 4, Dims[k].A.y));
            Ln(DPoint(Dims[k].B.x - 4, Dims[k].B.y), DPoint(Dims[k].B.x + 4, Dims[k].B.y));
            EnclText(Txt, DPoint(Dims[k].A.x + 3, (Dims[k].A.y + Dims[k].B.y) / 2), TH, 0, 1, SEL_COLOR, True);
          end;
        end;
    end;
  end;
  if O.ShowDims then
    EnclMeasures(O);
  { the alignment guides while a penetration is dragged (on the screen only) }
  if not FPrinting then
  begin
    SetPen(RGB(0, 160, 0), 1, 1);
    if O.GuideX >= 0 then
      Ln(O.ToSheet(O.GuideX, 0), O.ToSheet(O.GuideX, O.CoverH));
    if O.GuideY >= 0 then
      Ln(O.ToSheet(0, O.GuideY), O.ToSheet(O.CoverW, O.GuideY));
  end;
  FSel := WasSel;
end;

{ ===========================================================================
  TSchematicPainter.PaintCloud  (procedure)
  Parameters:
    O: TDrawCloud - the cloud
  Notes:
    Draws a revision cloud: each edge of the rectangle as a row of outward semicircular
    scallops.
  =========================================================================== }
procedure TSchematicPainter.PaintCloud(O: TDrawCloud);
var
  St: TLineStyleResource;
  L, T, R, B: Double;
  Pts: array of TPoint;
  Edges: array[0..3] of record A, Bp, Nrm: TDPoint end;
  e, n, k, j, Total: Integer;
  Len, Seg, Rad, Phi: Double;
  Ux, Uy: Double;
  C: TDPoint;
begin
  St := FOpts.Styles.Get(O.Style) as TLineStyleResource;
  SetPen(St.Color, St.Thickness, St.Style);
  L := Min(O.PointA.x, O.PointB.x); R := Max(O.PointA.x, O.PointB.x);
  T := Min(O.PointA.y, O.PointB.y); B := Max(O.PointA.y, O.PointB.y);
  { four edges, clockwise from the top left, each with its outward normal }
  Edges[0].A := DPoint(L, T); Edges[0].Bp := DPoint(R, T); Edges[0].Nrm := DPoint(0, -1);
  Edges[1].A := DPoint(R, T); Edges[1].Bp := DPoint(R, B); Edges[1].Nrm := DPoint(1, 0);
  Edges[2].A := DPoint(R, B); Edges[2].Bp := DPoint(L, B); Edges[2].Nrm := DPoint(0, 1);
  Edges[3].A := DPoint(L, B); Edges[3].Bp := DPoint(L, T); Edges[3].Nrm := DPoint(-1, 0);
  Total := 0;
  SetLength(Pts, 0);
  for e := 0 to 3 do
  begin
    Len := Hypot(Edges[e].Bp.x - Edges[e].A.x, Edges[e].Bp.y - Edges[e].A.y);
    if Len < 1 then
      Continue;
    n := Max(1, Round(Len / Max(2, O.Bump)));
    Seg := Len / n;
    Rad := Seg / 2;
    Ux := (Edges[e].Bp.x - Edges[e].A.x) / Len;
    Uy := (Edges[e].Bp.y - Edges[e].A.y) / Len;
    for k := 0 to n - 1 do
    begin
      C := DPoint(Edges[e].A.x + Ux * (k + 0.5) * Seg, Edges[e].A.y + Uy * (k + 0.5) * Seg);
      for j := 0 to 12 do
      begin
        Phi := Pi * j / 12;
        { a semicircle from one end of the scallop to the other, bulging outwards }
        SetLength(Pts, Total + 1);
        Pts[Total] := Px(DPoint(C.x + Rad * (-Cos(Phi) * Ux + Sin(Phi) * Edges[e].Nrm.x),
                                C.y + Rad * (-Cos(Phi) * Uy + Sin(Phi) * Edges[e].Nrm.y)));
        Inc(Total);
      end;
    end;
  end;
  FCanvas.Brush.Style := bsClear;
  if (Total > 1) and DashedPen then
    DashedPath(Pts, False)
  else if Total > 1 then
    FCanvas.Polyline(Pts);
end;

{ ===========================================================================
  TSchematicPainter.PaintRefText  (procedure)
  Parameters:
    O: TDrawRefText - the linked text
  Notes:
    Draws linked text (prefix, resolved value, suffix), with a frame when selected.
  =========================================================================== }
procedure TSchematicPainter.PaintRefText(O: TDrawRefText);
begin
  TextBox(O.DisplayText, O.PointA, O.PointB, False, O.FontStyle, O.FontColor);
  if FSel then
  begin
    SetPen(0, 1, 0);
    FCanvas.Pen.Color := FSelColor;
    FCanvas.Frame(Px(O.PointA).x - 1, Px(O.PointB).y - 1, Px(O.PointB).x + 2, Px(O.PointA).y + 2);
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintObject  (procedure)
  Parameters:
    Obj: TDrawingObject - the object
    Selected: Boolean - True to draw it highlighted
  Notes:
    Draws any drawing object by finding its class, in the selection color when selected. Used
    for sheets, the placement ghost and previews.
  =========================================================================== }
procedure TSchematicPainter.PaintObject(Obj: TDrawingObject; Selected: Boolean);
var
  WasSel: Boolean;
begin
  WasSel := FSel;
  FSel := Selected;
  FOpts := Obj.Options;
  FCanvas.Brush.Style := bsClear;
  try
    if Obj is TDrawLine then
      PaintLine(Obj as TDrawLine)
    else if Obj is TDrawJunction then
      PaintJunction(Obj as TDrawJunction)
    else if Obj is TDrawNoConnect then
      PaintNoConnect(Obj as TDrawNoConnect)
    else if Obj is TDrawError then
      PaintError(Obj as TDrawError)
    else if Obj is TDrawSquare then
      PaintSquare(Obj as TDrawSquare)
    else if Obj is TDrawPolygon then
      PaintPolygon(Obj as TDrawPolygon)
    else if Obj is TDrawStencil then
      PaintStencil(Obj as TDrawStencil)
    else if Obj is TDrawMetaFile then
      PaintMetaFile(Obj as TDrawMetaFile)
    else if Obj is TDrawText then
      PaintText(Obj as TDrawText)
    else if Obj is TDrawLabel then
      PaintLabel(Obj as TDrawLabel)
    else if Obj is TDrawPower then
      PaintPower(Obj as TDrawPower)
    else if Obj is TDrawPin then
      PaintPin(Obj as TDrawPin)
    else if Obj is TDrawNoteText then
      PaintNote(Obj as TDrawNoteText)
    else if Obj is TDrawHierarchicalSymbol then
      PaintHierarchicalSymbol(Obj as TDrawHierarchicalSymbol)
    else if Obj is TDrawMethod then
      PaintMethod(Obj as TDrawMethod)
    else if Obj is TDrawLadder then
      PaintLadder(Obj as TDrawLadder)
    else if Obj is TDrawRungGrid then
      PaintRungGrid(Obj as TDrawRungGrid)
    else if Obj is TDrawBusSlash then
      PaintBusSlash(Obj as TDrawBusSlash)
    else if Obj is TDrawRuler then
      PaintRuler(Obj as TDrawRuler)
    else if Obj is TDrawMeasure then
      PaintMeasure(Obj as TDrawMeasure)
    else if Obj is TDrawCloud then
      PaintCloud(Obj as TDrawCloud)
    else if Obj is TDrawTable then
      PaintTable(Obj as TDrawTable)
    else if Obj is TDrawEnclCover then
      PaintEnclCover(Obj as TDrawEnclCover)
    else if Obj is TDrawSubpanel then
      PaintSubpanel(Obj as TDrawSubpanel)
    else if Obj is TDrawDinRail then
      PaintDinRail(Obj as TDrawDinRail)
    else if Obj is TDrawTermStrip then
      PaintTermStrip(Obj as TDrawTermStrip)
    else if Obj is TDrawRefText then
      PaintRefText(Obj as TDrawRefText);
  finally
    FSel := WasSel;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintSheet  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet
    Selected: TList - the selected objects (may be nil)
  Notes:
    Draws every object of a sheet in order, highlighting those in the selection.
  =========================================================================== }
procedure TSchematicPainter.PaintSheet(Sheet: TDesignSheet; Selected: TList);
var
  i: Integer;
begin
  FCurSheet := Sheet;
  FOpts := Sheet.Options;
  FPageW := Sheet.Details.PageWidth;
  FPageH := Sheet.Details.PageHeight;
  for i := 0 to Sheet.Drawing.Count - 1 do
    if not ((FPrinting and Sheet.Drawing[i].IsConstruction) or (FHideSymbolText and (Sheet.Drawing[i] is TDrawSymbolText))) then
      PaintObject(Sheet.Drawing[i], (Selected <> nil) and (Selected.IndexOf(Sheet.Drawing[i]) >= 0));
end;

{ ===========================================================================
  TSchematicPainter.PaintObjects  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet the objects are on
    Objects: TList - the objects to draw (TDrawingObject), in order
  Notes:
    Draws only these objects of a sheet, none of them highlighted and nothing else (no page,
    border or title block): what Export Image draws of a selection.
  =========================================================================== }
procedure TSchematicPainter.PaintObjects(Sheet: TDesignSheet; Objects: TList);
var
  i: Integer;
begin
  FCurSheet := Sheet;
  FOpts := Sheet.Options;
  FPageW := Sheet.Details.PageWidth;
  FPageH := Sheet.Details.PageHeight;
  for i := 0 to Objects.Count - 1 do
    if not ((FPrinting and TDrawingObject(Objects[i]).IsConstruction) or (FHideSymbolText and (TObject(Objects[i]) is TDrawSymbolText))) then
      PaintObject(TDrawingObject(Objects[i]), False);
end;

{ ===========================================================================
  TSchematicPainter.PaintPage  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet
    ShowGrid: Boolean - True to draw grid dots
    const Viewport: TRect - the visible pixel area, to skip dots outside it
    const AFileName: String - path of the file
    const ASheetsText: String - text
    const ADocNoText: String - text
  Notes:
    Draws the paper with its shadow, the grid dots (only when they are at least 6 pixels apart),
    and the border rectangle if the sheet has one.
  =========================================================================== }
procedure TSchematicPainter.PaintPage(Sheet: TDesignSheet; ShowGrid: Boolean; const Viewport: TRect;
  const AFileName: String; const ASheetsText: String; const ADocNoText: String);
var
  D: TDetails;
  P1, P2: TPoint;
  R: TDRect;
  Grid, X, Y: Double;
  DotSize: Integer;
  Gx, Gy: Integer;
begin
  FOpts := Sheet.Options;     // (the fonts of the title block and rulers come from the sheet)
  D := Sheet.Details;
  P1 := Px(DPoint(0, 0));
  P2 := Px(DPoint(D.PageWidth, D.PageHeight));
  if not FPrinting then   // (on a printer there is the page itself, and nothing behind it)
  begin
    { shadow, then the paper }
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Pen.Style := psClear;
    FCanvas.Brush.Color := TColor($808080);
    FCanvas.Rectangle(P1.x + 4, P1.y + 4, P2.x + 5, P2.y + 5);
    FCanvas.Pen.Style := psSolid;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := clBlack;
    FCanvas.Brush.Color := TColor(FOpts.Colors.Get(UC_BACKGROUND) and $FFFFFF);       // the paper: the background color of the sheet
    FCanvas.Rectangle(P1.x, P1.y, P2.x + 1, P2.y + 1);
    { the grid, as dots, only when it is not too dense }
    Grid := Sheet.Snap.Grid;
    if ShowGrid and (Grid > 0) and (Grid * FT.GetZoomFactor >= 6) then
    begin
      DotSize := GridDotSize(FT.GetZoomFactor, FOnePxDots);
      X := 0;
      while X <= D.PageWidth do
      begin
        Y := 0;
        while Y <= D.PageHeight do
        begin
          Gx := Px(DPoint(X, Y)).x; Gy := Px(DPoint(X, Y)).y;
          if (Gx >= Viewport.Left) and (Gx <= Viewport.Right) and (Gy >= Viewport.Top) and (Gy <= Viewport.Bottom) then
          begin
            { a dot is two thirds as many pixels wide as the zoom is hundreds of per cent (600% = 4 pixels; GridDotSize), or one pixel in the 1 px grid mode;
              centred on the grid point; from 3 pixels it is a circle }
            FCanvas.Brush.Style := bsSolid;
            if FOnePxDots then
              FCanvas.Brush.Color := TColor($404040)       // one pixel: dark, so it can be seen
            else
              FCanvas.Brush.Color := TColor($B0B0B0);
            if DotSize >= 3 then
            begin
              FCanvas.Pen.Style := psClear;
              FCanvas.Ellipse(Gx - (DotSize - 1) div 2, Gy - (DotSize - 1) div 2, Gx - (DotSize - 1) div 2 + DotSize + 1, Gy - (DotSize - 1) div 2 + DotSize + 1);
              FCanvas.Pen.Style := psSolid;
            end
            else
              FCanvas.FillRect(Gx - (DotSize - 1) div 2, Gy - (DotSize - 1) div 2, Gx - (DotSize - 1) div 2 + DotSize, Gy - (DotSize - 1) div 2 + DotSize);
            if DotSize >= 3 then
            begin
              { a big dot gets a darker pixel at its centre: the exact grid point, for placing things by hand }
              FCanvas.Brush.Color := TColor($606060);
              FCanvas.FillRect(Gx, Gy, Gx + 1, Gy + 1);
            end;
            FCanvas.Brush.Style := bsClear;
          end;
          Y := Y + Grid;
        end;
        X := X + Grid;
      end;
    end;
  end;
  { the border: a rectangle round the printable area }
  if D.ShowBorder then
  begin
    R := D.BorderRectangle;
    P1 := Px(DPoint(R.Left, R.Top));
    P2 := Px(DPoint(R.Right, R.Bottom));
    FCanvas.Pen.Color := clBlack;
    FCanvas.Pen.Width := Max(1, Dist(2));
    FCanvas.Brush.Style := bsClear;
    FCanvas.Rectangle(P1.x, P1.y, P2.x + 1, P2.y + 1);
    FCanvas.Pen.Width := 1;
  end;
  { the title block and the rulers (CDetails::Display) }
  PaintTitleBlock(Sheet, AFileName, ASheetsText, ADocNoText);
  PaintExtendedBlock(Sheet);
  PaintRulers(Sheet);
end;


const
  BOX_WIDTH = 400;          // CDetails::M_NBOXWIDTH
  LINE_HEIGHT = 18;         // M_NLINEHEIGHT
  RULER_HEIGHT = 15;        // M_NRULERHEIGHT

{ ===========================================================================
  TSchematicPainter.DetailsText  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet (its fonts and text sizes)
    const Str: String - the text
    X: Double - x of the anchor, design units
    Y: Double - y of the anchor, design units
    Centre: Boolean - True to centre the text on the anchor
    Vertical: Boolean - True to draw it reading upwards
    FontNumber: Integer - font resource number
    MaxWidth: Double - widest the text may be, 0 for no limit
    Font: TFontResource - font to use instead of FontNumber, nil for none
    Turn: Integer - quarter turns counter-clockwise
    MidEllipsis: Boolean - True to shorten text that is too wide by putting ... in its middle (file names), else the end is cut
  Notes:
    Draws one piece of title block or ruler text with TinyCAD's alignment: the bottom of the
    text at Y (TA_BOTTOM), left aligned or centred on X, or standing upright and reading
    upwards. Text longer than MaxWidth is cut to fit.
  =========================================================================== }
procedure TSchematicPainter.DetailsText(Sheet: TDesignSheet; const Str: String; X, Y: Double; Centre, Vertical: Boolean;
  FontNumber: Integer; MaxWidth: Double; Font: TFontResource; Turn: Integer; MidEllipsis: Boolean);
var
  S: String;
  W: Double;
  n, keep: Integer;
  function Wide(const T: String): Double;
  begin
    if Font <> nil then
      Result := Sheet.Options.Metrics.TextExtent(T, Font).cx
    else
      Result := Sheet.Options.TextExtent(T, FontNumber).cx;
  end;
begin
  S := Str;
  if S = '' then
    Exit;
  W := Wide(S);
  { TextOut with a width: the text is cut so it fits }
  if (MaxWidth > 0) and MidEllipsis and (W > MaxWidth) then
  begin
    { keep as many characters as fit, half from each end, with ... between them }
    n := UTF8Length(Str);
    keep := n - 1;
    while keep > 0 do
    begin
      S := UTF8Copy(Str, 1, (keep + 1) div 2) + '...' + UTF8Copy(Str, n - keep div 2 + 1, keep div 2);
      W := Wide(S);
      if W <= MaxWidth then
        Break;
      Dec(keep);
    end;
    if keep <= 0 then
    begin
      S := '...';
      W := Wide(S);
    end;
  end;
  if MaxWidth > 0 then
    while (Length(S) > 0) and (W > MaxWidth) do
    begin
      SetLength(S, Length(S) - 1);
      W := Wide(S);
    end;
  if S = '' then
    Exit;
  FFontOverride := Font;
  try
    if (Turn = 0) and Vertical then
      Turn := 1;
    { the text reads along a direction turned Turn quarter turns counter-clockwise (0 right, 1 up, 2 left, 3 down); centred, it is moved back half its width along that direction }
    if Centre then
      case Turn of
        0: X := X - W / 2;
        1: Y := Y + W / 2;
        2: X := X + W / 2;
        3: Y := Y - W / 2;
      end;
    TextAtTurn(S, DPoint(X, Y), Turn, FontNumber, 0);
  finally
    FFontOverride := nil;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintTitleBlock  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet
    const AFileName: String - path of the file
    const ASheetsText: String - text
    const ADocNoText: String - text
  Notes:
    Draws the title block in the bottom right corner of the page when the sheet's details are
    visible (CDetails::DisplayBox): the outline and its dividing lines, the captions Title,
    Author, File, Document, Sheets, Date and Revision, and the sheet's own text in the boxes.
    The block moves in from the edge when the rulers are on. With a revision history the
    revision and date shown are those of the current revision.
  =========================================================================== }
procedure TSchematicPainter.PaintTitleBlock(Sheet: TDesignSheet; const AFileName, ASheetsText, ADocNoText: String);
var
  D: TDetails;
  TLx, TLy, BRx, BRy, BottomRow, MiddleRow, TextSpace: Double;
begin
  D := Sheet.Details;
  if not D.IsVisible then
    Exit;
  if D.BlockStyle in [bsCustom, bsFullSide] then
  begin
    PaintBlockLayout(Sheet, AFileName, ASheetsText, ADocNoText);
    Exit;
  end;
  SetPen(0, 1, 0);
  TLx := D.PageWidth - BOX_WIDTH - 2;
  TLy := D.PageHeight - LINE_HEIGHT * 9 - 2;
  BRx := D.PageWidth - 2;
  BRy := D.PageHeight - 2;
  if D.HasRulers then
  begin
    TLx := TLx - RULER_HEIGHT; TLy := TLy - RULER_HEIGHT;
    BRx := BRx - RULER_HEIGHT; BRy := BRy - RULER_HEIGHT;
  end;
  TextSpace := LINE_HEIGHT / 2;
  BottomRow := (BRx - TLx) / 3;
  MiddleRow := BRx - (BRx - TLx) / 5;
  { the outline }
  Ln(DPoint(TLx, TLy), DPoint(BRx, TLy));
  Ln(DPoint(BRx, TLy), DPoint(BRx, BRy));
  Ln(DPoint(BRx, BRy), DPoint(TLx, BRy));
  Ln(DPoint(TLx, BRy), DPoint(TLx, TLy));
  { the horizontal lines }
  Ln(DPoint(TLx, TLy + LINE_HEIGHT * 2), DPoint(BRx, TLy + LINE_HEIGHT * 2));
  Ln(DPoint(TLx, TLy + LINE_HEIGHT * 5), DPoint(BRx, TLy + LINE_HEIGHT * 5));
  Ln(DPoint(TLx, TLy + LINE_HEIGHT * 7), DPoint(BRx, TLy + LINE_HEIGHT * 7));
  { the vertical lines }
  Ln(DPoint(MiddleRow, TLy + LINE_HEIGHT * 5), DPoint(MiddleRow, TLy + LINE_HEIGHT * 7));
  Ln(DPoint(TLx + BottomRow, TLy + LINE_HEIGHT * 7), DPoint(TLx + BottomRow, TLy + LINE_HEIGHT * 9));
  Ln(DPoint(MiddleRow, TLy + LINE_HEIGHT * 7), DPoint(MiddleRow, TLy + LINE_HEIGHT * 9));
  { the captions }
  DetailsText(Sheet, rsTitle, TLx + TextSpace, TLy + LINE_HEIGHT, False, False, fTEXT);
  DetailsText(Sheet, rsAuthor, TLx + TextSpace, TLy + LINE_HEIGHT * 3, False, False, fTEXT);
  DetailsText(Sheet, rsFile, TLx + TextSpace, TLy + LINE_HEIGHT * 6, False, False, fTEXT);
  DetailsText(Sheet, rsDocument, TLx + TextSpace, TLy + LINE_HEIGHT * 8, False, False, fTEXT);
  DetailsText(Sheet, rsSheets, MiddleRow + TextSpace, TLy + LINE_HEIGHT * 6, False, False, fTEXT);
  DetailsText(Sheet, rsDate, TLx + BottomRow + TextSpace, TLy + LINE_HEIGHT * 8, False, False, fTEXT);
  DetailsText(Sheet, rsRevision, MiddleRow + TextSpace, TLy + LINE_HEIGHT * 8, False, False, fTEXT);
  { the sheet's own text }
  DetailsText(Sheet, D.Title, TLx + TextSpace * 2, TLy + LINE_HEIGHT * 2, False, False, fTEXT);
  DetailsText(Sheet, D.Author, TLx + TextSpace * 2, TLy + LINE_HEIGHT * 4, False, False, fTEXT);
  DetailsText(Sheet, D.Org, TLx + TextSpace * 2, TLy + LINE_HEIGHT * 5, False, False, fTEXT);
  DetailsText(Sheet, AFileName, TLx + TextSpace * 2, TLy + LINE_HEIGHT * 7, False, False, fTEXT, MiddleRow - TLx - TextSpace * 4, nil, 0, True);
  if ADocNoText <> '' then
    DetailsText(Sheet, ADocNoText, TLx + TextSpace * 2, TLy + LINE_HEIGHT * 9, False, False, fTEXT)
  else
    DetailsText(Sheet, D.DocNo, TLx + TextSpace * 2, TLy + LINE_HEIGHT * 9, False, False, fTEXT);
  DetailsText(Sheet, ASheetsText, MiddleRow + TextSpace * 2, TLy + LINE_HEIGHT * 7, False, False, fTEXT);
  DetailsText(Sheet, D.EffectiveRevisionDate, TLx + BottomRow + TextSpace * 2, TLy + LINE_HEIGHT * 9, False, False, fTEXT);
  DetailsText(Sheet, D.EffectiveRevision, MiddleRow + TextSpace * 2, TLy + LINE_HEIGHT * 9, False, False, fTEXT);
end;

{ ===========================================================================
  TSchematicPainter.PaintExtendedBlock  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet
  Notes:
    The extended information of the title block, when the sheet shows its title block and has
    the extended information switched on (see UTitleBlock for where everything is): a table to
    the left of the block with a heading row (REV, DATE, DESCRIPTION, BY) and the five newest
    revisions below it, newest first by date or by revision label as the sheet says; and above
    the two together a cell halved into NOTES and REFERENCE with the text the sheet holds,
    filled out to the width of its half. A revision's description is its notes on one line; text
    too long for its column is cut at the column's edge, and notes too long for the cell end in
    "...".
  =========================================================================== }
procedure TSchematicPainter.PaintExtendedBlock(Sheet: TDesignSheet);
var
  D: TDetails;
  L: TExtendedLayout;
  Revs: TRevisionArray;
  i, k: Integer;
  TextSpace, FontH, ColW, Capacity: Double;
  Lines: TStringArray;
  Heads: array[0..3] of String;
  Cells: array[0..3] of String;
  function Base(Row: Integer): Double;      // where the text of a row stands: centred in its height
  begin
    Result := L.RowY[Row] + (L.RowHeight + FontH) / 2;
  end;
  function Flat(const S: String): String;
  begin
    Result := Trim(StringReplace(StringReplace(StringReplace(S, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), #9, ' ', [rfReplaceAll]));
  end;
  procedure Cell(const Str: String; Col, Row: Integer);
  begin
    DetailsText(Sheet, Str, L.ColX[Col] + TextSpace, Base(Row), False, False, fTEXT, L.ColX[Col + 1] - L.ColX[Col] - TextSpace * 2);
  end;
  procedure Part(const Caption, Text: String; Left, Top, Right, Bottom: Double);
  var
    j: Integer;
  begin
    Ln(DPoint(Left, Top), DPoint(Right, Top));
    Ln(DPoint(Right, Top), DPoint(Right, Bottom));
    Ln(DPoint(Right, Bottom), DPoint(Left, Bottom));
    Ln(DPoint(Left, Bottom), DPoint(Left, Top));
    DetailsText(Sheet, Caption, Left + TextSpace, Top + TB_LINE_HEIGHT, False, False, fTEXT);
    Capacity := Int((Bottom - 2 - (Top + TB_LINE_HEIGHT * 2)) / TB_LINE_HEIGHT) + 1;
    Lines := WrapToWidth(Text, Right - Left - TextSpace * 2, Sheet.Options, fTEXT, Trunc(Capacity));
    for j := 0 to High(Lines) do
      DetailsText(Sheet, Lines[j], Left + TextSpace, Top + TB_LINE_HEIGHT * 2 + TB_LINE_HEIGHT * j, False, False, fTEXT);
  end;
begin
  D := Sheet.Details;
  if not (D.IsVisible and not (D.BlockStyle in [bsLimited, bsCustom, bsFullSide])) then
    Exit;
  L := BlockLayout(D.BlockStyle, D.PageWidth, D.PageHeight, D.HasRulers);
  SetPen(0, 1, 0);
  TextSpace := TB_LINE_HEIGHT / 2;
  FontH := Sheet.Options.TextExtent('Ag', fTEXT).cy;
  { the revision table: its outline, the lines between its rows and its columns }
  Ln(DPoint(L.ColX[0], L.RowY[0]), DPoint(L.ColX[4], L.RowY[0]));
  Ln(DPoint(L.ColX[4], L.RowY[0]), DPoint(L.ColX[4], L.RowY[TB_ROWS]));
  Ln(DPoint(L.ColX[4], L.RowY[TB_ROWS]), DPoint(L.ColX[0], L.RowY[TB_ROWS]));
  Ln(DPoint(L.ColX[0], L.RowY[TB_ROWS]), DPoint(L.ColX[0], L.RowY[0]));
  for i := 1 to TB_ROWS - 1 do Ln(DPoint(L.ColX[0], L.RowY[i]), DPoint(L.ColX[4], L.RowY[i]));
  for i := 1 to 3 do Ln(DPoint(L.ColX[i], L.RowY[0]), DPoint(L.ColX[i], L.RowY[TB_ROWS]));
  { the headings and the five newest revisions }
  Heads[0] := 'REV'; Heads[1] := 'DATE'; Heads[2] := 'DESCRIPTION'; Heads[3] := 'BY';
  for i := 0 to 3 do Cell(Heads[i], i, 0);
  Revs := NewestRevisions(D.Revisions, D.Revision, D.LastChange, D.SortByRevision, EXTENDED_ROWS);
  for i := 0 to High(Revs) do
  begin
    Cells[0] := Revs[i].Rev; Cells[1] := Revs[i].Date; Cells[2] := Flat(Revs[i].Notes); Cells[3] := Revs[i].Author;
    for k := 0 to 3 do Cell(Cells[k], k, i + 1);
  end;
  { the cell above the block and the table: notes on the left, reference on the right }
  Part('NOTES', D.Notes, L.NoteL, L.NoteT, L.NoteR, L.NoteB);
  Part('REFERENCE', D.Reference, L.RefL, L.RefT, L.RefR, L.RefB);
end;

{ ===========================================================================
  TSchematicPainter.PaintBlockLayout  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet
    const AFileName, ASheetsText, ADocNoText: String - the values the sheet window knows (file name, "1 of 3", the document number it works out)
  Notes:
    Draws the details block of a sheet whose style is Custom: the nodes of its layout (UBlockLayout) in the order of the tree, each by its kind. The rules are those of the standard block and of the
    extended information (see PaintTitleBlock and PaintExtendedBlock): text stands on the bottom edge of its rectangle from its left edge, cut at the right edge; a memo wraps to its width, its first
    line a line height below its top; the table has a heading row and the five newest revisions in six equal rows. A text with a font of its own is drawn in it.
  =========================================================================== }
procedure TSchematicPainter.PaintBlockLayout(Sheet: TDesignSheet; const AFileName, ASheetsText, ADocNoText: String);
var
  D: TDetails;
  Lay: TBlockLayout;
  TextSpace: Double;
  { A node is drawn in its own coordinates (u across, v down, from the top left of its rectangle, as the standard block is); a turned node has its rectangle turned on the page (Turn 1: 90 degrees counter-clockwise, so its u runs up the page from the bottom edge and its v across from the left edge; 3: clockwise, u runs down from the top edge and v leftwards from the right edge). P gives the page point of (u, v), LW and LHt the node's own width and height. }
  function P(N: TBlockNode; U, V: Double): TDPoint;
  begin
    case N.Turn of
      1: Result := DPoint(N.Left + V, N.Bottom - U);
      2: Result := DPoint(N.Right - U, N.Bottom - V);
      3: Result := DPoint(N.Right - V, N.Top + U);
    else
      Result := DPoint(N.Left + U, N.Top + V);
    end;
  end;
  function LW(N: TBlockNode): Double;
  begin
    if N.Turn in [1, 3] then Result := N.Bottom - N.Top else Result := N.Right - N.Left;
  end;
  function LHt(N: TBlockNode): Double;
  begin
    if N.Turn in [1, 3] then Result := N.Right - N.Left else Result := N.Bottom - N.Top;
  end;
  procedure Seg(N: TBlockNode; U1, V1, U2, V2: Double);
  begin
    Ln(P(N, U1, V1), P(N, U2, V2));
  end;
  procedure Box(N: TBlockNode);
  begin
    Seg(N, 0, 0, LW(N), 0);
    Seg(N, LW(N), 0, LW(N), LHt(N));
    Seg(N, LW(N), LHt(N), 0, LHt(N));
    Seg(N, 0, LHt(N), 0, 0);
  end;
  function FontOf(N: TBlockNode): TFontResource;       // a new font resource for a node with a font of its own, else nil (the caller frees it)
  var
    Base: TFontResource;
  begin
    Result := nil;
    if N.FontName = '' then
      Exit;
    Base := Sheet.Options.Fonts.Get(fTEXT) as TFontResource;
    Result := TFontResource.Create;
    Result.Height := Round(Max(N.FontPoints, 4) * 96 / 72);
    Result.Width := 0;
    Result.Weight := 400;
    if N.FontBold then Result.Weight := 700;
    Result.Italic := Ord(N.FontItalic);
    Result.Underline := 0;
    Result.StrikeOut := 0;
    Result.CharSet := Base.CharSet;
    Result.FaceName := N.FontName;
  end;
  function ValueOf(const Src: String): String;
  begin
    if Src = 'title' then Result := D.Title
    else if Src = 'author' then Result := D.Author
    else if Src = 'org' then Result := D.Org
    else if Src = 'file' then Result := AFileName
    else if Src = 'docno' then
    begin
      if ADocNoText <> '' then Result := ADocNoText else Result := D.DocNo;
    end
    else if Src = 'sheets' then Result := ASheetsText
    else if Src = 'date' then Result := D.EffectiveRevisionDate
    else if Src = 'revision' then Result := D.EffectiveRevision
    else if Src = 'notes' then Result := D.Notes
    else if Src = 'reference' then Result := D.Reference
    else if D.CustomFields.FindBySource(Src) <> nil then Result := D.CustomFields.FindBySource(Src).Text
    else Result := '';
  end;
  { text standing on the line v from u (or centred on u), cut at MaxWidth }
  procedure TextAtLocal(N: TBlockNode; const Str: String; U, V: Double; Centre: Boolean; MaxWidth: Double; F: TFontResource; Ellipsis: Boolean = False);
  var
    Pt: TDPoint;
  begin
    Pt := P(N, U, V);
    DetailsText(Sheet, Str, Pt.X, Pt.Y, Centre, False, fTEXT, MaxWidth, F, N.Turn, Ellipsis);
  end;
  procedure Text(N: TBlockNode; const Str: String);
  var
    F: TFontResource;
  begin
    F := FontOf(N);
    try
      if N.Centre then
        TextAtLocal(N, Str, LW(N) / 2, LHt(N), True, LW(N), F, N.Source = 'file')
      else
        TextAtLocal(N, Str, 0, LHt(N), False, LW(N), F, N.Source = 'file');
    finally
      F.Free;
    end;
  end;
  procedure Memo(N: TBlockNode);
  var
    F: TFontResource;
    Lines: TStringArray;
    j, Capacity: Integer;
  begin
    F := FontOf(N);
    try
      Capacity := Trunc(Int((LHt(N) - 2 - TB_LINE_HEIGHT) / TB_LINE_HEIGHT) + 1);
      Lines := WrapToWidth(ValueOf(N.Source), LW(N), Sheet.Options, fTEXT, Capacity);
      for j := 0 to High(Lines) do
        TextAtLocal(N, Lines[j], 0, TB_LINE_HEIGHT + TB_LINE_HEIGHT * j, False, 0, F);
    finally
      F.Free;
    end;
  end;
  procedure Table(N: TBlockNode);
  var
    F: TFontResource;
    Sh: array[0..3] of Double;
    ColX: array[0..4] of Double;
    RowH, FontH, Total, Acc: Double;
    Revs: TRevisionArray;
    Heads: array[0..3] of String;
    Cells: array[0..3] of String;
    i, k: Integer;
    function Flat(const S: String): String;
    begin
      Result := Trim(StringReplace(StringReplace(StringReplace(S, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), #9, ' ', [rfReplaceAll]));
    end;
    procedure Cell(const Str: String; Col, Row: Integer);
    begin
      TextAtLocal(N, Str, ColX[Col] + TextSpace, RowH * Row + (RowH + FontH) / 2, False, ColX[Col + 1] - ColX[Col] - TextSpace * 2, F);
    end;
  begin
    F := FontOf(N);
    try
      ParseShares(N.Shares, Sh);
      Total := Sh[0] + Sh[1] + Sh[2] + Sh[3];
      Acc := 0;
      ColX[0] := 0;
      for i := 0 to 3 do
      begin
        Acc := Acc + Sh[i];
        ColX[i + 1] := LW(N) * Acc / Total;
      end;
      ColX[4] := LW(N);
      RowH := LHt(N) / TB_ROWS;
      if F <> nil then
        FontH := Sheet.Options.Metrics.TextExtent('Ag', F).cy
      else
        FontH := Sheet.Options.TextExtent('Ag', fTEXT).cy;
      Box(N);
      for i := 1 to TB_ROWS - 1 do Seg(N, 0, RowH * i, LW(N), RowH * i);
      for i := 1 to 3 do Seg(N, ColX[i], 0, ColX[i], LHt(N));
      Heads[0] := 'REV'; Heads[1] := 'DATE'; Heads[2] := 'DESCRIPTION'; Heads[3] := 'BY';
      for i := 0 to 3 do Cell(Heads[i], i, 0);
      Revs := NewestRevisions(D.Revisions, D.Revision, D.LastChange, D.SortByRevision, EXTENDED_ROWS);
      for i := 0 to High(Revs) do
      begin
        Cells[0] := Revs[i].Rev; Cells[1] := Revs[i].Date; Cells[2] := Flat(Revs[i].Notes); Cells[3] := Revs[i].Author;
        for k := 0 to 3 do Cell(Cells[k], k, i + 1);
      end;
    finally
      F.Free;
    end;
  end;
  procedure Image(N: TBlockNode);
  var
    Bmp: TBitmap;
    CF: TCustomField;
    P1, P2: TPoint;
  begin
    CF := D.CustomFields.FindBySource(N.Source);
    if (CF <> nil) and (CF.Kind = cfGraphic) then
      Bmp := BitmapOfData(CF.ImageType, CF.ImageData, N.Turn)      // (the picture of a custom field)
    else
      Bmp := NodeBitmap(N);                     // (its own picture; turned 90 degrees counter-clockwise when the item is Rotated)
    if Bmp = nil then
      Exit;
    try
      P1 := Px(DPoint(N.Left, N.Top));
      P2 := Px(DPoint(N.Right, N.Bottom));
      FCanvas.StretchDraw(Rect(P1.x, P1.y, P2.x + 1, P2.y + 1), Bmp);
    finally
      Bmp.Free;
    end;
  end;
  procedure Walk(N: TBlockNode);
  var
    i: Integer;
  begin
    case N.Kind of
      bkFrame: Box(N);
      bkLabel: Text(N, N.Text);
      bkField: Text(N, ValueOf(N.Source));
      bkMemo: Memo(N);
      bkTable: Table(N);
      bkImage: Image(N);
    end;
    for i := 0 to N.Count - 1 do
      Walk(N[i]);
  end;
begin
  D := Sheet.Details;
  if not D.IsVisible then
    Exit;
  Lay := D.CurrentLayout;
  try
    SetPen(0, 1, 0);
    TextSpace := TB_LINE_HEIGHT / 2;
    Walk(Lay.Root);
  finally
    Lay.Free;
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintRulers  (procedure)
  Parameters:
    Sheet: TDesignSheet - the sheet
  Notes:
    Draws the drawing frame when the sheet has rulers on (CDetails::DisplayRulers): an outer and
    an inner rectangle joined at the corners, divided into columns numbered 1, 2, 3 ... along
    the top and bottom and rows lettered A, B, C ... down the sides. A portrait page always has
    5 columns and 7 rows; a landscape page has the numbers set in its details.
  =========================================================================== }
procedure TSchematicPainter.PaintRulers(Sheet: TDesignSheet);
var
  D: TDetails;
  TL1x, TL1y, TL2x, TL2y, BR1x, BR1y, BR2x, BR2y, Split: Double;
  Cols, Rows, ColNo, RowNo: Integer;
begin
  D := Sheet.Details;
  if not D.HasRulers then
    Exit;
  SetPen(0, 1, 0);
  TL1x := 0; TL1y := 0;
  TL2x := RULER_HEIGHT + 2; TL2y := RULER_HEIGHT + 2;
  BR2x := D.PageWidth - RULER_HEIGHT - 2; BR2y := D.PageHeight - RULER_HEIGHT - 2;
  BR1x := D.PageWidth - 2; BR1y := D.PageHeight - 2;
  { the outer border }
  Ln(DPoint(TL1x, TL1y), DPoint(BR1x, TL1y));
  Ln(DPoint(BR1x, TL1y), DPoint(BR1x, BR1y));
  Ln(DPoint(BR1x, BR1y), DPoint(TL1x, BR1y));
  Ln(DPoint(TL1x, BR1y), DPoint(TL1x, TL1y));
  { the inner border }
  Ln(DPoint(TL2x, TL2y), DPoint(BR2x, TL2y));
  Ln(DPoint(BR2x, TL2y), DPoint(BR2x, BR2y));
  Ln(DPoint(BR2x, BR2y), DPoint(TL2x, BR2y));
  Ln(DPoint(TL2x, BR2y), DPoint(TL2x, TL2y));
  { the cross bracing at the corners }
  Ln(DPoint(TL1x, TL1y), DPoint(TL2x, TL2y));
  Ln(DPoint(BR1x, BR1y), DPoint(BR2x, BR2y));
  Ln(DPoint(BR1x, TL1y), DPoint(BR2x, TL2y));
  Ln(DPoint(TL1x, BR1y), DPoint(TL2x, BR2y));
  Cols := D.HorizRulerSize;
  Rows := D.VertRulerSize;
  if D.PageWidth < D.PageHeight then     // a portrait page
  begin
    Cols := 5;
    Rows := 7;
  end;
  if (Cols < 1) or (Rows < 1) then
    Exit;
  Split := (BR1x - TL1x) / Cols;
  for ColNo := 0 to Cols - 1 do
  begin
    Ln(DPoint(ColNo * Split, TL1y), DPoint(ColNo * Split, TL2y));
    DetailsText(Sheet, IntToStr(ColNo + 1), Split * ColNo + Split / 2, TL2y - 2, True, False, fPIN);
    Ln(DPoint(ColNo * Split, BR1y), DPoint(ColNo * Split, BR2y));
    DetailsText(Sheet, IntToStr(ColNo + 1), Split * ColNo + Split / 2, BR1y - 2, True, False, fPIN);
  end;
  Split := (BR1y - TL1y) / Rows;
  for RowNo := 0 to Rows - 1 do
  begin
    Ln(DPoint(TL1x, RowNo * Split), DPoint(TL2x, RowNo * Split));
    DetailsText(Sheet, Chr(Ord('A') + RowNo), TL2x - 2, Split * RowNo + Split / 2, True, True, fPIN);
    Ln(DPoint(BR1x, RowNo * Split), DPoint(BR2x, RowNo * Split));
    DetailsText(Sheet, Chr(Ord('A') + RowNo), BR1x - 1, Split * RowNo + Split / 2, True, True, fPIN);
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintPolygonHandles  (procedure)
  Parameters:
    Pg: TDrawPolygon
  Notes:
    Draws the handles of a selected polygon as small black squares (CDrawPolygon::PaintHandles),
    and the control point of a curved segment the same way. The squares are at least 2 pixels
    each side of the point so they can still be seen and picked when the sheet is zoomed out.
  =========================================================================== }
procedure TSchematicPainter.PaintPolygonHandles(Pg: TDrawPolygon);
var
  i, Half: Integer;
  Pt: TPoint;
begin
  Half := Max(2, Dist(2));
  FCanvas.Pen.Style := psSolid;
  FCanvas.Pen.Width := 1;
  FCanvas.Pen.Color := clBlack;
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := clBlack;
  for i := 0 to High(Pg.Handles) do
  begin
    Pt := Px(DPoint(Pg.Handles[i].X + Pg.PointA.x, Pg.Handles[i].Y + Pg.PointA.y));
    FCanvas.Rectangle(Pt.x - Half, Pt.y - Half, Pt.x + Half + 1, Pt.y + Half + 1);
    if Pg.Handles[i].Arc = Arc_control then
    begin
      Pt := Px(DPoint(Pg.Handles[i].Control.x + Pg.PointA.x, Pg.Handles[i].Control.y + Pg.PointA.y));
      FCanvas.Rectangle(Pt.x - Half, Pt.y - Half, Pt.x + Half + 1, Pt.y + Half + 1);
    end;
  end;
  FCanvas.Brush.Style := bsClear;
end;

{ ===========================================================================
  TSchematicPainter.PaintLineHandles  (procedure)
  Parameters:
    L: TDrawLine
  Notes:
    Draws the small light gray squares TinyCAD shows at both ends of a chosen wire
    (CDrawLine::PaintHandles: 4 design units across, centred on the end), at least 2 pixels each
    side so they can be seen when the sheet is zoomed out. Screen only: a printout or a picture
    does not have them (the view paints them after the sheet).
  =========================================================================== }
procedure TSchematicPainter.PaintLineHandles(L: TDrawingObject);
var
  k, Half: Integer;
  Pt: TPoint;
begin
  Half := Max(2, Dist(2));
  FCanvas.Pen.Style := psSolid;
  FCanvas.Pen.Width := 1;
  FCanvas.Pen.Color := TColor($808080);
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := TColor($C0C0C0);
  for k := 0 to 1 do
  begin
    if k = 0 then
      Pt := Px(L.PointA)
    else
      Pt := Px(L.PointB);
    FCanvas.Rectangle(Pt.x - Half, Pt.y - Half, Pt.x + Half + 1, Pt.y + Half + 1);
  end;
  FCanvas.Brush.Style := bsClear;
end;

{ ===========================================================================
  TSchematicPainter.PaintErrorMarker  (procedure)
  Parameters:
    const P: TDPoint - a point, in design units
    Selected: Boolean - flag
  Notes:
    The red circle TinyCAD puts on what Find (and the design rules check) has found
    (CDrawError::Paint): a ring of radius 6 units drawn with a heavy pen, red-brown (127, 0, 0),
    and bright red (255, 32, 32) for the one that is chosen. The ring and the pen are never
    smaller than a few pixels, so the circles can still be seen when the sheet is zoomed out.
  =========================================================================== }
procedure TSchematicPainter.PaintErrorMarker(const P: TDPoint; Selected: Boolean);
var
  C: TPoint;
  R: Integer;
begin
  C := Px(P);
  R := Max(Dist(6), 6);
  FCanvas.Brush.Style := bsClear;
  FCanvas.Pen.Style := psSolid;
  FCanvas.Pen.Width := Max(Dist(5), 2);
  if Selected then
    FCanvas.Pen.Color := RGBToColor(255, 32, 32)
  else
    FCanvas.Pen.Color := RGBToColor(127, 0, 0);
  FCanvas.Ellipse(C.x - R, C.y - R, C.x + R + 1, C.y + R + 1);
  FCanvas.Pen.Width := 1;
end;

{ ===========================================================================
  TSchematicPainter.PaintOriginMarker  (procedure)
  Parameters:
    const P: TDPoint - a point, in design units
  Notes:
    The mark TinyCAD puts on the origin of a library symbol that is being edited
    (CDrawOrigin::Paint): a cross 6 units each way in very light grey (208, 208, 208).
  =========================================================================== }
procedure TSchematicPainter.PaintOriginMarker(const P: TDPoint; Chosen: Boolean);
var
  A, B: TPoint;
begin
  FCanvas.Pen.Style := psSolid;
  if Chosen then
  begin
    FCanvas.Pen.Width := 2;                        // (chosen or being dragged: drawn stronger, in the selection colour)
    FCanvas.Pen.Color := RGBToColor(0, 120, 215);
  end
  else
  begin
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := RGBToColor(208, 208, 208);
  end;
  A := Px(DPoint(P.x - 6, P.y));
  B := Px(DPoint(P.x + 6, P.y));
  FCanvas.MoveTo(A.x, A.y);
  FCanvas.LineTo(B.x, B.y);
  A := Px(DPoint(P.x, P.y - 6));
  B := Px(DPoint(P.x, P.y + 6));
  FCanvas.MoveTo(A.x, A.y);
  FCanvas.LineTo(B.x, B.y);
end;

{ ===========================================================================
  TSchematicPainter.ContextOrient  (function)
  Parameters:  none
  Returns:
    TOrient
  Notes:
    Where the picture's own directions go on the screen: along it and down it, found by
    following two steps in the design's directions through the transform. For a sheet that is
    the upright orientation; inside a symbol that is placed turned or flipped it is the symbol's
    turn and flip (the zoom only scales and has no effect on which way is which).
  =========================================================================== }
function TSchematicPainter.ContextOrient: TOrient;
var
  Z, U, V: TPoint;
  function Dir(Dx, Dy: Integer; out Ax, Ay: Integer): Boolean;
  begin
    Ax := 0; Ay := 0;
    if Abs(Dx) >= Abs(Dy) then begin if Dx > 0 then
      Ax := 1
    else
      Ax := -1; end
    else begin if Dy > 0 then
      Ay := 1
    else
      Ay := -1; end;
    Result := True;
  end;
begin
  Z := Px(DPoint(0, 0));
  U := Px(DPoint(1000, 0));
  V := Px(DPoint(0, 1000));
  Dir(U.x - Z.x, U.y - Z.y, Result.A, Result.C);
  Dir(V.x - Z.x, V.y - Z.y, Result.B, Result.D);
end;

{ ===========================================================================
  TSchematicPainter.PaintMetaFile  (procedure)
  Parameters:
    O: TDrawMetaFile
  Notes:
    Draws a picture stretched into the rectangle between its two corners (CDrawMetaFile::Paint),
    turned and flipped as it has been (its own orientation) and as the symbol it may be part of
    is turned and flipped: the picture's pixels are rearranged (UOrient), never blurred, and
    then stretched into the box. (TinyCAD itself draws it upright, squeezed into the turned
    box.) A picture that cannot be drawn (it is missing, damaged, or of a kind this port does
    not draw) is shown as TinyCAD shows it: a white rectangle with a black outline and the words
    "Invalid image". A selected picture also gets an outline in the selection color.
  =========================================================================== }
procedure TSchematicPainter.PaintMetaFile(O: TDrawMetaFile);
var
  P1, P2: TPoint;
  R: TRect;
  G: TGraphic;
begin
  P1 := Px(O.PointA);
  P2 := Px(O.PointB);
  R := Rect(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
  G := OrientedPictureOf(TImageResource(FOpts.Images.Get(O.Image)), OrientMul(ContextOrient, O.Orient));
  if G <> nil then
    FCanvas.StretchDraw(R, G)
  else
  begin
    FCanvas.Pen.Style := psSolid;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := clBlack;
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := clWhite;
    FCanvas.Rectangle(R);
    FCanvas.Font.Color := clBlack;
    FCanvas.Font.Height := -Max(8, Min(14, (R.Bottom - R.Top) div 3));
    FCanvas.TextRect(R, R.Left + 5, R.Top + 5, rsInvalidImage);
    FCanvas.Brush.Style := bsClear;
  end;
  if FSel then
  begin
    FCanvas.Pen.Style := psSolid;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := FSelColor;
    FCanvas.Brush.Style := bsClear;
    FCanvas.Rectangle(R);
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintStencil  (procedure)
  Parameters:
    O: TDrawStencil - the stencil
  Notes:
    Draws the stencil's picture (turned and flipped as it has been) stretched into its rectangle, blended over what is already drawn there: its Transparency is the part of the
    picture that does not show. A stencil is not part of the design, so a painter told to skip stencils (printing, exporting) draws nothing. A selected stencil gets the outline
    of a selected picture.
  =========================================================================== }
procedure TSchematicPainter.PaintStencil(O: TDrawStencil);
var
  P1, P2: TPoint;
  R, Clip, Vis: TRect;
  G: TGraphic;
  Src, Dst: TBitmap;
  SI, DI: TLazIntfImage;
  x, y, Keep, CW, CH: Integer;
  S, D: TFPColor;
begin
  if FSkipStencils then
    Exit;
  P1 := Px(O.PointA);
  P2 := Px(O.PointB);
  R := Rect(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
  G := OrientedPictureOf(O.Pic, OrientMul(ContextOrient, O.Orient));
  Keep := 100 - Max(0, Min(100, O.Transparency));
  if (G <> nil) and (Keep > 0) then
  begin
    Vis := FCanvas.ClipRect;
    if (Vis.Right <= Vis.Left) or (Vis.Bottom <= Vis.Top) then
      Vis := Rect(0, 0, 8192, 8192);         // (no clip set: the whole canvas)
    if not IntersectRect(Clip, R, Vis) then
      Clip := Rect(0, 0, 0, 0);
    CW := Clip.Right - Clip.Left;
    CH := Clip.Bottom - Clip.Top;
    if (CW > 0) and (CH > 0) then
    begin
      Src := TBitmap.Create;
      Dst := TBitmap.Create;
      SI := nil;
      DI := nil;
      try
        Src.SetSize(CW, CH);
        Src.Canvas.StretchDraw(Rect(R.Left - Clip.Left, R.Top - Clip.Top, R.Right - Clip.Left, R.Bottom - Clip.Top), G);
        Dst.SetSize(CW, CH);
        Dst.Canvas.CopyRect(Rect(0, 0, CW, CH), FCanvas, Clip);
        SI := Src.CreateIntfImage;
        DI := Dst.CreateIntfImage;
        for y := 0 to CH - 1 do
          for x := 0 to CW - 1 do
          begin
            S := SI.Colors[x, y];
            D := DI.Colors[x, y];
            D.Red := D.Red + (Integer(S.Red) - Integer(D.Red)) * Keep div 100;
            D.Green := D.Green + (Integer(S.Green) - Integer(D.Green)) * Keep div 100;
            D.Blue := D.Blue + (Integer(S.Blue) - Integer(D.Blue)) * Keep div 100;
            DI.Colors[x, y] := D;
          end;
        Dst.LoadFromIntfImage(DI);
        FCanvas.Draw(Clip.Left, Clip.Top, Dst);
      finally
        DI.Free;
        SI.Free;
        Dst.Free;
        Src.Free;
      end;
    end;
  end;
  if FSel then
  begin
    FCanvas.Pen.Style := psSolid;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := FSelColor;
    FCanvas.Brush.Style := bsClear;
    FCanvas.Rectangle(R);
  end;
end;

{ ===========================================================================
  TSchematicPainter.PaintResizeHandles  (procedure)
  Parameters:
    O: TDrawingObject
    HandleSize: Double - number
  Notes:
    What MFC's tracker draws round a selected rectangle (CContext::PaintTracker): a dotted
    outline a pixel outside the rectangle and eight black squares just outside it, at the
    corners and the middles of the sides.
  =========================================================================== }
procedure TSchematicPainter.PaintResizeHandles(O: TDrawingObject; HandleSize: Double);
var
  P1, P2, H1, H2: TPoint;
  i: Integer;
  R: TDRect;
begin
  if O is TDrawRungGrid then
  begin
    { the rung grid has no corners of its own: its outline is the area of the table, its one handle is the middle of its bottom edge }
    P1 := Px(DPoint(TDrawRungGrid(O).AreaRect.Left, TDrawRungGrid(O).AreaRect.Top));
    P2 := Px(DPoint(TDrawRungGrid(O).AreaRect.Right, TDrawRungGrid(O).AreaRect.Bottom));
    FCanvas.Brush.Style := bsClear;
    FCanvas.Pen.Style := psDot;
    FCanvas.Pen.Width := 1;
    FCanvas.Pen.Color := clBlack;
    FCanvas.Rectangle(Min(P1.x, P2.x), Min(P1.y, P2.y), Max(P1.x, P2.x) + 1, Max(P1.y, P2.y) + 1);
    FCanvas.Pen.Style := psSolid;
    FCanvas.Brush.Style := bsSolid;
    FCanvas.Brush.Color := clBlack;
    R := O.ResizeHandleRect(HANDLE_BOTTOM, HandleSize);
    H1 := Px(DPoint(R.Left, R.Top));
    H2 := Px(DPoint(R.Right, R.Bottom));
    FCanvas.Rectangle(Min(H1.x, H2.x), Min(H1.y, H2.y), Max(H1.x, H2.x) + 1, Max(H1.y, H2.y) + 1);
    FCanvas.Brush.Style := bsClear;
    Exit;
  end;
  P1 := Px(O.PointA);
  P2 := Px(O.PointB);
  if O is TDrawDinRail then
  begin
    { (a rail is kept by its centre line: the dotted box is its body) }
    P1 := Px(DPoint(TDrawDinRail(O).BodyRect.Left, TDrawDinRail(O).BodyRect.Top));
    P2 := Px(DPoint(TDrawDinRail(O).BodyRect.Right, TDrawDinRail(O).BodyRect.Bottom));
  end;
  FCanvas.Brush.Style := bsClear;
  FCanvas.Pen.Style := psDot;
  FCanvas.Pen.Width := 1;
  FCanvas.Pen.Color := clBlack;
  FCanvas.Rectangle(Min(P1.x, P2.x) - 1, Min(P1.y, P2.y) - 1, Max(P1.x, P2.x) + 2, Max(P1.y, P2.y) + 2);
  FCanvas.Pen.Style := psSolid;
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := clBlack;
  for i := HANDLE_TOPLEFT to HANDLE_LEFT do
    if O.ResizeHandleUsed(i) then
    begin
      R := O.ResizeHandleRect(i, HandleSize);
      H1 := Px(DPoint(R.Left, R.Top));
      H2 := Px(DPoint(R.Right, R.Bottom));
      FCanvas.Rectangle(Min(H1.x, H2.x), Min(H1.y, H2.y), Max(H1.x, H2.x) + 1, Max(H1.y, H2.y) + 1);
    end;
  FCanvas.Brush.Style := bsClear;
end;

{ ===========================================================================
  TSchematicPainter.PaintGroupHandles  (procedure)
  Parameters:
    const B: TDRect - the box round the selection
    HandleSize: Double - side of a handle in design units
  Notes:
    The dotted box and the eight handles of Resize All, drawn as those of a single rectangle.
  =========================================================================== }
procedure TSchematicPainter.PaintGroupHandles(const B: TDRect; HandleSize: Double);
var
  P1, P2, H1, H2: TPoint;
  i: Integer;
  R: TDRect;
begin
  P1 := Px(DPoint(B.Left, B.Top));
  P2 := Px(DPoint(B.Right, B.Bottom));
  FCanvas.Brush.Style := bsClear;
  FCanvas.Pen.Style := psDot;
  FCanvas.Pen.Width := 1;
  FCanvas.Pen.Color := clBlack;
  FCanvas.Rectangle(Min(P1.x, P2.x) - 1, Min(P1.y, P2.y) - 1, Max(P1.x, P2.x) + 2, Max(P1.y, P2.y) + 2);
  FCanvas.Pen.Style := psSolid;
  FCanvas.Brush.Style := bsSolid;
  FCanvas.Brush.Color := clBlack;
  for i := HANDLE_TOPLEFT to HANDLE_LEFT do
  begin
    R := GroupHandleRect(B, i, HandleSize);
    H1 := Px(DPoint(R.Left, R.Top));
    H2 := Px(DPoint(R.Right, R.Bottom));
    FCanvas.Rectangle(Min(H1.x, H2.x), Min(H1.y, H2.y), Max(H1.x, H2.x) + 1, Max(H1.y, H2.y) + 1);
  end;
  FCanvas.Brush.Style := bsClear;
end;

end.
