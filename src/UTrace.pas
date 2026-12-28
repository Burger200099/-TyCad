// SPDX-License-Identifier: LGPL-2.1-or-later
unit UTrace;

{ Trace: turns a picture of a drawing (a screenshot of a symbol, say) into lines, polygons and circles.

  Only black against white is traced. The picture is made grey first and cut to 4 bits (16 levels, 0 black to 15 white); the pixels at TraceBlackLevel or darker are the ink.
  The ink is thinned to a one pixel wide skeleton (Zhang and Suen), the skeleton is followed from end to end and junction to junction, and each path is made into:
    - a circle, when the path closes on itself and every pixel of it is about the same distance from one point (a least squares fit);
    - a polygon (closed), when it closes on itself some other way, with its corners found by the Douglas and Peucker simplification;
    - a line, when it is straight, or an open polygon, when it bends.
  Paths that meet at a junction are given the same end point, and sides within a pixel or so of horizontal or vertical are made so.
  Arcs are not recognised: they come out as polylines. Filled areas are thinned to their middle.

  This unit only works on pixels. UView turns the result into drawing objects.

  Licence: LGPL 2.1 or later, as the rest of this port. }

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, Graphics, IntfGraphics, FPImage;

const
  TraceBlackLevel = 6;          // the levels 0..6 of 15 (a grey of up to about 111 of 255) are ink
  TraceSimplifyTol = 1.4;       // pixels a path may be from the straight side that stands for it
  TraceSnapTol = 1.2;           // pixels off horizontal or vertical that are made level or plumb

type
  TTracePoint = record
    X, Y: Double;
  end;
  TTracePoints = array of TTracePoint;
  TTraceCircle = record
    Cx, Cy, R: Double;
  end;
  TTracePoly = record
    Pts: TTracePoints;
    Closed: Boolean;
  end;

  { TTraceResult: what was found, in pixels of the picture (the centre of the top left pixel is 0.5, 0.5) }
  TTraceResult = class
  public
    Width, Height: Integer;
    Lines: array of array[0..1] of TTracePoint;
    Polys: array of TTracePoly;
    Circles: array of TTraceCircle;
    InkPixels: Integer;
    procedure Clear;
    procedure AddLine(const A, B: TTracePoint);
    procedure AddPoly(const Pts: TTracePoints; Closed: Boolean);
    procedure AddCircle(Cx, Cy, R: Double);
    function Total: Integer;
  end;

{ a point of a trace }
function TracePoint(X, Y: Double): TTracePoint;

{ the picture as 4 bit grey: Levels[y * W + x] is 0 (black) to 15 (white); transparent pixels are white }
procedure GreyLevels4(Bmp: TBitmap; out Levels: TBytes; out W, H: Integer);

{ trace the levels: the result is filled in (cleared first) }
procedure TraceLevels(const Levels: TBytes; W, H: Integer; Res: TTraceResult);

{ both of the above }
procedure TraceBitmap(Bmp: TBitmap; Res: TTraceResult);

implementation

function TracePoint(X, Y: Double): TTracePoint;
begin
  Result.X := X;
  Result.Y := Y;
end;

{ ==== TTraceResult ==== }

procedure TTraceResult.Clear;
begin
  SetLength(Lines, 0);
  SetLength(Polys, 0);
  SetLength(Circles, 0);
  InkPixels := 0;
end;

procedure TTraceResult.AddLine(const A, B: TTracePoint);
var
  n: Integer;
begin
  n := Length(Lines);
  SetLength(Lines, n + 1);
  Lines[n][0] := A;
  Lines[n][1] := B;
end;

procedure TTraceResult.AddPoly(const Pts: TTracePoints; Closed: Boolean);
var
  n: Integer;
begin
  n := Length(Polys);
  SetLength(Polys, n + 1);
  Polys[n].Pts := Copy(Pts);
  Polys[n].Closed := Closed;
end;

procedure TTraceResult.AddCircle(Cx, Cy, R: Double);
var
  n: Integer;
begin
  n := Length(Circles);
  SetLength(Circles, n + 1);
  Circles[n].Cx := Cx;
  Circles[n].Cy := Cy;
  Circles[n].R := R;
end;

function TTraceResult.Total: Integer;
begin
  Result := Length(Lines) + Length(Polys) + Length(Circles);
end;

