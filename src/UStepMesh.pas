// SPDX-License-Identifier: LGPL-2.1-or-later
{ A STEP file (ISO 10303-21, AP203 / AP214 / AP242 B-rep) made into triangles for the 3D view (B9d3).

  Read: the entities of the DATA section (simple and complex ones). Each face (ADVANCED_FACE, FACE_SURFACE) is made from its loops: every edge of a loop
  (ORIENTED_EDGE > EDGE_CURVE) is followed along its curve - LINE, CIRCLE, ELLIPSE, B-spline curves (with knots, rational too), SURFACE_CURVE / SEAM_CURVE /
  TRIMMED_CURVE by the curve under them - at no more than 10 degrees (or 1/24 of a spline) a step. The loops are laid flat on the face's surface and cut
  into triangles (ear cutting, holes joined to the outside first):
    PLANE                    its own X and Y;
    CYLINDRICAL_SURFACE,     the turn round the axis (times the radius) and the height along it; a band round the whole axis between two loops (no seam
    CONICAL_SURFACE          edge) is joined loop to loop;
    SPHERICAL_SURFACE        longitude and latitude;
    TOROIDAL_SURFACE         round the axis and round the tube;
    B-spline surfaces        their own U and V (each point of a loop found on the surface: the nearest of a grid, then Gauss-Newton), rational too;
    any other surface        the plane that fits the outer loop best.
  On a curved surface each triangle is then split N x N (N from 1 to 8, from how far the triangles are from the surface) and the new points put on the
  surface, so a curved face bulges as it should between its edges.

  Colours (B9d4): STYLED_ITEM / OVER_RIDING_STYLED_ITEM of a face, a shell, a solid or a representation's item, through its presentation style to a
  COLOUR_RGB or a DRAUGHTING_PRE_DEFINED_COLOUR; a face's own colour before its solid's.

  Assemblies: the faces of each shape representation (ADVANCED_BREP_SHAPE_REPRESENTATION ...: its items > MANIFOLD_SOLID_BREP / BREP_WITH_VOIDS /
  SHELL_BASED_SURFACE_MODEL > shells > faces) are placed as each use of the part says: REPRESENTATION_RELATIONSHIP_WITH_TRANSFORMATION with an
  ITEM_DEFINED_TRANSFORMATION (the child's axis system onto the parent's), up to the top; representations joined without a move (SHAPE_REPRESENTATION_
  RELATIONSHIP) are one. A part used twice is drawn twice. Faces no representation reaches are left out, unless none is reached at all (a file of
  bare faces: all are drawn where they are).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UStepMesh;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, StrUtils, Types, UMesh3D;

type
  TPoly = array of TV3;
  TPolys = array of TPoly;

{ the triangles of a flat polygon: the first ring its outline, the others holes in it (x, y of each point; z not used); Idx three indexes a triangle into
  all the rings' points one after another }
procedure Triangulate(const Rings: TPolys; out Idx: TIntegerDynArray);
{ the faces of a STEP file (its text, any case) into the mesh as triangles, and their edges as lines (the file's units: the caller's Finish scales);
  returns the number of faces made }
function StepToMesh(const AText: String; AMesh: TMesh3D): Integer;

implementation

type
  TStepKind = (skNone, skRef, skNum, skStr, skEnum, skList, skTyped);

  PStepParam = ^TStepParam;
  TStepParam = record
    Kind: TStepKind;
    Ref: Integer;
    Num: Double;
    Str: String;          // a string, an enum (without the dots), the type of a typed value
    Items: array of TStepParam;
  end;
  TStepParams = array of TStepParam;

  { one entity: its type(s) and where its arguments are in the text; a complex one has several (type, arguments) parts }
  TStepEntity = record
    Types: array of String;
    ArgFrom, ArgTo: array of Integer;   // the text between its brackets, for each type
  end;

  { a B-spline surface: (degree + 1) by (degree + 1) points round a place in it; rational with weights }
  TSplineSurf = record
    Ok: Boolean;
    DegU, DegV, NU, NV: Integer;
    Pts: array of array of TV3;      // [u index][v index]
    W: array of array of Double;
    KU, KV: array of Double;         // the knots, each as often as its multiplicity
    U0, U1, V0, V1: Double;          // the domain
  end;

  { TStepReader }

  TStepReader = class
  private
    S: String;
    Ents: array of TStepEntity;
    PtCache: array of TV3;
    PtDone: array of Boolean;
    FTriBuf: TPoly;          // the triangles of the face being made (grows by doubling, kept from face to face)
    FTriN: Integer;
    FTol: Double;            // the model's tolerance (file units): how far a chord may be from its curve (Build sets it from the model's size)
    FMesh: TMesh3D;          // the mesh being made: its progress is reported through it
    function ParseArgs(AFrom, ATo: Integer): TStepParams;
    function TypeOf(Id: Integer): String;
    function ArgsOf(Id: Integer; const AType: String = ''): TStepParams;
    function HasType(Id: Integer; const AType: String): Boolean;
    function PointOf(Id: Integer): TV3;
    function DirOf(Id: Integer): TV3;
    function PlacementOf(Id: Integer): TM43;
    function SampleCurve(CurveId: Integer; const P0, P1: TV3; Forward: Boolean): TPoly;
    function SampleSpline(Id: Integer): TPoly;
    function LoopOf(LoopId: Integer): TPoly;
    function SplineSurfOf(Id: Integer): TSplineSurf;
    procedure FaceTrianglesRaw(FaceId: Integer; out Lines: TPolys);
    procedure FaceTriangles(FaceId: Integer; out Tris: TPoly; out Lines: TPolys);
  public
    procedure Load(const AText: String);
    function Build(AMesh: TMesh3D): Integer;
  end;

{ a colour as $BBGGRR (as TColor keeps it) }
function RGBToColour(R, G, B: Integer): Integer;
begin
  Result := (B shl 16) or (G shl 8) or R;
end;

{ ===========================================================================
  Triangulate  (procedure)
  Parameters:
    const Outer: array of the 2D outline (x, y in X, Y of TV3; Z not used) and the holes in it; out Idx: the triangles as indexes into all the points
    (the outline's first, then each hole's, in order)
  Notes:
    The holes are joined to the outline by a bridge from their right-most point to the nearest outline point it can see; the polygon is then cut ear by
    ear. A polygon that does not cut (it crosses itself) gets the rest as a fan.
  =========================================================================== }
procedure Triangulate(const Rings: TPolys; out Idx: TIntegerDynArray);
var
  NIdx: Integer;
  Poly: array of Integer;     // indexes into All
  All: TPoly;
  i, k, n, Base, Hole, M, BestV, Guard, Cnt: Integer;
  Prev, Next: array of Integer;
  Area, BestD, D: Double;
  Holes: array of Integer;
  HoleX, Dist: array of Double;
  Starts: array of Integer;
  Relaxed: Boolean;           // a stalled cut: a point on the edge of an ear does not spoil it (only one strictly inside does)
  Eps: Double;                // what counts as no turn (the size of the outline squared, times 1E-12)
  Pass: Integer;

  function Cross2(const A, B, C: TV3): Double;
  begin
    Result := (B.X - A.X) * (C.Y - A.Y) - (B.Y - A.Y) * (C.X - A.X);
  end;

  function RingArea(r: Integer): Double;
  var
    j, L: Integer;
  begin
    Result := 0;
    L := Length(Rings[r]);
    for j := 0 to L - 1 do
      Result := Result + Rings[r][j].X * Rings[r][(j + 1) mod L].Y - Rings[r][(j + 1) mod L].X * Rings[r][j].Y;
    Result := Result / 2;
  end;

  function SegCross(const A, B, C, D2: TV3): Boolean;
  var
    D1, Dd2, D3, D4: Double;
  begin
    D1 := Cross2(A, B, C);
    Dd2 := Cross2(A, B, D2);
    D3 := Cross2(C, D2, A);
    D4 := Cross2(C, D2, B);
    Result := (((D1 > 1E-12) and (Dd2 < -1E-12)) or ((D1 < -1E-12) and (Dd2 > 1E-12))) and (((D3 > 1E-12) and (D4 < -1E-12)) or ((D3 < -1E-12) and (D4 > 1E-12)));
  end;

  function InTri(const P, A, B, C: TV3): Boolean;
  begin
    if Relaxed then
      Result := (Cross2(A, B, P) > Eps) and (Cross2(B, C, P) > Eps) and (Cross2(C, A, P) > Eps)
    else
      Result := (Cross2(A, B, P) >= -1E-12) and (Cross2(B, C, P) >= -1E-12) and (Cross2(C, A, P) >= -1E-12);
  end;

  procedure AddIdx(A, B, C: Integer);
  begin
    if NIdx + 3 > Length(Idx) then
      SetLength(Idx, Max(48, Length(Idx) * 2));
    Idx[NIdx] := A;
    Idx[NIdx + 1] := B;
    Idx[NIdx + 2] := C;
    NIdx := NIdx + 3;
  end;

  function IsEar(v: Integer): Boolean;
  var
    a, c, w: Integer;
  begin
    a := Prev[v];
    c := Next[v];
    Result := Cross2(All[Poly[a]], All[Poly[v]], All[Poly[c]]) > 1E-14;
    if Result then
    begin
      w := Next[c];
      while Result and (w <> a) do
      begin
        { (only a point where the polygon turns back can be inside an ear (a reflex corner); a point at the same place as a corner of the ear does not
          spoil it: the bridges of holes give those) }
        if (Cross2(All[Poly[Prev[w]]], All[Poly[w]], All[Poly[Next[w]]]) <= 1E-14) and (Poly[w] <> Poly[a]) and (Poly[w] <> Poly[v]) and (Poly[w] <> Poly[c]) and
           not (SameValue(All[Poly[w]].X, All[Poly[v]].X, 1E-12) and SameValue(All[Poly[w]].Y, All[Poly[v]].Y, 1E-12)) and
           InTri(All[Poly[w]], All[Poly[a]], All[Poly[v]], All[Poly[c]]) then
          Result := False;
        w := Next[w];
      end;
    end;
  end;

  { takes out of the ring (from V round) the points that make no turn: in a line with their two neighbours going on the same way, at the same place as
    one of them, or the tip of a spike that goes back the same way (no area either way); returns how many; V is left on a point still in }
  function DropFlat(var V: Integer): Integer;
  var
    w, Left, Steps: Integer;
    A, B, C: TV3;
  begin
    Result := 0;
    w := V;
    Left := Cnt;
    Steps := 0;
    while (Steps < Left) and (Left > 3) do
    begin
      A := All[Poly[Prev[w]]];
      B := All[Poly[w]];
      C := All[Poly[Next[w]]];
      if Abs(Cross2(A, B, C)) <= Eps then
      begin
        { (the point goes: its neighbours join) }
        Next[Prev[w]] := Next[w];
        Prev[Next[w]] := Prev[w];
        Inc(Result);
        w := Prev[w];
        V := w;
        Steps := 0;
        Left := Left - 1;
      end
      else
      begin
        w := Next[w];
        Inc(Steps);
      end;
    end;
  end;

  { the way from point k of the polygon so far towards Q goes into the polygon there (between its edge out and its edge in; the polygon goes round
    anticlockwise): where a point is in the polygon more than once (a hole joined there before, or holes touching), only the right copy takes the
    bridge, so the bridges do not cross }
  function InsideAt(k: Integer; const Q: TV3): Boolean;
  var
    Lp: Integer;
    A, Pp, Nn: TV3;
  begin
    Lp := Length(Poly);
    A := All[Poly[k]];
    Pp := All[Poly[(k + Lp - 1) mod Lp]];
    Nn := All[Poly[(k + 1) mod Lp]];
    if Cross2(Pp, A, Nn) >= 0 then
      Result := (Cross2(A, Nn, Q) >= 0) and (Cross2(A, Q, Pp) >= 0)
    else
      Result := (Cross2(A, Nn, Q) >= 0) or (Cross2(A, Q, Pp) >= 0);
  end;

  { the bridge P - Q crosses no edge: of the polygon so far, nor of any ring (the hole itself, the holes not joined yet); an edge wholly to one
    side of the bridge's box is passed over without the cross test }
  function Visible(const P, Q: TV3): Boolean;
  var
    j, r, Lr, Lp: Integer;
    MinX, MaxX, MinY, MaxY: Double;

    function Clear(const A, B: TV3): Boolean;
    begin
      Result := ((A.X < MinX) and (B.X < MinX)) or ((A.X > MaxX) and (B.X > MaxX)) or ((A.Y < MinY) and (B.Y < MinY)) or ((A.Y > MaxY) and (B.Y > MaxY));
    end;

  begin
    MinX := Min(P.X, Q.X) - 1E-12;
    MaxX := Max(P.X, Q.X) + 1E-12;
    MinY := Min(P.Y, Q.Y) - 1E-12;
    MaxY := Max(P.Y, Q.Y) + 1E-12;
    Result := True;
    Lp := Length(Poly);
    j := 0;
    while Result and (j < Lp) do
    begin
      if not Clear(All[Poly[j]], All[Poly[(j + 1) mod Lp]]) and SegCross(P, Q, All[Poly[j]], All[Poly[(j + 1) mod Lp]]) then
        Result := False;
      Inc(j);
    end;
    r := 1;
    while Result and (r <= High(Rings)) do
    begin
      Lr := Length(Rings[r]);
      j := 0;
      while Result and (j < Lr) do
      begin
        if not Clear(Rings[r][j], Rings[r][(j + 1) mod Lr]) and SegCross(P, Q, Rings[r][j], Rings[r][(j + 1) mod Lr]) then
          Result := False;
        Inc(j);
      end;
      Inc(r);
    end;
  end;

begin
  SetLength(Idx, 0);
  NIdx := 0;
  SetLength(Starts, Length(Rings));
  n := 0;
  for i := 0 to High(Rings) do
    n := n + Length(Rings[i]);
  SetLength(All, n);
  n := 0;
  for i := 0 to High(Rings) do
  begin
    Starts[i] := n;
    for k := 0 to High(Rings[i]) do
    begin
      All[n] := Rings[i][k];
      Inc(n);
    end;
  end;
  if (Length(Rings) = 0) or (Length(Rings[0]) < 3) then
    Exit;     // (nothing to cut)
  { the outline counter-clockwise, the holes clockwise }
  SetLength(Poly, Length(Rings[0]));
  if RingArea(0) >= 0 then
    for k := 0 to High(Rings[0]) do
      Poly[k] := k
  else
    for k := 0 to High(Rings[0]) do
      Poly[k] := High(Rings[0]) - k;
  { holes, right-most first }
  SetLength(Holes, 0);
  for i := 1 to High(Rings) do
    if Length(Rings[i]) >= 3 then
    begin
      SetLength(Holes, Length(Holes) + 1);
      Holes[High(Holes)] := i;
    end;
  SetLength(HoleX, Length(Holes));
  for i := 0 to High(Holes) do
  begin
    HoleX[i] := -MaxDouble;
    for n := 0 to High(Rings[Holes[i]]) do
      HoleX[i] := Max(HoleX[i], Rings[Holes[i]][n].X);
  end;
  for i := 0 to High(Holes) do
    for k := i + 1 to High(Holes) do
      if HoleX[k] > HoleX[i] then
      begin
        { (sort by the hole's largest x, larger first) }
        n := Holes[i];
        Holes[i] := Holes[k];
        Holes[k] := n;
        D := HoleX[i];
        HoleX[i] := HoleX[k];
        HoleX[k] := D;
      end;
  for i := 0 to High(Holes) do
  begin
    Hole := Holes[i];
    Base := Starts[Hole];
    n := Length(Rings[Hole]);
    { its right-most point }
    M := 0;
    for k := 1 to n - 1 do
      if Rings[Hole][k].X > Rings[Hole][M].X then
        M := k;
    { the nearest point of the polygon so far that it sees: the points tried nearest first, stopping at the first one seen }
    SetLength(Dist, Length(Poly));
    for k := 0 to High(Poly) do
      Dist[k] := Sqr(All[Poly[k]].X - Rings[Hole][M].X) + Sqr(All[Poly[k]].Y - Rings[Hole][M].Y);
    BestV := -1;
    Guard := 0;
    while (BestV < 0) and (Guard <= High(Poly)) do
    begin
      Cnt := -1;
      BestD := MaxDouble;
      for k := 0 to High(Poly) do
        if Dist[k] < BestD then
        begin
          BestD := Dist[k];
          Cnt := k;
        end;
      if Cnt < 0 then
        Guard := High(Poly) + 1
      else
      begin
        if Visible(Rings[Hole][M], All[Poly[Cnt]]) and InsideAt(Cnt, Rings[Hole][M]) then
          BestV := Cnt;
        Dist[Cnt] := MaxDouble;
        Inc(Guard);
      end;
    end;
    if BestV < 0 then
      BestV := 0;
    { splice: ... V, hole from M round (clockwise), M again, V again ... }
    Cnt := Length(Poly);
    SetLength(Poly, Cnt + n + 2);
    for k := Cnt - 1 downto BestV + 1 do
      Poly[k + n + 2] := Poly[k];
    for k := 0 to n do
      if RingArea(Hole) <= 0 then
        Poly[BestV + 1 + k] := Base + (M + k) mod n
      else
        Poly[BestV + 1 + k] := Base + ((M - k) mod n + n) mod n;
    Poly[BestV + n + 2] := Poly[BestV];
  end;
  { cut the ears; when no ear is found all the way round (holes touching each other or the outline put points on the edges of the ears, and
    points in a line with their neighbours are never ears), first the points that make no turn are taken out (in a line, or a spike back the same
    way: no area is lost), then a point on an ear's edge is let be; only then is what is left cut as a fan (as before) }
  n := Length(Poly);
  SetLength(Prev, n);
  SetLength(Next, n);
  for k := 0 to n - 1 do
  begin
    Prev[k] := (k + n - 1) mod n;
    Next[k] := (k + 1) mod n;
  end;
  BestD := 0;
  for k := 0 to High(Rings[0]) do
    BestD := Max(BestD, Max(Abs(Rings[0][k].X - Rings[0][0].X), Abs(Rings[0][k].Y - Rings[0][0].Y)));
  Eps := Max(1E-14, Sqr(BestD) * 1E-12);
  Relaxed := False;
  Pass := 0;
  i := 0;
  Cnt := n;
  Guard := 0;
  while (Cnt > 3) and (Pass < 3) do
  begin
    if Guard >= Cnt * 2 + 4 then
    begin
      { (stalled: the next pass) }
      if Pass = 0 then
        Cnt := Cnt - DropFlat(i)
      else if Pass = 1 then
        Relaxed := True;
      Inc(Pass);
      Guard := 0;
    end
    else if IsEar(i) then
    begin
      AddIdx(Poly[Prev[i]], Poly[i], Poly[Next[i]]);
      Next[Prev[i]] := Next[i];
      Prev[Next[i]] := Prev[i];
      Dec(Cnt);
      Guard := 0;
      Pass := 0;
      Relaxed := False;
      i := Next[i];
    end
    else
    begin
      i := Next[i];
      Inc(Guard);
    end;
  end;
  { (what is left: a fan) }
  if Cnt >= 3 then
  begin
    k := Next[i];
    while Next[k] <> i do
    begin
      AddIdx(Poly[i], Poly[k], Poly[Next[k]]);
      k := Next[k];
    end;
  end;
  SetLength(Idx, NIdx);
end;

{ ============================================================================ B-spline surfaces (B9d4) }

{ ===========================================================================
  DeBoor  (function)
  Parameters:
    Deg: Integer; const K: array of Double - the degree and the knots
    const Pts: array of TV3; const W: array of Double - the points of the curve and their weights (homogeneous: the result is divided)
    T: Double - where on the curve
  Returns:
    TV3 - the point of the curve at T
  =========================================================================== }
function DeBoor(Deg: Integer; const K: array of Double; const Pts: array of TV3; const W: array of Double; T: Double): TV3;
var
  N, Span, i, r: Integer;
  D: array of TV3;
  Dw: array of Double;
  Den, Alpha: Double;
begin
  N := Length(Pts);
  Span := Deg;
  while (Span < N - 1) and (T >= K[Span + 1]) do
    Inc(Span);
  SetLength(D, Deg + 1);
  SetLength(Dw, Deg + 1);
  for i := 0 to Deg do
  begin
    Dw[i] := W[Span - Deg + i];
    D[i] := VScale(Pts[Span - Deg + i], Dw[i]);
  end;
  for r := 1 to Deg do
    for i := Deg downto r do
    begin
      Den := K[i + 1 + Span - r] - K[i + Span - Deg];
      if Abs(Den) < 1E-15 then
        Alpha := 0
      else
        Alpha := (T - K[i + Span - Deg]) / Den;
      D[i] := VAdd(VScale(D[i - 1], 1 - Alpha), VScale(D[i], Alpha));
      Dw[i] := Dw[i - 1] * (1 - Alpha) + Dw[i] * Alpha;
    end;
  if Abs(Dw[Deg]) > 1E-15 then
    Result := VScale(D[Deg], 1 / Dw[Deg])
  else
    Result := D[Deg];
end;

{ ===========================================================================
  SpanOf / BasisOf  (function, procedure)
  Parameters:
    Deg, N: Integer; const K: array of Double; T: Double - a degree, the number of points, the knots and a place
    out B: array of Double - the Deg + 1 basis functions at T of the points Span - Deg .. Span
  Returns:
    SpanOf: Integer - the knot span of T (Deg .. N - 1)
  Notes:
    The usual algorithms (The NURBS Book, A2.1 and A2.2), with no arrays made: a degree of more than 15 is not drawn.
  =========================================================================== }
function SpanOf(Deg, N: Integer; const K: array of Double; T: Double): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  if T >= K[N] then
    Result := N - 1
  else if T <= K[Deg] then
    Result := Deg
  else
  begin
    Lo := Deg;
    Hi := N;
    Mid := (Lo + Hi) div 2;
    while (T < K[Mid]) or (T >= K[Mid + 1]) do
    begin
      if T < K[Mid] then
        Hi := Mid
      else
        Lo := Mid;
      Mid := (Lo + Hi) div 2;
    end;
    Result := Mid;
  end;
end;

procedure BasisOf(Span, Deg: Integer; const K: array of Double; T: Double; var B: array of Double);
var
  Left, Right: array[0..15] of Double;
  j, r: Integer;
  Saved, Tmp, Den: Double;
begin
  B[0] := 1;
  for j := 1 to Deg do
  begin
    Left[j] := T - K[Span + 1 - j];
    Right[j] := K[Span + j] - T;
    Saved := 0;
    for r := 0 to j - 1 do
    begin
      Den := Right[r + 1] + Left[j - r];
      if Abs(Den) < 1E-300 then
        Tmp := 0
      else
        Tmp := B[r] / Den;
      B[r] := Saved + Right[r + 1] * Tmp;
      Saved := Left[j - r] * Tmp;
    end;
    B[j] := Saved;
  end;
end;

{ ===========================================================================
  SurfAt  (function)
  Parameters:
    const S: TSplineSurf - a B-spline surface; U, V: Double - a place in its domain (kept inside it)
  Returns:
    TV3 - the point of the surface there: the (U degree + 1) x (V degree + 1) points round it, weighted (B9d4; fast: no arrays made)
  =========================================================================== }
function SurfAt(const S: TSplineSurf; U, V: Double): TV3;
var
  Bu, Bv: array[0..15] of Double;
  Su, Sv, i, j: Integer;
  W, Wt: Double;
  P: TV3;
begin
  Result := V3(0, 0, 0);
  if (S.DegU <= 15) and (S.DegV <= 15) then
  begin
    U := EnsureRange(U, S.U0, S.U1);
    V := EnsureRange(V, S.V0, S.V1);
    Su := SpanOf(S.DegU, S.NU, S.KU, U);
    Sv := SpanOf(S.DegV, S.NV, S.KV, V);
    BasisOf(Su, S.DegU, S.KU, U, Bu);
    BasisOf(Sv, S.DegV, S.KV, V, Bv);
    W := 0;
    P := V3(0, 0, 0);
    for i := 0 to S.DegU do
      for j := 0 to S.DegV do
      begin
        Wt := Bu[i] * Bv[j] * S.W[Su - S.DegU + i][Sv - S.DegV + j];
        P := VAdd(P, VScale(S.Pts[Su - S.DegU + i][Sv - S.DegV + j], Wt));
        W := W + Wt;
      end;
    if Abs(W) > 1E-300 then
      Result := VScale(P, 1 / W);
  end;
end;

{ ============================================================================ TStepReader }

{ ===========================================================================
  TStepReader.Load  (procedure)
  Parameters:
    const AText: String - the file
  Notes:
    Each "#n = TYPE(...);" or "#n = (A(...) B(...));" of the DATA section is noted (its types and where their arguments are); strings ('' inside) and
    comments are stepped over.
  =========================================================================== }
procedure TStepReader.Load(const AText: String);
var
  P, L, Id, Depth, TStart, AStart, Cnt: Integer;
  T: String;
  Complex: Boolean;

  procedure SkipBlank;
  var
    E: Integer;
  begin
    while (P <= L) and ((S[P] in [' ', #9, #10, #13]) or ((S[P] = '/') and (P < L) and (S[P + 1] = '*'))) do
      if S[P] = '/' then
      begin
        E := PosEx('*/', S, P + 2);
        if E = 0 then
          P := L + 1
        else
          P := E + 2;
      end
      else
        Inc(P);
  end;

  { past a 'string' that starts at At; returns the position of its closing quote }
  function StrEnd(At: Integer): Integer;
  begin
    Result := At + 1;
    while (Result <= L) and not ((S[Result] = '''') and ((Result = L) or (S[Result + 1] <> ''''))) do
      if (S[Result] = '''') and (Result < L) and (S[Result + 1] = '''') then
        Result := Result + 2
      else
        Inc(Result);
  end;

  { past the brackets that start at P (P at '('); returns the position of the closing one }
  function CloseOf(At: Integer): Integer;
  var
    Dp: Integer;
    InStr: Boolean;
  begin
    Dp := 0;
    InStr := False;
    Result := At;
    while Result <= L do
    begin
      if InStr then
      begin
        if S[Result] = '''' then
        begin
          if (Result < L) and (S[Result + 1] = '''') then
            Inc(Result)
          else
            InStr := False;
        end;
      end
      else if S[Result] = '''' then
        InStr := True
      else if S[Result] = '(' then
        Inc(Dp)
      else if S[Result] = ')' then
      begin
        Dec(Dp);
        if Dp = 0 then
          Break;
      end;
      Inc(Result);
    end;
  end;

  procedure Note(AId: Integer; const AType: String; AFrom, ATo: Integer);
  var
    K: Integer;
  begin
    if AId >= Length(Ents) then
      SetLength(Ents, Max(AId + 1, Length(Ents) * 2));
    K := Length(Ents[AId].Types);
    SetLength(Ents[AId].Types, K + 1);
    SetLength(Ents[AId].ArgFrom, K + 1);
    SetLength(Ents[AId].ArgTo, K + 1);
    Ents[AId].Types[K] := AType;
    Ents[AId].ArgFrom[K] := AFrom;
    Ents[AId].ArgTo[K] := ATo;
  end;

begin
  S := UpperCase(AText);
  L := Length(S);
  SetLength(Ents, 1024);
  P := Pos('DATA;', S);
  if P = 0 then
    P := 1;
  Cnt := 0;
  while P <= L do
  begin
    { (how far through the text: the first tenth of the progress) }
    if (Cnt and 4095) = 0 then
      FMesh.Report(P * 10 div Max(L, 1));
    { the next '#' that starts a line's entity }
    while (P <= L) and (S[P] <> '#') do
    begin
      if S[P] = '''' then
        P := StrEnd(P);
      Inc(P);
    end;
    if P > L then
      Break;
    Inc(P);
    Id := 0;
    while (P <= L) and (S[P] in ['0'..'9']) do
    begin
      Id := Id * 10 + Ord(S[P]) - Ord('0');
      Inc(P);
    end;
    SkipBlank;
    if (P <= L) and (S[P] = '=') then
    begin
      Inc(P);
      SkipBlank;
      Complex := (P <= L) and (S[P] = '(');
      if Complex then
      begin
        Depth := CloseOf(P);
        Inc(P);
        while P < Depth do
        begin
          SkipBlank;
          TStart := P;
          while (P < Depth) and (S[P] in ['A'..'Z', '0'..'9', '_']) do
            Inc(P);
          T := Copy(S, TStart, P - TStart);
          SkipBlank;
          if (T <> '') and (P < Depth) and (S[P] = '(') then
          begin
            AStart := P;
            P := CloseOf(P);
            Note(Id, T, AStart + 1, P - 1);
            Inc(P);
          end
          else
            Inc(P);
        end;
        P := Depth + 1;
      end
      else
      begin
        TStart := P;
        while (P <= L) and (S[P] in ['A'..'Z', '0'..'9', '_']) do
          Inc(P);
        T := Copy(S, TStart, P - TStart);
        SkipBlank;
        if (T <> '') and (P <= L) and (S[P] = '(') then
        begin
          AStart := P;
          P := CloseOf(P);
          Note(Id, T, AStart + 1, P - 1);
        end;
      end;
      Inc(Cnt);
    end;
    { to the end of the statement }
    while (P <= L) and (S[P] <> ';') do
    begin
      if S[P] = '''' then
        P := StrEnd(P);
      Inc(P);
    end;
  end;
  SetLength(PtCache, Length(Ents));
  SetLength(PtDone, Length(Ents));
end;

{ ===========================================================================
  TStepReader.ParseArgs  (function)
  Parameters:
    AFrom, ATo: Integer - the text of an argument list (inside its brackets)
  Returns:
    TStepParams - the arguments: #refs, numbers, 'strings', .ENUMS., $ and *, lists (...) and typed values TYPE(...)
  =========================================================================== }
function TStepReader.ParseArgs(AFrom, ATo: Integer): TStepParams;
var
  P: Integer;

  function ParseOne: TStepParam; forward;

  function ParseList: TStepParams;
  var
    N: Integer;
  begin
    SetLength(Result, 0);
    while P <= ATo do
    begin
      while (P <= ATo) and (S[P] in [' ', #9, #10, #13, ',']) do
        Inc(P);
      if (P > ATo) or (S[P] = ')') then
        Break;
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N] := ParseOne;
    end;
  end;

  function ParseOne: TStepParam;
  var
    St: Integer;
    FS: TFormatSettings;
    V: Double;
  begin
    Result := Default(TStepParam);
    if S[P] = '#' then
    begin
      Inc(P);
      St := P;
      while (P <= ATo) and (S[P] in ['0'..'9']) do
        Inc(P);
      Result.Kind := skRef;
      Result.Ref := StrToIntDef(Copy(S, St, P - St), 0);
    end
    else if S[P] = '''' then
    begin
      Inc(P);
      St := P;
      while (P <= ATo) and not ((S[P] = '''') and ((P = ATo) or (S[P + 1] <> ''''))) do
        if (S[P] = '''') and (S[P + 1] = '''') then
          P := P + 2
        else
          Inc(P);
      Result.Kind := skStr;
      Result.Str := Copy(S, St, P - St);
      Inc(P);
    end
    else if S[P] = '.' then
    begin
      Inc(P);
      St := P;
      while (P <= ATo) and (S[P] <> '.') do
        Inc(P);
      Result.Kind := skEnum;
      Result.Str := Copy(S, St, P - St);
      Inc(P);
    end
    else if S[P] = '(' then
    begin
      Inc(P);
      Result.Kind := skList;
      Result.Items := ParseList;
      Inc(P);
    end
    else if S[P] in ['0'..'9', '-', '+'] then
    begin
      St := P;
      while (P <= ATo) and (S[P] in ['0'..'9', '-', '+', '.', 'E']) do
        Inc(P);
      FS := DefaultFormatSettings;
      FS.DecimalSeparator := '.';
      Result.Kind := skNum;
      if TryStrToFloat(Copy(S, St, P - St), V, FS) then
        Result.Num := V;
    end
    else if S[P] in ['A'..'Z', '_'] then
    begin
      St := P;
      while (P <= ATo) and (S[P] in ['A'..'Z', '0'..'9', '_']) do
        Inc(P);
      Result.Kind := skTyped;
      Result.Str := Copy(S, St, P - St);
      while (P <= ATo) and (S[P] in [' ', #9, #10, #13]) do
        Inc(P);
      if (P <= ATo) and (S[P] = '(') then
      begin
        Inc(P);
        Result.Items := ParseList;
        Inc(P);
      end;
    end
    else
    begin
      { ($ or *: nothing) }
      Inc(P);
      Result.Kind := skNone;
    end;
  end;

begin
  P := AFrom;
  Result := ParseList;
end;

{ the first type of an entity ('' none) }
function TStepReader.TypeOf(Id: Integer): String;
begin
  Result := '';
  if (Id > 0) and (Id <= High(Ents)) and (Length(Ents[Id].Types) > 0) then
    Result := Ents[Id].Types[0];
end;

function TStepReader.HasType(Id: Integer; const AType: String): Boolean;
var
  K: Integer;
begin
  Result := False;
  if (Id > 0) and (Id <= High(Ents)) then
    for K := 0 to High(Ents[Id].Types) do
      if Ents[Id].Types[K] = AType then
        Result := True;
end;

{ the arguments of an entity (of the part of a complex one that has the type AType; '' the first part) }
function TStepReader.ArgsOf(Id: Integer; const AType: String): TStepParams;
var
  K: Integer;
begin
  SetLength(Result, 0);
  if (Id > 0) and (Id <= High(Ents)) then
    for K := 0 to High(Ents[Id].Types) do
      if ((AType = '') and (K = 0)) or (Ents[Id].Types[K] = AType) then
        Result := ParseArgs(Ents[Id].ArgFrom[K], Ents[Id].ArgTo[K]);
end;

{ a CARTESIAN_POINT (or a VERTEX_POINT's point) }
function TStepReader.PointOf(Id: Integer): TV3;
var
  A: TStepParams;
  C: array[0..2] of Double;
  K: Integer;
begin
  Result := V3(0, 0, 0);
  if (Id > 0) and (Id <= High(Ents)) then
  begin
    if PtDone[Id] then
      Result := PtCache[Id]
    else
    begin
      if TypeOf(Id) = 'VERTEX_POINT' then
      begin
        A := ArgsOf(Id);
        if (Length(A) >= 2) and (A[1].Kind = skRef) then
          Result := PointOf(A[1].Ref);
      end
      else
      begin
        A := ArgsOf(Id);
        C[0] := 0;
        C[1] := 0;
        C[2] := 0;
        if (Length(A) >= 2) and (A[1].Kind = skList) then
          for K := 0 to Min(2, High(A[1].Items)) do
            C[K] := A[1].Items[K].Num;
        Result := V3(C[0], C[1], C[2]);
      end;
      PtCache[Id] := Result;
      PtDone[Id] := True;
    end;
  end;
end;

{ a DIRECTION (or a VECTOR's direction) }
function TStepReader.DirOf(Id: Integer): TV3;
var
  A: TStepParams;
begin
  Result := V3(0, 0, 1);
  A := ArgsOf(Id);
  if TypeOf(Id) = 'VECTOR' then
  begin
    if (Length(A) >= 2) and (A[1].Kind = skRef) then
      Result := DirOf(A[1].Ref);
  end
  else if (Length(A) >= 2) and (A[1].Kind = skList) and (Length(A[1].Items) >= 3) then
    Result := VUnit(V3(A[1].Items[0].Num, A[1].Items[1].Num, A[1].Items[2].Num));
end;

{ an AXIS2_PLACEMENT_3D (location, axis (Z), ref direction (X)) as a placement }
function TStepReader.PlacementOf(Id: Integer): TM43;
var
  A: TStepParams;
  O, Z, X: TV3;
begin
  A := ArgsOf(Id);
  O := V3(0, 0, 0);
  Z := V3(0, 0, 1);
  X := V3(1, 0, 0);
  if (Length(A) >= 2) and (A[1].Kind = skRef) then
    O := PointOf(A[1].Ref);
  if (Length(A) >= 3) and (A[2].Kind = skRef) then
    Z := DirOf(A[2].Ref);
  if (Length(A) >= 4) and (A[3].Kind = skRef) then
    X := DirOf(A[3].Ref);
  Result := MFrame(O, X, Z);
end;

{ ===========================================================================
  TStepReader.SampleSpline  (function)
  Parameters:
    Id: Integer - a B-spline curve (simple B_SPLINE_CURVE_WITH_KNOTS, or a complex one with RATIONAL_B_SPLINE_CURVE weights)
  Returns:
    TPoly - the curve from the start of its knots to the end, 8 points a span (at least 24)
  =========================================================================== }
function TStepReader.SampleSpline(Id: Integer): TPoly;
var
  Base, Knots, Rat: TStepParams;
  Deg, NCtl, i, k, j, Steps, Span: Integer;
  Ctl: array of TV3;
  W, Kn, Mult: array of Double;
  U, U0, U1, Den, Alpha: Double;
  D: array of TV3;
  Dw: array of Double;
begin
  SetLength(Result, 0);
  if HasType(Id, 'B_SPLINE_CURVE') then
    Base := ArgsOf(Id, 'B_SPLINE_CURVE')
  else
    Base := ArgsOf(Id, 'B_SPLINE_CURVE_WITH_KNOTS');
  if HasType(Id, 'B_SPLINE_CURVE_WITH_KNOTS') then
    Knots := ArgsOf(Id, 'B_SPLINE_CURVE_WITH_KNOTS')
  else
    Knots := Base;
  { simple form: name, degree, points, form, closed, self, mults, knots, spec; complex: B_SPLINE_CURVE(degree, points, ...), ..._WITH_KNOTS(mults, knots, spec) }
  if Length(Base) >= 9 then
  begin
    Deg := System.Round(Base[1].Num);
    for i := 0 to High(Base[2].Items) do
    begin
      SetLength(Ctl, Length(Ctl) + 1);
      Ctl[High(Ctl)] := PointOf(Base[2].Items[i].Ref);
    end;
    SetLength(Mult, Length(Base[6].Items));
    for i := 0 to High(Mult) do
      Mult[i] := Base[6].Items[i].Num;
    SetLength(Kn, 0);
    for i := 0 to High(Base[7].Items) do
      for k := 1 to System.Round(Mult[i]) do
      begin
        SetLength(Kn, Length(Kn) + 1);
        Kn[High(Kn)] := Base[7].Items[i].Num;
      end;
  end
  else if (Length(Base) >= 2) and (Length(Knots) >= 2) then
  begin
    Deg := System.Round(Base[0].Num);
    for i := 0 to High(Base[1].Items) do
    begin
      SetLength(Ctl, Length(Ctl) + 1);
      Ctl[High(Ctl)] := PointOf(Base[1].Items[i].Ref);
    end;
    SetLength(Kn, 0);
    for i := 0 to High(Knots[1].Items) do
      for k := 1 to System.Round(Knots[0].Items[i].Num) do
      begin
        SetLength(Kn, Length(Kn) + 1);
        Kn[High(Kn)] := Knots[1].Items[i].Num;
      end;
  end
  else
    Deg := 0;
  NCtl := Length(Ctl);
  SetLength(W, NCtl);
  for i := 0 to NCtl - 1 do
    W[i] := 1;
  if HasType(Id, 'RATIONAL_B_SPLINE_CURVE') then
  begin
    Rat := ArgsOf(Id, 'RATIONAL_B_SPLINE_CURVE');
    if (Length(Rat) >= 1) and (Rat[0].Kind = skList) then
      for i := 0 to Min(NCtl, Length(Rat[0].Items)) - 1 do
        W[i] := Rat[0].Items[i].Num;
  end;
  { the knots must be degree + points + 1; else the points are taken as a line through them }
  if (Deg < 1) or (NCtl < 2) or (Length(Kn) <> NCtl + Deg + 1) then
    Result := Copy(TPoly(Ctl))
  else
  begin
    U0 := Kn[Deg];
    U1 := Kn[NCtl];
    Steps := EnsureRange((NCtl - Deg) * 8, 16, 200);
    SetLength(Result, Steps + 1);
    SetLength(D, Deg + 1);
    SetLength(Dw, Deg + 1);
    for j := 0 to Steps do
    begin
      U := U0 + (U1 - U0) * j / Steps;
      { the span: Kn[Span] <= U < Kn[Span + 1] }
      Span := Deg;
      while (Span < NCtl - 1) and (U >= Kn[Span + 1]) do
        Inc(Span);
      { de Boor, in homogeneous points }
      for i := 0 to Deg do
      begin
        Dw[i] := W[Span - Deg + i];
        D[i] := VScale(Ctl[Span - Deg + i], Dw[i]);
      end;
      for k := 1 to Deg do
        for i := Deg downto k do
        begin
          Den := Kn[i + 1 + Span - k] - Kn[i + Span - Deg];
          if Abs(Den) < 1E-15 then
            Alpha := 0
          else
            Alpha := (U - Kn[i + Span - Deg]) / Den;
          D[i] := VAdd(VScale(D[i - 1], 1 - Alpha), VScale(D[i], Alpha));
          Dw[i] := Dw[i - 1] * (1 - Alpha) + Dw[i] * Alpha;
        end;
      if Abs(Dw[Deg]) > 1E-15 then
        Result[j] := VScale(D[Deg], 1 / Dw[Deg])
      else
        Result[j] := D[Deg];
    end;
  end;
end;

{ ===========================================================================
  TStepReader.SampleCurve  (function)
  Parameters:
    CurveId: Integer - the edge's curve; const P0, P1: TV3 - the edge's start and end (the same for a whole circle)
    Forward: Boolean - the edge runs the way the curve runs
  Returns:
    TPoly - points from P0 to P1 along the curve (P0 and P1 included)
  =========================================================================== }
function TStepReader.SampleCurve(CurveId: Integer; const P0, P1: TV3; Forward: Boolean): TPoly;
var
  T: String;
  A: TStepParams;
  M, Mi: TM43;
  R1, R2, A0, A1, Sweep, Ang: Double;
  L0, L1: TV3;
  i, N: Integer;
  Sp: TPoly;
begin
  T := TypeOf(CurveId);
  A := ArgsOf(CurveId);
  if ((T = 'SURFACE_CURVE') or (T = 'SEAM_CURVE') or (T = 'TRIMMED_CURVE') or (T = 'INTERSECTION_CURVE')) and (Length(A) >= 2) and (A[1].Kind = skRef) then
    Result := SampleCurve(A[1].Ref, P0, P1, Forward)
  else if ((T = 'CIRCLE') or (T = 'ELLIPSE')) and (Length(A) >= 3) and (A[1].Kind = skRef) then
  begin
    M := PlacementOf(A[1].Ref);
    Mi := MInverse(M);
    R1 := A[2].Num;
    R2 := R1;
    if (T = 'ELLIPSE') and (Length(A) >= 4) then
      R2 := A[3].Num;
    if (R1 <= 0) or (R2 <= 0) then
      R1 := Max(R1, 1E-9);
    L0 := MApply(Mi, P0);
    L1 := MApply(Mi, P1);
    A0 := ArcTan2(L0.Y / Max(R2, 1E-12), L0.X / Max(R1, 1E-12));
    A1 := ArcTan2(L1.Y / Max(R2, 1E-12), L1.X / Max(R1, 1E-12));
    if Forward then
      Sweep := A1 - A0
    else
      Sweep := A0 - A1;
    while Sweep <= 1E-9 do
      Sweep := Sweep + 2 * Pi;
    while Sweep > 2 * Pi + 1E-9 do
      Sweep := Sweep - 2 * Pi;
    if not Forward then
      Sweep := -Sweep;
    { (as many steps as keep the chord within the model's tolerance: 5 to 30 degrees a step) }
    if Max(R1, R2) > FTol then
      Ang := 2 * ArcCos(Max(-1, 1 - FTol / Max(R1, R2)))
    else
      Ang := DegToRad(30);
    Ang := EnsureRange(Ang, DegToRad(5), DegToRad(30));
    N := Max(2, Ceil(Abs(Sweep) / Ang));
    { (a whole circle in a number of steps that is a multiple of 4: its points at the quarters are on it, so its size is right) }
    if Abs(Sweep) > 2 * Pi - 1E-6 then
      N := ((N + 3) div 4) * 4;
    SetLength(Result, N + 1);
    for i := 0 to N do
    begin
      Ang := A0 + Sweep * i / N;
      Result[i] := MApply(M, V3(R1 * Cos(Ang), R2 * Sin(Ang), 0));
    end;
    Result[0] := P0;
    Result[N] := P1;
  end
  else if Pos('B_SPLINE_CURVE', T) = 1 then
  begin
    Sp := SampleSpline(CurveId);
    if Length(Sp) < 2 then
    begin
      SetLength(Result, 2);
      Result[0] := P0;
      Result[1] := P1;
    end
    else
    begin
      { (the whole curve, turned when the edge runs the other way; its ends put on the edge's) }
      SetLength(Result, Length(Sp));
      for i := 0 to High(Sp) do
        if VLen(VSub(Sp[0], P0)) + VLen(VSub(Sp[High(Sp)], P1)) <= VLen(VSub(Sp[0], P1)) + VLen(VSub(Sp[High(Sp)], P0)) then
          Result[i] := Sp[i]
        else
          Result[i] := Sp[High(Sp) - i];
      Result[0] := P0;
      Result[High(Result)] := P1;
    end;
  end
  else
  begin
    SetLength(Result, 2);
    Result[0] := P0;
    Result[1] := P1;
  end;
end;

{ ===========================================================================
  TStepReader.LoopOf  (function)
  Parameters:
    LoopId: Integer - an EDGE_LOOP (or a POLY_LOOP)
  Returns:
    TPoly - its points in order round the loop (the last not the first again)
  =========================================================================== }
function TStepReader.LoopOf(LoopId: Integer): TPoly;
var
  A, Oe, Ec: TStepParams;
  i, k, N: Integer;
  Fwd, Same: Boolean;
  V0, V1: TV3;
  Seg: TPoly;
begin
  SetLength(Result, 0);
  A := ArgsOf(LoopId);
  if (TypeOf(LoopId) = 'POLY_LOOP') and (Length(A) >= 2) then
  begin
    SetLength(Result, Length(A[1].Items));
    for i := 0 to High(A[1].Items) do
      Result[i] := PointOf(A[1].Items[i].Ref);
  end
  else if (Length(A) >= 2) and (A[1].Kind = skList) then
    for i := 0 to High(A[1].Items) do
    begin
      { ORIENTED_EDGE(name, *, *, edge, orientation) > EDGE_CURVE(name, start, end, curve, same sense) }
      Oe := ArgsOf(A[1].Items[i].Ref);
      if (Length(Oe) >= 5) and (Oe[3].Kind = skRef) then
      begin
        Fwd := Oe[4].Str <> 'F';
        Ec := ArgsOf(Oe[3].Ref);
        if (Length(Ec) >= 5) and (Ec[1].Kind = skRef) and (Ec[2].Kind = skRef) then
        begin
          Same := Ec[4].Str <> 'F';
          V0 := PointOf(Ec[1].Ref);
          V1 := PointOf(Ec[2].Ref);
          Seg := SampleCurve(Ec[3].Ref, V0, V1, Same);
          N := Length(Result);
          { (the edge's points in the loop's direction, without its last: the next edge starts there) }
          SetLength(Result, N + Length(Seg) - 1);
          for k := 0 to High(Seg) - 1 do
            if Fwd then
              Result[N + k] := Seg[k]
            else
              Result[N + k] := Seg[High(Seg) - k];
        end;
      end;
    end;
end;

{ ===========================================================================
  TStepReader.SplineSurfOf  (function)
  Parameters:
    Id: Integer - a B_SPLINE_SURFACE_WITH_KNOTS (simple), or a complex one (B_SPLINE_SURFACE, ..._WITH_KNOTS, RATIONAL_B_SPLINE_SURFACE)
  Returns:
    TSplineSurf - Ok False when it cannot be made (the knots do not fit the points)
  =========================================================================== }
function TStepReader.SplineSurfOf(Id: Integer): TSplineSurf;
var
  Base, Kn, Rat: TStepParams;
  PtsAt, MuAt, MvAt, KuAt, KvAt, i, j, k: Integer;
begin
  Result := Default(TSplineSurf);
  if HasType(Id, 'B_SPLINE_SURFACE') then
  begin
    { complex: B_SPLINE_SURFACE(u degree, v degree, points, form, u closed, v closed, self), ..._WITH_KNOTS(u mults, v mults, u knots, v knots, spec) }
    Base := ArgsOf(Id, 'B_SPLINE_SURFACE');
    Kn := ArgsOf(Id, 'B_SPLINE_SURFACE_WITH_KNOTS');
    PtsAt := 2;
    MuAt := 0;
    MvAt := 1;
    KuAt := 2;
    KvAt := 3;
    if Length(Base) >= 3 then
    begin
      Result.DegU := System.Round(Base[0].Num);
      Result.DegV := System.Round(Base[1].Num);
    end;
  end
  else
  begin
    { simple: name, u degree, v degree, points, form, u closed, v closed, self, u mults, v mults, u knots, v knots, spec }
    Base := ArgsOf(Id);
    Kn := Base;
    PtsAt := 3;
    MuAt := 8;
    MvAt := 9;
    KuAt := 10;
    KvAt := 11;
    if Length(Base) >= 4 then
    begin
      Result.DegU := System.Round(Base[1].Num);
      Result.DegV := System.Round(Base[2].Num);
    end;
  end;
  if (Length(Base) > PtsAt) and (Base[PtsAt].Kind = skList) and (Length(Kn) > KvAt) then
  begin
    Result.NU := Length(Base[PtsAt].Items);
    if Result.NU > 0 then
      Result.NV := Length(Base[PtsAt].Items[0].Items);
    SetLength(Result.Pts, Result.NU, Result.NV);
    SetLength(Result.W, Result.NU, Result.NV);
    for i := 0 to Result.NU - 1 do
      for j := 0 to Result.NV - 1 do
      begin
        if j <= High(Base[PtsAt].Items[i].Items) then
          Result.Pts[i][j] := PointOf(Base[PtsAt].Items[i].Items[j].Ref);
        Result.W[i][j] := 1;
      end;
    for i := 0 to High(Kn[KuAt].Items) do
      for k := 1 to System.Round(Kn[MuAt].Items[i].Num) do
      begin
        SetLength(Result.KU, Length(Result.KU) + 1);
        Result.KU[High(Result.KU)] := Kn[KuAt].Items[i].Num;
      end;
    for i := 0 to High(Kn[KvAt].Items) do
      for k := 1 to System.Round(Kn[MvAt].Items[i].Num) do
      begin
        SetLength(Result.KV, Length(Result.KV) + 1);
        Result.KV[High(Result.KV)] := Kn[KvAt].Items[i].Num;
      end;
    if HasType(Id, 'RATIONAL_B_SPLINE_SURFACE') then
    begin
      Rat := ArgsOf(Id, 'RATIONAL_B_SPLINE_SURFACE');
      if (Length(Rat) >= 1) and (Rat[0].Kind = skList) then
        for i := 0 to Min(Result.NU, Length(Rat[0].Items)) - 1 do
          for j := 0 to Min(Result.NV, Length(Rat[0].Items[i].Items)) - 1 do
            Result.W[i][j] := Rat[0].Items[i].Items[j].Num;
    end;
    Result.Ok := (Result.DegU >= 1) and (Result.DegV >= 1) and (Result.NU > Result.DegU) and (Result.NV > Result.DegV) and
      (Length(Result.KU) = Result.NU + Result.DegU + 1) and (Length(Result.KV) = Result.NV + Result.DegV + 1);
    if Result.Ok then
    begin
      Result.U0 := Result.KU[Result.DegU];
      Result.U1 := Result.KU[Result.NU];
      Result.V0 := Result.KV[Result.DegV];
      Result.V1 := Result.KV[Result.NV];
    end;
  end;
end;

{ ===========================================================================
  SurfInvert  (procedure)
  Parameters:
    const S: TSplineSurf - the surface; const P: TV3 - a point on (or near) it
    var U, V: Double - where on the surface it is; Warm: Boolean - U, V hold a good start (the point before it on the loop)
  Notes:
    Without a start the nearest of a 10 x 10 grid of places; then up to eight steps of Gauss-Newton (the slopes measured), kept in the domain. A start
    that lands far from the point (more than the grid's start would) is tried again from the grid.
  =========================================================================== }
procedure SurfInvert(const S: TSplineSurf; const P: TV3; var U, V: Double; Warm: Boolean);
const
  GRID = 10;
var
  i, j, It, Pass: Integer;
  Best, D, Hu, Hv, A11, A12, A22, B1, B2, Det, Du, Dv, U0, V0: Double;
  Q, Su, Sv, E: TV3;
begin
  Hu := (S.U1 - S.U0) * 1E-4;
  Hv := (S.V1 - S.V0) * 1E-4;
  for Pass := 0 to 1 do
    if (Pass = 1) or Warm then
    begin
      if not Warm or (Pass = 1) then
      begin
        Best := MaxDouble;
        U := S.U0;
        V := S.V0;
        for i := 0 to GRID do
          for j := 0 to GRID do
          begin
            Q := SurfAt(S, S.U0 + (S.U1 - S.U0) * i / GRID, S.V0 + (S.V1 - S.V0) * j / GRID);
            D := VLen(VSub(Q, P));
            if D < Best then
            begin
              Best := D;
              U := S.U0 + (S.U1 - S.U0) * i / GRID;
              V := S.V0 + (S.V1 - S.V0) * j / GRID;
            end;
          end;
      end;
      U0 := U;
      V0 := V;
      for It := 1 to 8 do
      begin
        Q := SurfAt(S, U, V);
        E := VSub(P, Q);
        Su := VScale(VSub(SurfAt(S, Min(U + Hu, S.U1), V), SurfAt(S, Max(U - Hu, S.U0), V)), 1 / (Min(U + Hu, S.U1) - Max(U - Hu, S.U0)));
        Sv := VScale(VSub(SurfAt(S, U, Min(V + Hv, S.V1)), SurfAt(S, U, Max(V - Hv, S.V0))), 1 / (Min(V + Hv, S.V1) - Max(V - Hv, S.V0)));
        A11 := VDot(Su, Su);
        A12 := VDot(Su, Sv);
        A22 := VDot(Sv, Sv);
        B1 := VDot(Su, E);
        B2 := VDot(Sv, E);
        Det := A11 * A22 - A12 * A12;
        if Abs(Det) > 1E-20 then
        begin
          Du := (B1 * A22 - B2 * A12) / Det;
          Dv := (A11 * B2 - A12 * B1) / Det;
          U := EnsureRange(U + Du, S.U0, S.U1);
          V := EnsureRange(V + Dv, S.V0, S.V1);
        end;
      end;
      { (a warm start that did not reach the point: the grid next) }
      if (Pass = 0) and (VLen(VSub(SurfAt(S, U, V), P)) <= Max(1E-3, VLen(VSub(SurfAt(S, U0, V0), P)) * 0.5 + 1E-3)) then
        Break;
      Warm := False;
    end;
end;

{ ===========================================================================
  TStepReader.FaceTriangles  (procedure)
  Parameters:
    FaceId: Integer - an ADVANCED_FACE or a FACE_SURFACE
    out Tris: TPoly - its triangles, three points each; out Lines: TPolys - its loops (for the lines drawing)
  Notes:
    See the unit's notes for how each kind of surface is laid flat.
  =========================================================================== }
procedure TStepReader.FaceTrianglesRaw(FaceId: Integer; out Lines: TPolys);
var
  A, Sa, Ba: TStepParams;
  Loops, Flat: TPolys;
  i, k, OuterIdx, N, NA, NB: Integer;
  SurfT: String;
  M, Mi: TM43;
  R, Turn0, Area, BestArea, Nx, Ny, Nz: Double;
  L: TV3;
  Idx: TIntegerDynArray;
  AllPts: TPoly;
  Band: Boolean;
  Normal: TV3;
  Ang0, Ang1: TDoubleDynArray;
  Sa0, Sa1: TPoly;
  Spl: TSplineSurf;
  R2, Semi, ScaleU, ScaleV, PrevV, AccV: Double;
  Uu: Double = 0;
  Vv: Double = 0;
  CanEval: Boolean;
  AllFlat: TPoly;

  { the point of the face's surface at a place of its flat picture (CanEval surfaces only) }
  function EvalFlat(const F: TV3): TV3;
  var
    Au, Av, Rr: Double;
  begin
    if (SurfT = 'CYLINDRICAL_SURFACE') or (SurfT = 'CONICAL_SURFACE') then
    begin
      Au := F.X / R;
      Rr := R;
      if SurfT = 'CONICAL_SURFACE' then
        Rr := R + F.Y * Tan(Semi);
      Result := MApply(M, V3(Rr * Cos(Au), Rr * Sin(Au), F.Y));
    end
    else if SurfT = 'SPHERICAL_SURFACE' then
    begin
      Au := F.X / R;
      Av := F.Y / R;
      Result := MApply(M, V3(R * Cos(Av) * Cos(Au), R * Cos(Av) * Sin(Au), R * Sin(Av)));
    end
    else if SurfT = 'TOROIDAL_SURFACE' then
    begin
      Au := F.X / R;
      Av := F.Y / R2;
      Result := MApply(M, V3((R + R2 * Cos(Av)) * Cos(Au), (R + R2 * Cos(Av)) * Sin(Au), R2 * Sin(Av)));
    end
    else
      Result := SurfAt(Spl, F.X / ScaleU, F.Y / ScaleV);
  end;

  procedure Put(const P: TV3);
  begin
    { (into the reader's buffer, which grows by doubling: FaceTriangles copies out what was put) }
    if FTriN >= Length(FTriBuf) then
      SetLength(FTriBuf, Max(256, Length(FTriBuf) * 2));
    FTriBuf[FTriN] := P;
    Inc(FTriN);
  end;

  { the triangles of a curved face made finer: each split into N x N, the new points put on the surface (N from how far the middle of the
    triangles is from the surface: 1 to 8, no more than about 4000 triangles a face) }
  procedure Refined(const Ix: TIntegerDynArray; const P3, PF: TPoly);
  var
    t, a, b, NT, Nn: Integer;
    Dev, Tol, Diag: Double;
    Lo, Hi: TV3;
    G: array of array of TV3;
    Fa, Fb, Fc: TV3;

    function GridPt(ii, jj: Integer): TV3;
    begin
      Result := G[ii][jj];
    end;

  begin
    NT := Length(Ix) div 3;
    if NT = 0 then
      Exit;     // (nothing to make finer)
    Lo := P3[Ix[0]];
    Hi := Lo;
    for t := 0 to High(P3) do
    begin
      Lo := V3(Min(Lo.X, P3[t].X), Min(Lo.Y, P3[t].Y), Min(Lo.Z, P3[t].Z));
      Hi := V3(Max(Hi.X, P3[t].X), Max(Hi.Y, P3[t].Y), Max(Hi.Z, P3[t].Z));
    end;
    Diag := VLen(VSub(Hi, Lo));
    { (the model's tolerance, not the face's: a small face is not made finer than a large one needs) }
    Tol := Max(FTol, Diag * 0.0004);
    Dev := 0;
    for t := 0 to NT - 1 do
      Dev := Max(Dev, VLen(VSub(EvalFlat(VScale(VAdd(VAdd(PF[Ix[t * 3]], PF[Ix[t * 3 + 1]]), PF[Ix[t * 3 + 2]]), 1 / 3)),
        VScale(VAdd(VAdd(P3[Ix[t * 3]], P3[Ix[t * 3 + 1]]), P3[Ix[t * 3 + 2]]), 1 / 3))));
    Nn := EnsureRange(Ceil(Sqrt(Dev / Tol)), 1, 8);
    Nn := Max(1, Min(Nn, Trunc(Sqrt(4000 / NT))));
    SetLength(G, Nn + 1, Nn + 1);
    for t := 0 to NT - 1 do
    begin
      Fa := PF[Ix[t * 3]];
      Fb := PF[Ix[t * 3 + 1]];
      Fc := PF[Ix[t * 3 + 2]];
      { the points: corners as they are, the others on the surface }
      for a := 0 to Nn do
        for b := 0 to Nn - a do
          if (a = 0) and (b = 0) then
            G[a][b] := P3[Ix[t * 3]]
          else if (a = Nn) and (b = 0) then
            G[a][b] := P3[Ix[t * 3 + 1]]
          else if (a = 0) and (b = Nn) then
            G[a][b] := P3[Ix[t * 3 + 2]]
          else
            G[a][b] := EvalFlat(VAdd(Fa, VAdd(VScale(VSub(Fb, Fa), a / Nn), VScale(VSub(Fc, Fa), b / Nn))));
      for a := 0 to Nn - 1 do
        for b := 0 to Nn - 1 - a do
        begin
          Put(GridPt(a, b));
          Put(GridPt(a + 1, b));
          Put(GridPt(a, b + 1));
          if a + b < Nn - 1 then
          begin
            Put(GridPt(a + 1, b));
            Put(GridPt(a + 1, b + 1));
            Put(GridPt(a, b + 1));
          end;
        end;
    end;
  end;

  { ===========================================================================
    AlignLoops  (nested procedure)
    Parameters:
      PeriodX, PeriodY: Double - a whole turn round the surface along the flat picture's X and Y (0: not round that way)
    Notes:
      Each loop is unrolled from its own first point, so a hole whose first point lies across the seam from the outer loop's comes out a whole turn
      away from it (outside the face: the face was drawn as nearly the whole cylinder). Every loop but the outer one is moved by whole turns to sit
      where the outer loop is (its middle nearest the outer loop's middle).
    =========================================================================== }
  procedure AlignLoops(PeriodX, PeriodY: Double);
  var
    Li, j, Oi: Integer;
    Ox, Oy, Cx, Cy, Dx, Dy: Double;
  begin
    Oi := Max(0, OuterIdx);
    if (Length(Flat) < 2) or (Length(Flat[Oi]) = 0) then
      Exit;     // (one loop: nothing to line up)
    Ox := 0;
    Oy := 0;
    for j := 0 to High(Flat[Oi]) do
    begin
      Ox := Ox + Flat[Oi][j].X;
      Oy := Oy + Flat[Oi][j].Y;
    end;
    Ox := Ox / Length(Flat[Oi]);
    Oy := Oy / Length(Flat[Oi]);
    for Li := 0 to High(Flat) do
      if (Li <> Oi) and (Length(Flat[Li]) > 0) then
      begin
        Cx := 0;
        Cy := 0;
        for j := 0 to High(Flat[Li]) do
        begin
          Cx := Cx + Flat[Li][j].X;
          Cy := Cy + Flat[Li][j].Y;
        end;
        Cx := Cx / Length(Flat[Li]);
        Cy := Cy / Length(Flat[Li]);
        Dx := 0;
        Dy := 0;
        if PeriodX > 1E-12 then
          Dx := System.Round((Ox - Cx) / PeriodX) * PeriodX;
        if PeriodY > 1E-12 then
          Dy := System.Round((Oy - Cy) / PeriodY) * PeriodY;
        if (Dx <> 0) or (Dy <> 0) then
          for j := 0 to High(Flat[Li]) do
          begin
            Flat[Li][j].X := Flat[Li][j].X + Dx;
            Flat[Li][j].Y := Flat[Li][j].Y + Dy;
          end;
      end;
  end;

  { the turn round the axis of a loop's points, made continuous (no jump of a whole turn) }
  function Unwrapped(const Lp: TPoly; out TotalTurn: Double): TPoly;
  var
    j: Integer;
    Lc: TV3;
    An, Pr, Acc: Double;
  begin
    SetLength(Result, Length(Lp));
    Pr := 0;
    Acc := 0;
    for j := 0 to High(Lp) do
    begin
      Lc := MApply(Mi, Lp[j]);
      An := ArcTan2(Lc.Y, Lc.X);
      if j = 0 then
        Acc := An
      else
      begin
        while An - Pr > Pi do
          An := An - 2 * Pi;
        while An - Pr < -Pi do
          An := An + 2 * Pi;
        Acc := Acc + (An - Pr);
      end;
      Pr := An;
      Result[j] := V3(Acc, Lc.Z, 0);
    end;
    { (back to the start: the whole loop's turn) }
    if Length(Lp) > 1 then
    begin
      Lc := MApply(Mi, Lp[0]);
      An := ArcTan2(Lc.Y, Lc.X);
      while An - Pr > Pi do
        An := An - 2 * Pi;
      while An - Pr < -Pi do
        An := An + 2 * Pi;
      TotalTurn := Acc + (An - Pr) - Result[0].X;
    end
    else
      TotalTurn := 0;
  end;

  { a loop of a band as a run round the axis: its points in the order the angle grows (from the first loop's first point, 0 .. 2 pi), the first
    again at the end (angle + 2 pi) }
  procedure SeqOf(Li: Integer; out Angs: TDoubleDynArray; out Seq: TPoly);
  var
    j, Nn, Start, Dir: Integer;
    Ref, An: Double;
    Lc: TV3;
    Ang: TDoubleDynArray;
    Tt: Double;
  begin
    Nn := Length(Loops[Li]);
    Lc := MApply(Mi, Loops[0][0]);
    Ref := ArcTan2(Lc.Y, Lc.X);
    SetLength(Ang, Nn);
    for j := 0 to Nn - 1 do
    begin
      Lc := MApply(Mi, Loops[Li][j]);
      An := ArcTan2(Lc.Y, Lc.X) - Ref;
      while An < 0 do
        An := An + 2 * Pi;
      while An >= 2 * Pi do
        An := An - 2 * Pi;
      Ang[j] := An;
    end;
    Unwrapped(Loops[Li], Tt);
    if Tt >= 0 then
      Dir := 1
    else
      Dir := -1;
    Start := 0;
    for j := 1 to Nn - 1 do
      if Ang[j] < Ang[Start] then
        Start := j;
    SetLength(Seq, Nn + 1);
    SetLength(Angs, Nn + 1);
    for j := 0 to Nn - 1 do
    begin
      Seq[j] := Loops[Li][((Start + Dir * j) mod Nn + Nn) mod Nn];
      Angs[j] := Ang[((Start + Dir * j) mod Nn + Nn) mod Nn];
      { (a point past the turn back to 0 counts after 2 pi) }
      if (j > 0) and (Angs[j] < Angs[j - 1] - Pi) then
        Angs[j] := Angs[j] + 2 * Pi;
    end;
    Seq[Nn] := Seq[0];
    Angs[Nn] := Angs[0] + 2 * Pi;
  end;

begin
  FTriN := 0;
  SetLength(Lines, 0);
  A := ArgsOf(FaceId);
  if (Length(A) < 3) or (A[1].Kind <> skList) then
    Exit;     // (not a face with bounds)
  { the loops; the outer one first }
  OuterIdx := -1;
  for i := 0 to High(A[1].Items) do
  begin
    Ba := ArgsOf(A[1].Items[i].Ref);
    if (Length(Ba) >= 2) and (Ba[1].Kind = skRef) then
    begin
      SetLength(Loops, Length(Loops) + 1);
      Loops[High(Loops)] := LoopOf(Ba[1].Ref);
      if (TypeOf(A[1].Items[i].Ref) = 'FACE_OUTER_BOUND') and (OuterIdx < 0) then
        OuterIdx := High(Loops);
    end;
  end;
  for i := High(Loops) downto 0 do
    if Length(Loops[i]) < 2 then
    begin
      for k := i to High(Loops) - 1 do
        Loops[k] := Loops[k + 1];
      SetLength(Loops, Length(Loops) - 1);
      if OuterIdx = i then
        OuterIdx := -1
      else if OuterIdx > i then
        Dec(OuterIdx);
    end;
  Lines := Copy(Loops);
  if Length(Loops) = 0 then
    Exit;     // (no loop with points)
  SurfT := '';
  M := MIdent;
  R := 1;
  if A[2].Kind = skRef then
  begin
    SurfT := TypeOf(A[2].Ref);
    Sa := ArgsOf(A[2].Ref);
    if (Length(Sa) >= 2) and (Sa[1].Kind = skRef) then
      M := PlacementOf(Sa[1].Ref);
    if (Length(Sa) >= 3) and (Sa[2].Kind = skNum) then
      R := Max(Sa[2].Num, 1E-9);
    R2 := 1;
    Semi := 0;
    if (Length(Sa) >= 4) and (Sa[3].Kind = skNum) then
    begin
      R2 := Max(Sa[3].Num, 1E-9);
      { (a cone's half angle: radians, or degrees when it could not be radians) }
      Semi := Sa[3].Num;
      if Abs(Semi) > Pi / 2 then
        Semi := DegToRad(Semi);
    end;
  end;
  Mi := MInverse(M);
  CanEval := (SurfT = 'CYLINDRICAL_SURFACE') or (SurfT = 'CONICAL_SURFACE') or (SurfT = 'SPHERICAL_SURFACE') or (SurfT = 'TOROIDAL_SURFACE');
  if (A[2].Kind = skRef) and ((Pos('B_SPLINE_SURFACE', SurfT) = 1) or HasType(A[2].Ref, 'B_SPLINE_SURFACE')) then
  begin
    Spl := SplineSurfOf(A[2].Ref);
    CanEval := Spl.Ok;
    if CanEval then
    begin
      SurfT := 'B_SPLINE_SURFACE';
      { (how long the surface is along U and along V, for a flat picture of its proportions) }
      ScaleU := 0;
      ScaleV := 0;
      for i := 0 to 7 do
      begin
        ScaleU := ScaleU + VLen(VSub(SurfAt(Spl, Spl.U0 + (Spl.U1 - Spl.U0) * (i + 1) / 8, (Spl.V0 + Spl.V1) / 2), SurfAt(Spl, Spl.U0 + (Spl.U1 - Spl.U0) * i / 8, (Spl.V0 + Spl.V1) / 2)));
        ScaleV := ScaleV + VLen(VSub(SurfAt(Spl, (Spl.U0 + Spl.U1) / 2, Spl.V0 + (Spl.V1 - Spl.V0) * (i + 1) / 8), SurfAt(Spl, (Spl.U0 + Spl.U1) / 2, Spl.V0 + (Spl.V1 - Spl.V0) * i / 8)));
      end;
      ScaleU := Max(ScaleU, 1E-6) / Max(Spl.U1 - Spl.U0, 1E-12);
      ScaleV := Max(ScaleV, 1E-6) / Max(Spl.V1 - Spl.V0, 1E-12);
    end;
  end;
  SetLength(Flat, Length(Loops));
  Band := False;
  if (SurfT = 'CYLINDRICAL_SURFACE') or (SurfT = 'CONICAL_SURFACE') then
  begin
    for i := 0 to High(Loops) do
    begin
      Flat[i] := Unwrapped(Loops[i], Turn0);
      for k := 0 to High(Flat[i]) do
        Flat[i][k].X := Flat[i][k].X * R;
      if Abs(Turn0) > Pi then
        Band := True;
    end;
    { (holes unrolled across the seam are brought back beside the outer loop) }
    if not Band then
      AlignLoops(2 * Pi * R, 0);
    { a band round the whole axis (two loops, each a whole turn): joined loop to loop by their turn }
    if Band and (Length(Loops) = 2) then
    begin
      SeqOf(0, Ang0, Sa0);
      SeqOf(1, Ang1, Sa1);
      NA := Length(Sa0) - 1;
      NB := Length(Sa1) - 1;
      i := 0;
      k := 0;
      while (i < NA) or (k < NB) do
      begin
        if (k >= NB) or ((i < NA) and (Ang0[i + 1] <= Ang1[k + 1])) then
        begin
          Put(Sa0[i]);
          Put(Sa0[i + 1]);
          Put(Sa1[k]);
          Inc(i);
        end
        else
        begin
          Put(Sa0[i]);
          Put(Sa1[k + 1]);
          Put(Sa1[k]);
          Inc(k);
        end;
      end;
      Exit;     // (the band is made)
    end;
  end
  else if SurfT = 'SPHERICAL_SURFACE' then
  begin
    for i := 0 to High(Loops) do
    begin
      Flat[i] := Unwrapped(Loops[i], Turn0);
      for k := 0 to High(Flat[i]) do
      begin
        L := MApply(Mi, Loops[i][k]);
        Flat[i][k] := V3(Flat[i][k].X * R, R * ArcTan2(L.Z, Sqrt(L.X * L.X + L.Y * L.Y)), 0);
      end;
    end;
    AlignLoops(2 * Pi * R, 0);
  end
  else if SurfT = 'TOROIDAL_SURFACE' then
  begin
    { round the axis (u, times the large radius) and round the tube (v, times the small one), both made continuous }
    for i := 0 to High(Loops) do
    begin
      Flat[i] := Unwrapped(Loops[i], Turn0);
      PrevV := 0;
      AccV := 0;
      for k := 0 to High(Flat[i]) do
      begin
        L := MApply(Mi, Loops[i][k]);
        Vv := ArcTan2(L.Z, Sqrt(L.X * L.X + L.Y * L.Y) - R);
        if k = 0 then
          AccV := Vv
        else
        begin
          while Vv - PrevV > Pi do
            Vv := Vv - 2 * Pi;
          while Vv - PrevV < -Pi do
            Vv := Vv + 2 * Pi;
          AccV := AccV + (Vv - PrevV);
        end;
        PrevV := Vv;
        Flat[i][k] := V3(Flat[i][k].X * R, AccV * R2, 0);
      end;
    end;
    AlignLoops(2 * Pi * R, 2 * Pi * R2);
  end
  else if SurfT = 'B_SPLINE_SURFACE' then
  begin
    for i := 0 to High(Loops) do
    begin
      SetLength(Flat[i], Length(Loops[i]));
      for k := 0 to High(Loops[i]) do
      begin
        { (each point starts from the one before it: they are close) }
        SurfInvert(Spl, Loops[i][k], Uu, Vv, k > 0);
        Flat[i][k] := V3(Uu * ScaleU, Vv * ScaleV, 0);
      end;
    end;
  end
  else
  begin
    { a plane: its own axes; any other surface: the plane that fits the outer loop (Newell) }
    if SurfT <> 'PLANE' then
    begin
      Nx := 0;
      Ny := 0;
      Nz := 0;
      k := Max(0, OuterIdx);
      N := Length(Loops[k]);
      for i := 0 to N - 1 do
      begin
        Nx := Nx + (Loops[k][i].Y - Loops[k][(i + 1) mod N].Y) * (Loops[k][i].Z + Loops[k][(i + 1) mod N].Z);
        Ny := Ny + (Loops[k][i].Z - Loops[k][(i + 1) mod N].Z) * (Loops[k][i].X + Loops[k][(i + 1) mod N].X);
        Nz := Nz + (Loops[k][i].X - Loops[k][(i + 1) mod N].X) * (Loops[k][i].Y + Loops[k][(i + 1) mod N].Y);
      end;
      Normal := V3(Nx, Ny, Nz);
      if VLen(Normal) < 1E-12 then
        Normal := V3(0, 0, 1);
      M := MFrame(Loops[k][0], V3(1, 0, 0), Normal);
      Mi := MInverse(M);
    end;
    for i := 0 to High(Loops) do
    begin
      SetLength(Flat[i], Length(Loops[i]));
      for k := 0 to High(Loops[i]) do
      begin
        L := MApply(Mi, Loops[i][k]);
        Flat[i][k] := V3(L.X, L.Y, 0);
      end;
    end;
  end;
  { the outer loop first (the one marked so, else the largest) }
  if OuterIdx < 0 then
  begin
    BestArea := -1;
    for i := 0 to High(Flat) do
    begin
      Area := 0;
      N := Length(Flat[i]);
      for k := 0 to N - 1 do
        Area := Area + Flat[i][k].X * Flat[i][(k + 1) mod N].Y - Flat[i][(k + 1) mod N].X * Flat[i][k].Y;
      if Abs(Area) > BestArea then
      begin
        BestArea := Abs(Area);
        OuterIdx := i;
      end;
    end;
  end;
  if OuterIdx > 0 then
  begin
    AllPts := Flat[0];
    Flat[0] := Flat[OuterIdx];
    Flat[OuterIdx] := AllPts;
    AllPts := Loops[0];
    Loops[0] := Loops[OuterIdx];
    Loops[OuterIdx] := AllPts;
  end;
  Triangulate(Flat, Idx);
  SetLength(AllPts, 0);
  SetLength(AllFlat, 0);
  for i := 0 to High(Loops) do
    for k := 0 to High(Loops[i]) do
    begin
      SetLength(AllPts, Length(AllPts) + 1);
      AllPts[High(AllPts)] := Loops[i][k];
      SetLength(AllFlat, Length(AllFlat) + 1);
      AllFlat[High(AllFlat)] := Flat[i][k];
    end;
  if CanEval then
    Refined(Idx, AllPts, AllFlat)
  else
    for i := 0 to High(Idx) do
      Put(AllPts[Idx[i]]);
end;

{ ===========================================================================
  TStepReader.FaceTriangles  (procedure)
  Parameters:
    FaceId: Integer - a face; out Tris: TPoly - its triangles, three points each; out Lines: TPolys - its loops
  Notes:
    FaceTrianglesRaw puts the triangles in a buffer of the reader that keeps its size from face to face (no growing one point at a time).
  =========================================================================== }
procedure TStepReader.FaceTriangles(FaceId: Integer; out Tris: TPoly; out Lines: TPolys);
begin
  FaceTrianglesRaw(FaceId, Lines);
  SetLength(Tris, FTriN);
  if FTriN > 0 then
    Move(FTriBuf[0], Tris[0], FTriN * SizeOf(TV3));
end;

{ ===========================================================================
  TStepReader.Build  (function)
  Parameters:
    AMesh: TMesh3D - where the triangles and lines go
  Returns:
    Integer - the faces made (each use of a part counted)
  Notes:
    The representations, their faces and their uses (see the unit's notes).
  =========================================================================== }
function TStepReader.Build(AMesh: TMesh3D): Integer;
var
  Id, i, k, j, G, NG: Integer;
  T: String;
  A, Rr, Idt: TStepParams;
  Group: array of Integer;           // representation -> its group (union of the ones joined without a move)
  FaceGroup: array of Integer;       // face -> the group whose items reach it (-1 none)
  ParentOf: array of array of Integer;   // group -> the groups it is placed in
  MoveOf: array of array of TM43;    // and the placement into each
  Inst: array of array of TM43;      // group -> its placements in the whole
  InstDone: array of Boolean;
  Tris: TPoly;
  Lines: TPolys;
  Ms: array of TM43;
  P0, P1, P2: Integer;
  Rep1, Rep2: Integer;
  M1, M2: TM43;
  AnyReached: Boolean;
  NFaces, DoneFaces: Integer;
  First: Boolean;
  Vp, BoxLo, BoxHi: TV3;
  ColOf: array of Integer;           // B9d4: an entity's own colour (a styled item's), -1 none
  FaceCol: array of Integer;         // a face's colour: its own, else of the solid or shell that holds it
  Sty: TStepParams;
  Cl: Integer;

  function Find(X: Integer): Integer;
  begin
    Result := X;
    while Group[Result] <> Result do
      Result := Group[Result];
  end;

  procedure Join(X, Y: Integer);
  var
    Fx, Fy: Integer;
  begin
    if (X > 0) and (Y > 0) and (X <= High(Group)) and (Y <= High(Group)) then
    begin
      Fx := Find(X);
      Fy := Find(Y);
      if Fx <> Fy then
        Group[Fx] := Fy;
    end;
  end;

  { the faces reached from an item (a brep, a shell, a face, a list of them) given to group Gr; Col the colour of what holds them (-1 none):
    a face takes its own colour, else that }
  procedure Reach(ItemId, Gr, Depth, Col: Integer);
  var
    Ia: TStepParams;
    Ty: String;
    q, r: Integer;
  begin
    if (ItemId <= 0) or (ItemId > High(Ents)) or (Depth > 6) then
      Exit;     // (not an entity, or too deep)
    Ty := TypeOf(ItemId);
    if ColOf[ItemId] >= 0 then
      Col := ColOf[ItemId];
    if (Ty = 'ADVANCED_FACE') or (Ty = 'FACE_SURFACE') then
    begin
      if FaceGroup[ItemId] < 0 then
        FaceGroup[ItemId] := Gr;
      if FaceCol[ItemId] < 0 then
        FaceCol[ItemId] := Col;
    end
    else if (Ty = 'MANIFOLD_SOLID_BREP') or (Ty = 'BREP_WITH_VOIDS') or (Ty = 'SHELL_BASED_SURFACE_MODEL') or (Ty = 'CLOSED_SHELL') or (Ty = 'OPEN_SHELL') or
            (Ty = 'ORIENTED_CLOSED_SHELL') or (Ty = 'CONNECTED_FACE_SET') or (Ty = 'FACETED_BREP') then
    begin
      Ia := ArgsOf(ItemId);
      for q := 1 to High(Ia) do
        if Ia[q].Kind = skRef then
          Reach(Ia[q].Ref, Gr, Depth + 1, Col)
        else if Ia[q].Kind = skList then
          for r := 0 to High(Ia[q].Items) do
            if Ia[q].Items[r].Kind = skRef then
              Reach(Ia[q].Items[r].Ref, Gr, Depth + 1, Col);
    end;
  end;

  { the colour a presentation style comes to (COLOUR_RGB or a named draughting colour), looked for through what it refers to; -1 none }
  function ColourIn(Id, Depth: Integer): Integer;
  var
    Ca: TStepParams;
    Ty, Nm: String;

    function InParams(const Ps: TStepParams): Integer;
    var
      q: Integer;
    begin
      Result := -1;
      for q := 0 to High(Ps) do
        if Result < 0 then
        begin
          if Ps[q].Kind = skRef then
            Result := ColourIn(Ps[q].Ref, Depth + 1)
          else if Ps[q].Kind in [skList, skTyped] then
            Result := InParams(Ps[q].Items);
        end;
    end;

  begin
    Result := -1;
    if (Id > 0) and (Id <= High(Ents)) and (Depth <= 10) then
    begin
      Ty := TypeOf(Id);
      Ca := ArgsOf(Id);
      if (Ty = 'COLOUR_RGB') and (Length(Ca) >= 4) then
        Result := RGBToColour(System.Round(EnsureRange(Ca[1].Num, 0, 1) * 255), System.Round(EnsureRange(Ca[2].Num, 0, 1) * 255),
          System.Round(EnsureRange(Ca[3].Num, 0, 1) * 255))
      else if (Ty = 'DRAUGHTING_PRE_DEFINED_COLOUR') and (Length(Ca) >= 1) then
      begin
        Nm := LowerCase(Ca[0].Str);
        if Nm = 'red' then
          Result := RGBToColour(255, 0, 0)
        else if Nm = 'green' then
          Result := RGBToColour(0, 255, 0)
        else if Nm = 'blue' then
          Result := RGBToColour(0, 0, 255)
        else if Nm = 'yellow' then
          Result := RGBToColour(255, 255, 0)
        else if Nm = 'magenta' then
          Result := RGBToColour(255, 0, 255)
        else if Nm = 'cyan' then
          Result := RGBToColour(0, 255, 255)
        else if Nm = 'black' then
          Result := RGBToColour(0, 0, 0)
        else if Nm = 'white' then
          Result := RGBToColour(255, 255, 255);
      end
      else if (Ty <> 'CARTESIAN_POINT') and (Ty <> 'ADVANCED_FACE') and (Ty <> 'MANIFOLD_SOLID_BREP') and (Pos('REPRESENTATION', Ty) = 0) then
        Result := InParams(Ca);
    end;
  end;

  { the placements of a group in the whole (memo; a loop of uses stops at none) }
  function InstancesOf(Gr: Integer; Depth: Integer): Integer;
  var
    q, r, Pg: Integer;
    Sub: array of TM43;
  begin
    if not InstDone[Gr] then
    begin
      InstDone[Gr] := True;
      SetLength(Inst[Gr], 0);
      if (Length(ParentOf[Gr]) = 0) or (Depth > 20) then
      begin
        SetLength(Inst[Gr], 1);
        Inst[Gr][0] := MIdent;
      end
      else
        for q := 0 to High(ParentOf[Gr]) do
        begin
          Pg := ParentOf[Gr][q];
          InstancesOf(Pg, Depth + 1);
          Sub := Inst[Pg];
          for r := 0 to High(Sub) do
          begin
            SetLength(Inst[Gr], Length(Inst[Gr]) + 1);
            Inst[Gr][High(Inst[Gr])] := MThen(MoveOf[Gr][q], Sub[r]);
          end;
        end;
    end;
    Result := Length(Inst[Gr]);
  end;

begin
  Result := 0;
  NG := Length(Ents);
  SetLength(Group, NG);
  for i := 0 to NG - 1 do
    Group[i] := i;
  SetLength(FaceGroup, NG);
  for i := 0 to NG - 1 do
    FaceGroup[i] := -1;
  { the colours of styled items (a face's, a solid's ...): an overriding style after the others }
  SetLength(ColOf, NG);
  SetLength(FaceCol, NG);
  for i := 0 to NG - 1 do
  begin
    ColOf[i] := -1;
    FaceCol[i] := -1;
  end;
  for k := 0 to 1 do
    for Id := 1 to NG - 1 do
      if ((k = 0) and HasType(Id, 'STYLED_ITEM') and not HasType(Id, 'OVER_RIDING_STYLED_ITEM')) or ((k = 1) and HasType(Id, 'OVER_RIDING_STYLED_ITEM')) then
      begin
        if k = 0 then
          Sty := ArgsOf(Id, 'STYLED_ITEM')
        else
          Sty := ArgsOf(Id, 'OVER_RIDING_STYLED_ITEM');
        if (Length(Sty) >= 3) and (Sty[2].Kind = skRef) and (Sty[2].Ref > 0) and (Sty[2].Ref < NG) then
        begin
          Cl := -1;
          if Sty[1].Kind = skList then
            for j := 0 to High(Sty[1].Items) do
              if (Cl < 0) and (Sty[1].Items[j].Kind = skRef) then
                Cl := ColourIn(Sty[1].Items[j].Ref, 0);
          if Cl >= 0 then
            ColOf[Sty[2].Ref] := Cl;
        end;
      end;
  { representations joined without a move are one }
  for Id := 1 to NG - 1 do
    if HasType(Id, 'SHAPE_REPRESENTATION_RELATIONSHIP') and not HasType(Id, 'REPRESENTATION_RELATIONSHIP_WITH_TRANSFORMATION') then
    begin
      if HasType(Id, 'REPRESENTATION_RELATIONSHIP') then
        A := ArgsOf(Id, 'REPRESENTATION_RELATIONSHIP')
      else
        A := ArgsOf(Id, 'SHAPE_REPRESENTATION_RELATIONSHIP');
      if (Length(A) >= 4) and (A[2].Kind = skRef) and (A[3].Kind = skRef) then
        Join(A[2].Ref, A[3].Ref);
    end;
  { the faces of each representation's items }
  for Id := 1 to NG - 1 do
  begin
    T := TypeOf(Id);
    if (Length(T) > 14) and (Copy(T, Length(T) - 13, 14) = 'REPRESENTATION') and (Pos('RELATIONSHIP', T) = 0) then
    begin
      A := ArgsOf(Id);
      if (Length(A) >= 2) and (A[1].Kind = skList) then
        for k := 0 to High(A[1].Items) do
          if A[1].Items[k].Kind = skRef then
            Reach(A[1].Items[k].Ref, Find(Id), 0, -1);
    end;
  end;
  { the uses: child representation placed in the parent by an item defined transformation }
  SetLength(ParentOf, NG);
  SetLength(MoveOf, NG);
  for Id := 1 to NG - 1 do
    if HasType(Id, 'REPRESENTATION_RELATIONSHIP_WITH_TRANSFORMATION') then
    begin
      Rr := ArgsOf(Id, 'REPRESENTATION_RELATIONSHIP');
      A := ArgsOf(Id, 'REPRESENTATION_RELATIONSHIP_WITH_TRANSFORMATION');
      if (Length(Rr) >= 4) and (Rr[2].Kind = skRef) and (Rr[3].Kind = skRef) and (Length(A) >= 1) and (A[0].Kind = skRef) then
      begin
        Rep1 := Find(Rr[2].Ref);
        Rep2 := Find(Rr[3].Ref);
        Idt := ArgsOf(A[0].Ref);
        M1 := MIdent;
        M2 := MIdent;
        if (Length(Idt) >= 4) and (Idt[2].Kind = skRef) and (Idt[3].Kind = skRef) then
        begin
          M1 := PlacementOf(Idt[2].Ref);
          M2 := PlacementOf(Idt[3].Ref);
        end;
        if Rep1 <> Rep2 then
        begin
          j := Length(ParentOf[Rep1]);
          SetLength(ParentOf[Rep1], j + 1);
          SetLength(MoveOf[Rep1], j + 1);
          ParentOf[Rep1][j] := Rep2;
          { (a point of the child: out of its item 1's axes into the parent's item 2 axes) }
          MoveOf[Rep1][j] := MThen(MInverse(M1), M2);
        end;
      end;
    end;
  SetLength(Inst, NG);
  SetLength(InstDone, NG);
  { the model's tolerance: 1/2000 of the size of the box round its corners (at least 0.002 file units), the faces counted for the progress }
  NFaces := 0;
  First := True;
  for Id := 1 to NG - 1 do
  begin
    T := TypeOf(Id);
    if T = 'VERTEX_POINT' then
    begin
      Vp := PointOf(Id);
      if First then
      begin
        BoxLo := Vp;
        BoxHi := Vp;
        First := False;
      end
      else
      begin
        BoxLo := V3(Min(BoxLo.X, Vp.X), Min(BoxLo.Y, Vp.Y), Min(BoxLo.Z, Vp.Z));
        BoxHi := V3(Max(BoxHi.X, Vp.X), Max(BoxHi.Y, Vp.Y), Max(BoxHi.Z, Vp.Z));
      end;
    end
    else if (T = 'ADVANCED_FACE') or (T = 'FACE_SURFACE') then
      Inc(NFaces);
  end;
  if not First then
    FTol := Max(0.002, VLen(VSub(BoxHi, BoxLo)) / 2000);
  DoneFaces := 0;
  { (faces no representation reaches are drawn only when none is reached at all: a file of bare faces) }
  AnyReached := False;
  for Id := 1 to NG - 1 do
    if FaceGroup[Id] >= 0 then
      AnyReached := True;
  { each face: made once, placed as often as its group is used }
  for Id := 1 to NG - 1 do
  begin
    T := TypeOf(Id);
    if ((T = 'ADVANCED_FACE') or (T = 'FACE_SURFACE')) and ((FaceGroup[Id] >= 0) or not AnyReached) then
    begin
      Inc(DoneFaces);
      FMesh.Report(10 + DoneFaces * 80 div Max(NFaces, 1));
      G := FaceGroup[Id];
      if G >= 0 then
      begin
        InstancesOf(G, 0);
        Ms := Inst[G];
      end
      else
      begin
        SetLength(Ms, 1);
        Ms[0] := MIdent;
      end;
      FaceTriangles(Id, Tris, Lines);
      for j := 0 to High(Ms) do
      begin
        k := 0;
        while k + 2 <= High(Tris) do
        begin
          P0 := AMesh.AddPtV(MApply(Ms[j], Tris[k]));
          P1 := AMesh.AddPtV(MApply(Ms[j], Tris[k + 1]));
          P2 := AMesh.AddPtV(MApply(Ms[j], Tris[k + 2]));
          if FaceCol[Id] >= 0 then
            AMesh.AddTri(P0, P1, P2, FaceCol[Id])
          else
            AMesh.AddTri(P0, P1, P2, ColOf[Id]);
          k := k + 3;
        end;
        for i := 0 to High(Lines) do
          for k := 0 to High(Lines[i]) do
          begin
            P0 := AMesh.AddPtV(MApply(Ms[j], Lines[i][k]));
            P1 := AMesh.AddPtV(MApply(Ms[j], Lines[i][(k + 1) mod Length(Lines[i])]));
            AMesh.AddEdge(P0, P1);
          end;
        Inc(Result);
      end;
    end;
  end;
end;

{ ===========================================================================
  StepToMesh  (function)
  =========================================================================== }
function StepToMesh(const AText: String; AMesh: TMesh3D): Integer;
var
  R: TStepReader;
begin
  R := TStepReader.Create;
  try
    R.FMesh := AMesh;
    R.FTol := 0.01;
    R.Load(AText);
    Result := R.Build(AMesh);
  finally
    R.Free;
  end;
end;

end.
