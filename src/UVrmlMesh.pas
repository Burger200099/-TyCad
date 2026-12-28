// SPDX-License-Identifier: LGPL-2.1-or-later
{ A VRML file (.wrl, VRML 2.0 / 97 and VRML 1.0) made into triangles for the 3D view (B9d3), with its placements.

  The file is read as a tree of nodes (DEF / USE kept: a node used again is drawn again where it is used). Walked with the placement so far:
    VRML 2   Transform (translation, rotation, scale, center, scaleOrientation) round its children; Group, Anchor, Billboard, Collision, Inline (not
             followed), LOD and Switch (their first level / choice) pass on; Shape > IndexedFaceSet (coord Coordinate point, coordIndex: faces split into
             fans of triangles).
    VRML 1   Separator keeps the placement and the points of its contents to itself; Transform, Translation, Rotation, Scale, MatrixTransform change
             the placement for what follows; Coordinate3 gives the points for the IndexedFaceSets after it.
  Colours (B9d4): a Shape's appearance material diffuseColor; VRML 1: the last Material (kept inside its Separator). Normals, textures and lines are
  not read.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UVrmlMesh;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, UMesh3D;

{ the faces of a VRML file into the mesh (the file's units); returns the number of triangles made }
function VrmlToMesh(const AText: String; AMesh: TMesh3D): Integer;

implementation

type
  TVNode = class;

  { a field of a node: its numbers, the nodes in it, or a word (TRUE, a string) }
  TVField = class
    Name: String;
    Nums: array of Double;
    Nodes: TList;       // of TVNode (not owned: the document owns all nodes)
    Word: String;
    constructor Create;
    destructor Destroy; override;
  end;

  TVNode = class
    NodeType: String;
    Fields: TList;      // of TVField (owned)
    Children: TList;    // of TVNode: nodes inside the body without a field name (VRML 1; not owned)
    constructor Create;
    destructor Destroy; override;
    function Field(const AName: String): TVField;
  end;

  { TVrmlReader }

  TVrmlReader = class
  private
    Toks: TStringList;
    P: Integer;
    All: TList;         // every node made (owned)
    Defs: TStringList;  // DEF name -> node
    Mesh: TMesh3D;
    Tris: Integer;
    Coords: array of TV3;   // VRML 1: the points of the last Coordinate3
    CurCol: Integer;        // VRML 1: the colour of the last Material ($BBGGRR, -1 none)
    procedure Tokenize(const S: String);
    function Peek: String;
    function Take: String;
    function IsNumber(const T: String): Boolean;
    function ParseNode: TVNode;
    procedure ParseBody(N: TVNode);
    function ParseValue(F: TVField): Boolean;
    procedure Walk(N: TVNode; const M: TM43; Depth: Integer);
    procedure WalkList(L: TList; var M: TM43; Depth: Integer; Separate: Boolean);
    procedure FaceSet(N: TVNode; const Pts: array of TV3; const M: TM43; ACol: Integer);
    function ColourOf(Mat: TVNode): Integer;
    function PointsOf(N: TVNode): TV3Array;
  public
    constructor Create;
    destructor Destroy; override;
    function Run(const S: String; AMesh: TMesh3D): Integer;
  end;

constructor TVField.Create;
begin
  inherited Create;
  Nodes := TList.Create;
end;

destructor TVField.Destroy;
begin
  Nodes.Free;
  inherited Destroy;
end;

constructor TVNode.Create;
begin
  inherited Create;
  Fields := TList.Create;
  Children := TList.Create;
end;

destructor TVNode.Destroy;
var
  i: Integer;
begin
  for i := 0 to Fields.Count - 1 do
    TVField(Fields[i]).Free;
  Fields.Free;
  Children.Free;
  inherited Destroy;
end;

{ the field of a name (nil none) }
function TVNode.Field(const AName: String): TVField;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to Fields.Count - 1 do
    if (Result = nil) and (TVField(Fields[i]).Name = AName) then
      Result := TVField(Fields[i]);
end;

constructor TVrmlReader.Create;
begin
  inherited Create;
  Toks := TStringList.Create;
  All := TList.Create;
  Defs := TStringList.Create;
end;

destructor TVrmlReader.Destroy;
var
  i: Integer;
begin
  for i := 0 to All.Count - 1 do
    TVNode(All[i]).Free;
  All.Free;
  Defs.Free;
  Toks.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TVrmlReader.Tokenize  (procedure)
  Parameters:
    const S: String - the file
  Notes:
    Words, numbers, strings ("..." as one word), braces and brackets; commas and comments (# to the end of the line) are left out.
  =========================================================================== }
procedure TVrmlReader.Tokenize(const S: String);
var
  i, St, L: Integer;
begin
  L := Length(S);
  i := 1;
  { (the first line is the header: #VRML ...) }
  while (i <= L) and (S[i] <> #10) do
    Inc(i);
  while i <= L do
  begin
    if S[i] in [' ', #9, #10, #13, ','] then
      Inc(i)
    else if S[i] = '#' then
    begin
      while (i <= L) and (S[i] <> #10) do
        Inc(i);
    end
    else if S[i] in ['{', '}', '[', ']'] then
    begin
      Toks.Add(S[i]);
      Inc(i);
    end
    else if S[i] = '"' then
    begin
      St := i;
      Inc(i);
      while (i <= L) and (S[i] <> '"') do
      begin
        if S[i] = '\' then
          Inc(i);
        Inc(i);
      end;
      Toks.Add(Copy(S, St, i - St + 1));
      Inc(i);
    end
    else
    begin
      St := i;
      while (i <= L) and not (S[i] in [' ', #9, #10, #13, ',', '{', '}', '[', ']', '#', '"']) do
        Inc(i);
      Toks.Add(Copy(S, St, i - St));
    end;
  end;
end;

function TVrmlReader.Peek: String;
begin
  if P < Toks.Count then
    Result := Toks[P]
  else
    Result := '';
end;

function TVrmlReader.Take: String;
begin
  Result := Peek;
  Inc(P);
end;

function TVrmlReader.IsNumber(const T: String): Boolean;
begin
  Result := (T <> '') and (T[1] in ['0'..'9', '-', '+', '.']);
end;

{ ===========================================================================
  TVrmlReader.ParseNode  (function)
  Returns:
    TVNode - the node at the reader (DEF name Type, USE name, or Type, with its body in braces); nil when there is none
  =========================================================================== }
function TVrmlReader.ParseNode: TVNode;
var
  T, DefName: String;
  k: Integer;
begin
  Result := nil;
  DefName := '';
  T := Take;
  if T = 'USE' then
  begin
    k := Defs.IndexOf(Take);
    if k >= 0 then
      Result := TVNode(Defs.Objects[k]);
  end
  else
  begin
    if T = 'DEF' then
    begin
      DefName := Take;
      T := Take;
    end;
    Result := TVNode.Create;
    All.Add(Result);
    Result.NodeType := T;
    if DefName <> '' then
      Defs.AddObject(DefName, Result);
    if Peek = '{' then
    begin
      Take;
      ParseBody(Result);
    end;
  end;
end;

{ ===========================================================================
  TVrmlReader.ParseBody  (procedure)
  Parameters:
    N: TVNode - the node whose body is read (after its opening brace, to its closing one)
  Notes:
    A word followed by an opening brace, or DEF / USE, is a node in the body (VRML 1); any other word is a field and its value follows. PROTO and ROUTE are passed.
  =========================================================================== }
procedure TVrmlReader.ParseBody(N: TVNode);
var
  T: String;
  F: TVField;
  Ch: TVNode;
begin
  while (P < Toks.Count) and (Peek <> '}') do
  begin
    T := Peek;
    if (T = 'DEF') or (T = 'USE') or ((P + 1 < Toks.Count) and (Toks[P + 1] = '{') and (T <> '') and (T[1] in ['A'..'Z'])) then
    begin
      Ch := ParseNode;
      if Ch <> nil then
        N.Children.Add(Ch);
    end
    else
    begin
      Take;
      F := TVField.Create;
      F.Name := T;
      N.Fields.Add(F);
      if not ParseValue(F) then
        Take;
    end;
  end;
  Take;
end;

{ ===========================================================================
  TVrmlReader.ParseValue  (function)
  Parameters:
    F: TVField - the field whose value comes next
  Returns:
    Boolean - False when nothing was taken
  Notes:
    [ ... ] a list of numbers or of nodes; a node; a run of numbers; else one word (TRUE, a string, an enum).
  =========================================================================== }
function TVrmlReader.ParseValue(F: TVField): Boolean;
var
  T: String;
  V: Double;
  FS: TFormatSettings;
  Nd: TVNode;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := True;
  T := Peek;
  if T = '[' then
  begin
    Take;
    while (P < Toks.Count) and (Peek <> ']') do
    begin
      T := Peek;
      if IsNumber(T) then
      begin
        Take;
        if TryStrToFloat(T, V, FS) then
        begin
          SetLength(F.Nums, Length(F.Nums) + 1);
          F.Nums[High(F.Nums)] := V;
        end;
      end
      else if (T = 'DEF') or (T = 'USE') or ((T <> '') and (T[1] in ['A'..'Z'])) then
      begin
        Nd := ParseNode;
        if Nd <> nil then
          F.Nodes.Add(Nd);
      end
      else
        Take;
    end;
    Take;
  end
  else if (T = 'DEF') or (T = 'USE') or ((P + 1 < Toks.Count) and (Toks[P + 1] = '{')) then
  begin
    Nd := ParseNode;
    if Nd <> nil then
      F.Nodes.Add(Nd);
  end
  else if IsNumber(T) then
    while IsNumber(Peek) do
    begin
      T := Take;
      if TryStrToFloat(T, V, FS) then
      begin
        SetLength(F.Nums, Length(F.Nums) + 1);
        F.Nums[High(F.Nums)] := V;
      end;
    end
  else if T = '' then
    Result := False
  else
    F.Word := Take;
end;

{ the points of a Coordinate / Coordinate3 node (its point field) }
function TVrmlReader.PointsOf(N: TVNode): TV3Array;
var
  F: TVField;
  i: Integer;
begin
  SetLength(Result, 0);
  if N <> nil then
  begin
    F := N.Field('point');
    if F <> nil then
    begin
      SetLength(Result, Length(F.Nums) div 3);
      for i := 0 to High(Result) do
        Result[i] := V3(F.Nums[i * 3], F.Nums[i * 3 + 1], F.Nums[i * 3 + 2]);
    end;
  end;
end;

{ ===========================================================================
  TVrmlReader.ColourOf  (function)
  Parameters:
    Mat: TVNode - a Material node (nil none)
  Returns:
    Integer - its diffuseColor as $BBGGRR (the first one of a VRML 1 list), -1 none
  =========================================================================== }
function TVrmlReader.ColourOf(Mat: TVNode): Integer;
var
  F: TVField;
begin
  Result := -1;
  if Mat <> nil then
  begin
    F := Mat.Field('diffuseColor');
    if (F <> nil) and (Length(F.Nums) >= 3) then
      Result := (System.Round(EnsureRange(F.Nums[2], 0, 1) * 255) shl 16) or (System.Round(EnsureRange(F.Nums[1], 0, 1) * 255) shl 8) or
        System.Round(EnsureRange(F.Nums[0], 0, 1) * 255);
  end;
end;

{ ===========================================================================
  TVrmlReader.FaceSet  (procedure)
  Parameters:
    N: TVNode - an IndexedFaceSet; const Pts: array of TV3 - its points (VRML 1: the last Coordinate3); const M: TM43 - the placement
    ACol: Integer - its colour ($BBGGRR, -1 none)
  Notes:
    Each face (coordIndex up to a -1) a fan of triangles; points that are not there are left out.
  =========================================================================== }
procedure TVrmlReader.FaceSet(N: TVNode; const Pts: array of TV3; const M: TM43; ACol: Integer);
var
  F: TVField;
  Base, i, k, First, Prev, Idx: Integer;
begin
  F := N.Field('coordIndex');
  if (F <> nil) and (Length(Pts) > 0) then
  begin
    Base := Mesh.PointCount;
    { (the points go in placed: the mesh holds no placements) }
    for i := 0 to High(Pts) do
      Mesh.AddPtV(MApply(M, Pts[i]));
    k := 0;
    First := -1;
    Prev := -1;
    for i := 0 to High(F.Nums) do
    begin
      Idx := System.Round(F.Nums[i]);
      if (Idx < 0) or (Idx > High(Pts)) then
        k := 0
      else
      begin
        if k = 0 then
          First := Idx
        else if k >= 2 then
        begin
          Mesh.AddTri(Base + First, Base + Prev, Base + Idx, ACol);
          Inc(Tris);
        end;
        Prev := Idx;
        Inc(k);
      end;
    end;
  end;
end;

{ ===========================================================================
  TVrmlReader.WalkList  (procedure)
  Parameters:
    L: TList - nodes one after another; var M: TM43 - the placement (VRML 1 nodes change it for what follows)
    Depth: Integer - how deep (a loop of USEs stops at 40); Separate: Boolean - a VRML 1 Separator: the placement and points are put back after
  =========================================================================== }
procedure TVrmlReader.WalkList(L: TList; var M: TM43; Depth: Integer; Separate: Boolean);
var
  i: Integer;
  Keep: TM43;
  KeepPts: TV3Array;
  KeepCol: Integer;
  N: TVNode;
  F: TVField;
  T, R, Sc, Mx: TM43;
  c, s1, t1: Double;
  Ax: TV3;
  k: Integer;
begin
  Keep := M;
  KeepPts := Copy(Coords);
  KeepCol := CurCol;
  for i := 0 to L.Count - 1 do
  begin
    N := TVNode(L[i]);
    { VRML 1 nodes that change what follows }
    if N.NodeType = 'Coordinate3' then
      Coords := PointsOf(N)
    else if (N.NodeType = 'Translation') or (N.NodeType = 'Rotation') or (N.NodeType = 'Scale') or (N.NodeType = 'MatrixTransform') or
            ((N.NodeType = 'Transform') and (N.Field('children') = nil) and (N.Children.Count = 0)) then
    begin
      Mx := MIdent;
      F := N.Field('scaleFactor');
      if (F <> nil) and (Length(F.Nums) >= 3) then
      begin
        Sc := MIdent;
        Sc.R[0, 0] := F.Nums[0];
        Sc.R[1, 1] := F.Nums[1];
        Sc.R[2, 2] := F.Nums[2];
        Mx := MThen(Sc, Mx);
      end;
      F := N.Field('rotation');
      if (F <> nil) and (Length(F.Nums) >= 4) then
      begin
        Ax := VUnit(V3(F.Nums[0], F.Nums[1], F.Nums[2]));
        c := Cos(F.Nums[3]);
        s1 := Sin(F.Nums[3]);
        t1 := 1 - c;
        R := MIdent;
        R.R[0, 0] := t1 * Ax.X * Ax.X + c;
        R.R[0, 1] := t1 * Ax.X * Ax.Y - s1 * Ax.Z;
        R.R[0, 2] := t1 * Ax.X * Ax.Z + s1 * Ax.Y;
        R.R[1, 0] := t1 * Ax.X * Ax.Y + s1 * Ax.Z;
        R.R[1, 1] := t1 * Ax.Y * Ax.Y + c;
        R.R[1, 2] := t1 * Ax.Y * Ax.Z - s1 * Ax.X;
        R.R[2, 0] := t1 * Ax.X * Ax.Z - s1 * Ax.Y;
        R.R[2, 1] := t1 * Ax.Y * Ax.Z + s1 * Ax.X;
        R.R[2, 2] := t1 * Ax.Z * Ax.Z + c;
        Mx := MThen(Mx, R);
      end;
      F := N.Field('translation');
      if (F <> nil) and (Length(F.Nums) >= 3) then
      begin
        T := MIdent;
        T.T[0] := F.Nums[0];
        T.T[1] := F.Nums[1];
        T.T[2] := F.Nums[2];
        Mx := MThen(Mx, T);
      end;
      F := N.Field('matrix');
      if (F <> nil) and (Length(F.Nums) >= 16) then
      begin
        { (VRML 1 matrices are row vectors: the last row is the move) }
        Mx := MIdent;
        for k := 0 to 2 do
        begin
          Mx.R[k, 0] := F.Nums[k];
          Mx.R[k, 1] := F.Nums[4 + k];
          Mx.R[k, 2] := F.Nums[8 + k];
          Mx.T[k] := F.Nums[12 + k];
        end;
      end;
      M := MThen(Mx, M);
    end
    else if N.NodeType = 'IndexedFaceSet' then
    begin
      if N.Field('coord') <> nil then
        Walk(N, M, Depth + 1)
      else
        FaceSet(N, Coords, M, CurCol);
    end
    else if N.NodeType = 'Material' then
      CurCol := ColourOf(N)
    else
      Walk(N, M, Depth + 1);
  end;
  if Separate then
  begin
    M := Keep;
    Coords := KeepPts;
    CurCol := KeepCol;
  end;
end;

{ ===========================================================================
  TVrmlReader.Walk  (procedure)
  Parameters:
    N: TVNode - a node; const M: TM43 - the placement it is under; Depth: Integer - how deep
  =========================================================================== }
procedure TVrmlReader.Walk(N: TVNode; const M: TM43; Depth: Integer);
var
  F, Fc: TVField;
  Mm, T, R, S1, C, Ci, So, Soi: TM43;
  Ax: TV3;
  cs, sn, t1: Double;
  i, KeepCol: Integer;

  function RotOf(const Nums: array of Double): TM43;
  begin
    Result := MIdent;
    if Length(Nums) >= 4 then
    begin
      Ax := VUnit(V3(Nums[0], Nums[1], Nums[2]));
      cs := Cos(Nums[3]);
      sn := Sin(Nums[3]);
      t1 := 1 - cs;
      Result.R[0, 0] := t1 * Ax.X * Ax.X + cs;
      Result.R[0, 1] := t1 * Ax.X * Ax.Y - sn * Ax.Z;
      Result.R[0, 2] := t1 * Ax.X * Ax.Z + sn * Ax.Y;
      Result.R[1, 0] := t1 * Ax.X * Ax.Y + sn * Ax.Z;
      Result.R[1, 1] := t1 * Ax.Y * Ax.Y + cs;
      Result.R[1, 2] := t1 * Ax.Y * Ax.Z - sn * Ax.X;
      Result.R[2, 0] := t1 * Ax.X * Ax.Z - sn * Ax.Y;
      Result.R[2, 1] := t1 * Ax.Y * Ax.Z + sn * Ax.X;
      Result.R[2, 2] := t1 * Ax.Z * Ax.Z + cs;
    end;
  end;

  function MoveOf(const Nums: array of Double; Sign: Double): TM43;
  begin
    Result := MIdent;
    if Length(Nums) >= 3 then
    begin
      Result.T[0] := Nums[0] * Sign;
      Result.T[1] := Nums[1] * Sign;
      Result.T[2] := Nums[2] * Sign;
    end;
  end;

begin
  if (N = nil) or (Depth > 40) then
    Exit;     // (nothing, or a loop of uses)
  Mm := M;
  if N.NodeType = 'Transform' then
  begin
    { P' = T * C * R * SR * S * -SR * -C * P }
    T := MIdent;
    R := MIdent;
    S1 := MIdent;
    C := MIdent;
    Ci := MIdent;
    So := MIdent;
    Soi := MIdent;
    F := N.Field('translation');
    if F <> nil then
      T := MoveOf(F.Nums, 1);
    F := N.Field('center');
    if F <> nil then
    begin
      C := MoveOf(F.Nums, 1);
      Ci := MoveOf(F.Nums, -1);
    end;
    F := N.Field('rotation');
    if F <> nil then
      R := RotOf(F.Nums);
    F := N.Field('scaleOrientation');
    if F <> nil then
    begin
      So := RotOf(F.Nums);
      Soi := MInverse(So);
    end;
    F := N.Field('scale');
    if (F <> nil) and (Length(F.Nums) >= 3) then
    begin
      S1.R[0, 0] := F.Nums[0];
      S1.R[1, 1] := F.Nums[1];
      S1.R[2, 2] := F.Nums[2];
    end;
    Mm := MThen(MThen(MThen(MThen(MThen(MThen(MThen(Ci, Soi), S1), So), R), C), T), M);
  end;
  if N.NodeType = 'IndexedFaceSet' then
  begin
    Fc := N.Field('coord');
    if (Fc <> nil) and (Fc.Nodes.Count > 0) then
      FaceSet(N, PointsOf(TVNode(Fc.Nodes[0])), Mm, CurCol)
    else
      FaceSet(N, Coords, Mm, CurCol);
  end
  else if N.NodeType = 'Shape' then
  begin
    { (its appearance's material: the colour of its geometry) }
    KeepCol := CurCol;
    F := N.Field('appearance');
    if (F <> nil) and (F.Nodes.Count > 0) then
    begin
      Fc := TVNode(F.Nodes[0]).Field('material');
      if (Fc <> nil) and (Fc.Nodes.Count > 0) then
        CurCol := ColourOf(TVNode(Fc.Nodes[0]));
    end;
    F := N.Field('geometry');
    if (F <> nil) and (F.Nodes.Count > 0) then
      Walk(TVNode(F.Nodes[0]), Mm, Depth + 1);
    CurCol := KeepCol;
  end
  else if (N.NodeType = 'LOD') or (N.NodeType = 'Switch') then
  begin
    { (the first level, the chosen choice) }
    F := N.Field('level');
    if F = nil then
      F := N.Field('choice');
    if (F <> nil) and (F.Nodes.Count > 0) then
    begin
      i := 0;
      Fc := N.Field('whichChoice');
      if (Fc <> nil) and (Length(Fc.Nums) > 0) then
        i := System.Round(Fc.Nums[0]);
      if (i >= 0) and (i < F.Nodes.Count) then
        Walk(TVNode(F.Nodes[i]), Mm, Depth + 1);
    end;
    WalkList(N.Children, Mm, Depth + 1, True);
  end
  else
  begin
    F := N.Field('children');
    if F <> nil then
      for i := 0 to F.Nodes.Count - 1 do
        Walk(TVNode(F.Nodes[i]), Mm, Depth + 1);
    { (VRML 1: nodes in the body; a Separator keeps its changes to itself) }
    if N.Children.Count > 0 then
      WalkList(N.Children, Mm, Depth + 1, True);
  end;
end;

{ ===========================================================================
  TVrmlReader.Run  (function)
  Parameters:
    const S: String - the file; AMesh: TMesh3D - where the triangles go
  Returns:
    Integer - the triangles made
  =========================================================================== }
function TVrmlReader.Run(const S: String; AMesh: TMesh3D): Integer;
var
  Top: TList;
  N: TVNode;
  M: TM43;
begin
  Mesh := AMesh;
  Tris := 0;
  CurCol := -1;
  Tokenize(S);
  P := 0;
  Top := TList.Create;
  try
    while P < Toks.Count do
    begin
      if (Peek = 'PROTO') or (Peek = 'EXTERNPROTO') or (Peek = 'ROUTE') then
      begin
        { (a prototype or a route: stepped over to the end of its brackets) }
        Take;
        while (P < Toks.Count) and (Peek <> '{') and (Peek <> '[') and (Peek <> 'ROUTE') do
          Take;
        if Peek = '{' then
          ParseBody(TVNode(All[All.Add(TVNode.Create)]));
      end
      else if (Peek = '}') or (Peek = ']') then
        Take
      else
      begin
        N := ParseNode;
        if N <> nil then
          Top.Add(N);
      end;
    end;
    M := MIdent;
    WalkList(Top, M, 0, True);
  finally
    Top.Free;
  end;
  Result := Tris;
end;

function VrmlToMesh(const AText: String; AMesh: TMesh3D): Integer;
var
  R: TVrmlReader;
begin
  R := TVrmlReader.Create;
  try
    Result := R.Run(AText, AMesh);
  finally
    R.Free;
  end;
end;

end.