{ ==== the picture as 4 bit grey ==== }

{ ===========================================================================
  GreyLevels4  (procedure)
  Parameters:
    Bmp: TBitmap - the picture
    Levels: TBytes - out: one byte a pixel, row by row, 0 (black) to 15 (white)
    W, H: Integer - out: the size
  Notes:
    The grey of a pixel is 0.299 R + 0.587 G + 0.114 B, shifted right by 4 bits. A transparent pixel counts as white.
  =========================================================================== }
procedure GreyLevels4(Bmp: TBitmap; out Levels: TBytes; out W, H: Integer);
var
  Img: TLazIntfImage;
  x, y, g: Integer;
  C: TFPColor;
begin
  W := Bmp.Width;
  H := Bmp.Height;
  SetLength(Levels, 0);
  if (W < 1) or (H < 1) then
    Exit;
  SetLength(Levels, W * H);
  Img := TLazIntfImage.Create(0, 0);
  try
    Img.LoadFromBitmap(Bmp.Handle, Bmp.MaskHandle);
    for y := 0 to H - 1 do
      for x := 0 to W - 1 do
      begin
        C := Img.Colors[x, y];
        { 16 bit channels, over white where not opaque }
        g := (299 * (C.Red * C.Alpha div 65535 + (65535 - C.Alpha)) + 587 * (C.Green * C.Alpha div 65535 + (65535 - C.Alpha)) +
          114 * (C.Blue * C.Alpha div 65535 + (65535 - C.Alpha))) div 1000;
        if g > 65535 then
          g := 65535;
        Levels[y * W + x] := g shr 12;       // 16 bit grey to 4 bits
      end;
  finally
    Img.Free;
  end;
end;

{ ==== thinning and following the skeleton ==== }

type
  TChain = record
    Pix: array of Integer;       // pixel indexes, first to last
    StartCl, EndCl: Integer;     // junction or end cluster at either end, -1 for none
    Closed: Boolean;             // comes back to where it began
  end;

  TTracer = class
  private
    W, H, Wp: Integer;
    Img: TBytes;                 // padded by one pixel all round: 1 ink / skeleton
    Off: array[0..7] of Integer; // N NE E SE S SW W NW
    Seen: TBytes;
    ClOf: array of Integer;      // cluster of a node pixel, -1 for none
    ClCount: Integer;
    ClSumX, ClSumY: array of Double;
    ClSize: array of Integer;
    ClFree: array of Boolean;    // a lone end of a path
    Chains: array of TChain;
    Res: TTraceResult;
    function Ring(p: Integer; k: Integer): Integer; inline;
    function Neighbours(p: Integer): Integer;
    function Crossings(p: Integer): Integer;
    procedure Thin;
    procedure RemoveCorners;
    procedure FindNodes;
    procedure AddChain(const AChain: TChain);
    procedure WalkFrom(p0, q: Integer);
    procedure WalkLoop(p0: Integer);
    procedure Follow;
    function PixX(p: Integer): Double; inline;
    function PixY(p: Integer): Double; inline;
    procedure MakeShapes;
    procedure Simplify(const Pts: TTracePoints; out Outp: TTracePoints);
    procedure SnapAxes(var Pts: TTracePoints; Closed: Boolean);
    function FitCircle(const Pts: TTracePoints; out Cx, Cy, R: Double): Boolean;
  public
    constructor Create(AW, AH: Integer);
    procedure Run(const Levels: TBytes; AResult: TTraceResult);
  end;

constructor TTracer.Create(AW, AH: Integer);
begin
  inherited Create;
  W := AW;
  H := AH;
  Wp := W + 2;
  Off[0] := -Wp; Off[1] := -Wp + 1; Off[2] := 1; Off[3] := Wp + 1;
  Off[4] := Wp; Off[5] := Wp - 1; Off[6] := -1; Off[7] := -Wp - 1;
end;

function TTracer.Ring(p, k: Integer): Integer;
begin
  Result := Img[p + Off[k and 7]];
end;

{ the ink pixels among the eight round p }
function TTracer.Neighbours(p: Integer): Integer;
var
  k: Integer;
begin
  Result := 0;
  for k := 0 to 7 do
    Inc(Result, Img[p + Off[k]]);
end;

{ the number of runs of ink in the ring of eight round p (1 = an end or the side of a blob, 2 = along a path, 3 or more = a junction) }
function TTracer.Crossings(p: Integer): Integer;
var
  k: Integer;
