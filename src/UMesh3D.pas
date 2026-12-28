// SPDX-License-Identifier: LGPL-2.1-or-later
{ The 3D view of a product's model (B9d2): the model read as a mesh (triangles and edges, millimetres) and drawn on a canvas without OpenGL, so it needs no
  package and works on every widget set.

    TMesh3D       the model's points, triangles and edges: STL (ASCII or binary), OBJ (v / f, faces split into triangles), WRL (UVrmlMesh: its face sets
                  with their placements) and STEP (UStepMesh: its faces cut into triangles, assemblies placed; a STEP without faces: its edges from
                  corner to corner).
    TModelView    how the mesh is looked at (turned about the vertical and the horizontal axis, zoom, pan; orthographic), drawing it shaded (the
                  triangles from the back to the front, lit from the eye) or as lines, marks (the terminals), the axes, and picking: the point of the model
                  under a pixel with the normal of the face there (for a mesh of edges only, the nearest point within 10 pixels, its normal towards the eye).

  Model axes as the file has them: X right, Y up, Z towards the eye in the front view.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UMesh3D;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, StrUtils, Types, Graphics, IntfGraphics, GraphType, FPImage;

type
  TV3 = record
    X, Y, Z: Double;
  end;
  TV3Array = array of TV3;
  TTri = record
    A, B, C: Integer;
    Colour: Integer;    // $BBGGRR of the face it is of (B9d4: STEP styles, WRL materials); -1 none (grey)
  end;
  TEdge3 = record
    A, B: Integer;
  end;

  { a placement of a part in an assembly: P' = R * P + T (R the 3 x 3 in rows, T the move) }
  TM43 = record
    R: array[0..2, 0..2] of Double;
    T: array[0..2] of Double;
  end;

  { a mark drawn on the model: a terminal with its name, and the direction it faces }
  TModelMark = record
    P, N: TV3;
    Text: String;
    Chosen: Boolean;
  end;
  TModelMarkArray = array of TModelMark;

  { the progress of reading a model: Percent 0..100; Cancel set True stops the reading (EMeshCancelled is raised) }
  TMeshProgress = procedure(Percent: Integer; var Cancel: Boolean) of object;
  { the reading was stopped by its progress handler }
  EMeshCancelled = class(Exception);

  { TMesh3D }

  TMesh3D = class
  private
    FPts: TV3Array;
    FTris: array of TTri;
    FEdges: array of TEdge3;
    FNPts, FNTris, FNEdges: Integer;   // while loading: how many of each (the arrays grow by doubling; Finish cuts them to these)
    FCornerN: TV3Array;      // B9d4: the normal at each corner of each triangle (3 a triangle): the faces round the corner that turn by less than 30 degrees
    FMin, FMax: TV3;
    FOnProgress: TMeshProgress;
    FLastPct: Integer;
    FLastTick: QWord;
    procedure MakeCornerNormals;
    procedure LoadStl(const S: String);
    procedure LoadObj(const S: String);
    procedure LoadStep(const S: String);
    procedure Finish(Factor: Double);
  public
    { the builders used by the readers of STEP and WRL (UStepMesh, UVrmlMesh): a point (the file's units), a triangle, a line (indexes of points) }
    function AddPt(X, Y, Z: Double): Integer;
    function AddPtV(const P: TV3): Integer;
    procedure AddTri(A, B, C: Integer; AColour: Integer = -1);
    { the colour of a triangle ($BBGGRR, -1 none) }
    function TriColour(i: Integer): Integer;
    { the normal at a corner (0, 1, 2) of a triangle, for smooth shading (the triangle's own when none was made) }
    function CornerNormal(i, Corner: Integer): TV3;
    procedure AddEdge(A, B: Integer);
    { reads a model file (its bytes, its kind as UModel3D.ModelFormatOf says, mm per unit of the file); False when the kind is not read or nothing was found }
    function Load(const AData, AFormat: String; AMmPerUnit: Double): Boolean;
    { how far the reading is (the readers call it; at most about ten times a second it reaches OnProgress); EMeshCancelled when it is stopped }
    procedure Report(Percent: Integer);
    procedure Clear;
    property OnProgress: TMeshProgress read FOnProgress write FOnProgress;
    function PointCount: Integer;
    function TriangleCount: Integer;
    function EdgeCount: Integer;
    function Point(i: Integer): TV3;
    { the box round the model (mm) }
    property MinP: TV3 read FMin;
    property MaxP: TV3 read FMax;
  end;

  { TModelView }

  TModelView = class
  private
    FMesh: TMesh3D;
    FYaw, FPitch: Double;       // degrees: about the vertical axis (positive turns the right side away), about the horizontal axis (positive looks from above)
    FZoom: Double;              // pixels per mm
    FPanX, FPanY: Double;       // pixels
    FCentre: TV3;               // the middle of the model's box: the point turned about
    FRect: TRect;
    FShaded: Boolean;
    FQuick: Boolean;
    function Turn(const P: TV3): TV3;
    function TurnBack(const P: TV3): TV3;
    procedure PaintShaded(C: TCanvas);
  public
    constructor Create;
    { the mesh looked at (not owned); fits it }
    procedure SetMesh(AMesh: TMesh3D);
    { the rectangle it is drawn in (pixels): Fit and the projection use it }
    procedure SetRect(const R: TRect);
    { the whole model in the rectangle (the turn is kept) }
    procedure Fit;
    { front (looking along -Z), top (from +Y), right (from +X), iso (from the front, right and above) }
    procedure SetView(const AName: String);
    procedure Rotate(DYaw, DPitch: Double);
    procedure ZoomBy(AFactor: Double; AtX, AtY: Integer);
    procedure Pan(DX, DY: Integer);
    { a point of the model (mm) on the screen; Depth larger is nearer the eye }
    function Project(const P: TV3; out Depth: Double): TPoint;
    { the point of the model under a pixel and the normal of the face there (towards the eye); False when the pixel misses the model }
    function Pick(X, Y: Integer; out P, N: TV3): Boolean;
    { the model's corner (a point of the mesh) nearest a pixel within ARadius pixels, the nearest to the eye first; False when none }
    function NearestPoint(X, Y, ARadius: Integer; out P: TV3): Boolean;
    { the direction towards the eye in model axes }
    function EyeDir: TV3;
    { draws the model, the marks and the axes into the rectangle }
    procedure Paint(C: TCanvas; const Marks: TModelMarkArray);
    property Shaded: Boolean read FShaded write FShaded;
    { J53: set while the view is dragged: a very large mesh (over 200000 triangles) is painted at half the resolution, small triangles left out }
    property Quick: Boolean read FQuick write FQuick;
    property Yaw: Double read FYaw;
    property Pitch: Double read FPitch;
    property Zoom: Double read FZoom;
  end;

function V3(X, Y, Z: Double): TV3;
function VSub(const A, B: TV3): TV3;
function VAdd(const A, B: TV3): TV3;
function VScale(const A: TV3; K: Double): TV3;
function VCross(const A, B: TV3): TV3;
function VDot(const A, B: TV3): Double;
function VUnit(const A: TV3): TV3;
function VLen(const A: TV3): Double;
{ placements: none, one after another (A then B: B * A), a point or a direction moved by one, the placement of an axis system (origin, X and Z axes) }
function MIdent: TM43;
function MThen(const A, B: TM43): TM43;
function MApply(const M: TM43; const P: TV3): TV3;
function MApplyDir(const M: TM43; const D: TV3): TV3;
function MFrame(const O, XAxis, ZAxis: TV3): TM43;
function MInverse(const M: TM43): TM43;
{ the units of a model file in mm per unit (mm, cm, m, in, ft; 1 for anything else) }
function MmPerUnitOf(const AUnits: String): Double;

implementation

uses UStepMesh, UVrmlMesh;

function V3(X, Y, Z: Double): TV3;
begin
  Result.X := X;
  Result.Y := Y;
  Result.Z := Z;
end;

function VSub(const A, B: TV3): TV3;
begin
  Result := V3(A.X - B.X, A.Y - B.Y, A.Z - B.Z);
end;

function VAdd(const A, B: TV3): TV3;
begin
  Result := V3(A.X + B.X, A.Y + B.Y, A.Z + B.Z);
end;

function VScale(const A: TV3; K: Double): TV3;
begin
  Result := V3(A.X * K, A.Y * K, A.Z * K);
end;

function VLen(const A: TV3): Double;
begin
  Result := Sqrt(A.X * A.X + A.Y * A.Y + A.Z * A.Z);
end;

{ ===========================================================================
  MIdent / MThen / MApply / MApplyDir / MFrame / MInverse  (functions)
  Notes:
    A placement is a turn (R, rows) and a move (T). MThen(A, B) is A first, then B. MFrame is the placement of an axis system: a point given in it comes out
    in the outer one (its columns are the X, Y and Z axes, its move the origin). MInverse is for a turn without stretch (the transpose).
  =========================================================================== }
function MIdent: TM43;
var
  i, k: Integer;
begin
  for i := 0 to 2 do
  begin
    for k := 0 to 2 do
      Result.R[i, k] := Ord(i = k);
    Result.T[i] := 0;
  end;
end;

function MThen(const A, B: TM43): TM43;
var
  i, k, j: Integer;
begin
  for i := 0 to 2 do
  begin
    for k := 0 to 2 do
    begin
      Result.R[i, k] := 0;
      for j := 0 to 2 do
        Result.R[i, k] := Result.R[i, k] + B.R[i, j] * A.R[j, k];
    end;
    Result.T[i] := B.T[i];
    for j := 0 to 2 do
      Result.T[i] := Result.T[i] + B.R[i, j] * A.T[j];
  end;
end;

function MApply(const M: TM43; const P: TV3): TV3;
begin
  Result.X := M.R[0, 0] * P.X + M.R[0, 1] * P.Y + M.R[0, 2] * P.Z + M.T[0];
  Result.Y := M.R[1, 0] * P.X + M.R[1, 1] * P.Y + M.R[1, 2] * P.Z + M.T[1];
  Result.Z := M.R[2, 0] * P.X + M.R[2, 1] * P.Y + M.R[2, 2] * P.Z + M.T[2];
end;

function MApplyDir(const M: TM43; const D: TV3): TV3;
begin
  Result.X := M.R[0, 0] * D.X + M.R[0, 1] * D.Y + M.R[0, 2] * D.Z;
  Result.Y := M.R[1, 0] * D.X + M.R[1, 1] * D.Y + M.R[1, 2] * D.Z;
  Result.Z := M.R[2, 0] * D.X + M.R[2, 1] * D.Y + M.R[2, 2] * D.Z;
end;

function MFrame(const O, XAxis, ZAxis: TV3): TM43;
var
  X, Y, Z: TV3;
begin
  Z := VUnit(ZAxis);
  { (X made square to Z; a missing or parallel X: any square one) }
  X := VSub(XAxis, VScale(Z, VDot(XAxis, Z)));
  if VLen(X) < 1E-9 then
  begin
    if Abs(Z.X) < 0.9 then
      X := VSub(V3(1, 0, 0), VScale(Z, Z.X))
    else
      X := VSub(V3(0, 1, 0), VScale(Z, Z.Y));
  end;
  X := VUnit(X);
  Y := VCross(Z, X);
  Result.R[0, 0] := X.X;
  Result.R[1, 0] := X.Y;
  Result.R[2, 0] := X.Z;
  Result.R[0, 1] := Y.X;
  Result.R[1, 1] := Y.Y;
  Result.R[2, 1] := Y.Z;
  Result.R[0, 2] := Z.X;
  Result.R[1, 2] := Z.Y;
  Result.R[2, 2] := Z.Z;
  Result.T[0] := O.X;
  Result.T[1] := O.Y;
  Result.T[2] := O.Z;
end;

function MInverse(const M: TM43): TM43;
var
  i, k: Integer;
begin
  for i := 0 to 2 do
    for k := 0 to 2 do
      Result.R[i, k] := M.R[k, i];
  for i := 0 to 2 do
    Result.T[i] := -(Result.R[i, 0] * M.T[0] + Result.R[i, 1] * M.T[1] + Result.R[i, 2] * M.T[2]);
end;

function VCross(const A, B: TV3): TV3;
begin
  Result := V3(A.Y * B.Z - A.Z * B.Y, A.Z * B.X - A.X * B.Z, A.X * B.Y - A.Y * B.X);
end;

function VDot(const A, B: TV3): Double;
begin
  Result := A.X * B.X + A.Y * B.Y + A.Z * B.Z;
end;

function VUnit(const A: TV3): TV3;
var
  L: Double;
begin
  L := Sqrt(VDot(A, A));
  if L > 1E-12 then
    Result := V3(A.X / L, A.Y / L, A.Z / L)
  else
    Result := V3(0, 0, 1);
end;

{ ===========================================================================
  MmPerUnitOf  (function)
  Parameters:
    const AUnits: String - mm, cm, m, in, ft (as the 3D Model page keeps them)
  Returns:
    Double - millimetres per unit (1 when not known)
  =========================================================================== }
function MmPerUnitOf(const AUnits: String): Double;
var
  U: String;
begin
  U := LowerCase(Trim(AUnits));
  if U = 'cm' then
    Result := 10
  else if U = 'm' then
    Result := 1000
  else if (U = 'in') or (U = 'inch') then
    Result := 25.4
  else if (U = 'ft') or (U = 'foot') then
    Result := 304.8
  else
    Result := 1;
end;

{ ===========================================================================
  NextNumber  (function)
  Parameters:
    const S: String; var P: Integer - the text and where to read (moved past the number)
    Last: Integer - read no further than this
    out V: Double - the number
  Returns:
    Boolean - False when no number is left before Last
  =========================================================================== }
function NextNumber(const S: String; var P: Integer; Last: Integer; out V: Double): Boolean;
var
  Start: Integer;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := False;
  V := 0;
  while (not Result) and (P <= Last) do
  begin
    if S[P] in ['0'..'9', '-', '+', '.'] then
    begin
      Start := P;
      while (P <= Last) and (S[P] in ['0'..'9', '-', '+', '.', 'e', 'E']) do
        Inc(P);
      Result := TryStrToFloat(Copy(S, Start, P - Start), V, FS);
    end
    else
      Inc(P);
  end;
end;

{ ============================================================================ TMesh3D }

procedure TMesh3D.Clear;
begin
  SetLength(FPts, 0);
  SetLength(FTris, 0);
  SetLength(FEdges, 0);
  SetLength(FCornerN, 0);
  FNPts := 0;
  FNTris := 0;
  FNEdges := 0;
  FMin := V3(0, 0, 0);
  FMax := V3(0, 0, 0);
end;

{ ===========================================================================
  TMesh3D.AddPt / AddTri / AddEdge  (function, procedures)
  Parameters:
    the point (in the file's units), or the indexes of the points of a triangle or an edge
  Returns:
    AddPt: Integer - the new point's index
  Notes:
    A triangle or an edge of a point that is not there is left out.
  =========================================================================== }
function TMesh3D.AddPt(X, Y, Z: Double): Integer;
begin
  Result := FNPts;
  if FNPts >= Length(FPts) then
    SetLength(FPts, Max(64, Length(FPts) * 2));
  FPts[FNPts] := V3(X, Y, Z);
  Inc(FNPts);
end;

function TMesh3D.AddPtV(const P: TV3): Integer;
begin
  Result := AddPt(P.X, P.Y, P.Z);
end;

procedure TMesh3D.AddTri(A, B, C: Integer; AColour: Integer);
begin
  if (A >= 0) and (B >= 0) and (C >= 0) and (A < FNPts) and (B < FNPts) and (C < FNPts) then
  begin
    if FNTris >= Length(FTris) then
      SetLength(FTris, Max(64, Length(FTris) * 2));
    FTris[FNTris].A := A;
    FTris[FNTris].B := B;
    FTris[FNTris].C := C;
    FTris[FNTris].Colour := AColour;
    Inc(FNTris);
  end;
end;

procedure TMesh3D.AddEdge(A, B: Integer);
begin
  if (A >= 0) and (B >= 0) and (A < FNPts) and (B < FNPts) and (A <> B) then
  begin
    if FNEdges >= Length(FEdges) then
      SetLength(FEdges, Max(64, Length(FEdges) * 2));
    FEdges[FNEdges].A := A;
    FEdges[FNEdges].B := B;
    Inc(FNEdges);
  end;
end;

{ ===========================================================================
  TMesh3D.MakeCornerNormals  (procedure)
  Notes:
    For each corner of each triangle: the mean of the normals of the triangles at that point that turn from this one by less than 30 degrees (a
    curved face is shaded smoothly, a sharp edge stays sharp). The normals are made to face the same way as this triangle's first. Not made for more
    than 400000 triangles (flat shading then).
  =========================================================================== }
procedure TMesh3D.MakeCornerNormals;
var
  i, k, j, t, Pt: Integer;
  TriN: TV3Array;
  Start, Cnt, List: array of Integer;
  Sum, N: TV3;
  CosLim, D: Double;
begin
  SetLength(FCornerN, 0);
  if (FNTris > 0) and (FNTris <= 400000) then
  begin
    CosLim := Cos(DegToRad(30));
    SetLength(TriN, FNTris);
    for i := 0 to FNTris - 1 do
      TriN[i] := VUnit(VCross(VSub(FPts[FTris[i].B], FPts[FTris[i].A]), VSub(FPts[FTris[i].C], FPts[FTris[i].A])));
    { the triangles at each point (counted, then listed) }
    SetLength(Cnt, FNPts + 1);
    SetLength(Start, FNPts + 1);
    for i := 0 to FNTris - 1 do
    begin
      Inc(Cnt[FTris[i].A]);
      Inc(Cnt[FTris[i].B]);
      Inc(Cnt[FTris[i].C]);
    end;
    for i := 1 to FNPts do
      Start[i] := Start[i - 1] + Cnt[i - 1];
    SetLength(List, Start[FNPts]);
    for i := 0 to FNPts - 1 do
      Cnt[i] := 0;
    for i := 0 to FNTris - 1 do
      for k := 0 to 2 do
      begin
        case k of
          0:
            Pt := FTris[i].A;
          1:
            Pt := FTris[i].B;
        else
          Pt := FTris[i].C;
        end;
        List[Start[Pt] + Cnt[Pt]] := i;
        Inc(Cnt[Pt]);
      end;
    SetLength(FCornerN, FNTris * 3);
    for i := 0 to FNTris - 1 do
      for k := 0 to 2 do
      begin
        case k of
          0:
            Pt := FTris[i].A;
          1:
            Pt := FTris[i].B;
        else
          Pt := FTris[i].C;
        end;
        Sum := V3(0, 0, 0);
        for j := Start[Pt] to Start[Pt] + Cnt[Pt] - 1 do
        begin
          t := List[j];
          N := TriN[t];
          D := VDot(N, TriN[i]);
          { (a triangle wound the other way counts the same) }
          if D < 0 then
          begin
            N := VScale(N, -1);
            D := -D;
          end;
          if D >= CosLim then
            Sum := VAdd(Sum, N);
        end;
        if VLen(Sum) < 1E-12 then
          Sum := TriN[i];
        FCornerN[i * 3 + k] := VUnit(Sum);
      end;
  end;
end;

function TMesh3D.CornerNormal(i, Corner: Integer): TV3;
begin
  if i * 3 + Corner <= High(FCornerN) then
    Result := FCornerN[i * 3 + Corner]
  else
    Result := VUnit(VCross(VSub(FPts[FTris[i].B], FPts[FTris[i].A]), VSub(FPts[FTris[i].C], FPts[FTris[i].A])));
end;

{ ===========================================================================
  TMesh3D.Report  (procedure)
  Parameters:
    Percent: Integer - how far the reading is, 0..100
  Notes:
    Passed on to OnProgress when it moved on and a tenth of a second went by (or at 0 and 100); a handler that sets Cancel stops the reading with
    EMeshCancelled.
  =========================================================================== }
procedure TMesh3D.Report(Percent: Integer);
var
  Cancel: Boolean;
begin
  if Assigned(FOnProgress) and (Percent <> FLastPct) and ((Percent = 0) or (Percent = 100) or (GetTickCount64 - FLastTick >= 100)) then
  begin
    FLastPct := Percent;
    FLastTick := GetTickCount64;
    Cancel := False;
    FOnProgress(Percent, Cancel);
    if Cancel then
      raise EMeshCancelled.Create('cancelled');
  end;
end;

function TMesh3D.TriColour(i: Integer): Integer;
begin
  Result := FTris[i].Colour;
end;

{ (while loading the arrays are longer than what is in them: the counts are what is there) }
function TMesh3D.PointCount: Integer;
begin
  Result := FNPts;
end;

function TMesh3D.TriangleCount: Integer;
begin
  Result := FNTris;
end;

function TMesh3D.EdgeCount: Integer;
begin
  Result := FNEdges;
end;

function TMesh3D.Point(i: Integer): TV3;
begin
  Result := FPts[i];
end;

{ ===========================================================================
  TMesh3D.LoadStl  (procedure)
  Parameters:
    const S: String - the file
  Notes:
    ASCII (solid ... vertex x y z) or binary (80 bytes, a count, 50 bytes a triangle). Each triangle has its own three points.
  =========================================================================== }
procedure TMesh3D.LoadStl(const S: String);
var
  P, i, k, Count, First: Integer;
  V: Double;
  Xyz: array[0..2] of Double;
  Tri: Cardinal;
  Pt: array[0..2] of Single;
begin
  if (LowerCase(Copy(S, 1, 5)) = 'solid') and (Pos('facet', Copy(S, 1, 1000)) > 0) then
  begin
    k := 0;
    First := 0;
    P := Pos('vertex', S);
    while P > 0 do
    begin
      P := P + 6;
      for i := 0 to 2 do
        if NextNumber(S, P, Length(S), V) then
          Xyz[i] := V;
      if k = 0 then
        First := AddPt(Xyz[0], Xyz[1], Xyz[2])
      else
        AddPt(Xyz[0], Xyz[1], Xyz[2]);
      Inc(k);
      if k = 3 then
      begin
        AddTri(First, First + 1, First + 2);
        k := 0;
      end;
      P := PosEx('vertex', S, P);
    end;
  end
  else if Length(S) >= 84 then
  begin
    Move(S[81], Tri, 4);
    Tri := LEtoN(Tri);
    Count := Min(Int64(Tri), (Length(S) - 84) div 50);
    for i := 0 to Count - 1 do
    begin
      First := FNPts;
      for k := 0 to 2 do
      begin
        Move(S[84 + i * 50 + 12 + k * 12 + 1], Pt, 12);
        AddPt(Pt[0], Pt[1], Pt[2]);
      end;
      AddTri(First, First + 1, First + 2);
    end;
  end;
end;

{ ===========================================================================
  TMesh3D.LoadObj  (procedure)
  Parameters:
    const S: String - the file
  Notes:
    v x y z lines and f lines (a/b/c and negative indices taken; a face of more than three corners is split into a fan of triangles).
  =========================================================================== }
procedure TMesh3D.LoadObj(const S: String);
var
  L: TStringList;
  i, k, Idx, N, First, Prev: Integer;
  Line, W: String;
  Parts: TStringArray;
  V: Double;
  P: Integer;
  Xyz: array[0..2] of Double;
begin
  L := TStringList.Create;
  try
    L.Text := S;
    for i := 0 to L.Count - 1 do
    begin
      Line := Trim(L[i]);
      if (Copy(Line, 1, 2) = 'v ') or (Copy(Line, 1, 2) = 'v'#9) then
      begin
        P := 2;
        for k := 0 to 2 do
        begin
          Xyz[k] := 0;
          if NextNumber(Line, P, Length(Line), V) then
            Xyz[k] := V;
        end;
        AddPt(Xyz[0], Xyz[1], Xyz[2]);
      end
      else if (Copy(Line, 1, 2) = 'f ') or (Copy(Line, 1, 2) = 'f'#9) then
      begin
        Parts := Copy(Line, 3, MaxInt).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
        N := FNPts;
        First := -1;
        Prev := -1;
        for k := 0 to High(Parts) do
        begin
          W := Parts[k];
          if Pos('/', W) > 0 then
            W := Copy(W, 1, Pos('/', W) - 1);
          Idx := StrToIntDef(W, 0);
          if Idx < 0 then
            Idx := N + Idx
          else
            Idx := Idx - 1;
          if k = 0 then
            First := Idx
          else if k >= 2 then
            AddTri(First, Prev, Idx);
          Prev := Idx;
        end;
      end;
    end;
  finally
    L.Free;
  end;
end;

{ ===========================================================================
  TMesh3D.LoadStep  (procedure)
  Parameters:
    const S: String - the file in capitals
  Notes:
    #n=CARTESIAN_POINT('',(x,y,z)), #m=VERTEX_POINT('',#n), EDGE_CURVE('',#m1,#m2,...): each edge a line from vertex to vertex. Without edges the points are
    taken alone (the size still counts them).
  =========================================================================== }
procedure TMesh3D.LoadStep(const S: String);
var
  PtOf, VxOf: TStringList;    // entity number -> point index; vertex entity number -> point index
  P, Q, E, i, A, B: Integer;
  Num: String;
  V: Double;
  Xyz: array[0..2] of Double;

  { the entity number before a '=' that ends at P ('#12=' gives '12') }
  function EntityAt(At: Integer): String;
  var
    K: Integer;
  begin
    K := At - 1;
    while (K > 0) and (S[K] in [' ', #9, #10, #13]) do
      Dec(K);
    if (K > 0) and (S[K] = '=') then
      Dec(K);
    while (K > 0) and (S[K] in [' ', #9]) do
      Dec(K);
    Result := '';
    while (K > 0) and (S[K] in ['0'..'9']) do
    begin
      Result := S[K] + Result;
      Dec(K);
    end;
  end;

  { the entity number of the n-th #reference after At (1 = the first) }
  function RefAt(At, N: Integer): String;
  var
    K, Found: Integer;
  begin
    Result := '';
    Found := 0;
    K := At;
    while (K <= Length(S)) and (S[K] <> ';') and (Result = '') do
    begin
      if S[K] = '#' then
      begin
        Inc(Found);
        Inc(K);
        if Found = N then
          while (K <= Length(S)) and (S[K] in ['0'..'9']) do
          begin
            Result := Result + S[K];
            Inc(K);
          end;
      end
      else
        Inc(K);
    end;
  end;

begin
  PtOf := TStringList.Create;
  VxOf := TStringList.Create;
  try
    PtOf.Sorted := True;
    PtOf.Duplicates := dupIgnore;
    VxOf.Sorted := True;
    VxOf.Duplicates := dupIgnore;
    P := Pos('CARTESIAN_POINT', S);
    while P > 0 do
    begin
      Num := EntityAt(P);
      Q := PosEx(',(', S, P + 15);
      E := PosEx(';', S, P);
      if (Q > 0) and (E > Q) then
      begin
        Q := Q + 2;
        i := 0;
        while (i < 3) and NextNumber(S, Q, E, V) do
        begin
          Xyz[i] := V;
          Inc(i);
        end;
        if i = 3 then
        begin
          A := AddPt(Xyz[0], Xyz[1], Xyz[2]);
          if Num <> '' then
            PtOf.AddObject(Num, TObject(PtrInt(A)));
        end;
      end;
      P := PosEx('CARTESIAN_POINT', S, P + 15);
    end;
    P := Pos('VERTEX_POINT', S);
    while P > 0 do
    begin
      Num := EntityAt(P);
      i := PtOf.IndexOf(RefAt(P, 1));
      if (Num <> '') and (i >= 0) then
        VxOf.AddObject(Num, PtOf.Objects[i]);
      P := PosEx('VERTEX_POINT', S, P + 12);
    end;
    P := Pos('EDGE_CURVE', S);
    while P > 0 do
    begin
      A := VxOf.IndexOf(RefAt(P, 1));
      B := VxOf.IndexOf(RefAt(P, 2));
      if (A >= 0) and (B >= 0) then
        AddEdge(PtrInt(VxOf.Objects[A]), PtrInt(VxOf.Objects[B]));
      P := PosEx('EDGE_CURVE', S, P + 10);
    end;
  finally
    PtOf.Free;
    VxOf.Free;
  end;
end;

{ ===========================================================================
  TMesh3D.Finish  (procedure)
  Parameters:
    Factor: Double - mm per unit of the file
  Notes:
    The points in mm, the same point given twice made one (STL gives each triangle its own three), the box round them. A mesh of triangles gets the lines
    of its shape: the edge of only one triangle, or between two whose faces turn by more than 20 degrees (not the edges inside a flat face). Very large
    meshes get their lines too (hash tables: as fast for a million points as for a hundred).
  =========================================================================== }
procedure TMesh3D.Finish(Factor: Double);
var
  i, k, Slot, Cap, H: Integer;
  Map: array of Integer;
  Np: TV3Array;
  QX, QY, QZ: array of Int64;        // the kept points, to 0.0001 mm
  Table: array of Integer;           // hash table of kept points (-1 empty)
  Ax, Ay, Az: Int64;
  Norm: array of TV3;
  EKeyA, EKeyB, EState: array of Integer;   // per edge seen: its two points and its first triangle (-1 flat: dropped, -2 sharp: kept)
  ETable: array of Integer;
  NE, ECap: Integer;
  CosLim: Double;

  function HashOf(X, Y, Z: Int64): Integer;
  begin
    Result := Integer(((X * 73856093) xor (Y * 19349663) xor (Z * 83492791)) and (Cap - 1));
  end;

  procedure SeeEdge(A, B, T: Integer);
  var
    Tmp, Hh, E: Integer;
  begin
    if A > B then
    begin
      Tmp := A;
      A := B;
      B := Tmp;
    end;
    Hh := Integer(((Int64(A) * 73856093) xor (Int64(B) * 19349663)) and (ECap - 1));
    E := ETable[Hh];
    while (E >= 0) and ((EKeyA[E] <> A) or (EKeyB[E] <> B)) do
    begin
      Hh := (Hh + 1) and (ECap - 1);
      E := ETable[Hh];
    end;
    if E < 0 then
    begin
      EKeyA[NE] := A;
      EKeyB[NE] := B;
      EState[NE] := T;
      ETable[Hh] := NE;
      Inc(NE);
    end
    else if EState[E] >= 0 then
    begin
      { (a second triangle: a sharp edge is kept, a flat one dropped) }
      if Abs(VDot(Norm[EState[E]], Norm[T])) < CosLim then
        EState[E] := -2
      else
        EState[E] := -1;
    end;
  end;

begin
  Report(90);
  SetLength(FPts, FNPts);
  SetLength(FTris, FNTris);
  SetLength(FEdges, FNEdges);
  for i := 0 to High(FPts) do
    FPts[i] := V3(FPts[i].X * Factor, FPts[i].Y * Factor, FPts[i].Z * Factor);
  { (one point for each place, to 0.0001 mm: a hash table of the points kept) }
  if FNTris > 0 then
  begin
    Cap := 1024;
    while Cap < FNPts * 2 do
      Cap := Cap * 2;
    SetLength(Table, Cap);
    for i := 0 to Cap - 1 do
      Table[i] := -1;
    SetLength(Map, FNPts);
    SetLength(Np, FNPts);
    SetLength(QX, FNPts);
    SetLength(QY, FNPts);
    SetLength(QZ, FNPts);
    Slot := 0;
    for i := 0 to FNPts - 1 do
    begin
      Ax := System.Round(FPts[i].X * 10000);
      Ay := System.Round(FPts[i].Y * 10000);
      Az := System.Round(FPts[i].Z * 10000);
      H := HashOf(Ax, Ay, Az);
      k := Table[H];
      while (k >= 0) and ((QX[k] <> Ax) or (QY[k] <> Ay) or (QZ[k] <> Az)) do
      begin
        H := (H + 1) and (Cap - 1);
        k := Table[H];
      end;
      if k < 0 then
      begin
        Np[Slot] := FPts[i];
        QX[Slot] := Ax;
        QY[Slot] := Ay;
        QZ[Slot] := Az;
        Table[H] := Slot;
        Map[i] := Slot;
        Inc(Slot);
      end
      else
        Map[i] := k;
    end;
    SetLength(Np, Slot);
    for i := 0 to High(FTris) do
    begin
      FTris[i].A := Map[FTris[i].A];
      FTris[i].B := Map[FTris[i].B];
      FTris[i].C := Map[FTris[i].C];
    end;
    for i := 0 to High(FEdges) do
    begin
      FEdges[i].A := Map[FEdges[i].A];
      FEdges[i].B := Map[FEdges[i].B];
    end;
    FPts := Np;
    FNPts := Slot;
  end;
  Report(94);
  if Length(FPts) > 0 then
  begin
    FMin := FPts[0];
    FMax := FPts[0];
  end;
  for i := 1 to High(FPts) do
  begin
    FMin := V3(Min(FMin.X, FPts[i].X), Min(FMin.Y, FPts[i].Y), Min(FMin.Z, FPts[i].Z));
    FMax := V3(Max(FMax.X, FPts[i].X), Max(FMax.Y, FPts[i].Y), Max(FMax.Z, FPts[i].Z));
  end;
  MakeCornerNormals;
  Report(97);
  { (the lines of the shape of a mesh of triangles: each edge once, an open or a sharp one kept) }
  if (FNEdges = 0) and (FNTris > 0) then
  begin
    CosLim := Cos(DegToRad(20));
    SetLength(Norm, FNTris);
    for i := 0 to High(FTris) do
      Norm[i] := VUnit(VCross(VSub(FPts[FTris[i].B], FPts[FTris[i].A]), VSub(FPts[FTris[i].C], FPts[FTris[i].A])));
    ECap := 1024;
    while ECap < FNTris * 6 do
      ECap := ECap * 2;
    SetLength(ETable, ECap);
    for i := 0 to ECap - 1 do
      ETable[i] := -1;
    SetLength(EKeyA, FNTris * 3);
    SetLength(EKeyB, FNTris * 3);
    SetLength(EState, FNTris * 3);
    NE := 0;
    for i := 0 to High(FTris) do
    begin
      SeeEdge(FTris[i].A, FTris[i].B, i);
      SeeEdge(FTris[i].B, FTris[i].C, i);
      SeeEdge(FTris[i].C, FTris[i].A, i);
    end;
    for i := 0 to NE - 1 do
      if EState[i] <> -1 then
        AddEdge(EKeyA[i], EKeyB[i]);
    SetLength(FEdges, FNEdges);
  end;
  Report(100);
end;

{ ===========================================================================
  TMesh3D.Load  (function)
  Parameters:
    const AData, AFormat: String - the file and its kind; AMmPerUnit: Double - mm per unit of the file
  Returns:
    Boolean - True when points were found
  =========================================================================== }
function TMesh3D.Load(const AData, AFormat: String; AMmPerUnit: Double): Boolean;
begin
  Clear;
  FLastPct := -1;
  FLastTick := 0;
  Report(0);
  if AFormat = 'STL' then
    LoadStl(AData)
  else if AFormat = 'OBJ' then
    LoadObj(AData)
  else if AFormat = 'WRL' then
    VrmlToMesh(AData, Self)
  else if AFormat = 'STEP' then
  begin
    { (the faces; a file without faces (a wire model): its edges from corner to corner) }
    if StepToMesh(AData, Self) = 0 then
    begin
      Clear;
      LoadStep(UpperCase(AData));
    end;
  end;
  if AMmPerUnit <= 0 then
    AMmPerUnit := 1;
  Finish(AMmPerUnit);
  Result := Length(FPts) > 0;
end;

{ ============================================================================ TModelView }

constructor TModelView.Create;
begin
  inherited Create;
  FZoom := 1;
  FShaded := True;
  SetView('iso');
end;

procedure TModelView.SetMesh(AMesh: TMesh3D);
begin
  FMesh := AMesh;
  Fit;
end;

procedure TModelView.SetRect(const R: TRect);
begin
  FRect := R;
end;

{ ===========================================================================
  TModelView.Turn / TurnBack  (functions)
  Parameters:
    const P: TV3 - a point (or a direction) of the model, or of the view
  Returns:
    TV3 - turned into the view (yaw about Y, then pitch about X), or back
  =========================================================================== }
function TModelView.Turn(const P: TV3): TV3;
var
  Cy, Sy, Cp, Sp, X1, Z1: Double;
begin
  Cy := Cos(DegToRad(FYaw));
  Sy := Sin(DegToRad(FYaw));
  Cp := Cos(DegToRad(FPitch));
  Sp := Sin(DegToRad(FPitch));
  X1 := P.X * Cy - P.Z * Sy;
  Z1 := P.X * Sy + P.Z * Cy;
  Result := V3(X1, P.Y * Cp - Z1 * Sp, P.Y * Sp + Z1 * Cp);
end;

function TModelView.TurnBack(const P: TV3): TV3;
var
  Cy, Sy, Cp, Sp, Y1, Z1: Double;
begin
  Cy := Cos(DegToRad(FYaw));
  Sy := Sin(DegToRad(FYaw));
  Cp := Cos(DegToRad(FPitch));
  Sp := Sin(DegToRad(FPitch));
  Y1 := P.Y * Cp + P.Z * Sp;
  Z1 := -P.Y * Sp + P.Z * Cp;
  Result := V3(P.X * Cy + Z1 * Sy, Y1, -P.X * Sy + Z1 * Cy);
end;

function TModelView.EyeDir: TV3;
begin
  Result := TurnBack(V3(0, 0, 1));
end;

{ ===========================================================================
  TModelView.Fit  (procedure)
  Notes:
    The model's box, turned as it is seen, fills the rectangle less a margin of 20 pixels; centred.
  =========================================================================== }
procedure TModelView.Fit;
var
  i: Integer;
  T: TV3;
  MinX, MaxX, MinY, MaxY, W, H: Double;
  Corner: TV3;
begin
  FPanX := 0;
  FPanY := 0;
  FZoom := 1;
  if (FMesh <> nil) and (FMesh.PointCount > 0) then
  begin
    FCentre := V3((FMesh.MinP.X + FMesh.MaxP.X) / 2, (FMesh.MinP.Y + FMesh.MaxP.Y) / 2, (FMesh.MinP.Z + FMesh.MaxP.Z) / 2);
    MinX := 0;
    MaxX := 0;
    MinY := 0;
    MaxY := 0;
    for i := 0 to 7 do
    begin
      Corner.X := IfThen(Odd(i), FMesh.MaxP.X, FMesh.MinP.X);
      Corner.Y := IfThen(Odd(i div 2), FMesh.MaxP.Y, FMesh.MinP.Y);
      Corner.Z := IfThen(Odd(i div 4), FMesh.MaxP.Z, FMesh.MinP.Z);
      T := Turn(VSub(Corner, FCentre));
      MinX := Min(MinX, T.X);
      MaxX := Max(MaxX, T.X);
      MinY := Min(MinY, T.Y);
      MaxY := Max(MaxY, T.Y);
    end;
    W := Max(MaxX - MinX, 1E-6);
    H := Max(MaxY - MinY, 1E-6);
    FZoom := Max(1E-6, Min((FRect.Right - FRect.Left - 40) / W, (FRect.Bottom - FRect.Top - 40) / H));
  end;
end;

procedure TModelView.SetView(const AName: String);
var
  N: String;
begin
  N := LowerCase(AName);
  if N = 'front' then
  begin
    FYaw := 0;
    FPitch := 0;
  end
  else if N = 'top' then
  begin
    FYaw := 0;
    FPitch := 90;
  end
  else if N = 'right' then
  begin
    FYaw := 90;
    FPitch := 0;
  end
  else if N = 'back' then
  begin
    FYaw := 180;
    FPitch := 0;
  end
  else if N = 'bottom' then
  begin
    FYaw := 0;
    FPitch := -90;
  end
  else if N = 'left' then
  begin
    FYaw := -90;
    FPitch := 0;
  end
  else
  begin
    FYaw := 35;
    FPitch := 30;
  end;
  Fit;
end;

procedure TModelView.Rotate(DYaw, DPitch: Double);
begin
  FYaw := FYaw + DYaw;
  FPitch := EnsureRange(FPitch + DPitch, -90, 90);
end;

{ the zoom changed about a pixel (that pixel stays over the same point of the model) }
procedure TModelView.ZoomBy(AFactor: Double; AtX, AtY: Integer);
var
  Cx, Cy: Double;
begin
  Cx := (FRect.Left + FRect.Right) / 2 + FPanX;
  Cy := (FRect.Top + FRect.Bottom) / 2 + FPanY;
  FPanX := FPanX + (AtX - Cx) * (1 - AFactor);
  FPanY := FPanY + (AtY - Cy) * (1 - AFactor);
  FZoom := FZoom * AFactor;
end;

procedure TModelView.Pan(DX, DY: Integer);
begin
  FPanX := FPanX + DX;
  FPanY := FPanY + DY;
end;

function TModelView.Project(const P: TV3; out Depth: Double): TPoint;
var
  T: TV3;
begin
  T := Turn(VSub(P, FCentre));
  Depth := T.Z;
  Result := Types.Point(System.Round((FRect.Left + FRect.Right) / 2 + FPanX + T.X * FZoom), System.Round((FRect.Top + FRect.Bottom) / 2 + FPanY - T.Y * FZoom));
end;

{ ===========================================================================
  TModelView.Pick  (function)
  Parameters:
    X, Y: Integer - a pixel; out P, N: TV3 - the point of the model there (mm) and the normal of its face, towards the eye
  Returns:
    Boolean - True when a triangle is under the pixel (the nearest to the eye); for a mesh of edges only, NearestPoint within 10 pixels with N towards the eye
  =========================================================================== }
function TModelView.Pick(X, Y: Integer; out P, N: TV3): Boolean;
var
  i: Integer;
  A, B, C: TV3;
  Pa, Pb, Pc: TV3;      // in view: x, y pixels, z depth
  D, Best, W0, W1, W2, Den: Double;

  { a point of the model in view: its pixel (not rounded) and its depth }
  function ViewOf(const M: TV3): TV3;
  var
    T: TV3;
  begin
    T := Turn(VSub(M, FCentre));
    Result := V3((FRect.Left + FRect.Right) / 2 + FPanX + T.X * FZoom, (FRect.Top + FRect.Bottom) / 2 + FPanY - T.Y * FZoom, T.Z);
  end;

begin
  Result := False;
  P := V3(0, 0, 0);
  N := EyeDir;
  Best := -MaxDouble;
  if FMesh <> nil then
  begin
    for i := 0 to FMesh.TriangleCount - 1 do
    begin
      A := FMesh.FPts[FMesh.FTris[i].A];
      B := FMesh.FPts[FMesh.FTris[i].B];
      C := FMesh.FPts[FMesh.FTris[i].C];
      Pa := ViewOf(A);
      Pb := ViewOf(B);
      Pc := ViewOf(C);
      Den := (Pb.Y - Pc.Y) * (Pa.X - Pc.X) + (Pc.X - Pb.X) * (Pa.Y - Pc.Y);
      if Abs(Den) > 1E-9 then
      begin
        W0 := ((Pb.Y - Pc.Y) * (X - Pc.X) + (Pc.X - Pb.X) * (Y - Pc.Y)) / Den;
        W1 := ((Pc.Y - Pa.Y) * (X - Pc.X) + (Pa.X - Pc.X) * (Y - Pc.Y)) / Den;
        W2 := 1 - W0 - W1;
        if (W0 >= -1E-6) and (W1 >= -1E-6) and (W2 >= -1E-6) then
        begin
          D := W0 * Pa.Z + W1 * Pb.Z + W2 * Pc.Z;
          if D > Best then
          begin
            Best := D;
            P := V3(W0 * A.X + W1 * B.X + W2 * C.X, W0 * A.Y + W1 * B.Y + W2 * C.Y, W0 * A.Z + W1 * B.Z + W2 * C.Z);
            N := VUnit(VCross(VSub(B, A), VSub(C, A)));
            if VDot(N, EyeDir) < 0 then
              N := V3(-N.X, -N.Y, -N.Z);
            Result := True;
          end;
        end;
      end;
    end;
    { (a mesh of edges only, a STEP model: the nearest corner) }
    if (not Result) and (FMesh.TriangleCount = 0) then
    begin
      Result := NearestPoint(X, Y, 10, P);
      N := EyeDir;
    end;
  end;
end;

{ ===========================================================================
  TModelView.NearestPoint  (function)
  Parameters:
    X, Y, ARadius: Integer - a pixel and how far to look; out P: TV3 - the point found
  Returns:
    Boolean - True when a point of the mesh is within ARadius pixels (the nearest one; of equals the nearest to the eye)
  =========================================================================== }
function TModelView.NearestPoint(X, Y, ARadius: Integer; out P: TV3): Boolean;
var
  i: Integer;
  Q: TPoint;
  D, Best, Dep, BestDep: Double;
begin
  Result := False;
  P := V3(0, 0, 0);
  Best := ARadius + 0.5;
  BestDep := -MaxDouble;
  if FMesh <> nil then
    for i := 0 to FMesh.PointCount - 1 do
    begin
      Q := Project(FMesh.FPts[i], Dep);
      D := Hypot(Q.X - X, Q.Y - Y);
      if (D < Best - 0.5) or ((D <= Best) and (Dep > BestDep)) then
      begin
        Best := D;
        BestDep := Dep;
        P := FMesh.FPts[i];
        Result := True;
      end;
    end;
end;

{ ===========================================================================
  TModelView.PaintShaded  (procedure)
  Parameters:
    C: TCanvas - where to draw (the rectangle set by SetRect)
  Notes:
    Each triangle filled pixel by pixel with a depth for each pixel (the nearest wins: no sorting, faces that cross are right), a grey lit from the eye;
    then the lines of the shape over it where they are not behind a face (a little in front of the faces they lie on). Drawn into a picture of the
    rectangle's size, put on the canvas at once.
  =========================================================================== }
procedure TModelView.PaintShaded(C: TCanvas);
var
  W, H, i, k, X, Y, X0, X1, Y0, Y1, G, Steps, Pa, Pb, Pc, N: Integer;
  Img: TLazIntfImage;
  Bmp: TBitmap;
  ZBuf: array of Single;
  Pix: array of Cardinal;         // the picture: $00RRGGBB a pixel (put into the image once at the end)
  SX, SY, SZ: array of Single;    // each point of the mesh on the screen (pixels) and its depth
  Px, Py, Pz: array[0..2] of Double;
  Cx, Cy, Den, W0, W1, W2, Z, Lit, Bias, Cyw, Syw, Cpt, Spt, Dx0, Dx1, Dy0, Dy1: Double;
  Inside: Boolean;
  Row: Integer;
  RX, RY, RZ: TV3;                // the rows of the turn (model to view)
  Lc: array[0..2] of Double;
  Base: Integer;
  Ax, Ay, Az, Bx, By, Bz, Fx, Fy, Fz: Double;
  D: TV3;
  Col: Cardinal;
  Sc, MinDen: Double;             // J53: the scale of the picture (1, or 0.5 when Quick) and the smallest triangle painted (twice its pixels)
  FullW, FullH: Integer;

  { a colour for a pixel: the face's own (45 % to 100 % as it turns away) or a grey (90 to 230) }
  function Shade(ALit: Double): Cardinal;
  var
    Rr, Gg, Bb: Integer;
  begin
    if Base < 0 then
    begin
      G := 90 + System.Round(140 * ALit);
      Result := (Cardinal(G) shl 16) or (Cardinal(G) shl 8) or Cardinal(Min(255, G + 12));
    end
    else
    begin
      ALit := 0.45 + 0.55 * ALit;
      Rr := Min(255, System.Round(Red(Base) * ALit));
      Gg := Min(255, System.Round(Green(Base) * ALit));
      Bb := Min(255, System.Round(Blue(Base) * ALit));
      Result := (Cardinal(Rr) shl 16) or (Cardinal(Gg) shl 8) or Cardinal(Bb);
    end;
  end;

begin
  FullW := FRect.Right - FRect.Left;
  FullH := FRect.Bottom - FRect.Top;
  if (FullW <= 2) or (FullH <= 2) then
    Exit;     // (no room)
  Sc := 1;
  MinDen := 1E-12;
  if FQuick and (FMesh.TriangleCount > 200000) then
  begin
    Sc := 0.5;
    MinDen := 0.05;
  end;
  W := Max(2, System.Round(FullW * Sc));
  H := Max(2, System.Round(FullH * Sc));
  Cx := ((FRect.Left + FRect.Right) / 2 + FPanX - FRect.Left) * Sc;
  Cy := ((FRect.Top + FRect.Bottom) / 2 + FPanY - FRect.Top) * Sc;
  { the turn once (as Turn does it): rows of the matrix }
  Cyw := Cos(DegToRad(FYaw));
  Syw := Sin(DegToRad(FYaw));
  Cpt := Cos(DegToRad(FPitch));
  Spt := Sin(DegToRad(FPitch));
  RX := V3(Cyw, 0, -Syw);
  RY := V3(-Spt * Syw, Cpt, -Spt * Cyw);
  RZ := V3(Cpt * Syw, Spt, Cpt * Cyw);
  { every point once }
  N := FMesh.PointCount;
  SetLength(SX, N);
  SetLength(SY, N);
  SetLength(SZ, N);
  for i := 0 to N - 1 do
  begin
    D := VSub(FMesh.FPts[i], FCentre);
    SX[i] := Cx + VDot(RX, D) * FZoom * Sc;
    SY[i] := Cy - VDot(RY, D) * FZoom * Sc;
    SZ[i] := VDot(RZ, D);
  end;
  SetLength(Pix, W * H);
  SetLength(ZBuf, W * H);
  for i := 0 to W * H - 1 do
  begin
    Pix[i] := $F4F4F4;
    ZBuf[i] := -MaxSingle;
  end;
  for i := 0 to FMesh.TriangleCount - 1 do
  begin
    Pa := FMesh.FTris[i].A;
    Pb := FMesh.FTris[i].B;
    Pc := FMesh.FTris[i].C;
    Px[0] := SX[Pa];
    Py[0] := SY[Pa];
    Pz[0] := SZ[Pa];
    Px[1] := SX[Pb];
    Py[1] := SY[Pb];
    Pz[1] := SZ[Pb];
    Px[2] := SX[Pc];
    Py[2] := SY[Pc];
    Pz[2] := SZ[Pc];
    { (the box of pixels it may cover; Trunc of a point left of or above the picture is clamped to 0 anyway) }
    X0 := Max(0, Trunc(Max(-1.0, Min(Px[0], Min(Px[1], Px[2])))));
    X1 := Min(W - 1, Trunc(Min(W + 1.0, Max(Px[0], Max(Px[1], Px[2])))) + 1);
    Y0 := Max(0, Trunc(Max(-1.0, Min(Py[0], Min(Py[1], Py[2])))));
    Y1 := Min(H - 1, Trunc(Min(H + 1.0, Max(Py[0], Max(Py[1], Py[2])))) + 1);
    Den := (Py[1] - Py[2]) * (Px[0] - Px[2]) + (Px[2] - Px[1]) * (Py[0] - Py[2]);
    if (X0 <= X1) and (Y0 <= Y1) and (Abs(Den) > MinDen) then
    begin
      { (the light at each corner: smooth over a curved face) }
      if Length(FMesh.FCornerN) >= (i + 1) * 3 then
        for k := 0 to 2 do
          Lc[k] := Abs(RZ.X * FMesh.FCornerN[i * 3 + k].X + RZ.Y * FMesh.FCornerN[i * 3 + k].Y + RZ.Z * FMesh.FCornerN[i * 3 + k].Z)
      else
      begin
        { (a very large mesh keeps no corner normals: the face's own, flat) }
        Lc[0] := Abs(VDot(RZ, FMesh.CornerNormal(i, 0)));
        Lc[1] := Lc[0];
        Lc[2] := Lc[0];
      end;
      Base := FMesh.FTris[i].Colour;
      { (the weights of the corners at a pixel's middle, stepped along a row by adding; a row is left once the triangle was entered and left again) }
      Den := 1 / Den;
      Dx0 := (Py[1] - Py[2]) * Den;
      Dx1 := (Py[2] - Py[0]) * Den;
      Dy0 := (Px[2] - Px[1]) * Den;
      Dy1 := (Px[0] - Px[2]) * Den;
      for Y := Y0 to Y1 do
      begin
        W0 := Dx0 * (X0 + 0.5 - Px[2]) + Dy0 * (Y + 0.5 - Py[2]);
        W1 := Dx1 * (X0 + 0.5 - Px[2]) + Dy1 * (Y + 0.5 - Py[2]);
        Inside := False;
        X := X0;
        Row := Y * W;
        while X <= X1 do
        begin
          W2 := 1 - W0 - W1;
          if (W0 >= -1E-9) and (W1 >= -1E-9) and (W2 >= -1E-9) then
          begin
            Inside := True;
            Z := W0 * Pz[0] + W1 * Pz[1] + W2 * Pz[2];
            if Z > ZBuf[Row + X] then
            begin
              ZBuf[Row + X] := Z;
              Lit := W0 * Lc[0] + W1 * Lc[1] + W2 * Lc[2];
              Pix[Row + X] := Shade(Lit);
            end;
          end
          else if Inside then
            X := X1;     // (past the triangle on this row)
          W0 := W0 + Dx0;
          W1 := W1 + Dx1;
          Inc(X);
        end;
      end;
    end;
  end;
  { the lines of the shape that are not hidden }
  Bias := 2 / Max(FZoom * Sc, 1E-9) + 0.01;
  for i := 0 to FMesh.EdgeCount - 1 do
  begin
    Pa := FMesh.FEdges[i].A;
    Pb := FMesh.FEdges[i].B;
    Ax := SX[Pa];
    Ay := SY[Pa];
    Az := SZ[Pa];
    Bx := SX[Pb];
    By := SY[Pb];
    Bz := SZ[Pb];
    Steps := Max(1, Ceil(Max(Abs(Bx - Ax), Abs(By - Ay))));
    { (a line far off the picture is not walked) }
    if ((Ax >= -W) or (Bx >= -W)) and ((Ax <= 2 * W) or (Bx <= 2 * W)) and ((Ay >= -H) or (By >= -H)) and ((Ay <= 2 * H) or (By <= 2 * H)) and (Steps < 100000) then
      for k := 0 to Steps do
      begin
        Fx := Ax + (Bx - Ax) * k / Steps;
        Fy := Ay + (By - Ay) * k / Steps;
        Fz := Az + (Bz - Az) * k / Steps;
        { (Trunc of a little negative number is 0: the test below wants it off the picture) }
        X := Trunc(Fx + 1) - 1;
        Y := Trunc(Fy + 1) - 1;
        if (X >= 0) and (Y >= 0) and (X < W) and (Y < H) and (Fz + Bias >= ZBuf[Y * W + X]) then
          Pix[Y * W + X] := $404040;
      end;
  end;
  Img := TLazIntfImage.Create(W, H, [riqfRGB]);
  Bmp := TBitmap.Create;
  try
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        Col := Pix[Y * W + X];
        Img.Colors[X, Y] := FPColor(((Col shr 16) and $FF) * 257, ((Col shr 8) and $FF) * 257, (Col and $FF) * 257);
      end;
    Bmp.LoadFromIntfImage(Img);
    if Sc = 1 then
      C.Draw(FRect.Left, FRect.Top, Bmp)
    else
      C.StretchDraw(Rect(FRect.Left, FRect.Top, FRect.Left + FullW, FRect.Top + FullH), Bmp);
  finally
    Bmp.Free;
    Img.Free;
  end;
end;

{ ===========================================================================
  TModelView.Paint  (procedure)
  Parameters:
    C: TCanvas - where to draw (the rectangle set by SetRect)
    const Marks: TModelMarkArray - the terminals to mark
  Notes:
    Shaded: PaintShaded (each pixel the nearest face, and the lines of the shape that show); lines: every edge. The marks always on top (a dot, a short
    line out along its normal and the name), the chosen one larger in the highlight colour. The axes in the bottom left corner (X red, Y green, Z blue).
  =========================================================================== }
procedure TModelView.Paint(C: TCanvas; const Marks: TModelMarkArray);
var
  i: Integer;
  Dz: Double;
  Nv: TV3;
  A, B: TPoint;
  Ax: TV3;
  Origin: TPoint;
begin
  C.Brush.Style := bsSolid;
  C.Brush.Color := $F4F4F4;
  C.Pen.Color := clSilver;
  C.Rectangle(FRect);
  if FMesh <> nil then
  begin
    if FShaded and (FMesh.TriangleCount > 0) then
      PaintShaded(C)
    else
    begin
      C.Pen.Color := $505050;
      for i := 0 to FMesh.EdgeCount - 1 do
      begin
        A := Project(FMesh.FPts[FMesh.FEdges[i].A], Dz);
        B := Project(FMesh.FPts[FMesh.FEdges[i].B], Dz);
        C.Line(A, B);
      end;
      if FMesh.EdgeCount = 0 then
        for i := 0 to FMesh.PointCount - 1 do
        begin
          A := Project(FMesh.FPts[i], Dz);
          C.Pixels[A.X, A.Y] := $505050;
        end;
    end;
  end;
  { the marks }
  C.Brush.Style := bsClear;
  for i := 0 to High(Marks) do
  begin
    A := Project(Marks[i].P, Dz);
    Nv := Marks[i].N;
    B := Project(V3(Marks[i].P.X + Nv.X * 12 / Max(FZoom, 1E-6), Marks[i].P.Y + Nv.Y * 12 / Max(FZoom, 1E-6), Marks[i].P.Z + Nv.Z * 12 / Max(FZoom, 1E-6)), Dz);
    if Marks[i].Chosen then
      C.Pen.Color := clHighlight
    else
      C.Pen.Color := clRed;
    C.Pen.Width := 2;
    C.Line(A, B);
    C.Brush.Style := bsSolid;
    C.Brush.Color := C.Pen.Color;
    if Marks[i].Chosen then
      C.Ellipse(A.X - 5, A.Y - 5, A.X + 6, A.Y + 6)
    else
      C.Ellipse(A.X - 3, A.Y - 3, A.X + 4, A.Y + 4);
    C.Pen.Width := 1;
    C.Brush.Style := bsClear;
    C.Font.Color := C.Pen.Color;
    C.TextOut(A.X + 7, A.Y - 7 - C.TextHeight('X'), Marks[i].Text);
  end;
  { the axes }
  Origin := Types.Point(FRect.Left + 28, FRect.Bottom - 28);
  for i := 0 to 2 do
  begin
    case i of
      0:
        begin
          Ax := Turn(V3(1, 0, 0));
          C.Pen.Color := clRed;
        end;
      1:
        begin
          Ax := Turn(V3(0, 1, 0));
          C.Pen.Color := clGreen;
        end;
    else
      begin
        Ax := Turn(V3(0, 0, 1));
        C.Pen.Color := clBlue;
      end;
    end;
    B := Types.Point(Origin.X + System.Round(Ax.X * 20), Origin.Y - System.Round(Ax.Y * 20));
    C.Line(Origin, B);
    C.Font.Color := C.Pen.Color;
    C.TextOut(B.X + 1, B.Y - 7, Copy('XYZ', i + 1, 1));
  end;
  C.Brush.Style := bsSolid;
end;

end.
