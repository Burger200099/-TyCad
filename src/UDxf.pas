// SPDX-License-Identifier: LGPL-2.1-or-later
{ DXF reader for footprints (B9a): reads the ASCII DXF a manufacturer or a CAD program writes and turns the front view of a part into a TinyCAD drawing (the symbol XML the library files
  use), so a footprint is drawn, kept and previewed like a symbol.

  DXF (Drawing Exchange Format) is documented by Autodesk and is plain text: pairs of lines, a group code and a value. What is read:
    LINE, LWPOLYLINE (closed flag, bulges = arcs), POLYLINE with VERTEX / SEQEND (2D, bulges), CIRCLE, ARC, TEXT, MTEXT (the text, the formatting codes dropped),
    INSERT of BLOCKs (nested, scaled, turned, flipped), SPLINE (the control polygon; an approximation, counted as such) and ELLIPSE (flattened).
  Everything else (dimensions, hatches, 3D solids, images, ...) is left out and counted, so the dialog can say what was skipped. Binary DXF is refused (save as ASCII DXF).
  The units are read from $INSUNITS; a file without them is taken to be millimetres (the caller can say otherwise).

  DWG (Autodesk's own format) is not read: it is not an open format. Convert it to DXF first (for example with the ODA File Converter or LibreDWG's dwg2dxf).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UDxf;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, StrUtils, Contnrs;

type
  TDxfKind = (dkLine, dkPoly, dkCircle, dkArc, dkText);

  TDxfPoint = record
    X, Y, Bulge: Double;      // Bulge = tan(a quarter of the angle of the arc to the next vertex); 0 for a straight side
  end;
  TDxfPointArray = array of TDxfPoint;

  TDxfEntity = record
    Kind: TDxfKind;
    Layer: String;
    P: TDxfPointArray;        // line: 2 points; polyline: the vertices; circle, arc, text: P[0] is the centre / the text's position
    Closed: Boolean;          // polyline: the last vertex joins the first
    R, A0, A1: Double;        // circle / arc: radius; arc: start and end angle in degrees (counter-clockwise from A0 to A1)
    Text: String;             // text
    Height, Rotation: Double; // text: height and angle (degrees)
  end;

  { what the symbol XML is made from }
  TDxfImportOptions = record
    Layers: String;           // the layers to take, separated by commas; '' = all
    MmPerUnit: Double;        // 0 = as the file says (millimetres when it says nothing)
    FlipY: Boolean;           // DXF's Y goes up, the drawing's goes down: True for a picture the right way up
  end;

  TDxfDrawing = class
  private
    FEnt: array of TDxfEntity;
    FCount: Integer;
    FBlocks: TObjectList;        // TDxfBlock
    FEntities: TObject;          // the ENTITIES section (a TDxfBlock)
    FInsUnits: Integer;
    FUnitsKnown: Boolean;
    FLayers: TStringList;
    FSkipped: TStringList;       // 'TYPE=count'
    FApprox: Integer;            // splines and ellipses that were approximated
    procedure Add(const E: TDxfEntity);
    procedure NoteSkipped(const AType: String);
    procedure Expand(Blk: TObject; const T: array of Double; Depth: Integer);
    procedure ParseText(const S: String);
    function FindBlock(const AName: String): TObject;
    function GetEntity(Index: Integer): TDxfEntity;
  public
    constructor Create;
    destructor Destroy; override;
    { reads the text of an ASCII DXF file; raises EDxfError when it is not one }
    procedure LoadFromString(const S: String);
    procedure LoadFromFile(const FileName: String);
    property Count: Integer read FCount;
    property Entity[Index: Integer]: TDxfEntity read GetEntity; default;
    { millimetres in one drawing unit, from $INSUNITS (1 when the file does not say) }
    function MmPerUnit: Double;
    { False when the file did not say what its units are (taken to be millimetres) }
    property UnitsKnown: Boolean read FUnitsKnown;
    property Layers: TStringList read FLayers;
    { what was left out: 'SPLINE=2,HATCH=1', '' for nothing }
    function SkippedText: String;
    property Approximated: Integer read FApprox;
    function CountOf(AKind: TDxfKind): Integer;
    { the size of the drawing in millimetres, for the layers chosen; False when nothing is there }
    function Extent(const Opt: TDxfImportOptions; out MinX, MinY, MaxX, MaxY: Double): Boolean;
  end;

  EDxfError = class(Exception);

{ the drawing as the library's symbol XML in the units of the drawing view (5 per millimetre), the top left of the picture at 0, 0; WidthMm / HeightMm are its size }
function DxfToSymbolXml(Drw: TDxfDrawing; const Opt: TDxfImportOptions; out WidthMm, HeightMm: Double): String;
{ the points of an arc from A0 to A1 degrees (counter-clockwise), no more than StepDeg degrees between them }
function DxfArcPoints(CX, CY, R, A0, A1, StepDeg: Double): TDxfPointArray;
function DefaultDxfOptions: TDxfImportOptions;

implementation

type
  TDxfInsert = record
    Name, Layer: String;
    X, Y, SX, SY, Rot: Double;
  end;

  TDxfBlock = class
  public
    Name: String;
    BaseX, BaseY: Double;
    Ents: array of TDxfEntity;
    Inserts: array of TDxfInsert;
  end;

  TPair = record
    Code: Integer;
    Value: String;
  end;
  TPairArray = array of TPair;

const
  ARC_STEP_DEG = 5.0;

function DefaultDxfOptions: TDxfImportOptions;
begin
  Result.Layers := '';
  Result.MmPerUnit := 0;
  Result.FlipY := True;
end;

{ a number of the file ('.' always the decimal point) }
function Num(const S: String): Double;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if not TryStrToFloat(Trim(S), Result, FS) then
    Result := 0;
end;

function DxfArcPoints(CX, CY, R, A0, A1, StepDeg: Double): TDxfPointArray;
var
  Span, A: Double;
  N, i: Integer;
begin
  Span := A1 - A0;
  while Span <= 0 do
    Span := Span + 360;
  while Span > 360 do
    Span := Span - 360;
  if StepDeg <= 0 then
    StepDeg := ARC_STEP_DEG;
  N := Max(2, Ceil(Span / StepDeg));
  SetLength(Result, N + 1);
  for i := 0 to N do
  begin
    A := DegToRad(A0 + Span * i / N);
    Result[i].X := CX + R * Cos(A);
    Result[i].Y := CY + R * Sin(A);
    Result[i].Bulge := 0;
  end;
end;

{ the points of the arc a bulge makes from P to Q, without P itself }
procedure BulgePoints(const P, Q: TDxfPoint; var Out: TDxfPointArray; var N: Integer);
var
  Theta, Chord, Rad, Sag, Mx, My, Dx, Dy, Off, Cx, Cy, A0, A1, A: Double;
  Steps, i: Integer;
begin
  if N >= Length(Out) then
    SetLength(Out, Length(Out) * 2 + 8);
  if Abs(P.Bulge) < 1E-12 then
  begin
    Out[N] := Q;
    Out[N].Bulge := 0;
    Inc(N);
    Exit;
  end;
  Theta := 4 * ArcTan(P.Bulge);                 // the angle of the arc, negative for clockwise
  Chord := Hypot(Q.X - P.X, Q.Y - P.Y);
  if Chord < 1E-12 then
    Exit;
  Sag := Abs(P.Bulge) * Chord / 2;              // the height of the arc over its chord
  Rad := (Sqr(Chord / 2) + Sqr(Sag)) / (2 * Sag);
  Mx := (P.X + Q.X) / 2;
  My := (P.Y + Q.Y) / 2;
  Dx := (Q.X - P.X) / Chord;
  Dy := (Q.Y - P.Y) / Chord;
  { the centre is Rad - Sag from the middle of the chord, on the left of P->Q for a counter-clockwise arc and on the right for a clockwise one (past the chord when the arc is more than a half circle) }
  Off := (Rad - Sag) * Sign(P.Bulge);
  Cx := Mx - Dy * Off;
  Cy := My + Dx * Off;
  A0 := ArcTan2(P.Y - Cy, P.X - Cx);
  A1 := A0 + Theta;
  Steps := Max(2, Ceil(Abs(RadToDeg(Theta)) / ARC_STEP_DEG));
  if N + Steps >= Length(Out) then
    SetLength(Out, Length(Out) + Steps + 8);
  for i := 1 to Steps do
  begin
    A := A0 + (A1 - A0) * i / Steps;
    Out[N].X := Cx + Rad * Cos(A);
    Out[N].Y := Cy + Rad * Sin(A);
    Out[N].Bulge := 0;
    Inc(N);
  end;
  { the last point is Q itself, not a rounded copy of it }
  Out[N - 1].X := Q.X;
  Out[N - 1].Y := Q.Y;
end;

{ a polyline entity's vertices with the arcs made into short straight sides }
function FlattenPoly(const P: TDxfPointArray; Closed: Boolean): TDxfPointArray;
var
  i, N, Last: Integer;
begin
  SetLength(Result, Length(P) * 2 + 8);
  N := 0;
  if Length(P) = 0 then
  begin
    SetLength(Result, 0);
    Exit;
  end;
  Result[N] := P[0];
  Result[N].Bulge := 0;
  Inc(N);
  for i := 1 to High(P) do
    BulgePoints(P[i - 1], P[i], Result, N);
  if Closed and (Length(P) > 1) and (Abs(P[High(P)].Bulge) > 1E-12) then
  begin
    BulgePoints(P[High(P)], P[0], Result, N);
    Dec(N);                      // the last point is the first again
  end;
  Last := N;
  SetLength(Result, Last);
end;

{ ---------------------------------------------------------------- the parser }

procedure UnescapeText(var S: String);
var
  Out: String;
  i, Code: Integer;
begin
  Out := '';
  i := 1;
  while i <= Length(S) do
  begin
    if (S[i] = '\') and (i + 6 <= Length(S)) and (UpCase(S[i + 1]) = 'U') and (S[i + 2] = '+') then
    begin
      Code := StrToIntDef('$' + Copy(S, i + 3, 4), 0);
      if Code > 0 then
        Out := Out + UTF8Encode(WideString(WideChar(Code)));
      Inc(i, 7);
    end
    else if (S[i] = '%') and (i + 2 <= Length(S)) and (S[i + 1] = '%') then
    begin
      case UpCase(S[i + 2]) of
        'D': Out := Out + #$C2#$B0;      // degree
        'P': Out := Out + #$C2#$B1;      // plus-minus
        'C': Out := Out + #$C3#$98;      // diameter
      else
        Out := Out + Copy(S, i, 3);
      end;
      Inc(i, 3);
    end
    else
    begin
      Out := Out + S[i];
      Inc(i);
    end;
  end;
  S := Out;
end;

{ the text of an MTEXT without its formatting: \P is a new line, {\fArial;x} is x }
function MTextPlain(const S: String): String;
var
  i: Integer;
begin
  Result := '';
  i := 1;
  while i <= Length(S) do
  begin
    case S[i] of
      '{', '}':
        ;
      '\':
        begin
          Inc(i);
          if i > Length(S) then
            Break;
          case S[i] of
            'P', 'p', 'N':
              Result := Result + ' ';
            '\', '{', '}':
              Result := Result + S[i];
            'f', 'F', 'H', 'h', 'C', 'c', 'T', 't', 'Q', 'q', 'W', 'w', 'A', 'a', 'L', 'l', 'O', 'o', 'K', 'k':
              begin
                while (i <= Length(S)) and (S[i] <> ';') do
                  Inc(i);
              end;
            'S', 's':
              begin
                Inc(i);
                while (i <= Length(S)) and (S[i] <> ';') do
                begin
                  if S[i] in ['^', '#'] then
                    Result := Result + '/'
                  else
                    Result := Result + S[i];
                  Inc(i);
                end;
              end;
          end;
        end;
    else
      Result := Result + S[i];
    end;
    Inc(i);
  end;
  Result := Trim(Result);
end;

constructor TDxfDrawing.Create;
begin
  inherited Create;
  FBlocks := TObjectList.Create(True);
  FEntities := TDxfBlock.Create;
  FLayers := TStringList.Create;
  FSkipped := TStringList.Create;
  FInsUnits := 0;
end;

destructor TDxfDrawing.Destroy;
begin
  FBlocks.Free;
  FEntities.Free;
  FLayers.Free;
  FSkipped.Free;
  inherited Destroy;
end;

function TDxfDrawing.GetEntity(Index: Integer): TDxfEntity;
begin
  Result := FEnt[Index];
end;

function TDxfDrawing.FindBlock(const AName: String): TObject;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FBlocks.Count - 1 do
    if SameText(TDxfBlock(FBlocks[i]).Name, AName) then
      Exit(FBlocks[i]);
end;

procedure TDxfDrawing.NoteSkipped(const AType: String);
var
  k: Integer;
begin
  k := FSkipped.IndexOfName(AType);
  if k < 0 then
    FSkipped.Add(AType + '=1')
  else
    FSkipped.ValueFromIndex[k] := IntToStr(StrToIntDef(FSkipped.ValueFromIndex[k], 0) + 1);
end;

function TDxfDrawing.SkippedText: String;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FSkipped.Count - 1 do
    Result := Result + IfThen(Result <> '', ',', '') + FSkipped[i];
end;

procedure TDxfDrawing.Add(const E: TDxfEntity);
begin
  if FCount >= Length(FEnt) then
    SetLength(FEnt, Length(FEnt) * 2 + 64);
  FEnt[FCount] := E;
  Inc(FCount);
  if (E.Layer <> '') and (FLayers.IndexOf(E.Layer) < 0) then
    FLayers.Add(E.Layer);
end;

function TDxfDrawing.CountOf(AKind: TDxfKind): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to FCount - 1 do
    if FEnt[i].Kind = AKind then
      Inc(Result);
end;

function TDxfDrawing.MmPerUnit: Double;
begin
  case FInsUnits of
    1: Result := 25.4;
    2: Result := 304.8;
    3: Result := 1609344;
    4: Result := 1;
    5: Result := 10;
    6: Result := 1000;
    7: Result := 1000000;
    8: Result := 0.0000254;
    9: Result := 0.0254;
    10: Result := 914.4;
    13: Result := 0.001;
    14: Result := 100;
    15: Result := 10000;
  else
    Result := 1;
  end;
end;

procedure TDxfDrawing.LoadFromFile(const FileName: String);
var
  FS: TFileStream;
  S: String;
begin
  FS := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(S, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(S[1], FS.Size);
  finally
    FS.Free;
  end;
  LoadFromString(S);
end;

procedure TDxfDrawing.LoadFromString(const S: String);
begin
  FCount := 0;
  SetLength(FEnt, 0);
  FBlocks.Clear;
  FreeAndNil(FEntities);
  FEntities := TDxfBlock.Create;
  FLayers.Clear;
  FSkipped.Clear;
  FApprox := 0;
  FInsUnits := 0;
  FUnitsKnown := False;
  if Copy(S, 1, 22) = 'AutoCAD Binary DXF' + #13#10 + #26 then
    raise EDxfError.Create('Binary DXF is not read: save the drawing as ASCII DXF');
  if Pos('AutoCAD Binary DXF', Copy(S, 1, 40)) > 0 then
    raise EDxfError.Create('Binary DXF is not read: save the drawing as ASCII DXF');
  ParseText(S);
  Expand(FEntities, [1, 0, 0, 1, 0, 0], 0);
  if FCount = 0 then
    raise EDxfError.Create('The DXF file has nothing in it that can be used (lines, polylines, circles, arcs, text)');
end;

procedure TDxfDrawing.ParseText(const S: String);
var
  Lines: TStringList;
  Pos_: Integer;
  Section: String;
  CurBlock: TDxfBlock;
  PendingPoly: Boolean;
  Poly: TDxfEntity;

  { the next group (code, value); False at the end }
  function Next(out Code: Integer; out Value: String): Boolean;
  begin
    Result := False;
    if Pos_ + 1 >= Lines.Count then
      Exit;
    Code := StrToIntDef(Trim(Lines[Pos_]), -9999);
    Value := Trim(Lines[Pos_ + 1]);
    Inc(Pos_, 2);
    Result := True;
  end;

  { the groups of one entity: from after its '0 TYPE' up to the next 0 }
  function ReadEntity(out Pairs: TPairArray): Boolean;
  var
    N: Integer;
    C: Integer;
  begin
    SetLength(Pairs, 0);
    N := 0;
    while Pos_ + 1 < Lines.Count do
    begin
      C := StrToIntDef(Trim(Lines[Pos_]), -9999);
      if C = 0 then
        Break;
      if N >= Length(Pairs) then
        SetLength(Pairs, N * 2 + 16);
      Pairs[N].Code := C;
      Pairs[N].Value := Trim(Lines[Pos_ + 1]);
      Inc(N);
      Inc(Pos_, 2);
    end;
    SetLength(Pairs, N);
    Result := True;
  end;

  function Val(const Pairs: TPairArray; Code: Integer; const Def: Double = 0): Double;
  var
    i: Integer;
  begin
    for i := 0 to High(Pairs) do
      if Pairs[i].Code = Code then
        Exit(Num(Pairs[i].Value));
    Result := Def;
  end;

  function Str(const Pairs: TPairArray; Code: Integer): String;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to High(Pairs) do
      if Pairs[i].Code = Code then
        Exit(Pairs[i].Value);
  end;

  function Has(const Pairs: TPairArray; Code: Integer): Boolean;
  var
    i: Integer;
  begin
    Result := False;
    for i := 0 to High(Pairs) do
      if Pairs[i].Code = Code then
        Exit(True);
  end;

  procedure Put(const E: TDxfEntity);
  var
    N: Integer;
  begin
    if CurBlock <> nil then
    begin
      N := Length(CurBlock.Ents);
      SetLength(CurBlock.Ents, N + 1);
      CurBlock.Ents[N] := E;
    end;
  end;

  function NewEnt(AKind: TDxfKind; const Pairs: TPairArray): TDxfEntity;
  begin
    Result := Default(TDxfEntity);
    Result.Kind := AKind;
    Result.Layer := Str(Pairs, 8);
  end;

  { the points listed in the groups: every 10 starts one, 20 gives its Y, 42 its bulge }
  function Vertices(const Pairs: TPairArray): TDxfPointArray;
  var
    i, N: Integer;
  begin
    SetLength(Result, 0);
    N := 0;
    for i := 0 to High(Pairs) do
      case Pairs[i].Code of
        10:
          begin
            SetLength(Result, N + 1);
            Result[N].X := Num(Pairs[i].Value);
            Result[N].Y := 0;
            Result[N].Bulge := 0;
            Inc(N);
          end;
        20: if N > 0 then Result[N - 1].Y := Num(Pairs[i].Value);
        42: if N > 0 then Result[N - 1].Bulge := Num(Pairs[i].Value);
      end;
  end;

  procedure OneEntity(const AType: String; const Pairs: TPairArray);
  var
    E: TDxfEntity;
    Ins: TDxfInsert;
    N, i: Integer;
    Pts: TDxfPointArray;
    Ax, Ay, Bx, By_, Rat, T0, T1, Ang: Double;
    Fl: Integer;
  begin
    if SameText(AType, 'LINE') then
    begin
      E := NewEnt(dkLine, Pairs);
      SetLength(E.P, 2);
      E.P[0].X := Val(Pairs, 10); E.P[0].Y := Val(Pairs, 20);
      E.P[1].X := Val(Pairs, 11); E.P[1].Y := Val(Pairs, 21);
      Put(E);
    end
    else if SameText(AType, 'LWPOLYLINE') then
    begin
      E := NewEnt(dkPoly, Pairs);
      E.P := Vertices(Pairs);
      E.Closed := (Trunc(Val(Pairs, 70)) and 1) <> 0;
      if Length(E.P) >= 2 then
        Put(E);
    end
    else if SameText(AType, 'POLYLINE') then
    begin
      Poly := NewEnt(dkPoly, Pairs);
      Fl := Trunc(Val(Pairs, 70));
      Poly.Closed := (Fl and 1) <> 0;
      PendingPoly := True;
      if (Fl and (8 or 16 or 64)) <> 0 then      // 3D polyline, polygon mesh, polyface mesh: not a flat outline
      begin
        PendingPoly := False;
        NoteSkipped('POLYLINE3D');
        { its VERTEX entities are read and dropped below }
        Poly := Default(TDxfEntity);
        Poly.Kind := dkPoly;
        PendingPoly := True;
        Poly.Text := '#skip';
      end;
    end
    else if SameText(AType, 'VERTEX') then
    begin
      if PendingPoly and (Poly.Text <> '#skip') and ((Trunc(Val(Pairs, 70)) and 16) = 0) then
      begin
        N := Length(Poly.P);
        SetLength(Poly.P, N + 1);
        Poly.P[N].X := Val(Pairs, 10); Poly.P[N].Y := Val(Pairs, 20); Poly.P[N].Bulge := Val(Pairs, 42);
      end;
    end
    else if SameText(AType, 'SEQEND') then
    begin
      if PendingPoly and (Poly.Text <> '#skip') and (Length(Poly.P) >= 2) then
        Put(Poly);
      PendingPoly := False;
    end
    else if SameText(AType, 'CIRCLE') then
    begin
      E := NewEnt(dkCircle, Pairs);
      SetLength(E.P, 1);
      E.P[0].X := Val(Pairs, 10); E.P[0].Y := Val(Pairs, 20);
      E.R := Val(Pairs, 40);
      if E.R > 0 then
        Put(E);
    end
    else if SameText(AType, 'ARC') then
    begin
      E := NewEnt(dkArc, Pairs);
      SetLength(E.P, 1);
      E.P[0].X := Val(Pairs, 10); E.P[0].Y := Val(Pairs, 20);
      E.R := Val(Pairs, 40); E.A0 := Val(Pairs, 50); E.A1 := Val(Pairs, 51);
      if E.R > 0 then
        Put(E);
    end
    else if SameText(AType, 'ELLIPSE') then
    begin
      { centre 10/20, major axis end point (relative) 11/21, ratio 40, start / end parameter 41 / 42 (radians) }
      E := NewEnt(dkPoly, Pairs);
      Ax := Val(Pairs, 11); Ay := Val(Pairs, 21);
      Rat := Val(Pairs, 40, 1);
      T0 := Val(Pairs, 41, 0); T1 := Val(Pairs, 42, 2 * Pi);
      if T1 <= T0 then
        T1 := T1 + 2 * Pi;
      Bx := -Ay * Rat; By_ := Ax * Rat;
      N := Max(12, Ceil(RadToDeg(T1 - T0) / ARC_STEP_DEG));
      SetLength(E.P, N + 1);
      for i := 0 to N do
      begin
        Ang := T0 + (T1 - T0) * i / N;
        E.P[i].X := Val(Pairs, 10) + Ax * Cos(Ang) + Bx * Sin(Ang);
        E.P[i].Y := Val(Pairs, 20) + Ay * Cos(Ang) + By_ * Sin(Ang);
        E.P[i].Bulge := 0;
      end;
      E.Closed := Abs((T1 - T0) - 2 * Pi) < 1E-6;
      if E.Closed then
        SetLength(E.P, N);
      Inc(FApprox);
      Put(E);
    end
    else if SameText(AType, 'SPLINE') then
    begin
      { the control polygon: a fair picture of a gentle curve, not exact }
      E := NewEnt(dkPoly, Pairs);
      Pts := Vertices(Pairs);
      E.P := Pts;
      E.Closed := (Trunc(Val(Pairs, 70)) and 1) <> 0;
      if Length(E.P) >= 2 then
      begin
        Inc(FApprox);
        Put(E);
      end;
    end
    else if SameText(AType, 'TEXT') or SameText(AType, 'MTEXT') then
    begin
      E := NewEnt(dkText, Pairs);
      SetLength(E.P, 1);
      E.P[0].X := Val(Pairs, 10); E.P[0].Y := Val(Pairs, 20);
      E.Height := Val(Pairs, 40, 2.5);
      E.Rotation := Val(Pairs, 50);
      if SameText(AType, 'MTEXT') then
      begin
        { the text may come in pieces: 3 groups then 1 }
        E.Text := '';
        for i := 0 to High(Pairs) do
          if Pairs[i].Code = 3 then
            E.Text := E.Text + Pairs[i].Value;
        E.Text := MTextPlain(E.Text + Str(Pairs, 1));
      end
      else
        E.Text := Str(Pairs, 1);
      UnescapeText(E.Text);
      if E.Text <> '' then
        Put(E);
    end
    else if SameText(AType, 'INSERT') then
    begin
      Ins.Name := Str(Pairs, 2);
      Ins.Layer := Str(Pairs, 8);
      Ins.X := Val(Pairs, 10); Ins.Y := Val(Pairs, 20);
      Ins.SX := Val(Pairs, 41, 1); Ins.SY := Val(Pairs, 42, 1);
      if Ins.SX = 0 then Ins.SX := 1;
      if Ins.SY = 0 then Ins.SY := 1;
      Ins.Rot := Val(Pairs, 50);
      if CurBlock <> nil then
      begin
        N := Length(CurBlock.Inserts);
        SetLength(CurBlock.Inserts, N + 1);
        CurBlock.Inserts[N] := Ins;
      end;
    end
    else if SameText(AType, 'ATTRIB') or SameText(AType, 'ATTDEF') then
      // attribute texts of blocks: not part of the outline
    else
      NoteSkipped(UpperCase(AType));
  end;

var
  Code: Integer;
  Value, EType, Header: String;
  Pairs: TPairArray;
  Blk: TDxfBlock;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := S;
    Pos_ := 0;
    Section := '';
    CurBlock := nil;
    PendingPoly := False;
    Header := '';
    if Lines.Count < 4 then
      raise EDxfError.Create('This is not a DXF file');
    while Next(Code, Value) do
    begin
      if Code <> 0 then
        Continue;
      EType := Value;
      if SameText(EType, 'EOF') then
        Break;
      if SameText(EType, 'SECTION') then
      begin
        Next(Code, Value);
        Section := UpperCase(Value);
        Continue;
      end;
      if SameText(EType, 'ENDSEC') then
      begin
        Section := '';
        CurBlock := nil;
        Continue;
      end;
      ReadEntity(Pairs);
      if Section = 'HEADER' then
        Continue;                // (the header's groups are read below)
      if Section = 'BLOCKS' then
      begin
        if SameText(EType, 'BLOCK') then
        begin
          Blk := TDxfBlock.Create;
          Blk.Name := Str(Pairs, 2);
          Blk.BaseX := Val(Pairs, 10); Blk.BaseY := Val(Pairs, 20);
          FBlocks.Add(Blk);
          CurBlock := Blk;
          Continue;
        end;
        if SameText(EType, 'ENDBLK') then
        begin
          CurBlock := nil;
          Continue;
        end;
        if CurBlock <> nil then
          OneEntity(EType, Pairs);
        Continue;
      end;
      if Section = 'ENTITIES' then
      begin
        CurBlock := TDxfBlock(FEntities);
        OneEntity(EType, Pairs);
        Continue;
      end;
    end;
    { $INSUNITS: a second pass over the header only (its groups are a 9 and the value, not entities) }
    Pos_ := 0;
    while Next(Code, Value) do
      if (Code = 9) and SameText(Value, '$INSUNITS') then
      begin
        if Next(Code, Value) and (Code = 70) then
        begin
          FInsUnits := StrToIntDef(Value, 0);
          FUnitsKnown := FInsUnits <> 0;
        end;
        Break;
      end
      else if (Code = 0) and SameText(Value, 'ENDSEC') then
        Break;
  finally
    Lines.Free;
  end;
end;

{ the entities of a block (or of the drawing) into the list, through the transformation T = a, b, c, d, tx, ty: x' = a x + c y + tx, y' = b x + d y + ty }
procedure TDxfDrawing.Expand(Blk: TObject; const T: array of Double; Depth: Integer);
var
  B: TDxfBlock;
  i, k: Integer;
  E: TDxfEntity;
  S, Th: Double;
  Similar: Boolean;
  Ins: TDxfInsert;
  Sub: TObject;
  Tn: array[0..5] of Double;
  Cs, Sn, A1, B1, C1, D1, X1, Y1: Double;

  procedure Apply(var X, Y: Double);
  var
    Nx: Double;
  begin
    Nx := T[0] * X + T[2] * Y + T[4];
    Y := T[1] * X + T[3] * Y + T[5];
    X := Nx;
  end;

begin
  B := TDxfBlock(Blk);
  if Depth > 8 then
    Exit;
  Th := ArcTan2(T[1], T[0]);
  S := Hypot(T[0], T[1]);
  Similar := (Abs(T[0] - T[3]) < 1E-9 * Max(1, S)) and (Abs(T[1] + T[2]) < 1E-9 * Max(1, S)) and (S > 0);
  for i := 0 to High(B.Ents) do
  begin
    E := B.Ents[i];
    E.P := Copy(E.P);           // (the block's own points are kept as they are: each INSERT works on a copy)
    case E.Kind of
      dkCircle, dkArc:
        if Similar then
        begin
          Apply(E.P[0].X, E.P[0].Y);
          E.R := E.R * S;
          if E.Kind = dkArc then
          begin
            E.A0 := E.A0 + RadToDeg(Th);
            E.A1 := E.A1 + RadToDeg(Th);
          end;
        end
        else
        begin
          { turned into a polyline of short sides (a mirrored or stretched block) }
          if E.Kind = dkCircle then
            E.P := DxfArcPoints(E.P[0].X, E.P[0].Y, E.R, 0, 360, ARC_STEP_DEG)
          else
            E.P := DxfArcPoints(E.P[0].X, E.P[0].Y, E.R, E.A0, E.A1, ARC_STEP_DEG);
          E.Closed := E.Kind = dkCircle;
          if E.Closed then
            SetLength(E.P, Length(E.P) - 1);
          E.Kind := dkPoly;
          for k := 0 to High(E.P) do
            Apply(E.P[k].X, E.P[k].Y);
        end;
      dkText:
        begin
          Apply(E.P[0].X, E.P[0].Y);
          E.Height := E.Height * S;
          E.Rotation := E.Rotation + RadToDeg(Th);
        end;
      dkPoly:
        begin
          { a mirrored block turns the arcs of a polyline over: the bulges change sign }
          if T[0] * T[3] - T[1] * T[2] < 0 then
            for k := 0 to High(E.P) do
              E.P[k].Bulge := -E.P[k].Bulge;
          for k := 0 to High(E.P) do
            Apply(E.P[k].X, E.P[k].Y);
        end;
    else
      for k := 0 to High(E.P) do
        Apply(E.P[k].X, E.P[k].Y);
    end;
    Add(E);
  end;
  for i := 0 to High(B.Inserts) do
  begin
    Ins := B.Inserts[i];
    Sub := FindBlock(Ins.Name);
    if Sub = nil then
    begin
      NoteSkipped('INSERT:' + StringReplace(Ins.Name, ' ', '_', [rfReplaceAll]));
      Continue;
    end;
    { T_total = T * (translate(ins) * rotate(rot) * scale(sx, sy) * translate(-base)) }
    Cs := Cos(DegToRad(Ins.Rot));
    Sn := Sin(DegToRad(Ins.Rot));
    begin
      A1 := Cs * Ins.SX; B1 := Sn * Ins.SX;
      C1 := -Sn * Ins.SY; D1 := Cs * Ins.SY;
      X1 := Ins.X - (A1 * TDxfBlock(Sub).BaseX + C1 * TDxfBlock(Sub).BaseY);
      Y1 := Ins.Y - (B1 * TDxfBlock(Sub).BaseX + D1 * TDxfBlock(Sub).BaseY);
      Tn[0] := T[0] * A1 + T[2] * B1;
      Tn[1] := T[1] * A1 + T[3] * B1;
      Tn[2] := T[0] * C1 + T[2] * D1;
      Tn[3] := T[1] * C1 + T[3] * D1;
      Tn[4] := T[0] * X1 + T[2] * Y1 + T[4];
      Tn[5] := T[1] * X1 + T[3] * Y1 + T[5];
    end;
    Expand(Sub, Tn, Depth + 1);
  end;
end;

{ ---------------------------------------------------------------- the extent and the XML }

function LayerWanted(const Opt: TDxfImportOptions; const ALayer: String): Boolean;
var
  L: TStringList;
begin
  if Trim(Opt.Layers) = '' then
    Exit(True);
  L := TStringList.Create;
  try
    L.Delimiter := ',';
    L.StrictDelimiter := True;
    L.DelimitedText := Opt.Layers;
    Result := L.IndexOf(ALayer) >= 0;
    if not Result then
      Result := L.IndexOf(Trim(ALayer)) >= 0;
  finally
    L.Free;
  end;
end;

{ every point of an entity that sets its extent (arcs and circles: the points along them) }
function EntityPoints(const E: TDxfEntity): TDxfPointArray;
begin
  case E.Kind of
    dkCircle: Result := DxfArcPoints(E.P[0].X, E.P[0].Y, E.R, 0, 360, 15);
    dkArc: Result := DxfArcPoints(E.P[0].X, E.P[0].Y, E.R, E.A0, E.A1, 3);
    dkPoly: Result := FlattenPoly(E.P, E.Closed);
  else
    Result := E.P;
  end;
end;

function TDxfDrawing.Extent(const Opt: TDxfImportOptions; out MinX, MinY, MaxX, MaxY: Double): Boolean;
var
  i, k: Integer;
  Pts: TDxfPointArray;
begin
  Result := False;
  MinX := 0; MinY := 0; MaxX := 0; MaxY := 0;
  for i := 0 to FCount - 1 do
  begin
    if not LayerWanted(Opt, FEnt[i].Layer) then
      Continue;
    Pts := EntityPoints(FEnt[i]);
    for k := 0 to High(Pts) do
      if not Result then
      begin
        MinX := Pts[k].X; MaxX := Pts[k].X; MinY := Pts[k].Y; MaxY := Pts[k].Y;
        Result := True;
      end
      else
      begin
        MinX := Min(MinX, Pts[k].X); MaxX := Max(MaxX, Pts[k].X);
        MinY := Min(MinY, Pts[k].Y); MaxY := Max(MaxY, Pts[k].Y);
      end;
  end;
end;

function DxfToSymbolXml(Drw: TDxfDrawing; const Opt: TDxfImportOptions; out WidthMm, HeightMm: Double): String;
const
  UNITS_PER_MM = 5.0;
var
  MinX, MinY, MaxX, MaxY, Mm, Sc: Double;
  Body, Fonts: String;
  FontHeights: TStringList;
  i, k, F: Integer;
  E: TDxfEntity;
  Pts: TDxfPointArray;
  FS: TFormatSettings;

  function N(V: Double): String;
  begin
    Result := FormatFloat('0.####', V, FS);
  end;
  function PX(X: Double): Double;
  begin
    Result := (X - MinX) * Sc;
  end;
  function PY(Y: Double): Double;
  begin
    if Opt.FlipY then
      Result := (MaxY - Y) * Sc
    else
      Result := (Y - MinY) * Sc;
  end;
  function Pair(X, Y: Double): String;
  begin
    Result := N(PX(X)) + ',' + N(PY(Y));
  end;

begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := '';
  WidthMm := 0;
  HeightMm := 0;
  if not Drw.Extent(Opt, MinX, MinY, MaxX, MaxY) then
    Exit;
  if Opt.MmPerUnit > 0 then
    Mm := Opt.MmPerUnit
  else
    Mm := Drw.MmPerUnit;
  Sc := Mm * UNITS_PER_MM;
  WidthMm := (MaxX - MinX) * Mm;
  HeightMm := (MaxY - MinY) * Mm;
  Body := '';
  FontHeights := TStringList.Create;
  try
    for i := 0 to Drw.Count - 1 do
    begin
      E := Drw[i];
      if not LayerWanted(Opt, E.Layer) then
        Continue;
      case E.Kind of
        dkLine:
          Body := Body + '  <LINE a=''' + Pair(E.P[0].X, E.P[0].Y) + ''' b=''' + Pair(E.P[1].X, E.P[1].Y) + ''' style=''2'' />' + #10;
        dkCircle:
          Body := Body + '  <ELLIPSE a=''' + Pair(E.P[0].X - E.R, E.P[0].Y + IfThen(Opt.FlipY, E.R, -E.R)) + ''' b=''' +
            Pair(E.P[0].X + E.R, E.P[0].Y + IfThen(Opt.FlipY, -E.R, E.R)) + ''' style=''2'' fill=''0'' />' + #10;
        dkArc, dkPoly:
          begin
            Pts := EntityPoints(E);
            if E.Kind = dkArc then
              Pts := DxfArcPoints(E.P[0].X, E.P[0].Y, E.R, E.A0, E.A1, ARC_STEP_DEG);
            if Length(Pts) < 2 then
              Continue;
            Body := Body + '  <POLYGON pos=''' + Pair(Pts[0].X, Pts[0].Y) + ''' style=''2'' fill=''0'' polygon=''' + IfThen(E.Closed, '1', '0') + '''>' + #10;
            for k := 0 to High(Pts) do
              Body := Body + '    <POINT pos=''' + N(PX(Pts[k].X) - PX(Pts[0].X)) + ',' + N(PY(Pts[k].Y) - PY(Pts[0].Y)) + ''' arc=''0'' />' + #10;
            Body := Body + '  </POLYGON>' + #10;
          end;
        dkText:
          begin
            F := Max(4, Round(E.Height * Sc * 1.4));           // the font's height in drawing units (the DXF height is the capital letters')
            if FontHeights.IndexOf(IntToStr(F)) < 0 then
              FontHeights.Add(IntToStr(F));
            Body := Body + '  <TEXT pos=''' + Pair(E.P[0].X, E.P[0].Y) + ''' direction=''' + IntToStr(IfThen(Abs(Frac(E.Rotation / 360)) > 0.4, 1, 3)) + ''' font=''' +
              IntToStr(10 + FontHeights.IndexOf(IntToStr(F))) + ''' color=''000000''>' + StringReplace(StringReplace(StringReplace(E.Text, '&', '&amp;', [rfReplaceAll]), '<', '&lt;', [rfReplaceAll]), '>', '&gt;', [rfReplaceAll]) + '</TEXT>' + #10;
          end;
      end;
    end;
    Fonts := '';
    for i := 0 to FontHeights.Count - 1 do
      Fonts := Fonts + '  <FONT id=''' + IntToStr(10 + i) + '''><HEIGHT>-' + FontHeights[i] + '</HEIGHT><WIDTH>0</WIDTH><WEIGHT>400</WEIGHT><ITALIC>0</ITALIC><UNDERLINE>0</UNDERLINE><STRIKEOUT>0</STRIKEOUT><CHARSET>0</CHARSET><FACENAME>Arial</FACENAME></FONT>' + #10;
  finally
    FontHeights.Free;
  end;
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + #10 + '<TinyCAD>' + #10 +
    '  <FONT id=''1''><HEIGHT>-10</HEIGHT><WIDTH>0</WIDTH><WEIGHT>400</WEIGHT><ITALIC>0</ITALIC><UNDERLINE>0</UNDERLINE><STRIKEOUT>0</STRIKEOUT><CHARSET>0</CHARSET><FACENAME>Arial</FACENAME></FONT>' + #10 +
    Fonts +
    '  <STYLE id=''2''><STYLE>0</STYLE><COLOR>000000</COLOR><THICKNESS>1</THICKNESS></STYLE>' + #10 +
    '  <FILL id=''0''><INDEX>-1</INDEX><COLOR>000000</COLOR></FILL>' + #10 + Body + '</TinyCAD>' + #10;
end;

end.