begin
  Result := 0;
  for k := 0 to 7 do
    if (Img[p + Off[k]] = 0) and (Img[p + Off[(k + 1) and 7]] = 1) then
      Inc(Result);
end;

{ ===========================================================================
  TTracer.Thin  (procedure)
  Notes:
    Zhang and Suen's thinning: strips the ink in two kinds of pass until nothing more can go, leaving a line one pixel wide that keeps the shape and the connections.
  =========================================================================== }
procedure TTracer.Thin;
var
  Del: array of Integer;
  nDel, pass, x, y, p, B, A, k: Integer;
  P2, P4, P6, P8: Integer;
  Changed: Boolean;
begin
  SetLength(Del, W * H);
  repeat
    Changed := False;
    for pass := 0 to 1 do
    begin
      nDel := 0;
      for y := 1 to H do
        for x := 1 to W do
        begin
          p := y * Wp + x;
          if Img[p] = 0 then
            Continue;
          B := Neighbours(p);
          if (B < 2) or (B > 6) then
            Continue;
          A := Crossings(p);
          if A <> 1 then
            Continue;
          P2 := Img[p + Off[0]]; P4 := Img[p + Off[2]]; P6 := Img[p + Off[4]]; P8 := Img[p + Off[6]];
          if pass = 0 then
          begin
            if (P2 * P4 * P6 <> 0) or (P4 * P6 * P8 <> 0) then
              Continue;
          end
          else if (P2 * P4 * P8 <> 0) or (P2 * P6 * P8 <> 0) then
            Continue;
          Del[nDel] := p;
          Inc(nDel);
        end;
      for k := 0 to nDel - 1 do
        Img[Del[k]] := 0;
      if nDel > 0 then
        Changed := True;
    end;
  until not Changed;
end;

{ ===========================================================================
  TTracer.RemoveCorners  (procedure)
  Notes:
    The thinning can leave the inside corner of a bend as a second pixel (three pixels in an L with a fourth beside them); this takes that pixel out so that the path has no false
    forks.
  =========================================================================== }
procedure TTracer.RemoveCorners;
var
  x, y, p, k: Integer;
begin
  for y := 1 to H do
    for x := 1 to W do
    begin
      p := y * Wp + x;
      if (Img[p] = 0) or (Neighbours(p) <> 3) then
        Continue;
      for k := 0 to 3 do
        { the corner pixel of an L: its two sides and the diagonal between them }
        if (Ring(p, 2 * k) = 1) and (Ring(p, 2 * k + 1) = 1) and (Ring(p, 2 * k + 2) = 1) then
        begin
          Img[p] := 0;
          Break;
        end;
    end;
end;

{ ===========================================================================
  TTracer.FindNodes  (procedure)
  Notes:
    Finds the pixels where paths end (one neighbour) or fork (three runs or more) and groups touching ones into clusters, each with its centre. Paths are joined at those centres.
  =========================================================================== }
procedure TTracer.FindNodes;
var
  x, y, p, q, k, n, c: Integer;
  Stack: array of Integer;
  sp: Integer;
  IsNode: TBytes;
begin
  SetLength(ClOf, Wp * (H + 2));
  SetLength(IsNode, Wp * (H + 2));
  for p := 0 to High(ClOf) do
    ClOf[p] := -1;
  for y := 1 to H do
    for x := 1 to W do
    begin
      p := y * Wp + x;
      if Img[p] = 0 then
        Continue;
      n := Neighbours(p);
      if (n = 1) or (Crossings(p) >= 3) then
        IsNode[p] := 1;
    end;
  ClCount := 0;
  SetLength(ClSumX, 0);
  SetLength(Stack, 0);
  SetLength(Stack, Wp * (H + 2));
  for y := 1 to H do
    for x := 1 to W do
    begin
      p := y * Wp + x;
      if (IsNode[p] = 0) or (ClOf[p] >= 0) then
        Continue;
      c := ClCount;
      Inc(ClCount);
      SetLength(ClSumX, ClCount);
      SetLength(ClSumY, ClCount);
      SetLength(ClSize, ClCount);
      SetLength(ClFree, ClCount);
      ClSumX[c] := 0; ClSumY[c] := 0; ClSize[c] := 0;
      sp := 0;
      Stack[sp] := p; Inc(sp);
      ClOf[p] := c;
      while sp > 0 do
      begin
        Dec(sp);
        q := Stack[sp];
        ClSumX[c] := ClSumX[c] + PixX(q);
        ClSumY[c] := ClSumY[c] + PixY(q);
        Inc(ClSize[c]);
        for k := 0 to 7 do
          if (IsNode[q + Off[k]] = 1) and (ClOf[q + Off[k]] < 0) then
          begin
            ClOf[q + Off[k]] := c;
            Stack[sp] := q + Off[k]; Inc(sp);
          end;
      end;
      ClFree[c] := (ClSize[c] = 1) and (Neighbours(p) = 1);
    end;
