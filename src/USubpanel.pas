// SPDX-License-Identifier: LGPL-2.1-or-later
{ The panel layout objects (J64): the subpanel of an enclosure (the plate inside it, Insert > Insert Enclosure > Subpanel...) and lengths of DIN rail
  laid on it (the DIN Rail tool of the Enclosures ribbon's Subpanel pane).

  A layout sheet is drawn at one scale, 1 : Options.LayoutScale (chosen when the subpanel is inserted, or with No subpanel when the devices are laid out
  first); every size here is a real one in mm (the plate's in its enclosure's units) and is drawn through TDocOptionsBase.LayoutUnits, so a change of the
  sheet's scale moves and resizes the objects and never their numbers (ApplyLayoutScale).

  The subpanel keeps its top left corner (PointA); its size comes from the enclosure: the plate, the usable area inside it (dashed) and the four mounting
  holes (their spacing and diameter), or the enclosure's subpanel symbol fitted to the plate. It is moved, not resized.
  A DIN rail is kept by its centre line, PointA to PointB, across or down the sheet; its profile (35 x 7.5, 35 x 15 or 15 mm mini) sets its width, the
  lines of its folds and its slots. Its length is changed by the handles at its two ends or typed.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit USubpanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, UDPoint, UDrawTypes, UDrawingObjects, UXMLReader, UXMLWriter, UGeometry, UEnclosure;

const
  { the DIN rail profiles (TDrawDinRail.Profile) }
  RAIL_TS35 = 0;       // 35 x 7.5 mm (top hat, EN 60715)
  RAIL_TS35D = 1;      // 35 x 15 mm (deep top hat)
  RAIL_TS15 = 2;       // 15 x 5.5 mm (mini)
  RAIL_PROFILES = 3;

type
  { what is drawn of a profile, seen from the front (mm): its width, the lines along it measured from one edge (the edges and the folds), and its slots:
    their width across the rail, their length along it and their pitch }
  TRailProfileInfo = record
    Key, Name: String;
    Width: Double;
    Lines: array[0..5] of Double;
    SlotW, SlotL, Pitch: Double;
  end;

  { SUBPANEL }
  TDrawSubpanel = class(TDrawingObject)
  public
    EnclUID, EnclName: String;        // the enclosure it belongs to ('' typed in)
    Units: Integer;                   // ENCL_UNIT_IN or ENCL_UNIT_MM: the units of the sizes below
    PlateW, PlateH: Double;           // the plate
    UsableW, UsableH: Double;         // the area devices may go on, centred on the plate (0: not known)
    HoleX, HoleY, HoleD: Double;      // the mounting holes: centred, this far apart across and down, this wide (0: none)
    Drawing: String;                  // the enclosure's subpanel symbol (TinyCAD XML), '' none; saved (DRAWING, uuencoded)
    DrawObjs: TDrawingList;           // that drawing read into objects by the painter (not saved)
    DrawRef: TDRect;                  // its plate's edge (its largest rectangle, else all of it)
    constructor Create(AOpts: TDocOptionsBase); override;
    destructor Destroy; override;
    procedure SetDrawing(const ABlob: String);
    { mm in one unit of the plate }
    function UnitMm: Double;
    { PointB from PointA and the plate's size at the sheet's scale }
    procedure Fit;
    function PlateRect: TDRect;
    { the plate's point X, Y (its units from its top left) on the sheet }
    function ToSheet(X, Y: Double): TDPoint;
    function GetType: TObjType; override;
    procedure RotateAbout(const P: TDPoint; Dir: Integer); override;
    procedure LoadXML(R: TXMLReader); override;
    procedure SaveXML(W: TXMLWriter); override;
    function Clone: TDrawingObject; override;
    function DistanceFromPoint(const P: TDPoint): Double; override;
    function IsInside(Left, Right, Top, Bottom: Double): Boolean; override;
  end;

  { DINRAIL }
  TDrawDinRail = class(TDrawingObject)
  public
    Profile: Integer;                 // RAIL_*
    Slotted: Boolean;                 // the slots are drawn
    constructor Create(AOpts: TDocOptionsBase); override;
    { the rail runs down the sheet (else across) }
    function Vertical: Boolean;
    { its real length and width (mm) }
    function LengthMm: Double;
    function WidthMm: Double;
    { the length typed: PointB moves along the rail (at the sheet's scale) }
    procedure SetLengthMm(AMm: Double);
    { the rail down the sheet (True) or across, about PointA, its length kept }
    procedure SetVertical(AVertical: Boolean);
    { the rectangle of its body on the sheet }
    function BodyRect: TDRect;
    { a point on the rail: Along mm from PointA towards PointB, Across mm from its centre line (to the right of the way it runs) }
    function ToSheet(Along, Across: Double): TDPoint;
    function GetType: TObjType; override;
    function CanResize: Boolean; override;
    function ResizeHandleRect(Handle: Integer; HandleSize: Double): TDRect; override;
    function ResizeHandleUsed(Handle: Integer): Boolean; override;
    procedure ResizeBy(Handle: Integer; const R: TDPoint); override;
    procedure RotateAbout(const P: TDPoint; Dir: Integer); override;
    procedure LoadXML(R: TXMLReader); override;
    procedure SaveXML(W: TXMLWriter); override;
    function Clone: TDrawingObject; override;
    function DistanceFromPoint(const P: TDPoint): Double; override;
    function IsInside(Left, Right, Top, Bottom: Double): Boolean; override;
  end;

{ the look of a profile }
function RailProfileInfo(AProfile: Integer): TRailProfileInfo;
{ a profile by its key (ts35, ts35d, ts15), RAIL_TS35 when unknown }
function RailProfileOfKey(const AKey: String): Integer;
{ the sheet's layout scale becomes NewScale (1 : NewScale): the subpanels and rails are moved (about the sheet's origin) and resized to stay true }
procedure ApplyLayoutScale(Objs: TDrawingList; Opts: TDocOptionsBase; NewScale: Double);

implementation

{ ===========================================================================
  RailProfileInfo / RailProfileOfKey  (functions)
  Notes:
    The lines are the two edges and the folds seen from the front; the slots are the usual 5.2 x 15 mm at 25 mm on a 35 mm rail, 4.2 x 5.2 mm at
    12.5 mm (as stamped for 15 mm rail).
  =========================================================================== }
function RailProfileInfo(AProfile: Integer): TRailProfileInfo;
begin
  Result := Default(TRailProfileInfo);
  case AProfile of
    RAIL_TS35D:
      begin
        Result.Key := 'ts35d';
        Result.Name := '35 x 15 mm';
        Result.Width := 35;
        Result.Lines[0] := 0;
        Result.Lines[1] := 1.5;
        Result.Lines[2] := 5;
        Result.Lines[3] := 30;
        Result.Lines[4] := 33.5;
        Result.Lines[5] := 35;
        Result.SlotW := 5.2;
        Result.SlotL := 15;
        Result.Pitch := 25;
      end;
    RAIL_TS15:
      begin
        Result.Key := 'ts15';
        Result.Name := '15 mm mini';
        Result.Width := 15;
        Result.Lines[0] := 0;
        Result.Lines[1] := 1;
        Result.Lines[2] := 2.5;
        Result.Lines[3] := 12.5;
        Result.Lines[4] := 14;
        Result.Lines[5] := 15;
        Result.SlotW := 4.2;
        Result.SlotL := 5.2;
        Result.Pitch := 12.5;
      end;
  else
    begin
      Result.Key := 'ts35';
      Result.Name := '35 x 7.5 mm';
      Result.Width := 35;
      Result.Lines[0] := 0;
      Result.Lines[1] := 2;
      Result.Lines[2] := 4;
      Result.Lines[3] := 31;
      Result.Lines[4] := 33;
      Result.Lines[5] := 35;
      Result.SlotW := 5.2;
      Result.SlotL := 15;
      Result.Pitch := 25;
    end;
  end;
end;

function RailProfileOfKey(const AKey: String): Integer;
var
  i: Integer;
begin
  Result := RAIL_TS35;
  for i := 0 to RAIL_PROFILES - 1 do
    if SameText(RailProfileInfo(i).Key, AKey) then
      Result := i;
end;

{ ===========================================================================
  ApplyLayoutScale  (procedure)
  Parameters:
    Objs: TDrawingList - the sheet's objects; Opts: TDocOptionsBase - its options (LayoutScale is set)
    NewScale: Double - the new scale (1 : NewScale; 0 leaves it a plain sheet, full size)
  Notes:
    Each subpanel's top left is moved as the scale changes (from the sheet's origin), then it takes its size again. The rails are left where they are on
    the sheet (see the note in the loop).
  =========================================================================== }
procedure ApplyLayoutScale(Objs: TDrawingList; Opts: TDocOptionsBase; NewScale: Double);
var
  OldF, NewF, K: Double;
  i: Integer;
  O: TDrawingObject;
begin
  OldF := Opts.LayoutUnits(1);
  Opts.LayoutScale := Max(0, NewScale);
  NewF := Opts.LayoutUnits(1);
  K := NewF / OldF;
  for i := 0 to Objs.Count - 1 do
  begin
    O := Objs[i];
    if O is TDrawSubpanel then
    begin
      O.PointA := DPoint(O.PointA.x * K, O.PointA.y * K);
      TDrawSubpanel(O).Fit;
    end
    else if O is TDrawDinRail then
    begin
      { (2026-12-13, by request: a rail is not moved when the scale changes; it keeps its place and length on the sheet, so its real length (LengthMm)
        follows the new scale. To keep rails true to size again, put back these two lines.) }
      // O.PointA := DPoint(O.PointA.x * K, O.PointA.y * K);
      // O.PointB := DPoint(O.PointB.x * K, O.PointB.y * K);
    end;
  end;
end;

{ ============================================================================ TDrawSubpanel }

constructor TDrawSubpanel.Create(AOpts: TDocOptionsBase);
begin
  inherited Create(AOpts);
  Units := ENCL_UNIT_IN;
  PlateW := 24;
  PlateH := 30;
end;

destructor TDrawSubpanel.Destroy;
begin
  FreeAndNil(DrawObjs);
  inherited Destroy;
end;

{ a new Drawing: the objects read from the old one are dropped (the painter reads the new one) }
procedure TDrawSubpanel.SetDrawing(const ABlob: String);
begin
  if ABlob <> Drawing then
  begin
    Drawing := ABlob;
    FreeAndNil(DrawObjs);
  end;
end;

function TDrawSubpanel.UnitMm: Double;
begin
  if Units = ENCL_UNIT_MM then
    Result := 1
  else
    Result := 25.4;
end;

procedure TDrawSubpanel.Fit;
begin
  PointB := DPoint(PointA.x + FOpts.LayoutUnits(PlateW * UnitMm), PointA.y + FOpts.LayoutUnits(PlateH * UnitMm));
end;

function TDrawSubpanel.PlateRect: TDRect;
begin
  Result := DRect(Min(PointA.x, PointB.x), Min(PointA.y, PointB.y), Max(PointA.x, PointB.x), Max(PointA.y, PointB.y));
end;

function TDrawSubpanel.ToSheet(X, Y: Double): TDPoint;
begin
  Result := DPoint(PlateRect.Left + FOpts.LayoutUnits(X * UnitMm), PlateRect.Top + FOpts.LayoutUnits(Y * UnitMm));
end;

function TDrawSubpanel.GetType: TObjType;
begin
  Result := xSubpanel;
end;

{ a subpanel is not turned or mirrored: it is the plate seen from the front }
procedure TDrawSubpanel.RotateAbout(const P: TDPoint; Dir: Integer);
begin
  { (nothing: see the notes) }
end;

{ ===========================================================================
  TDrawSubpanel.SaveXML / LoadXML  (procedures)
  Notes:
    <SUBPANEL a= uid= name= units= w= h= uw= uh= hx= hy= hd=> with a DRAWING (the subpanel symbol, uuencoded); PointB is worked out (Fit).
  =========================================================================== }
procedure TDrawSubpanel.SaveXML(W: TXMLWriter);
begin
  BeginTag(W, 'SUBPANEL');
  W.AddAttribute('a', PointA);
  if EnclUID <> '' then
    W.AddAttribute('uid', EnclUID);
  if EnclName <> '' then
    W.AddAttribute('name', EnclName);
  if Units = ENCL_UNIT_MM then
    W.AddAttribute('units', 'mm')
  else
    W.AddAttribute('units', 'in');
  W.AddAttribute('w', PlateW);
  W.AddAttribute('h', PlateH);
  W.AddAttribute('uw', UsableW);
  W.AddAttribute('uh', UsableH);
  W.AddAttribute('hx', HoleX);
  W.AddAttribute('hy', HoleY);
  W.AddAttribute('hd', HoleD);
  if Drawing <> '' then
  begin
    W.AddTag('DRAWING');
    W.AddChildDataUUEncode(@Drawing[1], Length(Drawing));
    W.CloseTag;
  end;
  W.CloseTag;
end;

procedure TDrawSubpanel.LoadXML(R: TXMLReader);
var
  Name, S, Dr: String;
  Blob: TBytes;
begin
  R.GetAttribute('a', PointA);
  R.GetAttribute('uid', EnclUID);
  R.GetAttribute('name', EnclName);
  S := 'in';
  R.GetAttribute('units', S);
  if SameText(S, 'mm') then
    Units := ENCL_UNIT_MM
  else
    Units := ENCL_UNIT_IN;
  R.GetAttribute('w', PlateW);
  R.GetAttribute('h', PlateH);
  R.GetAttribute('uw', UsableW);
  R.GetAttribute('uh', UsableH);
  R.GetAttribute('hx', HoleX);
  R.GetAttribute('hy', HoleY);
  R.GetAttribute('hd', HoleD);
  SetDrawing('');
  R.IntoTag;
  while R.NextTag(Name) do
    if Name = 'DRAWING' then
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
    end;
  R.OutOfTag;
  Fit;
end;

function TDrawSubpanel.Clone: TDrawingObject;
var
  O: TDrawSubpanel;
begin
  O := TDrawSubpanel.Create(FOpts);
  O.PointA := PointA;
  O.PointB := PointB;
  O.EnclUID := EnclUID;
  O.EnclName := EnclName;
  O.Units := Units;
  O.PlateW := PlateW;
  O.PlateH := PlateH;
  O.UsableW := UsableW;
  O.UsableH := UsableH;
  O.HoleX := HoleX;
  O.HoleY := HoleY;
  O.HoleD := HoleD;
  O.Drawing := Drawing;
  Result := O;
end;

{ ===========================================================================
  TDrawSubpanel.DistanceFromPoint / IsInside  (functions)
  Notes:
    As the cover: 0 anywhere on the plate, else the distance to it.
  =========================================================================== }
function TDrawSubpanel.DistanceFromPoint(const P: TDPoint): Double;
var
  B: TDRect;
  Dx, Dy: Double;
begin
  B := PlateRect;
  Dx := Max(Max(B.Left - P.x, 0), P.x - B.Right);
  Dy := Max(Max(B.Top - P.y, 0), P.y - B.Bottom);
  Result := Min(100.0, Hypot(Dx, Dy));
end;

function TDrawSubpanel.IsInside(Left, Right, Top, Bottom: Double): Boolean;
var
  B: TDRect;
begin
  B := PlateRect;
  if (Left = Right) and (Top = Bottom) then
    Result := DistanceFromPoint(DPoint(Left, Top)) < 3 / FOpts.ZoomFactor
  else
    Result := not ((B.Right < Left) or (B.Left > Right) or (B.Bottom < Top) or (B.Top > Bottom));
end;

{ ============================================================================ TDrawDinRail }

constructor TDrawDinRail.Create(AOpts: TDocOptionsBase);
begin
  inherited Create(AOpts);
  Profile := RAIL_TS35;
  Slotted := True;
end;

function TDrawDinRail.Vertical: Boolean;
begin
  Result := Abs(PointB.y - PointA.y) > Abs(PointB.x - PointA.x);
end;

function TDrawDinRail.LengthMm: Double;
begin
  Result := Hypot(PointB.x - PointA.x, PointB.y - PointA.y) / FOpts.LayoutUnits(1);
end;

function TDrawDinRail.WidthMm: Double;
begin
  Result := RailProfileInfo(Profile).Width;
end;

{ ===========================================================================
  TDrawDinRail.SetLengthMm / SetVertical  (procedures)
  Parameters:
    AMm: Double - the new length (more than 0); AVertical: Boolean - down the sheet
  Notes:
    PointA stays; PointB goes along the rail's way (down or to the right when the rail has no length yet).
  =========================================================================== }
procedure TDrawDinRail.SetLengthMm(AMm: Double);
var
  L, S: Double;
begin
  if AMm > 0 then
  begin
    L := FOpts.LayoutUnits(AMm);
    if Vertical then
    begin
      S := Sign(PointB.y - PointA.y);
      if S = 0 then
        S := 1;
      PointB := DPoint(PointA.x, PointA.y + S * L);
    end
    else
    begin
      S := Sign(PointB.x - PointA.x);
      if S = 0 then
        S := 1;
      PointB := DPoint(PointA.x + S * L, PointA.y);
    end;
  end;
end;

procedure TDrawDinRail.SetVertical(AVertical: Boolean);
var
  L: Double;
begin
  if AVertical <> Vertical then
  begin
    L := Hypot(PointB.x - PointA.x, PointB.y - PointA.y);
    if AVertical then
      PointB := DPoint(PointA.x, PointA.y + L)
    else
      PointB := DPoint(PointA.x + L, PointA.y);
  end;
end;

function TDrawDinRail.ToSheet(Along, Across: Double): TDPoint;
var
  L, Ux, Uy: Double;
begin
  L := Hypot(PointB.x - PointA.x, PointB.y - PointA.y);
  if L > 0 then
  begin
    Ux := (PointB.x - PointA.x) / L;
    Uy := (PointB.y - PointA.y) / L;
  end
  else
  begin
    Ux := 1;
    Uy := 0;
  end;
  { (across: to the right of the way it runs, the normal (-Uy, Ux)) }
  Result := DPoint(PointA.x + FOpts.LayoutUnits(Along) * Ux - FOpts.LayoutUnits(Across) * Uy,
    PointA.y + FOpts.LayoutUnits(Along) * Uy + FOpts.LayoutUnits(Across) * Ux);
end;

function TDrawDinRail.BodyRect: TDRect;
var
  H: Double;
begin
  H := FOpts.LayoutUnits(WidthMm / 2);
  if Vertical then
    Result := DRect(PointA.x - H, Min(PointA.y, PointB.y), PointA.x + H, Max(PointA.y, PointB.y))
  else
    Result := DRect(Min(PointA.x, PointB.x), PointA.y - H, Max(PointA.x, PointB.x), PointA.y + H);
end;

function TDrawDinRail.GetType: TObjType;
begin
  Result := xDinRail;
end;

function TDrawDinRail.CanResize: Boolean;
begin
  Result := True;
end;

{ ===========================================================================
  TDrawDinRail.ResizeHandleRect / ResizeHandleUsed / ResizeBy
  Notes:
    Only the two handles at the ends are offered (top and bottom of a vertical rail, left and right of one across); they move that end along the rail,
    so only its length changes (the grid snaps the drag as for any handle).
  =========================================================================== }
function TDrawDinRail.ResizeHandleRect(Handle: Integer; HandleSize: Double): TDRect;
var
  B: TDRect;
  Cx, Cy, H: Double;
begin
  B := BodyRect;
  Cx := (B.Left + B.Right) / 2;
  Cy := (B.Top + B.Bottom) / 2;
  H := HandleSize / 2;
  case Handle of
    HANDLE_TOP: Result := DRect(Cx - H, B.Top - HandleSize, Cx + H, B.Top);
    HANDLE_BOTTOM: Result := DRect(Cx - H, B.Bottom, Cx + H, B.Bottom + HandleSize);
    HANDLE_LEFT: Result := DRect(B.Left - HandleSize, Cy - H, B.Left, Cy + H);
    HANDLE_RIGHT: Result := DRect(B.Right, Cy - H, B.Right + HandleSize, Cy + H);
  else
    Result := DRect(Cx, Cy, Cx, Cy);
  end;
end;

function TDrawDinRail.ResizeHandleUsed(Handle: Integer): Boolean;
begin
  if Vertical then
    Result := (Handle = HANDLE_TOP) or (Handle = HANDLE_BOTTOM)
  else
    Result := (Handle = HANDLE_LEFT) or (Handle = HANDLE_RIGHT);
end;

procedure TDrawDinRail.ResizeBy(Handle: Integer; const R: TDPoint);
var
  AFirst: Boolean;
begin
  if (Handle = 8) or (Handle = 11) then
  begin
    { (the whole rail moved) }
    PointA := DPoint(PointA.x + R.x, PointA.y + R.y);
    PointB := DPoint(PointB.x + R.x, PointB.y + R.y);
  end
  else if Vertical then
  begin
    AFirst := PointA.y <= PointB.y;
    if (Handle = HANDLE_TOP) = AFirst then
      PointA := DPoint(PointA.x, PointA.y + R.y)
    else if (Handle = HANDLE_TOP) or (Handle = HANDLE_BOTTOM) then
      PointB := DPoint(PointB.x, PointB.y + R.y);
  end
  else
  begin
    AFirst := PointA.x <= PointB.x;
    if (Handle = HANDLE_LEFT) = AFirst then
      PointA := DPoint(PointA.x + R.x, PointA.y)
    else if (Handle = HANDLE_LEFT) or (Handle = HANDLE_RIGHT) then
      PointB := DPoint(PointB.x + R.x, PointB.y);
  end;
end;

{ a turn makes it run the other way (both ends turn about the point); a flip mirrors it }
procedure TDrawDinRail.RotateAbout(const P: TDPoint; Dir: Integer);
begin
  inherited RotateAbout(P, Dir);
end;

{ ===========================================================================
  TDrawDinRail.SaveXML / LoadXML  (procedures)
  Notes:
    <DINRAIL a= b= profile= slotted= len=> (len: the real length in mm, for reading the file; the ends are what count)
  =========================================================================== }
procedure TDrawDinRail.SaveXML(W: TXMLWriter);
begin
  BeginTag(W, 'DINRAIL');
  W.AddAttribute('a', PointA);
  W.AddAttribute('b', PointB);
  W.AddAttribute('profile', RailProfileInfo(Profile).Key);
  W.AddAttribute('slotted', Ord(Slotted));
  W.AddAttribute('len', System.Round(LengthMm * 100) / 100);
  W.CloseTag;
end;

procedure TDrawDinRail.LoadXML(R: TXMLReader);
var
  S: String;
  N: Integer;
begin
  R.GetAttribute('a', PointA);
  R.GetAttribute('b', PointB);
  S := 'ts35';
  R.GetAttribute('profile', S);
  Profile := RailProfileOfKey(S);
  N := 1;
  R.GetAttribute('slotted', N);
  Slotted := N <> 0;
end;

function TDrawDinRail.Clone: TDrawingObject;
var
  O: TDrawDinRail;
begin
  O := TDrawDinRail.Create(FOpts);
  O.PointA := PointA;
  O.PointB := PointB;
  O.Profile := Profile;
  O.Slotted := Slotted;
  Result := O;
end;

function TDrawDinRail.DistanceFromPoint(const P: TDPoint): Double;
var
  B: TDRect;
  Dx, Dy: Double;
begin
  B := BodyRect;
  Dx := Max(Max(B.Left - P.x, 0), P.x - B.Right);
  Dy := Max(Max(B.Top - P.y, 0), P.y - B.Bottom);
  Result := Min(100.0, Hypot(Dx, Dy));
end;

function TDrawDinRail.IsInside(Left, Right, Top, Bottom: Double): Boolean;
var
  B: TDRect;
begin
  B := BodyRect;
  if (Left = Right) and (Top = Bottom) then
    Result := DistanceFromPoint(DPoint(Left, Top)) < 3 / FOpts.ZoomFactor
  else
    Result := not ((B.Right < Left) or (B.Left > Right) or (B.Bottom < Top) or (B.Top > Bottom));
end;

{ the empty objects for the elements of a file }
function MakeSubpanel(Opts: TDocOptionsBase): TDrawingObject;
begin
  Result := TDrawSubpanel.Create(Opts);
end;

function MakeDinRail(Opts: TDocOptionsBase): TDrawingObject;
begin
  Result := TDrawDinRail.Create(Opts);
end;

initialization
  RegisterObjectTag('SUBPANEL', @MakeSubpanel);
  RegisterObjectTag('DINRAIL', @MakeDinRail);
end.
