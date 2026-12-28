// SPDX-License-Identifier: LGPL-2.1-or-later
{ 3D model files of a product (B9d): what kind of file it is (by its extension, else by its first bytes) and the size of the model read from the file, the box
  round all of its points (STEP and WRL with faces: the box of the model as UMesh3D draws it, placements of an assembly applied): STEP (CARTESIAN_POINT), STL (ASCII or binary), VRML / WRL (point [ ... ]) and Wavefront OBJ (v lines). IGES and the others are
  stored but not measured. The size is in millimetres: STEP says its units (MILLI METRE, INCH ...); STL, OBJ and WRL do not, so millimetres are taken
  and the caller says so. Width is the model's X, height its Y, depth its Z, as the file has them (the axes are not turned).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UModel3D;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, StrUtils, UMesh3D;

type
  { what ModelExtent found }
  TModelExtent = record
    Found: Boolean;           // there were points
    Width, Height, Depth: Double;   // mm (X, Y, Z)
    Units: String;            // the file's units: mm, in, m, cm ... ('' when the file does not say)
    Points: Integer;          // how many points were read
  end;

{ the kind of a model file: STEP, IGES, STL, WRL, OBJ or the extension in capitals ('' none); the bytes decide when the extension says nothing }
function ModelFormatOf(const AFileName, AData: String): String;
{ the box round the points of the model (see the unit's notes) }
function ModelExtent(const AData, AFormat: String): TModelExtent;
{ the size of a file as people say it: 512 B, 12.3 KB, 4.5 MB }
function ByteSizeText(ABytes: Int64): String;

implementation

{ ===========================================================================
  ModelFormatOf  (function)
  Parameters:
    const AFileName: String - the file's name (its extension); const AData: String - its first bytes (or all of it)
  Returns:
    String - STEP, IGES, STL, WRL, OBJ, another extension in capitals, '' when nothing says
  =========================================================================== }
function ModelFormatOf(const AFileName, AData: String): String;
var
  E, Head: String;
begin
  E := UpperCase(ExtractFileExt(AFileName));
  if (E <> '') and (E[1] = '.') then
    Delete(E, 1, 1);
  Head := UpperCase(Copy(AData, 1, 64));
  if (E = 'STEP') or (E = 'STP') or (Copy(Head, 1, 13) = 'ISO-10303-21;') then
    Result := 'STEP'
  else if (E = 'IGS') or (E = 'IGES') then
    Result := 'IGES'
  else if (E = 'WRL') or (E = 'VRML') or (Copy(Head, 1, 5) = '#VRML') then
    Result := 'WRL'
  else
    Result := E;
end;

{ ===========================================================================
  ByteSizeText  (function)
  Parameters:
    ABytes: Int64 - a size
  Returns:
    String - in B, KB or MB (1024)
  =========================================================================== }
function ByteSizeText(ABytes: Int64): String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if ABytes < 1024 then
    Result := IntToStr(ABytes) + ' B'
  else if ABytes < 1024 * 1024 then
    Result := FormatFloat('0.#', ABytes / 1024, FS) + ' KB'
  else
    Result := FormatFloat('0.#', ABytes / (1024 * 1024), FS) + ' MB';
end;

type
  { the box being made }
  TBox = record
    MinX, MinY, MinZ, MaxX, MaxY, MaxZ: Double;
    N: Integer;
  end;

{ a point into the box }
procedure AddPoint(var B: TBox; X, Y, Z: Double);
begin
  if B.N = 0 then
  begin
    B.MinX := X;
    B.MaxX := X;
    B.MinY := Y;
    B.MaxY := Y;
    B.MinZ := Z;
    B.MaxZ := Z;
  end
  else
  begin
    B.MinX := Min(B.MinX, X);
    B.MaxX := Max(B.MaxX, X);
    B.MinY := Min(B.MinY, Y);
    B.MaxY := Max(B.MaxY, Y);
    B.MinZ := Min(B.MinZ, Z);
    B.MaxZ := Max(B.MaxZ, Z);
  end;
  Inc(B.N);
end;

{ ===========================================================================
  ReadNumbers  (function)
  Parameters:
    const S: String; var P: Integer - the text and where to start (moved past what is read)
    Count: Integer - how many numbers; out V: array of Double - them
    Stop: Char - a character that ends the search (#0 none)
  Returns:
    Boolean - True when Count numbers were read before Stop (spaces, commas, brackets between them)
  =========================================================================== }
function ReadNumbers(const S: String; var P: Integer; Count: Integer; out V: array of Double; Stop: Char): Boolean;
var
  k, Start: Integer;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  k := 0;
  while (k < Count) and (P <= Length(S)) and (S[P] <> Stop) do
  begin
    if S[P] in ['0'..'9', '-', '+', '.'] then
    begin
      Start := P;
      while (P <= Length(S)) and (S[P] in ['0'..'9', '-', '+', '.', 'e', 'E']) do
        Inc(P);
      if TryStrToFloat(Copy(S, Start, P - Start), V[k], FS) then
        Inc(k);
    end
    else
      Inc(P);
  end;
  Result := k = Count;
end;

{ ===========================================================================
  StepUnits  (function)
  Parameters:
    const S: String - the STEP text (in capitals)
    out Factor: Double - mm per unit of the file
  Returns:
    String - mm, cm, m, in or ft ('' when it does not say: mm is taken)
  =========================================================================== }
function StepUnits(const S: String; out Factor: Double): String;
var
  P: Integer;
begin
  Factor := 1;
  Result := '';
  if (Pos('''INCH''', S) > 0) or (Pos('.INCH.', S) > 0) then
  begin
    Factor := 25.4;
    Result := 'in';
  end
  else if (Pos('''FOOT''', S) > 0) or (Pos('.FOOT.', S) > 0) then
  begin
    Factor := 304.8;
    Result := 'ft';
  end
  else
  begin
    { (the SI_UNIT of length: the one with .METRE.) }
    P := Pos('SI_UNIT(', S);
    while (P > 0) and (Pos('.METRE.', Copy(S, P, 40)) = 0) do
      P := PosEx('SI_UNIT(', S, P + 8);
    if P > 0 then
    begin
      if Pos('.MILLI.', Copy(S, P, 40)) > 0 then
        Result := 'mm'
      else if Pos('.CENTI.', Copy(S, P, 40)) > 0 then
      begin
        Factor := 10;
        Result := 'cm';
      end
      else
      begin
        Factor := 1000;
        Result := 'm';
      end;
    end;
  end;
end;

{ ===========================================================================
  ModelExtent  (function)
  Parameters:
    const AData: String - the whole file; const AFormat: String - from ModelFormatOf
  Returns:
    TModelExtent - Found False when the kind is not measured or no point was read
  =========================================================================== }
function ModelExtent(const AData, AFormat: String): TModelExtent;
var
  B: TBox;
  P, Q, E, i, Count: Integer;
  V: array[0..2] of Double;
  U: String;
  F: Double;
  Tri: Cardinal;
  Pt: array[0..2] of Single;
  IsAscii: Boolean;
  Mesh: TMesh3D;
begin
  Result := Default(TModelExtent);
  B := Default(TBox);
  F := 1;
  if AFormat = 'STEP' then
  begin
    U := UpperCase(AData);
    Result.Units := StepUnits(U, F);
    P := Pos('CARTESIAN_POINT', U);
    while P > 0 do
    begin
      { (CARTESIAN_POINT('name',(x,y,z)): the numbers after ',(' ) }
      Q := PosEx(',(', U, P + 15);
      if (Q > 0) and (Q < P + 400) then
      begin
        Q := Q + 2;
        if ReadNumbers(U, Q, 3, V, ')') then
          AddPoint(B, V[0], V[1], V[2]);
      end;
      P := PosEx('CARTESIAN_POINT', U, P + 15);
    end;
  end
  else if AFormat = 'STL' then
  begin
    IsAscii := (LowerCase(Copy(AData, 1, 5)) = 'solid') and (Pos('facet', Copy(AData, 1, 1000)) > 0);
    if IsAscii then
    begin
      P := Pos('vertex', AData);
      while P > 0 do
      begin
        Q := P + 6;
        if ReadNumbers(AData, Q, 3, V, #10) then
          AddPoint(B, V[0], V[1], V[2]);
        P := PosEx('vertex', AData, Q);
      end;
    end
    else if Length(AData) >= 84 then
    begin
      Move(AData[81], Tri, 4);
      Tri := LEtoN(Tri);
      Count := Min(Int64(Tri), (Length(AData) - 84) div 50);
      for i := 0 to Count - 1 do
        for E := 0 to 2 do
        begin
          Move(AData[84 + i * 50 + 12 + E * 12 + 1], Pt, 12);
          AddPoint(B, Pt[0], Pt[1], Pt[2]);
        end;
    end;
  end
  else if AFormat = 'OBJ' then
  begin
    P := 1;
    while P <= Length(AData) do
    begin
      if (AData[P] = 'v') and (P < Length(AData)) and (AData[P + 1] in [' ', #9]) and ((P = 1) or (AData[P - 1] in [#10, #13])) then
      begin
        Q := P + 1;
        if ReadNumbers(AData, Q, 3, V, #10) then
          AddPoint(B, V[0], V[1], V[2]);
        P := Q;
      end
      else
        Inc(P);
    end;
  end
  else if AFormat = 'WRL' then
  begin
    P := Pos('point', AData);
    while P > 0 do
    begin
      Q := P + 5;
      while (Q <= Length(AData)) and (AData[Q] in [' ', #9, #10, #13]) do
        Inc(Q);
      if (Q <= Length(AData)) and (AData[Q] = '[') then
      begin
        Inc(Q);
        while ReadNumbers(AData, Q, 3, V, ']') do
          AddPoint(B, V[0], V[1], V[2]);
      end;
      P := PosEx('point', AData, Q);
    end;
  end;
  if B.N > 0 then
  begin
    Result.Found := True;
    Result.Points := B.N;
    Result.Width := (B.MaxX - B.MinX) * F;
    Result.Height := (B.MaxY - B.MinY) * F;
    Result.Depth := (B.MaxZ - B.MinZ) * F;
  end;
  { (STEP and WRL: the box of the model as it is drawn - its faces with the placements of an assembly - when it has faces; the points alone count
    the axis systems and every use of a part once) }
  if (AFormat = 'STEP') or (AFormat = 'WRL') then
  begin
    Mesh := TMesh3D.Create;
    try
      if Mesh.Load(AData, AFormat, F) and (Mesh.TriangleCount > 0) then
      begin
        Result.Found := True;
        Result.Points := Mesh.PointCount;
        Result.Width := Mesh.MaxP.X - Mesh.MinP.X;
        Result.Height := Mesh.MaxP.Y - Mesh.MinP.Y;
        Result.Depth := Mesh.MaxP.Z - Mesh.MinP.Z;
      end;
    finally
      Mesh.Free;
    end;
  end;
end;

end.