end;

function TTracer.PixX(p: Integer): Double;
begin
  Result := (p mod Wp) - 1 + 0.5;
end;

function TTracer.PixY(p: Integer): Double;
begin
  Result := (p div Wp) - 1 + 0.5;
end;

procedure TTracer.AddChain(const AChain: TChain);
var
  n: Integer;
begin
  n := Length(Chains);
  SetLength(Chains, n + 1);
  Chains[n] := AChain;
end;

{ the next pixel to walk to from Cur, a side before a diagonal, or -1; Prev is the pixel before; node pixels may be entered again, other pixels only once }
function NextPixel(T: TBytes; const Img: TBytes; const Off: array of Integer; Cur, Prev: Integer; const ClOf: array of Integer; Skip: Integer): Integer;
const
  Order: array[0..7] of Integer = (0, 2, 4, 6, 1, 3, 5, 7);
var
  kk, cand: Integer;
begin
  Result := -1;
  for kk := 0 to 7 do
  begin
    cand := Cur + Off[Order[kk]];
    if (Img[cand] = 0) or (cand = Prev) then
      Continue;
    if ClOf[cand] >= 0 then
    begin
      if ClOf[cand] = Skip then
        Continue;
    end
    else if T[cand] <> 0 then
      Continue;
    Exit(cand);
  end;
end;

{ ===========================================================================
  TTracer.WalkFrom  (procedure)
  Parameters:
    p0: Integer - a node pixel
    q: Integer - the pixel next to it, not a node and not walked yet, that the path leaves by
  Notes:
    Walks along the skeleton a pixel at a time until it reaches a node again (its cluster is the other end of the path) or a dead end, and keeps the path. Pixels walked are marked, so
    that the path is not found again from its other end.
  =========================================================================== }
procedure TTracer.WalkFrom(p0, q: Integer);
var
  C: TChain;
  prev, cur, nxt, n, Skip: Integer;
begin
  C.StartCl := ClOf[p0];
  C.EndCl := -1;
  C.Closed := False;
  SetLength(C.Pix, 2);
  C.Pix[0] := p0;
  C.Pix[1] := q;
  n := 2;
  Seen[q] := 1;
  prev := p0;
  cur := q;
  repeat
    if n < 4 then
      Skip := ClOf[p0]          // not straight back into the cluster it came from
    else
      Skip := -2;
    nxt := NextPixel(Seen, Img, Off, cur, prev, ClOf, Skip);
    if nxt < 0 then
      Break;
    SetLength(C.Pix, n + 1);
    C.Pix[n] := nxt;
    Inc(n);
    if ClOf[nxt] >= 0 then
    begin
      C.EndCl := ClOf[nxt];
      Break;
    end;
    Seen[nxt] := 1;
    prev := cur;
    cur := nxt;
  until False;
  C.Closed := (C.EndCl >= 0) and (C.EndCl = C.StartCl);
  AddChain(C);
end;

{ ===========================================================================
  TTracer.WalkLoop  (procedure)
  Parameters:
    p0: Integer - a skeleton pixel with no node on its curve and not walked yet
  Notes:
    A curve that closes on itself with no fork on it (a circle, a plain rectangle) has no node to start from: this follows it round from any pixel until it is back at the start.
  =========================================================================== }
procedure TTracer.WalkLoop(p0: Integer);
var
  C: TChain;
  prev, cur, nxt, n, kk, cand: Integer;
  Order: array[0..7] of Integer;
