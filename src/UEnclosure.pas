// SPDX-License-Identifier: LGPL-2.1-or-later
{ The enclosure cover object (Insert > Insert Enclosure > Cover...): the door or cover of an enclosure seen from the front, drawn on a sheet at a scale that the
  object's own rectangle sets (it is made about 80 % of the page and resized by its handles; the cover keeps its shape). Its size, its units and the hardware
  already on it (a door handle, the disconnect handle, latches) come from an Enclosure part of a parts library (UEnclLib) or are typed in. On it are the
  penetrations: holes for 16, 22 and 30 mm operators, cutouts for 1/16, 1/8 and 1/4 DIN instruments, a hole or a rectangle of any size. Each is kept by its centre,
  measured from the top left corner of the cover in the cover's units (inches or mm), so the scale on the sheet never changes the numbers.
  Two ways of drawing it (Display): the layout (the devices as they will look: bezels, colours, the legend above each) and the stencil (the cutouts with their
  centre crosses, sizes and positions, to mark the holes from).
  The rulers along the top and the left show the cover's own units. While a penetration is chosen (SelPen, not saved) the view draws its spacing: from its centre
  to the next penetration or hardware (or the edge) to the left, right, above and below.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UEnclosure;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, StrUtils, UDPoint, UDrawTypes, UDrawingObjects, UXMLReader, UXMLWriter, UGeometry;

const
  ENCL_BAND = 40;           // internal units (8 mm on the sheet) kept above and left of the cover for its rulers
  ENCL_MARGIN = 20;         // internal units kept right of and below the cover
  ENCL_PAGE_SHARE = 0.8;    // a new cover takes this share of the page

  { the kinds of penetration (TPenetration.Kind) }
  PEN_16 = 0;
  PEN_22 = 1;
  PEN_30 = 2;
  PEN_DIN16 = 3;
  PEN_DIN8 = 4;
  PEN_DIN4 = 5;
  PEN_HOLE = 6;
  PEN_SQUARE = 7;
  PEN_LABEL = 8;            // a label of the cover (an engraved plate or a sticker with text): no cutout
  PEN_SAFETY = 9;           // a safety label (a part of the class SafetyLabel, or one typed in): no cutout
  PEN_ROTSQ = 10;           // J56: the handle of a rotary disconnect on a square plate (60 x 60 mm, red on yellow), a round cutout for its shaft
  PEN_ROTPISTOL = 11;       // J56: a pistol-grip handle of a rotary disconnect (a round plate, the grip pointing down at OFF), a round cutout
  PEN_LAST = 11;
  { how far the grip of a pistol handle reaches below its centre at OFF, mm (to the end of the grip), with its 22.5 mm hole (scaled with the hole) }
  ROTPISTOL_REACH = 82;
  { the name of each kind, as the Add buttons show it (the captions of the split buttons) }
  PEN_TEXT: array[0..PEN_LAST] of string = ('16 mm', '22 mm', '30 mm', '1/16 DIN', '1/8 DIN', '1/4 DIN', 'Hole', 'Square', 'Label', 'Safety Label', 'Rotary Sq.', 'Rotary Pistol');
  { the legend plate of a device: 0 none, else that many lines (TPenetration.Lines) }
  LEGEND_MAX = 3;
  { TPenetration.Legend of an emergency stop plate: a yellow ring round the device with EMERGENCY along its top and STOP along its bottom (no lines) }
  LEGEND_ESTOP = 4;
  { the legend plate of a 22 mm device: a plate with rounded corners round the device (the device's hole in it), its text above the hole; sizes in mm }
  PLATE22_W = 40;
  PLATE22_H = 50;
  PLATE22_HOLE = 35;        // from the plate's top edge to the centre of the hole
  PLATE22_RADIUS = 4;       // its corners
  { the legend plate of a 16 mm device: as the 22 mm one, smaller }
  PLATE16_W = 32;
  PLATE16_H = 38;
  PLATE16_HOLE = 24;
  { the legend plate of a 30 mm device: the same, with square corners }
  PLATE30_W = 50;
  PLATE30_H = 58;
  PLATE30_HOLE = 40;

  ENCL_UNIT_IN = 0;
  ENCL_UNIT_MM = 1;

  ENCL_LAYOUT = 0;
  ENCL_STENCIL = 1;

  HW_ROUND = 0;
  HW_RECT = 1;

type
  { what a kind of penetration is: its key in the file, its name, the cutout and the face of the device (mm; a round one only uses W) }
  TPenKindInfo = record
    Key, Name: String;
    Round: Boolean;
    CutW, CutH, FaceW, FaceH: Double;
    Custom: Boolean;      // the cutout is the person's (a hole or a rectangle of any size)
  end;

  { one penetration of the cover }
  TPenetration = record
    Id: Integer;          // unique in the cover (links to it later: a legend plate, a part)
    Kind: Integer;        // PEN_*
    X, Y: Double;         // the centre, from the top left corner of the cover, in the cover's units
    CutW, CutH: Double;   // the cutout, mm (a hole: CutW is the diameter)
    Name: String;         // what the device is (START, E-STOP ...): the legend in the layout, the label in the stencil
    Color: Cardinal;      // the face of the device in the layout ($BBGGRR)
    PartUID: String;      // a part the penetration is for (a push button ...), '' none
    PartName: String;     // its name, as it was when it was linked (shown on the ribbon)
    Legend: Integer;      // legend plate: 0 none, 1 to LEGEND_MAX lines, LEGEND_ESTOP the emergency stop ring
    Lines: array[0..LEGEND_MAX - 1] of String;   // the text of the legend plate, line by line
  end;
  TPenetrationArray = array of TPenetration;

  { hardware already on the cover (from the enclosure part): drawn dashed, kept clear }
  TCoverHardware = record
    Name: String;
    X, Y, W, H: Double;   // centre and size, cover units
    Shape: Integer;       // HW_ROUND or HW_RECT
  end;
  TCoverHardwareArray = array of TCoverHardware;

  { a dimension the view draws for the chosen penetration: from A to B (sheet points) with the value in cover units }
  TEnclDim = record
    A, B: TDPoint;
    Value: Double;
    Horizontal: Boolean;
  end;
  TEnclDimArray = array of TEnclDim;

  { a dimension of the cover's drawing (cover units): from P1 to P2 along one axis, its line at Level (the y of a horizontal one, the x of a vertical one);
    Ext1 / Ext2: a dotted extension line runs from that end's point to the dimension line (an edge of the cover needs none) }
  TEnclMeasure = record
    P1, P2: TDPoint;
    Level: Double;
    Value: Double;
    Horizontal: Boolean;
    Ext1, Ext2: Boolean;
  end;
  TEnclMeasureArray = array of TEnclMeasure;

  { ENCLCOVER }
  TDrawEnclCover = class(TDrawingObject)
  public
    EnclUID, EnclName: String;   // the enclosure part it came from ('' typed in)
    CoverW, CoverH: Double;      // the size of the cover, its units
    Units: Integer;              // ENCL_UNIT_IN or ENCL_UNIT_MM
    Display: Integer;            // ENCL_LAYOUT or ENCL_STENCIL
    Hardware: TCoverHardwareArray;
    Pens: TPenetrationArray;
    NextId: Integer;
    LinkId: Integer;             // covers of a sheet with the same LinkId (not 0) are one layout drawn twice (Mirror): a change to one goes to all
    BackView: Boolean;           // drawn as seen from inside the door (left and right swapped: the stencil to drill from the back)
    SelPen: Integer;             // the penetration chosen in the view, -1 none (not saved)
    Drawing: String;             // the enclosure's panel symbol (the TinyCAD XML of its part's symbol of the purpose panel), '' none; saved (DRAWING, uuencoded)
    DrawObjs: TDrawingList;      // that drawing read into objects (the painter reads it when it first draws; nil until then; not saved)
    DrawRef: TDRect;             // the rectangle of the drawing that is the cover's edge (the largest rectangle, else all of it), with DrawObjs
    DrawExt: TDRect;             // the box round the drawing's objects that are drawn (the hinges and latches that stand out past the edge too), with DrawObjs
    ShowDims: Boolean;           // the dimensions of the penetrations are drawn (Measures), saved as dims='0' when off
    GuideX, GuideY: Double;      // while a penetration is dragged: the centre line it lines up with (cover units), -1 none (not saved)
    constructor Create(AOpts: TDocOptionsBase); override;
    destructor Destroy; override;
    { a new Drawing: the objects read from the old one are dropped (the painter reads the new one) }
    procedure SetDrawing(const ABlob: String);
    { False for an object of the drawing whose middle (a text: its place) lies more than 3 % outside DrawRef: the drawing's own dimensions and notes round
      the outline are not drawn }
    function DrawKeeps(Ob: TDrawingObject): Boolean;
    function GetType: TObjType; override;
    function CanResize: Boolean; override;
    procedure ResizeBy(Handle: Integer; const R: TDPoint); override;
    function ResizeAspectRatio: Double; override;
    procedure LoadXML(R: TXMLReader); override;
    procedure SaveXML(W: TXMLWriter); override;
    function Clone: TDrawingObject; override;
    function DistanceFromPoint(const P: TDPoint): Double; override;
    function IsInside(Left, Right, Top, Bottom: Double): Boolean; override;
    procedure RotateAbout(const P: TDPoint; Dir: Integer); override;
    { mm in one unit of the cover }
    function UnitMm: Double;
    function UnitName: String;
    { internal units on the sheet per unit of the cover }
    function Scale: Double;
    { the cover's rectangle on the sheet }
    function CoverRect: TDRect;
    function ToSheet(X, Y: Double): TDPoint;
    function ToCover(const P: TDPoint): TDPoint;
    { makes the rectangle the shape of the cover: the width sets the scale (FromHeight: the height does), the corner that is not dragged stays }
    procedure Fit(FromHeight: Boolean = False; KeepRight: Boolean = False; KeepBottom: Boolean = False);
    { a size that fits the share of the page asked, its top left at P }
    procedure SizeForPage(PageW, PageH: Double; const P: TDPoint);
    { the cutout and the face of penetration i, in cover units }
    procedure PenCut(i: Integer; out W, H: Double);
    procedure PenFace(i: Integer; out W, H: Double);
    function PenRound(i: Integer): Boolean;
    { the penetration under a sheet point (the larger of its face and cutout), -1 none; the last drawn wins }
    function PenAt(const P: TDPoint): Integer;
    function PenIndexOfId(AId: Integer): Integer;
    { adds a penetration of a kind at X, Y (cover units); returns its index }
    function AddPen(AKind: Integer; X, Y: Double): Integer;
    procedure DeletePen(i: Integer);
    { the text of the size of penetration i (22 mm, 1/4 DIN, 25.4 mm hole, 50 x 50 mm) }
    function PenSizeText(i: Integer): String;
    { the spacing of penetration i: to the nearest penetration or hardware centre (or the edge of the cover) left, right, above and below it in its row / column }
    function Spacing(i: Integer): TEnclDimArray;
    { a position in the cover's units as text: 18.0 (in, one decimal; 2 when needed) or 457 (mm) }
    function FmtLen(V: Double): String;
    { True for a label or a safety label (no cutout: not in the stencil's holes) }
    function PenIsLabel(i: Integer): Boolean;
    { True for a custom hole or rectangle (PEN_HOLE, PEN_SQUARE): dimensioned by its edges, not by its centre }
    function PenIsCustomCut(i: Integer): Boolean;
    { True when the cutout of penetration i is typed (a hole, a rectangle, the shaft hole of a rotary handle) }
    function PenCutTyped(i: Integer): Boolean;
    { a rotary handle's size against its kind's: its shaft hole against 22.5 mm (1 for other kinds) }
    function RotaryScale(i: Integer): Double;
    { how far a pistol grip reaches below its centre, cover units }
    function PistolReach(i: Integer): Double;
    { the cover, its hardware and penetrations of Src (the layout, not the place, size, display or view) }
    procedure CopyLayoutFrom(Src: TDrawEnclCover);
    { the height of the legend plate of penetration i above its face, cover units (0 without one) }
    function LegendHeight(i: Integer): Double;
    { the outer diameter of the emergency stop ring of penetration i, cover units (0 without one): 60 mm, 90 mm round a 30 mm device }
    function EStopDiameter(i: Integer): Double;
    { True when penetration i has a legend plate round it (a 16, 22 or 30 mm device with 1 to 3 lines) instead of one above it }
    function LegendAround(i: Integer): Boolean;
    { that plate's rectangle, cover units (left, top, right, bottom) }
    procedure PlateAround(i: Integer; out L, T, R, B: Double);
    { while penetration i is dragged along Axis (0 left-right, 1 up-down): the centre of another penetration or hardware within Tol (cover units) of V on that
      axis, else V; GuideX / GuideY are set to it (-1 when there is none) }
    function AlignTo(i, Axis: Integer; V, Tol: Double): Double;
    { the stencil as a DXF drawing (R12, mm, y up): the cover's outline (layer OUTLINE), every cutout (CUTOUTS: circles and rectangles), the names (TEXT);
      left and right as the cover is drawn (the back view swapped) }
    procedure SaveDxf(const FileName: String);
    { how far penetration i reaches from its centre (cover units): half its width, and up (with its legend plate) and down }
    procedure PenExtent(i: Integer; out HalfW, Up, Down: Double);
    { the dimensions of the drawing: a chain along each row of centres from the left edge and along each column from the top edge, each chain on one lane
      past the outside of its row (column), on the side that crosses fewer other things (see the implementation) }
    function Measures: TEnclMeasureArray;
  end;

function PenKindInfo(Kind: Integer): TPenKindInfo;
function PenKindOfKey(const Key: String): Integer;

implementation

{ ===========================================================================
  PenKindInfo  (function)
  Parameters:
    Kind: Integer - PEN_*
  Returns:
    TPenKindInfo - what that kind is: the cutout of the hole (a little over the nominal size, as the makers ask: 22.3 mm for 22 mm operators) and the face of a
    typical device (the bezel of a push button, the front of a DIN instrument)
  =========================================================================== }
function PenKindInfo(Kind: Integer): TPenKindInfo;

  procedure Put(const AKey, AName: String; ARound: Boolean; ACw, ACh, AFw, AFh: Double; ACustom: Boolean);
  begin
    Result.Key := AKey;
    Result.Name := AName;
    Result.Round := ARound;
    Result.CutW := ACw;
    Result.CutH := ACh;
    Result.FaceW := AFw;
    Result.FaceH := AFh;
    Result.Custom := ACustom;
  end;

begin
  case Kind of
    PEN_16: Put('16', '16 mm', True, 16.2, 16.2, 24, 24, False);
    PEN_22: Put('22', '22 mm', True, 22.3, 22.3, 30, 30, False);
    PEN_30: Put('30', '30 mm', True, 30.5, 30.5, 42, 42, False);
    PEN_DIN16: Put('din16', '1/16 DIN', False, 45, 45, 48, 48, False);
    PEN_DIN8: Put('din8', '1/8 DIN', False, 45, 92, 48, 96, False);
    PEN_DIN4: Put('din4', '1/4 DIN', False, 92, 92, 96, 96, False);
    PEN_HOLE: Put('hole', 'Hole', True, 25.4, 25.4, 25.4, 25.4, True);
    PEN_LABEL: Put('label', 'Label', False, 60, 15, 60, 15, True);
    PEN_SAFETY: Put('safety', 'Safety label', False, 102, 152, 102, 152, True);
    { (J56: a door-mounted handle: the face is the handle's plate; the cutout is one round hole for the shaft, 22.5 mm to start with, typed as the maker's
      drawing asks; handles fixed by screws need their holes added as holes) }
    PEN_ROTSQ: Put('rotsq', 'Rotary disconnect (square)', True, 22.5, 22.5, 60, 60, False);
    PEN_ROTPISTOL: Put('rotpistol', 'Rotary disconnect (pistol)', True, 22.5, 22.5, 65, 65, False);
  else
    Put('square', 'Rectangle', False, 50, 50, 50, 50, True);
  end;
end;

{ ===========================================================================
  PenKindOfKey  (function)
  Parameters:
    const Key: String - the key in a file (22, din4, hole ...)
  Returns:
    Integer - the kind (a key not known: a hole)
  =========================================================================== }
function PenKindOfKey(const Key: String): Integer;
var
  k: Integer;
begin
  Result := PEN_HOLE;
  for k := 0 to PEN_LAST do
    if SameText(PenKindInfo(k).Key, Key) then
      Result := k;
end;

{ ===========================================================================
  TDrawEnclCover.Create  (constructor)
  Parameters:
    AOpts: TDocOptionsBase - the sheet options
  Notes:
    A 24 x 30 inch cover with nothing on it, shown as a layout, 100 x 125 mm on the sheet (SizeForPage makes it the size of the page).
  =========================================================================== }
constructor TDrawEnclCover.Create(AOpts: TDocOptionsBase);
begin
  inherited Create(AOpts);
  CoverW := 24;
  CoverH := 30;
  Units := ENCL_UNIT_IN;
  Display := ENCL_LAYOUT;
  NextId := 1;
  SelPen := -1;
  GuideX := -1;
  GuideY := -1;
  ShowDims := True;
  PointA := DPoint(0, 0);
  PointB := DPoint(500, 0);
  Fit;
end;

{ ===========================================================================
  TDrawEnclCover.GetType / CanResize / ResizeAspectRatio  (functions)
  Returns:
    xEnclCover; True (the eight handles); the cover's height / width
  =========================================================================== }
function TDrawEnclCover.GetType: TObjType;
begin
  Result := xEnclCover;
end;

function TDrawEnclCover.CanResize: Boolean;
begin
  Result := True;
end;

function TDrawEnclCover.ResizeAspectRatio: Double;
begin
  Result := Abs(PointB.y - PointA.y) / Max(1, Abs(PointB.x - PointA.x));
end;

{ ===========================================================================
  TDrawEnclCover.UnitMm / UnitName  (functions)
  Returns:
    Double - 25.4 for inches, 1 for mm; String - in or mm
  =========================================================================== }
function TDrawEnclCover.UnitMm: Double;
begin
  if Units = ENCL_UNIT_MM then
    Result := 1
  else
    Result := 25.4;
end;

function TDrawEnclCover.UnitName: String;
begin
  if Units = ENCL_UNIT_MM then
    Result := 'mm'
  else
    Result := 'in';
end;

{ ===========================================================================
  TDrawEnclCover.Scale  (function)
  Returns:
    Double - internal units of the sheet per unit of the cover: the room right of the ruler band over the cover's width
  =========================================================================== }
function TDrawEnclCover.Scale: Double;
begin
  Result := Max(0.01, (Abs(PointB.x - PointA.x) - ENCL_BAND - ENCL_MARGIN) / Max(0.001, CoverW));
end;

{ ===========================================================================
  TDrawEnclCover.CoverRect / ToSheet / ToCover  (functions)
  Notes:
    The cover starts ENCL_BAND right of and below the top left of the object's rectangle.
  =========================================================================== }
function TDrawEnclCover.CoverRect: TDRect;
var
  L, T: Double;
begin
  L := Min(PointA.x, PointB.x) + ENCL_BAND;
  T := Min(PointA.y, PointB.y) + ENCL_BAND;
  Result.Left := L;
  Result.Top := T;
  Result.Right := L + CoverW * Scale;
  Result.Bottom := T + CoverH * Scale;
end;

function TDrawEnclCover.ToSheet(X, Y: Double): TDPoint;
var
  R: TDRect;
begin
  R := CoverRect;
  if BackView then
    X := CoverW - X;
  Result := DPoint(R.Left + X * Scale, R.Top + Y * Scale);
end;

function TDrawEnclCover.ToCover(const P: TDPoint): TDPoint;
var
  R: TDRect;
begin
  R := CoverRect;
  Result := DPoint((P.x - R.Left) / Scale, (P.y - R.Top) / Scale);
  if BackView then
    Result.x := CoverW - Result.x;
end;

{ ===========================================================================
  TDrawEnclCover.Fit  (procedure)
  Parameters:
    FromHeight: Boolean - the height sets the scale (a top or bottom handle was dragged), else the width
    KeepRight, KeepBottom: Boolean - the right / bottom side stays where it is (a left / top handle was dragged), else the left / top
  Notes:
    The rectangle is put in order (A top left) and made the cover's shape with the band for the rulers; it is never less than 20 internal units of cover.
  =========================================================================== }
procedure TDrawEnclCover.Fit(FromHeight: Boolean; KeepRight: Boolean; KeepBottom: Boolean);
var
  L, T, R, B, S, W, H: Double;
begin
  L := Min(PointA.x, PointB.x);
  R := Max(PointA.x, PointB.x);
  T := Min(PointA.y, PointB.y);
  B := Max(PointA.y, PointB.y);
  if FromHeight then
    S := (B - T - ENCL_BAND - ENCL_MARGIN) / Max(0.001, CoverH)
  else
    S := (R - L - ENCL_BAND - ENCL_MARGIN) / Max(0.001, CoverW);
  S := Max(S, 20 / Max(0.001, Min(CoverW, CoverH)));
  W := ENCL_BAND + ENCL_MARGIN + CoverW * S;
  H := ENCL_BAND + ENCL_MARGIN + CoverH * S;
  if KeepRight then
    L := R - W
  else
    R := L + W;
  if KeepBottom then
    T := B - H
  else
    B := T + H;
  PointA := DPoint(L, T);
  PointB := DPoint(R, B);
end;

{ ===========================================================================
  TDrawEnclCover.SizeForPage  (procedure)
  Parameters:
    PageW, PageH: Double - the page, internal units
    const P: TDPoint - where the top left goes
  Notes:
    The largest size that fits ENCL_PAGE_SHARE of the page both ways.
  =========================================================================== }
procedure TDrawEnclCover.SizeForPage(PageW, PageH: Double; const P: TDPoint);
var
  S: Double;
begin
  S := Min((PageW * ENCL_PAGE_SHARE - ENCL_BAND - ENCL_MARGIN) / Max(0.001, CoverW), (PageH * ENCL_PAGE_SHARE - ENCL_BAND - ENCL_MARGIN) / Max(0.001, CoverH));
  S := Max(S, 0.5);
  PointA := P;
  PointB := DPoint(P.x + ENCL_BAND + ENCL_MARGIN + CoverW * S, P.y + ENCL_BAND + ENCL_MARGIN + CoverH * S);
end;

{ ===========================================================================
  TDrawEnclCover.ResizeBy  (procedure)
  Parameters:
    Handle: Integer - the handle dragged
    const R: TDPoint - how far
  Notes:
    The rectangle moves as any; then it is made the cover's shape again: a top or bottom handle sets the scale by the height, the others by the width, and the
    sides opposite the handle stay. The cover's numbers do not change (only how large it is drawn).
  =========================================================================== }
procedure TDrawEnclCover.ResizeBy(Handle: Integer; const R: TDPoint);
begin
  inherited ResizeBy(Handle, R);
  if (Handle <> 8) and (Handle <> 11) then
    Fit(Handle in [HANDLE_TOP, HANDLE_BOTTOM], Handle in [HANDLE_TOPLEFT, HANDLE_BOTTOMLEFT, HANDLE_LEFT], Handle in [HANDLE_TOPLEFT, HANDLE_TOPRIGHT, HANDLE_TOP]);
end;

{ ===========================================================================
  TDrawEnclCover.RotateAbout  (procedure)
  Parameters:
    const P: TDPoint - the centre; Dir: Integer - the turn
  Notes:
    A cover is not turned or mirrored (its drawing is always the front of the door): it only keeps its place, the rectangle stays as it is.
  =========================================================================== }
procedure TDrawEnclCover.RotateAbout(const P: TDPoint; Dir: Integer);
begin
  { (nothing: see the notes) }
end;

{ ===========================================================================
  TDrawEnclCover.PenCut / PenFace / PenRound
  Parameters:
    i: Integer - a penetration
    out W, H: Double - its cutout / its face, in cover units
  =========================================================================== }
procedure TDrawEnclCover.PenCut(i: Integer; out W, H: Double);
begin
  W := Pens[i].CutW / UnitMm;
  if PenRound(i) then
    H := W
  else
    H := Pens[i].CutH / UnitMm;
end;

procedure TDrawEnclCover.PenFace(i: Integer; out W, H: Double);
var
  K: TPenKindInfo;
begin
  K := PenKindInfo(Pens[i].Kind);
  if K.Custom then
  begin
    W := Pens[i].CutW / UnitMm;
    H := Pens[i].CutH / UnitMm;
  end
  else
  begin
    { (J56: a rotary handle is drawn in proportion to its shaft hole) }
    W := K.FaceW * RotaryScale(i) / UnitMm;
    H := K.FaceH * RotaryScale(i) / UnitMm;
  end;
  if PenRound(i) then
    H := W;
end;

{ ===========================================================================
  TDrawEnclCover.RotaryScale / PistolReach  (functions)
  Parameters:
    i: Integer - a penetration
  Returns:
    Double - a rotary handle's size against its kind's (its hole against 22.5 mm; 1 for any other kind); how far a pistol grip reaches below its centre
    (cover units, ROTPISTOL_REACH scaled the same way)
  =========================================================================== }
function TDrawEnclCover.RotaryScale(i: Integer): Double;
begin
  if (Pens[i].Kind in [PEN_ROTSQ, PEN_ROTPISTOL]) and (Pens[i].CutW > 0) then
    Result := Pens[i].CutW / PenKindInfo(Pens[i].Kind).CutW
  else
    Result := 1;
end;

function TDrawEnclCover.PistolReach(i: Integer): Double;
begin
  Result := ROTPISTOL_REACH * RotaryScale(i) / UnitMm;
end;

function TDrawEnclCover.PenRound(i: Integer): Boolean;
begin
  Result := PenKindInfo(Pens[i].Kind).Round;
end;

{ ===========================================================================
  TDrawEnclCover.PenAt  (function)
  Parameters:
    const P: TDPoint - a point of the sheet
  Returns:
    Integer - the penetration whose face (or cutout, if larger) holds the point, -1 none
  =========================================================================== }
function TDrawEnclCover.PenAt(const P: TDPoint): Integer;
var
  i: Integer;
  C: TDPoint;
  Hw, Up, Dn, M: Double;
begin
  Result := -1;
  C := ToCover(P);
  M := 2 / Scale;
  for i := 0 to High(Pens) do
  begin
    { anywhere on the device, its plate or its ring, and 2 design units round it }
    PenExtent(i, Hw, Up, Dn);
    if (Abs(C.x - Pens[i].X) <= Hw + M) and (C.y >= Pens[i].Y - Up - M) and (C.y <= Pens[i].Y + Dn + M) then
      Result := i;
  end;
end;

function TDrawEnclCover.PenIndexOfId(AId: Integer): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(Pens) do
    if Pens[i].Id = AId then
      Result := i;
end;

{ ===========================================================================
  TDrawEnclCover.AddPen  (function)
  Parameters:
    AKind: Integer - PEN_*
    X, Y: Double - the centre, cover units
  Returns:
    Integer - the index of the new penetration
  Notes:
    It gets the kind's cutout, a grey face (black for the DIN instruments), no name, and the next id.
  =========================================================================== }
function TDrawEnclCover.AddPen(AKind: Integer; X, Y: Double): Integer;
var
  K: TPenKindInfo;
  P: TPenetration;
begin
  K := PenKindInfo(AKind);
  P := Default(TPenetration);
  P.Id := NextId;
  Inc(NextId);
  P.Kind := AKind;
  P.X := X;
  P.Y := Y;
  P.CutW := K.CutW;
  P.CutH := K.CutH;
  if AKind in [PEN_DIN16, PEN_DIN8, PEN_DIN4] then
    P.Color := $303030
  else if AKind = PEN_LABEL then
    P.Color := $F0F0F0
  else if AKind = PEN_SAFETY then
    P.Color := $00C8FF
  else if AKind in [PEN_ROTSQ, PEN_ROTPISTOL] then
    P.Color := $30D0E0     // (yellow, as ENCL_COLORS has it: the red handle of an isolator)
  else
    P.Color := $B0B0B0;
  Result := Length(Pens);
  SetLength(Pens, Result + 1);
  Pens[Result] := P;
end;

procedure TDrawEnclCover.DeletePen(i: Integer);
var
  k: Integer;
begin
  if (i >= 0) and (i <= High(Pens)) then
  begin
    for k := i to High(Pens) - 1 do
      Pens[k] := Pens[k + 1];
    SetLength(Pens, Length(Pens) - 1);
    if SelPen = i then
      SelPen := -1
    else if SelPen > i then
      Dec(SelPen);
  end;
end;

{ ===========================================================================
  TDrawEnclCover.FmtLen  (function)
  Parameters:
    V: Double - a length, cover units
  Returns:
    String - inches with one decimal (two when the second is not 0: 4.75), mm whole (one decimal when needed)
  =========================================================================== }
function TDrawEnclCover.FmtLen(V: Double): String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if Units = ENCL_UNIT_MM then
  begin
    if Abs(V - Round(V)) < 0.05 then
      Result := IntToStr(Round(V))
    else
      Result := FormatFloat('0.0', V, FS);
  end
  else if Abs(V * 10 - Round(V * 10)) < 0.005 then
    Result := FormatFloat('0.0', V, FS)
  else
    Result := FormatFloat('0.00', V, FS);
end;

{ ===========================================================================
  TDrawEnclCover.PenSizeText  (function)
  Parameters:
    i: Integer - a penetration
  Returns:
    String - 22 mm, 1/8 DIN, a hole: 25.4 mm hole, a rectangle: 50 x 50 mm
  =========================================================================== }
function TDrawEnclCover.PenSizeText(i: Integer): String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  case Pens[i].Kind of
    PEN_HOLE: Result := FormatFloat('0.#', Pens[i].CutW, FS) + ' mm hole';
    PEN_SQUARE: Result := FormatFloat('0.#', Pens[i].CutW, FS) + ' x ' + FormatFloat('0.#', Pens[i].CutH, FS) + ' mm';
    PEN_ROTSQ, PEN_ROTPISTOL: Result := PenKindInfo(Pens[i].Kind).Name + ', ' + FormatFloat('0.#', Pens[i].CutW, FS) + ' mm hole';
    PEN_LABEL, PEN_SAFETY: Result := PenKindInfo(Pens[i].Kind).Name + ' ' + FormatFloat('0.#', Pens[i].CutW, FS) + ' x ' + FormatFloat('0.#', Pens[i].CutH, FS) + ' mm';
  else
    Result := PenKindInfo(Pens[i].Kind).Name;
  end;
end;

{ ===========================================================================
  TDrawEnclCover.Spacing  (function)
  Parameters:
    i: Integer - a penetration
  Returns:
    TEnclDimArray - four dimensions: left, right, above, below
  Notes:
    In its row (a centre within half the larger of the two heights) the nearest penetration or hardware centre to the left and to the right, else the edge of
    the cover; in its column the same above and below. Each runs from that centre (or edge) to this centre, in a straight line.
  =========================================================================== }
function TDrawEnclCover.Spacing(i: Integer): TEnclDimArray;
var
  k: Integer;
  X, Y, W, H, Ow, Oh, L, R, T, B: Double;

  procedure Other(Cx, Cy, Hw, Hh: Double);
  begin
    if Abs(Cy - Y) <= Max(H, Hh) / 2 then
    begin
      if (Cx < X) and (Cx > L) then
        L := Cx;
      if (Cx > X) and (Cx < R) then
        R := Cx;
    end;
    if Abs(Cx - X) <= Max(W, Hw) / 2 then
    begin
      if (Cy < Y) and (Cy > T) then
        T := Cy;
      if (Cy > Y) and (Cy < B) then
        B := Cy;
    end;
  end;

  procedure Add(Ax, Ay, Bx, By, V: Double; AHorz: Boolean);
  var
    N: Integer;
  begin
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N].A := ToSheet(Ax, Ay);
    Result[N].B := ToSheet(Bx, By);
    Result[N].Value := V;
    Result[N].Horizontal := AHorz;
  end;

begin
  SetLength(Result, 0);
  if (i >= 0) and (i <= High(Pens)) then
  begin
    X := Pens[i].X;
    Y := Pens[i].Y;
    PenFace(i, W, H);
    L := 0;
    R := CoverW;
    T := 0;
    B := CoverH;
    for k := 0 to High(Pens) do
      if k <> i then
      begin
        PenFace(k, Ow, Oh);
        Other(Pens[k].X, Pens[k].Y, Ow, Oh);
      end;
    for k := 0 to High(Hardware) do
      Other(Hardware[k].X, Hardware[k].Y, Hardware[k].W, Hardware[k].H);
    Add(L, Y, X, Y, X - L, True);
    Add(X, Y, R, Y, R - X, True);
    Add(X, T, X, Y, Y - T, False);
    Add(X, Y, X, B, B - Y, False);
  end;
end;

{ ===========================================================================
  TDrawEnclCover.PenExtent  (procedure)
  Parameters:
    i: Integer - a penetration
    out HalfW, Up, Down: Double - half its width, how far it reaches above and below its centre (cover units)
  Notes:
    The largest of the face, the cutout and the emergency stop ring; Up adds the legend plate.
  =========================================================================== }
procedure TDrawEnclCover.PenExtent(i: Integer; out HalfW, Up, Down: Double);
var
  W, H, Cw, Ch, E, L, T, R, B: Double;
begin
  PenFace(i, W, H);
  PenCut(i, Cw, Ch);
  E := EStopDiameter(i);
  HalfW := Max(Max(W, Cw), E) / 2;
  Down := Max(Max(H, Ch), E) / 2;
  Up := Down;
  { (the grip of a pistol handle hangs below its plate) }
  if Pens[i].Kind = PEN_ROTPISTOL then
    Down := Max(Down, PistolReach(i));
  if LegendHeight(i) > 0 then
    Up := Max(H, Ch) / 2 + 2 / UnitMm + LegendHeight(i);
  if LegendAround(i) then
  begin
    PlateAround(i, L, T, R, B);
    HalfW := Max(HalfW, (R - L) / 2);
    Up := Max(Up, Pens[i].Y - T);
    Down := Max(Down, B - Pens[i].Y);
  end;
end;

{ ===========================================================================
  TDrawEnclCover.Measures  (function)
  Returns:
    TEnclMeasureArray - the dimensions to draw
  Notes:
    Chains, as on a drawing: the penetrations (and hardware) whose centres are on one row are dimensioned from the left edge to the first, the first to the
    second and so on, all on one dimension line (a lane) 1 in (25 mm) past the outside of the tallest of them, above the row or below it, whichever crosses
    fewer of the other things on the cover (above when even, and never off the cover); the same for each column from the top edge, left or right of it.
    A centre counts as on the row or column when it is within 0.01 cover units of it (as the alignment while dragging leaves them). A link between two pieces
    of hardware is left out. Labels are not dimensioned.
  =========================================================================== }
function TDrawEnclCover.Measures: TEnclMeasureArray;
const
  SAME = 0.01;
type
  TItem = record
    X, Y, HalfW, Up, Down: Double;
    IsPen: Boolean;
    Used: Boolean;
    Chain: Boolean;      // in the rows' and columns' chains (a custom cutout is not: it is dimensioned by its edges)
  end;
var
  Items: array of TItem;
  Group: array of Integer;
  i, k, j, N, Tmp: Integer;
  Off, Lane1, Lane2, Far1, Far2, Lv, Prev: Double;
  M: TEnclMeasure;
  Horz, PrevPen: Boolean;

  procedure AddItem(AX, AY, AHw, AUp, ADn: Double; APen: Boolean; AChain: Boolean = True);
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)].X := AX;
    Items[High(Items)].Y := AY;
    Items[High(Items)].HalfW := AHw;
    Items[High(Items)].Up := AUp;
    Items[High(Items)].Down := ADn;
    Items[High(Items)].IsPen := APen;
    Items[High(Items)].Used := False;
    Items[High(Items)].Chain := AChain;
  end;

  { how many of the items not in the group the lane at Lv (from A to B along the other axis) runs through }
  function Crossings(ALv, A, B: Double; AHorz: Boolean): Integer;
  var
    q, g: Integer;
    InGroup: Boolean;
  begin
    Result := 0;
    for q := 0 to High(Items) do
    begin
      InGroup := False;
      for g := 0 to High(Group) do
        if Group[g] = q then
          InGroup := True;
      if not InGroup then
      begin
        if AHorz then
        begin
          if (ALv >= Items[q].Y - Items[q].Up) and (ALv <= Items[q].Y + Items[q].Down) and (Items[q].X + Items[q].HalfW >= A) and (Items[q].X - Items[q].HalfW <= B) then
            Inc(Result);
        end
        else
        begin
          if (ALv >= Items[q].X - Items[q].HalfW) and (ALv <= Items[q].X + Items[q].HalfW) and (Items[q].Y + Items[q].Down >= A) and (Items[q].Y - Items[q].Up <= B) then
            Inc(Result);
        end;
      end;
    end;
  end;

  procedure Put;
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := M;
  end;

  { a dimension of a custom cutout along its centre line at ALv (no extension lines: the edges are drawn); none when it is 0 long }
  procedure CutDim(AHorz: Boolean; A, B, ALv: Double);
  begin
    M := Default(TEnclMeasure);
    M.Horizontal := AHorz;
    M.Level := ALv;
    M.Value := B - A;
    if AHorz then
    begin
      M.P1 := DPoint(A, ALv);
      M.P2 := DPoint(B, ALv);
    end
    else
    begin
      M.P1 := DPoint(ALv, A);
      M.P2 := DPoint(ALv, B);
    end;
    if M.Value > 0.0001 then
      Put;
  end;

begin
  SetLength(Result, 0);
  SetLength(Items, 0);
  if Units = ENCL_UNIT_MM then
    Off := 25
  else
    Off := 1;
  for i := 0 to High(Pens) do
    if not PenIsLabel(i) then
    begin
      PenExtent(i, Lane1, Lane2, Lv);
      AddItem(Pens[i].X, Pens[i].Y, Lane1, Lane2, Lv, True, not PenIsCustomCut(i));
    end;
  for i := 0 to High(Hardware) do
    AddItem(Hardware[i].X, Hardware[i].Y, Hardware[i].W / 2, Hardware[i].H / 2, Hardware[i].H / 2, False);
  { rows first (Horz), then columns }
  for Horz := True downto False do
  begin
    for i := 0 to High(Items) do
      Items[i].Used := False;
    for i := 0 to High(Items) do
      if (not Items[i].Used) and Items[i].IsPen and Items[i].Chain then
      begin
        { the group: every item on the same row (column), in order along it }
        SetLength(Group, 0);
        for k := 0 to High(Items) do
          if Items[k].Chain and ((Horz and (Abs(Items[k].Y - Items[i].Y) <= SAME)) or ((not Horz) and (Abs(Items[k].X - Items[i].X) <= SAME))) then
          begin
            Items[k].Used := True;
            SetLength(Group, Length(Group) + 1);
            Group[High(Group)] := k;
          end;
        N := Length(Group);
        for k := 1 to N - 1 do
          for j := k downto 1 do
            if (Horz and (Items[Group[j]].X < Items[Group[j - 1]].X)) or ((not Horz) and (Items[Group[j]].Y < Items[Group[j - 1]].Y)) then
            begin
              Tmp := Group[j];
              Group[j] := Group[j - 1];
              Group[j - 1] := Tmp;
            end;
        { the two lanes: past the outside of the group on one side and on the other }
        Far1 := 0;
        Far2 := 0;
        for k := 0 to N - 1 do
          if Horz then
          begin
            Far1 := Max(Far1, Items[Group[k]].Up);
            Far2 := Max(Far2, Items[Group[k]].Down);
          end
          else
          begin
            Far1 := Max(Far1, Items[Group[k]].HalfW);
            Far2 := Max(Far2, Items[Group[k]].HalfW);
          end;
        if Horz then
        begin
          Lane1 := Items[i].Y - Far1 - Off;
          Lane2 := Items[i].Y + Far2 + Off;
          Lv := Items[Group[N - 1]].X;
        end
        else
        begin
          Lane1 := Items[i].X - Far1 - Off;
          Lane2 := Items[i].X + Far2 + Off;
          Lv := Items[Group[N - 1]].Y;
        end;
        { the side that crosses fewer other things (and is on the cover) }
        if Lane1 < 0 then
          Lv := Lane2
        else if (Horz and (Lane2 > CoverH)) or ((not Horz) and (Lane2 > CoverW)) then
          Lv := Lane1
        else if Crossings(Lane2, 0, Lv, Horz) < Crossings(Lane1, 0, Lv, Horz) then
          Lv := Lane2
        else
          Lv := Lane1;
        { the chain: from the edge to the first, then each to the next }
        Prev := 0;
        PrevPen := False;
        for k := 0 to N - 1 do
        begin
          M := Default(TEnclMeasure);
          M.Horizontal := Horz;
          M.Level := Lv;
          M.Ext1 := k > 0;
          M.Ext2 := True;
          if Horz then
          begin
            M.P1 := DPoint(Prev, Items[i].Y);
            M.P2 := DPoint(Items[Group[k]].X, Items[i].Y);
            M.Value := Items[Group[k]].X - Prev;
            Prev := Items[Group[k]].X;
          end
          else
          begin
            M.P1 := DPoint(Items[i].X, Prev);
            M.P2 := DPoint(Items[i].X, Items[Group[k]].Y);
            M.Value := Items[Group[k]].Y - Prev;
            Prev := Items[Group[k]].Y;
          end;
          if (M.Value > 0.0001) and (Items[Group[k]].IsPen or PrevPen) then
            Put;
          PrevPen := Items[Group[k]].IsPen;
        end;
      end;
  end;
  { a custom cutout (a hole or a rectangle of any size): from each of its edges to the cover's edge on that side, and its own width (and height) across it,
    all on its centre lines }
  for i := 0 to High(Pens) do
    if PenIsCustomCut(i) then
    begin
      PenCut(i, Lane1, Lane2);
      Far1 := Pens[i].X - Lane1 / 2;
      Far2 := Pens[i].X + Lane1 / 2;
      CutDim(True, 0, Far1, Pens[i].Y);
      CutDim(True, Far1, Far2, Pens[i].Y);
      CutDim(True, Far2, CoverW, Pens[i].Y);
      Far1 := Pens[i].Y - Lane2 / 2;
      Far2 := Pens[i].Y + Lane2 / 2;
      CutDim(False, 0, Far1, Pens[i].X);
      if Pens[i].Kind <> PEN_HOLE then
        CutDim(False, Far1, Far2, Pens[i].X);
      CutDim(False, Far2, CoverH, Pens[i].X);
    end;
end;

function TDrawEnclCover.PenIsLabel(i: Integer): Boolean;
begin
  Result := Pens[i].Kind in [PEN_LABEL, PEN_SAFETY];
end;

function TDrawEnclCover.PenIsCustomCut(i: Integer): Boolean;
begin
  Result := Pens[i].Kind in [PEN_HOLE, PEN_SQUARE];
end;

{ ===========================================================================
  TDrawEnclCover.PenCutTyped  (function)
  Parameters:
    i: Integer - a penetration
  Returns:
    Boolean - its cutout is typed (a hole, a rectangle, a rotary handle's shaft hole), not fixed by its kind
  =========================================================================== }
function TDrawEnclCover.PenCutTyped(i: Integer): Boolean;
begin
  Result := PenKindInfo(Pens[i].Kind).Custom or (Pens[i].Kind in [PEN_ROTSQ, PEN_ROTPISTOL]);
end;

{ ===========================================================================
  TDrawEnclCover.CopyLayoutFrom  (procedure)
  Parameters:
    Src: TDrawEnclCover - a cover of the same link
  Notes:
    The enclosure, the size, units, hardware and penetrations (and the next id) are taken; the place on the sheet keeps its width (Fit), the display and the view
    stay. The chosen penetration stays chosen when it is still there.
  =========================================================================== }
procedure TDrawEnclCover.CopyLayoutFrom(Src: TDrawEnclCover);
begin
  EnclUID := Src.EnclUID;
  EnclName := Src.EnclName;
  CoverW := Src.CoverW;
  CoverH := Src.CoverH;
  Units := Src.Units;
  Hardware := Copy(Src.Hardware, 0, Length(Src.Hardware));
  SetDrawing(Src.Drawing);
  Pens := Copy(Src.Pens, 0, Length(Src.Pens));
  NextId := Src.NextId;
  if SelPen > High(Pens) then
    SelPen := -1;
  Fit;
end;

{ ===========================================================================
  TDrawEnclCover.LegendHeight  (function)
  Parameters:
    i: Integer - a penetration
  Returns:
    Double - the legend plate's height in cover units: 10 mm for the first line, 6 mm more for each other (0 without a plate)
  =========================================================================== }
function TDrawEnclCover.LegendHeight(i: Integer): Double;
begin
  if (Pens[i].Legend <= 0) or (Pens[i].Legend > LEGEND_MAX) or LegendAround(i) then
    Result := 0
  else
    Result := (10 + 6 * (Min(Pens[i].Legend, LEGEND_MAX) - 1)) / UnitMm;
end;

{ ===========================================================================
  TDrawEnclCover.LegendAround / PlateAround  (function, procedure)
  Parameters:
    i: Integer - a penetration; out L, T, R, B: Double - the plate (cover units)
  =========================================================================== }
function TDrawEnclCover.LegendAround(i: Integer): Boolean;
begin
  Result := (Pens[i].Kind in [PEN_16, PEN_22, PEN_30]) and (Pens[i].Legend >= 1) and (Pens[i].Legend <= LEGEND_MAX);
end;

procedure TDrawEnclCover.PlateAround(i: Integer; out L, T, R, B: Double);
var
  W, H, Hole: Double;
begin
  if Pens[i].Kind = PEN_30 then
  begin
    W := PLATE30_W;
    H := PLATE30_H;
    Hole := PLATE30_HOLE;
  end
  else if Pens[i].Kind = PEN_16 then
  begin
    W := PLATE16_W;
    H := PLATE16_H;
    Hole := PLATE16_HOLE;
  end
  else
  begin
    W := PLATE22_W;
    H := PLATE22_H;
    Hole := PLATE22_HOLE;
  end;
  L := Pens[i].X - W / 2 / UnitMm;
  R := Pens[i].X + W / 2 / UnitMm;
  T := Pens[i].Y - Hole / UnitMm;
  B := Pens[i].Y + (H - Hole) / UnitMm;
end;

{ ===========================================================================
  TDrawEnclCover.EStopDiameter  (function)
  Parameters:
    i: Integer - a penetration
  Returns:
    Double - the ring's outer diameter in cover units, 0 when it has none
  =========================================================================== }
function TDrawEnclCover.EStopDiameter(i: Integer): Double;
begin
  if Pens[i].Legend <> LEGEND_ESTOP then
    Result := 0
  else if Pens[i].Kind = PEN_30 then
    Result := 90 / UnitMm
  else
    Result := 60 / UnitMm;
end;

{ ===========================================================================
  TDrawEnclCover.AlignTo  (function)
  Parameters:
    i, Axis: Integer - the penetration dragged and the way it moves; V: Double - where it would go; Tol: Double - how near counts
  Returns:
    Double - the centre line it lines up with, or V
  =========================================================================== }
function TDrawEnclCover.AlignTo(i, Axis: Integer; V, Tol: Double): Double;
var
  k: Integer;
  Best, C: Double;

  procedure Try_(Cv: Double);
  begin
    if (Abs(Cv - V) <= Tol) and ((Best < 0) or (Abs(Cv - V) < Abs(Best - V))) then
      Best := Cv;
  end;

begin
  Best := -1;
  for k := 0 to High(Pens) do
    if k <> i then
    begin
      if Axis = 0 then
        C := Pens[k].X
      else
        C := Pens[k].Y;
      Try_(C);
    end;
  for k := 0 to High(Hardware) do
    if Axis = 0 then
      Try_(Hardware[k].X)
    else
      Try_(Hardware[k].Y);
  GuideX := -1;
  GuideY := -1;
  if Best >= 0 then
  begin
    Result := Best;
    if Axis = 0 then
      GuideX := Best
    else
      GuideY := Best;
  end
  else
    Result := V;
end;

{ ===========================================================================
  TDrawEnclCover.SaveDxf  (procedure)
  Parameters:
    const FileName: String - the file written (replaced when it is there)
  Notes:
    Only the ENTITIES section is written: every CAD program reads such a file. Labels and the legend plates are not cut, so they are left out.
  =========================================================================== }
procedure TDrawEnclCover.SaveDxf(const FileName: String);
var
  L: TStringList;
  FS: TFormatSettings;
  i: Integer;
  M, Cx, Cy, W, H: Double;

  function F(V: Double): String;
  begin
    Result := FormatFloat('0.####', V, FS);
  end;

  { a point of the cover (cover units, from the top left) in mm, y up }
  procedure Pt(X, Y: Double; out Dx, Dy: Double);
  begin
    if BackView then
      X := CoverW - X;
    Dx := X * M;
    Dy := (CoverH - Y) * M;
  end;

  procedure Line(const Layer: String; X1, Y1, X2, Y2: Double);
  begin
    L.Add('0');
    L.Add('LINE');
    L.Add('8');
    L.Add(Layer);
    L.Add('10');
    L.Add(F(X1));
    L.Add('20');
    L.Add(F(Y1));
    L.Add('11');
    L.Add(F(X2));
    L.Add('21');
    L.Add(F(Y2));
  end;

  procedure Rect(const Layer: String; X1, Y1, X2, Y2: Double);
  begin
    Line(Layer, X1, Y1, X2, Y1);
    Line(Layer, X2, Y1, X2, Y2);
    Line(Layer, X2, Y2, X1, Y2);
    Line(Layer, X1, Y2, X1, Y1);
  end;

begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  M := UnitMm;
  L := TStringList.Create;
  try
    L.Add('0');
    L.Add('SECTION');
    L.Add('2');
    L.Add('ENTITIES');
    Rect('OUTLINE', 0, 0, CoverW * M, CoverH * M);
    for i := 0 to High(Pens) do
      if not PenIsLabel(i) then
      begin
        Pt(Pens[i].X, Pens[i].Y, Cx, Cy);
        PenCut(i, W, H);
        W := W * M;
        H := H * M;
        if PenRound(i) then
        begin
          L.Add('0');
          L.Add('CIRCLE');
          L.Add('8');
          L.Add('CUTOUTS');
          L.Add('10');
          L.Add(F(Cx));
          L.Add('20');
          L.Add(F(Cy));
          L.Add('40');
          L.Add(F(W / 2));
        end
        else
          Rect('CUTOUTS', Cx - W / 2, Cy - H / 2, Cx + W / 2, Cy + H / 2);
        if Pens[i].Name <> '' then
        begin
          L.Add('0');
          L.Add('TEXT');
          L.Add('8');
          L.Add('TEXT');
          L.Add('10');
          L.Add(F(Cx - W / 2));
          L.Add('20');
          L.Add(F(Cy - H / 2 - 5));
          L.Add('40');
          L.Add('3');
          L.Add('1');
          L.Add(Pens[i].Name);
        end;
      end;
    L.Add('0');
    L.Add('ENDSEC');
    L.Add('0');
    L.Add('EOF');
    L.SaveToFile(FileName);
  finally
    L.Free;
  end;
end;

{ ===========================================================================
  TDrawEnclCover.Destroy  (destructor)
  Notes:
    Frees the objects read from the drawing.
  =========================================================================== }
destructor TDrawEnclCover.Destroy;
begin
  DrawObjs.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TDrawEnclCover.SetDrawing  (procedure)
  Parameters:
    const ABlob: String - the panel symbol's XML ('' none)
  =========================================================================== }
procedure TDrawEnclCover.SetDrawing(const ABlob: String);
begin
  if ABlob <> Drawing then
  begin
    Drawing := ABlob;
    FreeAndNil(DrawObjs);
  end;
end;

{ ===========================================================================
  TDrawEnclCover.DrawKeeps  (function)
  Parameters:
    Ob: TDrawingObject - an object of DrawObjs
  Returns:
    Boolean - True when it is drawn on the cover
  =========================================================================== }
function TDrawEnclCover.DrawKeeps(Ob: TDrawingObject): Boolean;
var
  Tx, Ty, Mx, My: Double;
begin
  Mx := 0.03 * (DrawRef.Right - DrawRef.Left);
  My := 0.03 * (DrawRef.Bottom - DrawRef.Top);
  Tx := (Ob.PointA.x + Ob.PointB.x) / 2;
  Ty := (Ob.PointA.y + Ob.PointB.y) / 2;
  { (a text keeps only its place: its PointB is not its other corner) }
  if Ob is TDrawText then
  begin
    Tx := Ob.PointA.x;
    Ty := Ob.PointA.y;
  end;
  Result := (Tx >= DrawRef.Left - Mx) and (Tx <= DrawRef.Right + Mx) and (Ty >= DrawRef.Top - My) and (Ty <= DrawRef.Bottom + My);
end;

{ ===========================================================================
  TDrawEnclCover.SaveXML  (procedure)
  Parameters:
    W: TXMLWriter - the XML writer
  Notes:
    <ENCLCOVER a= b= uid= name= w= h= units= display= nextid=> with a <HW name= x= y= w= h= shape=/> for each piece of hardware and a
    <PEN id= kind= x= y= cw= ch= name= color= part= legend=/> for each penetration.
  =========================================================================== }
procedure TDrawEnclCover.SaveXML(W: TXMLWriter);
var
  i, k: Integer;
begin
  BeginTag(W, 'ENCLCOVER');
  W.AddAttribute('a', PointA);
  W.AddAttribute('b', PointB);
  if EnclUID <> '' then
    W.AddAttribute('uid', EnclUID);
  if EnclName <> '' then
    W.AddAttribute('name', EnclName);
  W.AddAttribute('w', CoverW);
  W.AddAttribute('h', CoverH);
  W.AddAttribute('units', UnitName);
  if Display = ENCL_STENCIL then
    W.AddAttribute('display', 'stencil')
  else
    W.AddAttribute('display', 'layout');
  W.AddAttribute('nextid', NextId);
  if LinkId <> 0 then
    W.AddAttribute('link', LinkId);
  if BackView then
    W.AddAttribute('back', 1);
  if not ShowDims then
    W.AddAttribute('dims', 0);
  for i := 0 to High(Hardware) do
  begin
    W.AddTag('HW');
    W.AddAttribute('name', Hardware[i].Name);
    W.AddAttribute('x', Hardware[i].X);
    W.AddAttribute('y', Hardware[i].Y);
    W.AddAttribute('w', Hardware[i].W);
    W.AddAttribute('h', Hardware[i].H);
    if Hardware[i].Shape = HW_RECT then
      W.AddAttribute('shape', 'rect')
    else
      W.AddAttribute('shape', 'round');
    W.CloseTag;
  end;
  for i := 0 to High(Pens) do
  begin
    W.AddTag('PEN');
    W.AddAttribute('id', Pens[i].Id);
    W.AddAttribute('kind', PenKindInfo(Pens[i].Kind).Key);
    W.AddAttribute('x', Pens[i].X);
    W.AddAttribute('y', Pens[i].Y);
    W.AddAttribute('cw', Pens[i].CutW);
    W.AddAttribute('ch', Pens[i].CutH);
    if Pens[i].Name <> '' then
      W.AddAttribute('name', Pens[i].Name);
    W.AddAttributeColor('color', Pens[i].Color);
    if Pens[i].PartUID <> '' then
      W.AddAttribute('part', Pens[i].PartUID);
    if Pens[i].PartName <> '' then
      W.AddAttribute('partname', Pens[i].PartName);
    if Pens[i].Legend <> 0 then
      W.AddAttribute('legend', Pens[i].Legend);
    for k := 0 to LEGEND_MAX - 1 do
      if Pens[i].Lines[k] <> '' then
        W.AddAttribute('l' + IntToStr(k + 1), Pens[i].Lines[k]);
    W.CloseTag;
  end;
  if Drawing <> '' then
  begin
    W.AddTag('DRAWING');
    W.AddChildDataUUEncode(@Drawing[1], Length(Drawing));
    W.CloseTag;
  end;
  W.CloseTag;
end;

{ ===========================================================================
  TDrawEnclCover.LoadXML  (procedure)
  Parameters:
    R: TXMLReader - the XML reader, positioned on this element
  =========================================================================== }
procedure TDrawEnclCover.LoadXML(R: TXMLReader);
var
  Name, S: String;
  N: Integer;
  P: TPenetration;
  H: TCoverHardware;
  Blob: TBytes;
  Dr: String;
begin
  R.GetAttribute('a', PointA);
  R.GetAttribute('b', PointB);
  R.GetAttribute('uid', EnclUID);
  R.GetAttribute('name', EnclName);
  R.GetAttribute('w', CoverW);
  R.GetAttribute('h', CoverH);
  S := 'in';
  R.GetAttribute('units', S);
  if SameText(S, 'mm') then
    Units := ENCL_UNIT_MM
  else
    Units := ENCL_UNIT_IN;
  S := 'layout';
  R.GetAttribute('display', S);
  if SameText(S, 'stencil') then
    Display := ENCL_STENCIL
  else
    Display := ENCL_LAYOUT;
  R.GetAttribute('nextid', NextId);
  R.GetAttribute('link', LinkId);
  N := 0;
  R.GetAttribute('back', N);
  BackView := N <> 0;
  N := 1;
  R.GetAttribute('dims', N);
  ShowDims := N <> 0;
  SetLength(Hardware, 0);
  SetLength(Pens, 0);
  SetDrawing('');
  R.IntoTag;
  while R.NextTag(Name) do
    if Name = 'HW' then
    begin
      H := Default(TCoverHardware);
      R.GetAttribute('name', H.Name);
      R.GetAttribute('x', H.X);
      R.GetAttribute('y', H.Y);
      R.GetAttribute('w', H.W);
      R.GetAttribute('h', H.H);
      S := 'round';
      R.GetAttribute('shape', S);
      if SameText(S, 'rect') then
        H.Shape := HW_RECT
      else
        H.Shape := HW_ROUND;
      N := Length(Hardware);
      SetLength(Hardware, N + 1);
      Hardware[N] := H;
    end
    else if Name = 'DRAWING' then
    begin
      { (its text is uuencoded in a UUENCODE tag inside it) }
      R.IntoTag;
      while R.NextTag(Name) do
        if Name = 'UUENCODE' then
        begin
          R.GetChildDataUUDecode(Blob);
          SetLength(Dr, Length(Blob));
          if Length(Blob) > 0 then
            Move(Blob[0], Dr[1], Length(Blob));
          SetDrawing(Dr);
        end;
      R.OutOfTag;
    end
    else if Name = 'PEN' then
    begin
      P := Default(TPenetration);
      R.GetAttribute('id', P.Id);
      S := '';
      R.GetAttribute('kind', S);
      P.Kind := PenKindOfKey(S);
      R.GetAttribute('x', P.X);
      R.GetAttribute('y', P.Y);
      P.CutW := PenKindInfo(P.Kind).CutW;
      P.CutH := PenKindInfo(P.Kind).CutH;
      R.GetAttribute('cw', P.CutW);
      R.GetAttribute('ch', P.CutH);
      R.GetAttribute('name', P.Name);
      R.GetAttributeColor('color', P.Color);
      R.GetAttribute('part', P.PartUID);
      R.GetAttribute('partname', P.PartName);
      R.GetAttribute('legend', P.Legend);
      for N := 0 to LEGEND_MAX - 1 do
        R.GetAttribute('l' + IntToStr(N + 1), P.Lines[N]);
      N := Length(Pens);
      SetLength(Pens, N + 1);
      Pens[N] := P;
      if P.Id >= NextId then
        NextId := P.Id + 1;
    end;
  R.OutOfTag;
  SelPen := -1;
end;

{ ===========================================================================
  TDrawEnclCover.Clone  (function)
  Returns:
    TDrawingObject - an independent copy (the chosen penetration too, so an undo step keeps it)
  =========================================================================== }
function TDrawEnclCover.Clone: TDrawingObject;
var
  O: TDrawEnclCover;
begin
  O := TDrawEnclCover.Create(FOpts);
  O.PointA := PointA;
  O.PointB := PointB;
  O.EnclUID := EnclUID;
  O.EnclName := EnclName;
  O.CoverW := CoverW;
  O.CoverH := CoverH;
  O.Units := Units;
  O.Display := Display;
  O.Hardware := Copy(Hardware, 0, Length(Hardware));
  O.Pens := Copy(Pens, 0, Length(Pens));
  O.NextId := NextId;
  O.LinkId := LinkId;
  O.BackView := BackView;
  O.ShowDims := ShowDims;
  O.Drawing := Drawing;
  O.SelPen := SelPen;
  Result := O;
end;

{ ===========================================================================
  TDrawEnclCover.DistanceFromPoint / IsInside  (functions)
  Notes:
    As a table: 0 anywhere inside the rectangle, else the distance to it.
  =========================================================================== }
function TDrawEnclCover.DistanceFromPoint(const P: TDPoint): Double;
var
  L, T, R, B, Dx, Dy: Double;
begin
  L := Min(PointA.x, PointB.x);
  R := Max(PointA.x, PointB.x);
  T := Min(PointA.y, PointB.y);
  B := Max(PointA.y, PointB.y);
  Dx := Max(Max(L - P.x, 0), P.x - R);
  Dy := Max(Max(T - P.y, 0), P.y - B);
  Result := Min(100.0, Hypot(Dx, Dy));
end;

function TDrawEnclCover.IsInside(Left, Right, Top, Bottom: Double): Boolean;
begin
  if (Left = Right) and (Top = Bottom) then
    Result := DistanceFromPoint(DPoint(Left, Top)) < 3 / FOpts.ZoomFactor
  else
    Result := not ((Max(PointA.x, PointB.x) < Left) or (Min(PointA.x, PointB.x) > Right) or (Max(PointA.y, PointB.y) < Top) or (Min(PointA.y, PointB.y) > Bottom));
end;

{ makes an empty cover for the ENCLCOVER element of a file }
function MakeEnclCover(Opts: TDocOptionsBase): TDrawingObject;
begin
  Result := TDrawEnclCover.Create(Opts);
end;

initialization
  RegisterObjectTag('ENCLCOVER', @MakeEnclCover);
end.
