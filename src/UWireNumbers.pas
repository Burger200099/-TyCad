// SPDX-License-Identifier: LGPL-2.1-or-later
{ Wire numbers (a TyCAD extension): the number a wire is given when it is drawn, and the wires of a design that share a number.

  A wire started from nothing, a symbol or a part is numbered after the rung its first point is on and its place on that rung: the rung number followed by
  a trailing number, 0 for the left-most wire of the rung, then 1, 2 ... going right (rung 204: 2040, 2041, 2042). A wire drawn between two others takes
  the place of the one to its right, and the program's own numbers from there on are shifted up by one (every wire with such a number: the wires that
  extend it too). A number typed in (TDrawLine.NumberAuto False) is the person's: it is never shifted, and the program's numbers step over it (2040 at
  the left, 2041 typed in at the right: a wire drawn in the middle is 2042). So is a number used by any wire numbered for another rung. The places are
  counted sheet by sheet (a rung number used on two sheets: the first sheet's wires come first), then left to right by the left-most end of the number's
  wires on that rung.
  A wire started on another wire takes that wire's number exactly (none when it has none: UEdit.TWireTool). A wire started off the rung grid, or on a
  sheet with no rung grid, gets no number.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UWireNumbers;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, UDPoint, UDrawTypes, UDrawingObjects, UDesign;

type
  { a wire with a given number, and where it is }
  TWireRef = record
    SheetIndex: Integer;    // the sheet of the design
    Obj: TDrawLine;         // the wire
    HasRung: Boolean;       // it starts on the sheet's rung grid
    Rung: Integer;          // the rung its first point is on (when HasRung)
  end;
  TWireRefArray = array of TWireRef;

{ The sheet's rung grid (the first one; a sheet has one), nil when it has none }
function SheetRungGrid(Sheet: TDesignSheet): TDrawRungGrid;
{ The rung number at a point of the sheet; False off the rung grid or with no rung grid }
function RungAtPoint(Sheet: TDesignSheet; const P: TDPoint; out Rung: Integer): Boolean;
{ The rung a wire is on: its first point's, else its second point's }
function RungOfWire(Sheet: TDesignSheet; W: TDrawLine; out Rung: Integer): Boolean;
{ The number a new wire started at P gets: the rung number + its place on the rung, the program's numbers to the right of it being shifted up to make
  room; '' when P is not on a rung (Rung: the rung number) }
function PlaceAutoNumber(Design: TDesignFile; Sheet: TDesignSheet; const P: TDPoint; out Rung: Integer): String;
{ Every wire of the design with the number (none for ''), in sheet order then drawing order }
function WiresWithNumber(Design: TDesignFile; const Number: String): TWireRefArray;

implementation

{ ===========================================================================
  SheetRungGrid  (function)
  Parameters:
    Sheet: TDesignSheet - the sheet
  Returns:
    TDrawRungGrid - the first rung grid of the sheet, nil when it has none
  Notes:
    A sheet has one rung grid; only the first one counts, as in ULinks.RungOfObject.
  =========================================================================== }
function SheetRungGrid(Sheet: TDesignSheet): TDrawRungGrid;
var
  i: Integer;
begin
  Result := nil;
  if Sheet = nil then
    Exit;      { (no sheet: no grid) }
  i := 0;
  while (Result = nil) and (i < Sheet.Drawing.Count) do
  begin
    if Sheet.Drawing[i] is TDrawRungGrid then
      Result := Sheet.Drawing[i] as TDrawRungGrid;
    Inc(i);
  end;
end;

{ ===========================================================================
  RungAtPoint  (function)
  Parameters:
    Sheet: TDesignSheet - the sheet
    const P: TDPoint - a point, in design units
    out Rung: Integer - the rung number there
  Returns:
    Boolean - True when P is on the sheet's rung grid
  Notes:
    The row of the rung grid P falls in and that row's number (TDrawRungGrid.LineNumberAt).
  =========================================================================== }
function RungAtPoint(Sheet: TDesignSheet; const P: TDPoint; out Rung: Integer): Boolean;
var
  Grid: TDrawRungGrid;
begin
  Rung := 0;
  Grid := SheetRungGrid(Sheet);
  if Grid = nil then
    Result := False
  else
    Result := Grid.LineNumberAt(P, Rung);
end;

{ ===========================================================================
  RungOfWire  (function)
  Parameters:
    Sheet: TDesignSheet - the sheet the wire is on
    W: TDrawLine - the wire
    out Rung: Integer - the rung number
  Returns:
    Boolean - True when either end of the wire is on the rung grid
  Notes:
    The rung of the wire's first point; when that is off the grid, the rung of its second point.
  =========================================================================== }
function RungOfWire(Sheet: TDesignSheet; W: TDrawLine; out Rung: Integer): Boolean;
begin
  Result := RungAtPoint(Sheet, W.PointA, Rung);
  if not Result then
    Result := RungAtPoint(Sheet, W.PointB, Rung);
end;

type
  { one of the program's numbers on the rung being numbered: its wires, and where it is }
  TAutoGroup = record
    Number: String;
    Wires: array of TDrawLine;
    SheetPos: Integer;      // the first sheet it has a wire on the rung on (MaxInt: none any more)
    XPos: Double;           // the left-most end of its wires on the rung, on that sheet
    IsNew: Boolean;         // the wire being drawn
    NewNumber: String;
  end;
  TAutoGroups = array of TAutoGroup;

{ ===========================================================================
  DesignSheetList  (function)
  Parameters:
    Design: TDesignFile - the design (nil: only Sheet)
    Sheet: TDesignSheet - the sheet being drawn on
    out Current: Integer - the place of Sheet in the list
  Returns:
    TList - the sheets to look at, in order (the caller frees the list, not the sheets)
  Notes:
    The design's sheets; the sheet being drawn on is added at the end when it is not one of them (a symbol being edited).
  =========================================================================== }
function DesignSheetList(Design: TDesignFile; Sheet: TDesignSheet; out Current: Integer): TList;
var
  i: Integer;
begin
  Result := TList.Create;
  if Design <> nil then
    for i := 0 to Design.SheetCount - 1 do
      Result.Add(Design.Sheets[i]);
  Current := Result.IndexOf(Sheet);
  if Current < 0 then
    Current := Result.Add(Sheet);
end;

{ ===========================================================================
  GroupBefore  (function)
  Parameters:
    const A: TAutoGroup - a number on the rung
    const B: TAutoGroup - another
  Returns:
    Boolean - True when A comes before B on the rung: an earlier sheet, or the same sheet and further left; at the same place the wire being drawn comes
    after the others, and numbers with no wire on the rung any more keep their order (their trailing number)
  =========================================================================== }
function GroupBefore(const A, B: TAutoGroup): Boolean;
begin
  if A.SheetPos <> B.SheetPos then
    Result := A.SheetPos < B.SheetPos
  else if A.XPos <> B.XPos then
    Result := A.XPos < B.XPos
  else if A.IsNew <> B.IsNew then
    Result := B.IsNew
  else
    Result := CompareStr(A.Number, B.Number) < 0;
end;

{ ===========================================================================
  PlaceAutoNumber  (function)
  Parameters:
    Design: TDesignFile - the design (nil: only Sheet is looked at)
    Sheet: TDesignSheet - the sheet being drawn on
    const P: TDPoint - where the new wire starts, in design units
    out Rung: Integer - the rung P is on
  Returns:
    String - the new wire's number ('' when P is not on a rung)
  Notes:
    The program's numbers of the rung (wires with NumberAuto and NumberRung = Rung whose number no typed-in wire shares) are put in order with the new
    wire, and given the trailing numbers 0, 1, 2 ... in that order, stepping over every other number in use (typed in, or numbered for another rung).
    The wires of a number that changes are given the new one; this is part of the drawing's undo step (the view's BeginChange around the click).
  =========================================================================== }
function PlaceAutoNumber(Design: TDesignFile; Sheet: TDesignSheet; const P: TDPoint; out Rung: Integer): String;
var
  Sheets: TList;
  Reserved: TStringList;
  Groups: TAutoGroups;
  Tmp: TAutoGroup;
  Current, si, i, g, k, n, Rr: Integer;
  O: TDrawingObject;
  W: TDrawLine;
  Sh: TDesignSheet;
  Fixed: Boolean;
  X: Double;
  Cand: String;
begin
  Result := '';
  if RungAtPoint(Sheet, P, Rung) then
  begin
    Sheets := DesignSheetList(Design, Sheet, Current);
    Reserved := TStringList.Create;
    try
      Reserved.Sorted := True;
      Reserved.Duplicates := dupIgnore;
      SetLength(Groups, 0);
      { 1. every number in use: the program's numbers of this rung become groups, the rest are reserved }
      for si := 0 to Sheets.Count - 1 do
      begin
        Sh := TDesignSheet(Sheets[si]);
        for i := 0 to Sh.Drawing.Count - 1 do
        begin
          O := Sh.Drawing[i];
          if (O.GetType = xWire) and (O is TDrawLine) and ((O as TDrawLine).WireNumber <> '') then
          begin
            W := O as TDrawLine;
            if W.NumberAuto and (W.NumberRung = Rung) then
            begin
              g := 0;
              while (g < Length(Groups)) and (Groups[g].Number <> W.WireNumber) do
                Inc(g);
              if g = Length(Groups) then
              begin
                SetLength(Groups, g + 1);
                Groups[g].Number := W.WireNumber;
                SetLength(Groups[g].Wires, 0);
                Groups[g].SheetPos := MaxInt;
                Groups[g].XPos := 0;
                Groups[g].IsNew := False;
              end;
              n := Length(Groups[g].Wires);
              SetLength(Groups[g].Wires, n + 1);
              Groups[g].Wires[n] := W;
              { where it is: its left-most end on the rung, on the first sheet it is on the rung on }
              if (RungAtPoint(Sh, W.PointA, Rr) and (Rr = Rung)) or (RungAtPoint(Sh, W.PointB, Rr) and (Rr = Rung)) then
              begin
                X := W.PointA.x;
                if W.PointB.x < X then
                  X := W.PointB.x;
                if (si < Groups[g].SheetPos) or ((si = Groups[g].SheetPos) and (X < Groups[g].XPos)) then
                begin
                  Groups[g].SheetPos := si;
                  Groups[g].XPos := X;
                end;
              end;
            end
            else
              Reserved.Add(W.WireNumber);
          end;
        end;
      end;
      { 2. a number a typed-in wire shares is the person's: it stays as it is }
      n := 0;
      for g := 0 to High(Groups) do
      begin
        Fixed := Reserved.IndexOf(Groups[g].Number) >= 0;
        if not Fixed then
        begin
          Groups[n] := Groups[g];
          Inc(n);
        end;
      end;
      SetLength(Groups, n + 1);
      { 3. the new wire, then everything in order along the rung }
      Groups[n].Number := '';
      SetLength(Groups[n].Wires, 0);
      Groups[n].SheetPos := Current;
      Groups[n].XPos := P.x;
      Groups[n].IsNew := True;
      for i := 1 to High(Groups) do
      begin
        Tmp := Groups[i];
        g := i - 1;
        while (g >= 0) and GroupBefore(Tmp, Groups[g]) do
        begin
          Groups[g + 1] := Groups[g];
          Dec(g);
        end;
        Groups[g + 1] := Tmp;
      end;
      { 4. the trailing numbers 0, 1, 2 ... in that order, over the reserved ones }
      k := 0;
      for g := 0 to High(Groups) do
      begin
        Cand := IntToStr(Rung) + IntToStr(k);
        while Reserved.IndexOf(Cand) >= 0 do
        begin
          Inc(k);
          Cand := IntToStr(Rung) + IntToStr(k);
        end;
        Groups[g].NewNumber := Cand;
        Inc(k);
      end;
      { 5. the wires of each number that moved get the new one (their lists were made before any changed, so two numbers cannot get mixed up) }
      for g := 0 to High(Groups) do
      begin
        if Groups[g].IsNew then
          Result := Groups[g].NewNumber
        else if Groups[g].NewNumber <> Groups[g].Number then
          for i := 0 to High(Groups[g].Wires) do
            Groups[g].Wires[i].WireNumber := Groups[g].NewNumber;
      end;
    finally
      Reserved.Free;
      Sheets.Free;
    end;
  end;
end;

{ ===========================================================================
  WiresWithNumber  (function)
  Parameters:
    Design: TDesignFile - the design
    const Number: String - a wire number
  Returns:
    TWireRefArray - each wire with the number, its sheet and its rung; empty for '' or no design
  =========================================================================== }
function WiresWithNumber(Design: TDesignFile; const Number: String): TWireRefArray;
var
  s, i, n: Integer;
  O: TDrawingObject;
  Sh: TDesignSheet;
begin
  SetLength(Result, 0);
  if (Design = nil) or (Number = '') then
    Exit;      { (nothing to look for) }
  n := 0;
  for s := 0 to Design.SheetCount - 1 do
  begin
    Sh := Design.Sheets[s];
    for i := 0 to Sh.Drawing.Count - 1 do
    begin
      O := Sh.Drawing[i];
      if (O.GetType = xWire) and (O is TDrawLine) and ((O as TDrawLine).WireNumber = Number) then
      begin
        SetLength(Result, n + 1);
        Result[n].SheetIndex := s;
        Result[n].Obj := O as TDrawLine;
        Result[n].HasRung := RungOfWire(Sh, O as TDrawLine, Result[n].Rung);
        Inc(n);
      end;
    end;
  end;
end;

end.