begin
  C.StartCl := -1;
  C.EndCl := -1;
  C.Closed := False;
  SetLength(C.Pix, 1);
  C.Pix[0] := p0;
  n := 1;
  Seen[p0] := 1;
  prev := -1;
  cur := p0;
  repeat
    nxt := NextPixel(Seen, Img, Off, cur, prev, ClOf, -2);
    if nxt < 0 then
    begin
      { no way on: back at the start? }
      if n >= 4 then
        for kk := 0 to 7 do
        begin
          cand := cur + Off[kk];
          if (cand = p0) and (prev <> p0) then
            C.Closed := True;
        end;
      Break;
    end;
    SetLength(C.Pix, n + 1);
    C.Pix[n] := nxt;
    Inc(n);
    Seen[nxt] := 1;
    prev := cur;
    cur := nxt;
  until False;
  if C.Closed then
  begin
    SetLength(C.Pix, n + 1);
    C.Pix[n] := p0;
  end;
  if Length(C.Pix) >= 2 then
    AddChain(C);
end;

{ every path of the skeleton: from each node along each way out, then the closed curves that have no node on them }
procedure TTracer.Follow;
var
  x, y, p, k, q: Integer;
begin
  SetLength(Seen, Length(Img));
  SetLength(Chains, 0);
  for y := 1 to H do
    for x := 1 to W do
    begin
      p := y * Wp + x;
      if (Img[p] = 0) or (ClOf[p] < 0) then
        Continue;
      for k := 0 to 7 do
      begin
        q := p + Off[k];
        if Img[q] = 0 then
          Continue;
        if ClOf[q] >= 0 then
        begin
          { nodes of two clusters side by side: a path of two pixels }
          if (ClOf[q] <> ClOf[p]) and (q > p) then
          begin
            SetLength(Chains, Length(Chains) + 1);
            with Chains[High(Chains)] do
            begin
              SetLength(Pix, 2); Pix[0] := p; Pix[1] := q; StartCl := ClOf[p]; EndCl := ClOf[q]; Closed := False;
            end;
          end;
        end
        else if Seen[q] = 0 then
          WalkFrom(p, q);
      end;
    end;
  for y := 1 to H do
    for x := 1 to W do
    begin
      p := y * Wp + x;
      if (Img[p] = 1) and (ClOf[p] < 0) and (Seen[p] = 0) then
        WalkLoop(p);
    end;
end;

{ ==== from paths to shapes ==== }

{ ===========================================================================
  TTracer.Simplify  (procedure)
  Parameters:
    Pts: TTracePoints - the points of a path
    Outp: TTracePoints - out: the corners (Douglas and Peucker: the farthest point is a corner when it is more than TraceSimplifyTol from the side, and each part is done in turn)
  =========================================================================== }
procedure TTracer.Simplify(const Pts: TTracePoints; out Outp: TTracePoints);
var
  Keep: array of Boolean;
  n, i: Integer;
  procedure Part(a, b: Integer);
  var
    j, Far: Integer;
    d, Best, dx, dy, L2, t: Double;
  begin
    if b <= a + 1 then
      Exit;
    Best := -1;
    Far := a;
    dx := Pts[b].X - Pts[a].X;
    dy := Pts[b].Y - Pts[a].Y;
    L2 := dx * dx + dy * dy;
    for j := a + 1 to b - 1 do
    begin
      if L2 < 1e-9 then
        d := Hypot(Pts[j].X - Pts[a].X, Pts[j].Y - Pts[a].Y)
      else
      begin
        t := ((Pts[j].X - Pts[a].X) * dx + (Pts[j].Y - Pts[a].Y) * dy) / L2;
        t := Max(0, Min(1, t));
        d := Hypot(Pts[j].X - (Pts[a].X + t * dx), Pts[j].Y - (Pts[a].Y + t * dy));
      end;
      if d > Best then
      begin
        Best := d;
        Far := j;
      end;
    end;
    if Best > TraceSimplifyTol then
    begin
      Keep[Far] := True;
      Part(a, Far);
      Part(Far, b);
    end;
  end;
begin
  n := Length(Pts);
  SetLength(Outp, 0);
  if n = 0 then
    Exit;
  SetLength(Keep, n);
  Keep[0] := True;
  Keep[n - 1] := True;
  Part(0, n - 1);
  for i := 0 to n - 1 do
    if Keep[i] then
    begin
      SetLength(Outp, Length(Outp) + 1);
      Outp[High(Outp)] := Pts[i];
    end;
