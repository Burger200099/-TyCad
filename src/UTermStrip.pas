// SPDX-License-Identifier: LGPL-2.1-or-later
{ Terminal blocks on a DIN rail (J67): the Terminal Blocks... button of the Enclosures ribbon's Subpanel pane lists products of the class TerminalBlock
  (and the classes under it) and spaces; the list chosen is drawn on the rail as one object, a strip, each block by its product's footprint.

  A strip belongs to one rail (RailId, the rail's object id on the same sheet). It is kept as its distance along the rail from the rail's first end
  (PointA) to the start of its first item (OffsetMm, real mm); SyncTermStrips puts it on its rail again after any change, so it follows the rail when the
  rail is moved, turned or made shorter. Moving the strip (dragging it or the arrow keys) slides it along the rail only, and never past either end.
  Each item is centred across the rail. A block is as long along the rail as its footprint's height and as wide across it as the footprint's width:
  footprints are drawn for a rail running down the page, so on a rail across the page the footprint is turned a quarter turn. A space is a gap of a
  length typed in mm (or inches, kept in mm).

  The footprints are kept in the strip itself (once per product, by its UID), so the drawing does not need the parts file to be open.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UTermStrip;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, UDPoint, UDrawTypes, UDrawingObjects, UXMLReader, UXMLWriter, UGeometry, USubpanel;

const
  TB_BLOCK = 0;        // TTermItem.Kind: a product
  TB_SPACE = 1;        // a gap

type
  { one item of a strip }
  TTermItem = record
    Kind: Integer;                    // TB_BLOCK or TB_SPACE
    UID, MPN, Desc: String;           // the product (a block)
    BaseUID, BaseMPN: String;         // J70: the base it is fitted on (a relay on its socket), '' none: the two are one item, drawn together
    AlongMm, AcrossMm: Double;        // its length along the rail and its width across it (a space: AlongMm only)
  end;
  TTermItemArray = array of TTermItem;

  { a terminal block product of a parts library (UEnclLib.TermBlockProductsOf): its footprint's height is its length along the rail, its width its width
    across (mm); HasFootprint False: it has no footprint, and cannot be put on a rail }
  TTermProduct = record
    UID, MPN, Maker, Desc, LibraryName: String;
    BaseUID, BaseMPN: String;         // J70: a product fitted on its base (BaseUID '' a product alone)
    AlongMm, AcrossMm: Double;
    HasFootprint: Boolean;
    Drawing: String;
  end;
  TTermProductArray = array of TTermProduct;

  { a product's footprint as the strip keeps it: its drawing and, once read by the painter, its objects as drawn (for a rail down the page) and turned
    a quarter turn (for a rail across it), each with the rectangle they fill }
  TTermFootprint = class
  public
    UID, Drawing: String;
    Objs, TurnedObjs: TDrawingList;
    Ref, TurnedRef: TDRect;
    destructor Destroy; override;
  end;

  { TBSTRIP }
  TDrawTermStrip = class(TDrawingObject)
  private
    FFootprints: TList;               // of TTermFootprint
  public
    RailId: Integer;                  // the rail it is on (0: none)
    OffsetMm: Double;                 // from the rail's PointA, along it, to the start of the first item
    Items: TTermItemArray;
    RailA, RailB: TDPoint;            // the rail's ends as last seen (SyncTermStrips); kept in the file for a strip whose rail has gone
    RailOK: Boolean;                  // its rail was found on the sheet
    constructor Create(AOpts: TDocOptionsBase); override;
    destructor Destroy; override;
    { the footprints: one per product UID (SetFootprint adds or replaces) }
    procedure SetFootprint(const AUID, ADrawing: String);
    function FootprintOf(const AUID: String): TTermFootprint;
    function FootprintCount: Integer;
    function Footprint(Index: Integer): TTermFootprint;
    { the sum of the items' lengths, and the widest of them (mm) }
    function LengthMm: Double;
    function WidthMm: Double;
    function RailLengthMm: Double;
    function RailVertical: Boolean;
    { a point Along mm from the rail's PointA and Across mm off its centre line, on the sheet }
    function ToSheet(Along, Across: Double): TDPoint;
    { the rectangle of item Index on the sheet; and of all of them }
    function ItemRect(Index: Integer): TDRect;
    function BodyRect: TDRect;
    { the rail's ends taken (RailOK); the offset kept on the rail; PointA and PointB the body's corners }
    procedure SetRail(ARail: TDrawDinRail);
    procedure ClampOffset;
    procedure Fit;
    function GetType: TObjType; override;
    procedure Shift(const R: TDPoint); override;
    procedure RotateAbout(const P: TDPoint; Dir: Integer); override;
    procedure LoadXML(R: TXMLReader); override;
    procedure SaveXML(W: TXMLWriter); override;
    function Clone: TDrawingObject; override;
    function DistanceFromPoint(const P: TDPoint): Double; override;
    function IsInside(Left, Right, Top, Bottom: Double): Boolean; override;
  end;

{ J70: the key a footprint is kept under in a strip: the product's UID, with '+' and the base's when it is fitted on one }
function TermKey(const AUID, ABaseUID: String): String;
function ItemKey(const It: TTermItem): String;
{ J70: what a rail profile clips on (MountingType.Rail): 'din35' for the 35 mm rails, 'din15' for the 15 mm one }
function RailMountKey(AProfile: Integer): String;

{ every strip of the sheet on its rail again (Objs: the sheet's objects) }
procedure SyncTermStrips(Objs: TDrawingList);
{ the rail of the list with that id (nil none) }
function RailOfId(Objs: TDrawingList; AId: Integer): TDrawDinRail;
{ True when the strip's rail is in the list too (a strip moved with its rail follows it: it is not moved on its own) }
function StripRailIn(Strip: TDrawTermStrip; List: TList): Boolean;

implementation

function TermKey(const AUID, ABaseUID: String): String;
begin
  if ABaseUID = '' then
    Result := AUID
  else
    Result := AUID + '+' + ABaseUID;
end;

function ItemKey(const It: TTermItem): String;
begin
  Result := TermKey(It.UID, It.BaseUID);
end;

function RailMountKey(AProfile: Integer): String;
begin
  if AProfile = RAIL_TS15 then
    Result := 'din15'
  else
    Result := 'din35';
end;

destructor TTermFootprint.Destroy;
begin
  FreeAndNil(Objs);
  FreeAndNil(TurnedObjs);
  inherited Destroy;
end;

function RailOfId(Objs: TDrawingList; AId: Integer): TDrawDinRail;
var
  i: Integer;
begin
  Result := nil;
  if AId <> 0 then
    for i := 0 to Objs.Count - 1 do
      if (Objs[i] is TDrawDinRail) and (Objs[i].Id = AId) then
        Result := TDrawDinRail(Objs[i]);
end;

{ ===========================================================================
  SyncTermStrips  (procedure)
  Parameters:
    Objs: TDrawingList - a sheet's objects
  Notes:
    Called from UpdateLinks (after every change, a load and an undo). A strip whose rail is not on the sheet stays where it was.
  =========================================================================== }
procedure SyncTermStrips(Objs: TDrawingList);
var
  i: Integer;
  S: TDrawTermStrip;
begin
  for i := 0 to Objs.Count - 1 do
    if Objs[i] is TDrawTermStrip then
    begin
      S := TDrawTermStrip(Objs[i]);
      S.SetRail(RailOfId(Objs, S.RailId));
      S.ClampOffset;
      S.Fit;
    end;
end;

function StripRailIn(Strip: TDrawTermStrip; List: TList): Boolean;
var
  i: Integer;
begin
  Result := False;
  if Strip.RailId <> 0 then
    for i := 0 to List.Count - 1 do
      if (TObject(List[i]) is TDrawDinRail) and (TDrawDinRail(List[i]).Id = Strip.RailId) then
        Result := True;
end;

{ ============================================================================ TDrawTermStrip }

constructor TDrawTermStrip.Create(AOpts: TDocOptionsBase);
begin
  inherited Create(AOpts);
  FFootprints := TList.Create;
end;

destructor TDrawTermStrip.Destroy;
var
  i: Integer;
begin
  for i := 0 to FFootprints.Count - 1 do
    TTermFootprint(FFootprints[i]).Free;
  FFootprints.Free;
  inherited Destroy;
end;

procedure TDrawTermStrip.SetFootprint(const AUID, ADrawing: String);
var
  F: TTermFootprint;
begin
  F := FootprintOf(AUID);
  if F = nil then
  begin
    F := TTermFootprint.Create;
    F.UID := AUID;
    FFootprints.Add(F);
  end;
  if F.Drawing <> ADrawing then
  begin
    F.Drawing := ADrawing;
    FreeAndNil(F.Objs);
    FreeAndNil(F.TurnedObjs);
  end;
end;

function TDrawTermStrip.FootprintOf(const AUID: String): TTermFootprint;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FFootprints.Count - 1 do
    if TTermFootprint(FFootprints[i]).UID = AUID then
      Result := TTermFootprint(FFootprints[i]);
end;

function TDrawTermStrip.FootprintCount: Integer;
begin
  Result := FFootprints.Count;
end;

function TDrawTermStrip.Footprint(Index: Integer): TTermFootprint;
begin
  Result := TTermFootprint(FFootprints[Index]);
end;

function TDrawTermStrip.LengthMm: Double;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(Items) do
    Result := Result + Items[i].AlongMm;
end;

function TDrawTermStrip.WidthMm: Double;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(Items) do
    if Items[i].Kind = TB_BLOCK then
      Result := Max(Result, Items[i].AcrossMm);
  if Result <= 0 then
    Result := 35;      // (spaces only: as wide as a rail)
end;

function TDrawTermStrip.RailLengthMm: Double;
begin
  Result := Hypot(RailB.x - RailA.x, RailB.y - RailA.y) / FOpts.LayoutUnits(1);
end;

function TDrawTermStrip.RailVertical: Boolean;
begin
  Result := Abs(RailB.y - RailA.y) > Abs(RailB.x - RailA.x);
end;

function TDrawTermStrip.ToSheet(Along, Across: Double): TDPoint;
var
  L, Ux, Uy: Double;
begin
  L := Hypot(RailB.x - RailA.x, RailB.y - RailA.y);
  if L > 0 then
  begin
    Ux := (RailB.x - RailA.x) / L;
    Uy := (RailB.y - RailA.y) / L;
  end
  else
  begin
    Ux := 0;
    Uy := 1;
  end;
  Result := DPoint(RailA.x + FOpts.LayoutUnits(Along) * Ux - FOpts.LayoutUnits(Across) * Uy,
    RailA.y + FOpts.LayoutUnits(Along) * Uy + FOpts.LayoutUnits(Across) * Ux);
end;

function TDrawTermStrip.ItemRect(Index: Integer): TDRect;
var
  i: Integer;
  A0, W: Double;
  P, Q: TDPoint;
begin
  A0 := OffsetMm;
  for i := 0 to Index - 1 do
    A0 := A0 + Items[i].AlongMm;
  if Items[Index].Kind = TB_BLOCK then
    W := Items[Index].AcrossMm
  else
    W := WidthMm;
  P := ToSheet(A0, -W / 2);
  Q := ToSheet(A0 + Items[Index].AlongMm, W / 2);
  Result := DRect(Min(P.x, Q.x), Min(P.y, Q.y), Max(P.x, Q.x), Max(P.y, Q.y));
end;

function TDrawTermStrip.BodyRect: TDRect;
var
  P, Q: TDPoint;
begin
  P := ToSheet(OffsetMm, -WidthMm / 2);
  Q := ToSheet(OffsetMm + LengthMm, WidthMm / 2);
  Result := DRect(Min(P.x, Q.x), Min(P.y, Q.y), Max(P.x, Q.x), Max(P.y, Q.y));
end;

procedure TDrawTermStrip.SetRail(ARail: TDrawDinRail);
begin
  RailOK := ARail <> nil;
  if RailOK then
  begin
    RailA := ARail.PointA;
    RailB := ARail.PointB;
  end;
end;

{ the strip stays on its rail: from 0 to the rail's length less its own (0 when it is longer than the rail) }
procedure TDrawTermStrip.ClampOffset;
begin
  if RailOK then
    OffsetMm := Max(0, Min(OffsetMm, RailLengthMm - LengthMm));
end;

procedure TDrawTermStrip.Fit;
var
  B: TDRect;
begin
  B := BodyRect;
  PointA := DPoint(B.Left, B.Top);
  PointB := DPoint(B.Right, B.Bottom);
end;

function TDrawTermStrip.GetType: TObjType;
begin
  Result := xTermStrip;
end;

{ ===========================================================================
  TDrawTermStrip.Shift  (procedure)
  Parameters:
    const R: TDPoint - the move asked for (design units)
  Notes:
    Only the part of the move along the rail counts, and the strip stops at the rail's ends (ClampOffset). A strip whose rail is gone moves freely.
  =========================================================================== }
procedure TDrawTermStrip.Shift(const R: TDPoint);
var
  L: Double;
begin
  L := Hypot(RailB.x - RailA.x, RailB.y - RailA.y);
  if (L > 0) and (FOpts.LayoutUnits(1) > 0) then
  begin
    if RailOK then
    begin
      OffsetMm := OffsetMm + (R.x * (RailB.x - RailA.x) + R.y * (RailB.y - RailA.y)) / L / FOpts.LayoutUnits(1);
      ClampOffset;
    end
    else
    begin
      RailA := PointAdd(RailA, R);
      RailB := PointAdd(RailB, R);
    end;
    Fit;
  end
  else
    inherited Shift(R);
end;

{ a strip is not turned or mirrored on its own: it lies on its rail (it turns with the rail) }
procedure TDrawTermStrip.RotateAbout(const P: TDPoint; Dir: Integer);
begin
  { (nothing: see the notes) }
end;

{ ===========================================================================
  TDrawTermStrip.SaveXML / LoadXML  (procedures)
  Notes:
    <TBSTRIP rail=<id> off=<mm> ra= rb=> then an FP per footprint (<FP uid=> with its drawing uuencoded) and an ITEM per item
    (<ITEM kind=block uid= mpn= desc= along= across=/> or <ITEM kind=space along=/>).
  =========================================================================== }
procedure TDrawTermStrip.SaveXML(W: TXMLWriter);
var
  i: Integer;
  F: TTermFootprint;
begin
  BeginTag(W, 'TBSTRIP');
  W.AddAttribute('rail', RailId);
  W.AddAttribute('off', System.Round(OffsetMm * 1000) / 1000);
  W.AddAttribute('ra', RailA);
  W.AddAttribute('rb', RailB);
  for i := 0 to FFootprints.Count - 1 do
  begin
    F := TTermFootprint(FFootprints[i]);
    if F.Drawing <> '' then
    begin
      W.AddTag('FP');
      W.AddAttribute('uid', F.UID);
      W.AddChildDataUUEncode(@F.Drawing[1], Length(F.Drawing));
      W.CloseTag;
    end;
  end;
  for i := 0 to High(Items) do
  begin
    W.AddTag('ITEM');
    if Items[i].Kind = TB_SPACE then
      W.AddAttribute('kind', 'space')
    else
    begin
      W.AddAttribute('kind', 'block');
      W.AddAttribute('uid', Items[i].UID);
      W.AddAttribute('mpn', Items[i].MPN);
      if Items[i].BaseUID <> '' then
      begin
        W.AddAttribute('base', Items[i].BaseUID);
        W.AddAttribute('basempn', Items[i].BaseMPN);
      end;
      if Items[i].Desc <> '' then
        W.AddAttribute('desc', Items[i].Desc);
      W.AddAttribute('across', Items[i].AcrossMm);
    end;
    W.AddAttribute('along', Items[i].AlongMm);
    W.CloseTag;
  end;
  W.CloseTag;
end;

procedure TDrawTermStrip.LoadXML(R: TXMLReader);
var
  Name, S, U, Dr: String;
  Blob: TBytes;
  It: TTermItem;
begin
  R.GetAttribute('rail', RailId);
  R.GetAttribute('off', OffsetMm);
  R.GetAttribute('ra', RailA);
  R.GetAttribute('rb', RailB);
  SetLength(Items, 0);
  R.IntoTag;
  while R.NextTag(Name) do
    if Name = 'FP' then
    begin
      U := '';
      R.GetAttribute('uid', U);
      R.IntoTag;
      while R.NextTag(Name) do
        if Name = 'UUENCODE' then
        begin
          R.GetChildDataUUDecode(Blob);
          SetLength(Dr, Length(Blob));
          if Length(Blob) > 0 then
            Move(Blob[0], Dr[1], Length(Blob));
          SetFootprint(U, Dr);
        end;
      R.OutOfTag;
    end
    else if Name = 'ITEM' then
    begin
      It := Default(TTermItem);
      S := 'block';
      R.GetAttribute('kind', S);
      if S = 'space' then
        It.Kind := TB_SPACE
      else
        It.Kind := TB_BLOCK;
      R.GetAttribute('uid', It.UID);
      R.GetAttribute('mpn', It.MPN);
      R.GetAttribute('base', It.BaseUID);
      R.GetAttribute('basempn', It.BaseMPN);
      R.GetAttribute('desc', It.Desc);
      R.GetAttribute('along', It.AlongMm);
      R.GetAttribute('across', It.AcrossMm);
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := It;
    end;
  R.OutOfTag;
  RailOK := True;      // (until SyncTermStrips looks for the rail; so a strip read keeps its offset)
  Fit;
end;

function TDrawTermStrip.Clone: TDrawingObject;
var
  O: TDrawTermStrip;
  i: Integer;
begin
  O := TDrawTermStrip.Create(FOpts);
  O.PointA := PointA;
  O.PointB := PointB;
  O.RailId := RailId;
  O.OffsetMm := OffsetMm;
  O.RailA := RailA;
  O.RailB := RailB;
  O.RailOK := RailOK;
  O.Items := Copy(Items);
  for i := 0 to FFootprints.Count - 1 do
    O.SetFootprint(Footprint(i).UID, Footprint(i).Drawing);
  Result := O;
end;

function TDrawTermStrip.DistanceFromPoint(const P: TDPoint): Double;
var
  B: TDRect;
  Dx, Dy: Double;
begin
  B := BodyRect;
  Dx := Max(Max(B.Left - P.x, 0), P.x - B.Right);
  Dy := Max(Max(B.Top - P.y, 0), P.y - B.Bottom);
  Result := Min(100.0, Hypot(Dx, Dy));
end;

function TDrawTermStrip.IsInside(Left, Right, Top, Bottom: Double): Boolean;
var
  B: TDRect;
begin
  B := BodyRect;
  if (Left = Right) and (Top = Bottom) then
    Result := DistanceFromPoint(DPoint(Left, Top)) < 3 / FOpts.ZoomFactor
  else
    Result := not ((B.Right < Left) or (B.Left > Right) or (B.Bottom < Top) or (B.Top > Bottom));
end;

function MakeTermStrip(Opts: TDocOptionsBase): TDrawingObject;
begin
  Result := TDrawTermStrip.Create(Opts);
end;

initialization
  RegisterObjectTag('TBSTRIP', @MakeTermStrip);

end.
