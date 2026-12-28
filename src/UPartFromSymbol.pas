// SPDX-License-Identifier: LGPL-2.1-or-later
unit UPartFromSymbol;

{$mode ObjFPC}{$H+}

{ Make part from this symbol (parts plan step 8): a symbol that is drawn in a design (and is no part yet) becomes a generic part of a parts library: the part itself, the
  symbol as its schematic symbol and one Terminal object for each pin of the symbol (with the pin's place on the symbol in SymbolPin). The symbol in the design then is the
  library's part (its PartInfo), so Insert Next Free Contact, the fit check, the parts list ... work on it at once.

  Which class the part gets is a guess from the letters of the symbol's reference (K = relay, Q = breaker ...; ClassGuessTable), the person can change it.
  Licence: LGPL 2.1 or later, as the rest of this port. }

interface

uses
  Classes, SysUtils, UPartsDb, USymbols;

type
  { what Make part from this symbol made }
  TMadePart = record
    PartID, SymbolID: Int64;
    Terminals: Integer;       // terminal objects made (one for each pin that has a number or a name, the first of two equal ones)
    Skipped: Integer;         // pins left out (no number and no name, or the same as an earlier one)
  end;

{ the name of the class a part with these reference letters would most likely be ('Relay' for 'K'); '' when none is known }
function GuessClassName(const ARefPrefix: String): String;
{ the pins of the symbol (of its first drawing): number and name of each, in the order they are drawn }
procedure SymbolPinList(ASym: TDesignFileSymbol; ANumbers, ANames: TStrings);
{ Makes the part (class AClassID) with the symbol and its terminals in ALib, in one piece: when anything is refused the part is deleted again and the EPartsError goes on. }
function MakePartFromSymbol(ALib: TPartsLibrary; ASym: TDesignFileSymbol; const AName, ARefPrefix, ADescription: String; AClassID: Int64;
  const AStandard: String = 'IEC'; const APurpose: String = 'schematic'): TMadePart;
{ the pins of a symbol as BindPins takes them (number, name and place on the symbol) }
function SymbolPins(ASym: TDesignFileSymbol): TSymPinArray;
{ the symbol of the design becomes the library's part: PartInfo is set from the part (the library must have been read again after the part was made) }
procedure LinkSymbolToPart(ALib: TPartsLibrary; ASym: TDesignFileSymbol; APartID: Int64);

implementation

uses
  UDrawingObjects, UPartData;

const
  { reference letters (upper case, the longest match wins) and the class of the part }
  ClassGuessTable: array[0..14] of record Letters, ClassName: String; end = (
    (Letters: 'K'; ClassName: 'Relay'),
    (Letters: 'KM'; ClassName: 'Contactor'),
    (Letters: 'Q'; ClassName: 'Breaker'),
    (Letters: 'F'; ClassName: 'Breaker'),
    (Letters: 'CB'; ClassName: 'Breaker'),
    (Letters: 'X'; ClassName: 'TerminalBlock'),
    (Letters: 'TB'; ClassName: 'TerminalBlock'),
    (Letters: 'PS'; ClassName: 'PowerSupply'),
    (Letters: 'G'; ClassName: 'PowerSupply'),
    (Letters: 'B'; ClassName: 'Sensor'),
    (Letters: 'S'; ClassName: 'Sensor'),
    (Letters: 'PL'; ClassName: 'Sensor'),
    (Letters: 'U'; ClassName: 'IOModule'),
    (Letters: 'A'; ClassName: 'ControlModule'),
    (Letters: 'PLC'; ClassName: 'ControlModule'));

function GuessClassName(const ARefPrefix: String): String;
var
  i, BestLen: Integer;
  R: String;
begin
  Result := '';
  BestLen := 0;
  R := UpperCase(Trim(ARefPrefix));
  while (R <> '') and (R[Length(R)] in ['0'..'9', '?', '_', '-']) do
    Delete(R, Length(R), 1);
  for i := Low(ClassGuessTable) to High(ClassGuessTable) do
    if (ClassGuessTable[i].Letters = R) and (Length(R) > BestLen) then
    begin
      Result := ClassGuessTable[i].ClassName;
      BestLen := Length(R);
    end;
end;

procedure SymbolPinList(ASym: TDesignFileSymbol; ANumbers, ANames: TStrings);
var
  L: TList;
  i: Integer;
  O: TDrawingObject;
begin
  ANumbers.Clear;
  ANames.Clear;
  L := TList.Create;
  try
    ASym.GetMethodObjects(0, True, L);
    for i := 0 to L.Count - 1 do
    begin
      O := TDrawingObject(L[i]);
      if O is TDrawPin then
      begin
        ANumbers.Add(TDrawPin(O).Number);
        ANames.Add(TDrawPin(O).Str);
      end;
    end;
  finally
    L.Free;
  end;
end;

function MakePartFromSymbol(ALib: TPartsLibrary; ASym: TDesignFileSymbol; const AName, ARefPrefix, ADescription: String; AClassID: Int64;
  const AStandard: String; const APurpose: String): TMadePart;
var
  L: TList;
  i, Sort: Integer;
  O: TDrawingObject;
  Pin: TDrawPin;
  Terminal, Obj: Int64;
  Nm: String;
  Seen: TStringList;
begin
  Result.PartID := 0; Result.SymbolID := 0; Result.Terminals := 0; Result.Skipped := 0;
  Result.PartID := ALib.AddPart(AName, AClassID, ARefPrefix, ADescription);
  Seen := TStringList.Create;
  L := TList.Create;
  try
    try
      Seen.CaseSensitive := False;
      Seen.Sorted := True;
      Seen.Duplicates := dupIgnore;
      Result.SymbolID := ALib.AddSymbol(Result.PartID, AStandard, APurpose, ASym.Name, SymbolXMLText(ASym, True));
      Terminal := ALib.KindIDOfName('Terminal');
      ASym.GetMethodObjects(0, True, L);
      Sort := 0;
      for i := 0 to L.Count - 1 do
      begin
        O := TDrawingObject(L[i]);
        if not (O is TDrawPin) then
          Continue;
        Pin := TDrawPin(O);
        Nm := Trim(Pin.Number);
        if Nm = '' then
          Nm := Trim(Pin.Str);
        if (Nm = '') or (Seen.IndexOf(Nm) >= 0) then
        begin
          Inc(Result.Skipped);
          Continue;
        end;
        Seen.Add(Nm);
        Inc(Sort);
        Obj := ALib.AddObject(Result.PartID, 0, Terminal, Nm, Trim(Pin.Number), Trim(Pin.Str), Sort * 10);
        ALib.AddSymbolPin(Result.SymbolID, Obj, Pin.PointA.x, Pin.PointA.y, Pin.Dir);
        Inc(Result.Terminals);
      end;
    except
      ALib.DeletePart(Result.PartID);
      Result.PartID := 0;
      raise;
    end;
  finally
    L.Free;
    Seen.Free;
  end;
end;

function SymbolPins(ASym: TDesignFileSymbol): TSymPinArray;
var
  L: TList;
  i: Integer;
  P: TDrawPin;
begin
  SetLength(Result, 0);
  L := TList.Create;
  try
    ASym.GetMethodObjects(0, True, L);
    for i := 0 to L.Count - 1 do
      if TObject(L[i]) is TDrawPin then
      begin
        P := TDrawPin(L[i]);
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)].Number := Trim(P.Number);
        Result[High(Result)].Name := Trim(P.Str);
        Result[High(Result)].X := P.PointA.x;
        Result[High(Result)].Y := P.PointA.y;
      end;
  finally
    L.Free;
  end;
end;

procedure LinkSymbolToPart(ALib: TPartsLibrary; ASym: TDesignFileSymbol; APartID: Int64);
var
  Idx: Integer;
begin
  Idx := ALib.PartIndexOfID(APartID);
  if Idx >= 0 then
  begin
    ASym.PartInfo := ALib.PartCopyOf(Idx);
    ASym.PartInfo.Pins := ALib.BindPins(APartID, '', SymbolPins(ASym));
  end;
end;

end.