end;

{ ===========================================================================
  TTracer.SnapAxes  (procedure)
  Parameters:
    Pts: TTracePoints - the corners of a path; changed
    Closed: Boolean - the last side runs back to the first point
  Notes:
    A side longer than 4 pixels that is within TraceSnapTol of horizontal or vertical is made so, by giving both its ends the mean of their heights (or positions).
  =========================================================================== }
procedure TTracer.SnapAxes(var Pts: TTracePoints; Closed: Boolean);
var
  i, j, n, Last: Integer;
  m: Double;
begin
  n := Length(Pts);
  if Closed then
    Last := n - 1
  else
    Last := n - 2;
  for i := 0 to Last do
  begin
    j := (i + 1) mod n;
    if Hypot(Pts[j].X - Pts[i].X, Pts[j].Y - Pts[i].Y) < 4 then
      Continue;
    if Abs(Pts[j].Y - Pts[i].Y) <= TraceSnapTol then
    begin
      m := (Pts[i].Y + Pts[j].Y) / 2;
      Pts[i].Y := m;
      Pts[j].Y := m;
    end
    else if Abs(Pts[j].X - Pts[i].X) <= TraceSnapTol then
    begin
      m := (Pts[i].X + Pts[j].X) / 2;
      Pts[i].X := m;
      Pts[j].X := m;
    end;
  end;
end;

{ ===========================================================================
  TTracer.FitCircle  (function)
  Parameters:
    Pts: TTracePoints - points of a closed path
    Cx, Cy, R: Double - out: the circle that fits best (least squares on x2 + y2 + Dx + Ey + F = 0)
  Returns:
    Boolean - True when every point is near the circle: on average within 1 pixel or 4% of the radius, and at most 1.5 pixels or 8% off
  =========================================================================== }
function TTracer.FitCircle(const Pts: TTracePoints; out Cx, Cy, R: Double): Boolean;
var
  n, i: Integer;
  mx, my, u, v, Suu, Svv, Suv, Suuu, Svvv, Suvv, Svuu, Det, uc, vc, d, Sum, Worst: Double;
begin
  Result := False;
  n := Length(Pts);
  if n < 8 then
    Exit;
  mx := 0; my := 0;
  for i := 0 to n - 1 do
  begin
    mx := mx + Pts[i].X;
    my := my + Pts[i].Y;
  end;
  mx := mx / n;
  my := my / n;
  Suu := 0; Svv := 0; Suv := 0; Suuu := 0; Svvv := 0; Suvv := 0; Svuu := 0;
  for i := 0 to n - 1 do
  begin
    u := Pts[i].X - mx;
    v := Pts[i].Y - my;
    Suu := Suu + u * u;
    Svv := Svv + v * v;
    Suv := Suv + u * v;
    Suuu := Suuu + u * u * u;
    Svvv := Svvv + v * v * v;
    Suvv := Suvv + u * v * v;
    Svuu := Svuu + v * u * u;
  end;
  Det := Suu * Svv - Suv * Suv;
  if Abs(Det) < 1e-9 then
    Exit;
  uc := (Svv * (Suuu + Suvv) / 2 - Suv * (Svvv + Svuu) / 2) / Det;
  vc := (Suu * (Svvv + Svuu) / 2 - Suv * (Suuu + Suvv) / 2) / Det;
  Cx := mx + uc;
  Cy := my + vc;
  Sum := 0;
  for i := 0 to n - 1 do
    Sum := Sum + Hypot(Pts[i].X - Cx, Pts[i].Y - Cy);
  R := Sum / n;
  if R < 3 then
    Exit;
  Sum := 0;
  Worst := 0;
  for i := 0 to n - 1 do
  begin
    d := Abs(Hypot(Pts[i].X - Cx, Pts[i].Y - Cy) - R);
    Sum := Sum + d;
    Worst := Max(Worst, d);
  end;
  Result := (Sum / n <= Max(1.0, 0.04 * R)) and (Worst <= Max(1.5, 0.08 * R));
end;

{ ===========================================================================
  TTracer.MakeShapes  (procedure)
  Notes:
    Makes the shapes of the result from the paths: drops specks and short stubs off a junction, joins paths at the centre of their cluster, then makes a circle, a polygon or a line of
    each.
  =========================================================================== }
procedure TTracer.MakeShapes;
var
  i, j, n: Integer;
  Pts, Simple: TTracePoints;
  Closed: Boolean;
  Cx, Cy, R: Double;
  FreeA, FreeB: Boolean;
begin
  for i := 0 to High(Chains) do
  begin
    n := Length(Chains[i].Pix);
    FreeA := (Chains[i].StartCl >= 0) and ClFree[Chains[i].StartCl];
    FreeB := (Chains[i].EndCl >= 0) and ClFree[Chains[i].EndCl];
    if n < 4 then
    begin
      { a speck, or a stub off a junction }
      if (FreeA and FreeB) or ((FreeA or FreeB) and (Chains[i].StartCl >= 0) and (Chains[i].EndCl >= 0)) or ((Chains[i].StartCl < 0) and (Chains[i].EndCl < 0)) then
        Continue;
    end;
    SetLength(Pts, n);
    for j := 0 to n - 1 do
    begin
      Pts[j].X := PixX(Chains[i].Pix[j]);
      Pts[j].Y := PixY(Chains[i].Pix[j]);
    end;
    if Chains[i].StartCl >= 0 then
    begin
      Pts[0].X := ClSumX[Chains[i].StartCl] / ClSize[Chains[i].StartCl];
      Pts[0].Y := ClSumY[Chains[i].StartCl] / ClSize[Chains[i].StartCl];
    end;
    if Chains[i].EndCl >= 0 then
    begin
      Pts[n - 1].X := ClSumX[Chains[i].EndCl] / ClSize[Chains[i].EndCl];
      Pts[n - 1].Y := ClSumY[Chains[i].EndCl] / ClSize[Chains[i].EndCl];
    end;
    Closed := Chains[i].Closed;
    if Closed then
    begin
      Pts[n - 1] := Pts[0];             // the same point both ends
      SetLength(Simple, n - 1);
      for j := 0 to n - 2 do
        Simple[j] := Pts[j];
      if FitCircle(Simple, Cx, Cy, R) then
      begin
        Res.AddCircle(Cx, Cy, R);
        Continue;
      end;
    end;
    Simplify(Pts, Simple);
    if Closed then
    begin
      SetLength(Simple, Length(Simple) - 1);      // (the last point is the first again)
      if Length(Simple) < 3 then
        Closed := False;
    end;
    if Length(Simple) < 2 then
      Continue;
    if (not Closed) and (Length(Simple) = 2) and (Hypot(Simple[1].X - Simple[0].X, Simple[1].Y - Simple[0].Y) < 2) then
      Continue;
    if Closed and (Length(Simple) < 3) then
      Continue;
    SnapAxes(Simple, Closed);
    if (not Closed) and (Length(Simple) = 2) then
      Res.AddLine(Simple[0], Simple[1])
    else
      Res.AddPoly(Simple, Closed);
  end;
end;

{ ===========================================================================
  TTracer.Run  (procedure)
  Parameters:
    Levels: TBytes - the 4 bit grey picture
    AResult: TTraceResult - filled in
  =========================================================================== }
procedure TTracer.Run(const Levels: TBytes; AResult: TTraceResult);
var
  x, y: Integer;
begin
  Res := AResult;
  Res.Clear;
  Res.Width := W;
  Res.Height := H;
  SetLength(Img, Wp * (H + 2));
  for y := 0 to H - 1 do
    for x := 0 to W - 1 do
      if Levels[y * W + x] <= TraceBlackLevel then
      begin
        Img[(y + 1) * Wp + x + 1] := 1;
        Inc(Res.InkPixels);
      end;
  if Res.InkPixels = 0 then
    Exit;
  Thin;
  RemoveCorners;
  FindNodes;
  Follow;
  MakeShapes;
end;

procedure TraceLevels(const Levels: TBytes; W, H: Integer; Res: TTraceResult);
var
  T: TTracer;
begin
  Res.Clear;
  if (W < 1) or (H < 1) or (Length(Levels) < W * H) then
    Exit;
  T := TTracer.Create(W, H);
  try
    T.Run(Levels, Res);
  finally
    T.Free;
  end;
end;

procedure TraceBitmap(Bmp: TBitmap; Res: TTraceResult);
var
  L: TBytes;
  W, H: Integer;
begin
  GreyLevels4(Bmp, L, W, H);
  TraceLevels(L, W, H, Res);
end;

end.
