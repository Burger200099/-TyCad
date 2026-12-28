// SPDX-License-Identifier: LGPL-2.1-or-later
{ A2e: do the part details kept in a design (the part copy: name, class, requirements) still match the part in the parts library?  The design keeps its own copy
  of every part it uses; when the library's part is changed afterwards (its Revision goes up) the copy is out of date.  CheckDesignParts lists the parts whose copy
  differs; UpdatePartCopies reads the copies again from the library.  The product chosen for a placed part is not touched (its fit to the new requirements is judged again).
  The drawing of the symbol is not read again: only the part details.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UPartRevision;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, UDesign, UDrawingObjects, USymbols, UPartData, UPartsDb;

type
  TPartCheckItem = record
    Sym: TDesignFileSymbol;      // the symbol (shared by every placement of it)
    Refs: String;                // the references of its placements, comma separated ('' when none has a reference)
    Name, DesignRev, LibRev: String;
    Reason: String;              // what differs, in words
    InLibrary: Boolean;          // False: the open library has no part with this GUID (Reason says so; it is not updated)
  end;
  TPartCheckItemArray = array of TPartCheckItem;

{ the parts of the design whose copy is out of date against ALib, or that ALib does not have (the symbol of a part used on several sheets is listed once) }
function CheckDesignParts(ADesign: TDesignFile; ALib: TPartsLibrary): TPartCheckItemArray;
{ reads the copy of every listed part that is in the library again; returns how many were updated }
function UpdatePartCopies(const Items: TPartCheckItemArray; ALib: TPartsLibrary): Integer;
{ what differs between a part copy and the library's current part, in words ('' when nothing); Rev is the library's revision }
function PartCopyDifference(const ACopy, ALibCopy: TPartCopy; const ACopyRev, ALibRev: String): String;

implementation

uses UStrings;

{ ===========================================================================
  RatingsSame  (function)
  Parameters:
    A, B: TRatingDataArray - two lists of requirements
  Returns:
    Boolean - True when they ask for the same things
  =========================================================================== }
function RatingsSame(const A, B: TRatingDataArray): Boolean;
var
  i: Integer;
begin
  Result := Length(A) = Length(B);
  if not Result then
    Exit;
  for i := 0 to High(A) do
    if (A[i].Quantity <> B[i].Quantity) or (A[i].Unit_ <> B[i].Unit_) or (A[i].Condition <> B[i].Condition) or (A[i].Sense <> B[i].Sense) or (A[i].AppliesTo <> B[i].AppliesTo) or
       (A[i].HasMin <> B[i].HasMin) or (A[i].HasTyp <> B[i].HasTyp) or (A[i].HasMax <> B[i].HasMax) or
       (A[i].HasMin and (A[i].Min <> B[i].Min)) or (A[i].HasTyp and (A[i].Typ <> B[i].Typ)) or (A[i].HasMax and (A[i].Max <> B[i].Max)) then
      Exit(False);
end;

function PartCopyDifference(const ACopy, ALibCopy: TPartCopy; const ACopyRev, ALibRev: String): String;
  procedure Add(const S: String);
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + S;
  end;
begin
  Result := '';
  if (ACopyRev <> '') and (ACopyRev <> ALibRev) then
    Add(Format(rsPartRevisionChanged, [ACopyRev, ALibRev]));
  if ACopy.Name <> ALibCopy.Name then
    Add(Format(rsPartRenamed, [ALibCopy.Name]));
  if ACopy.ClassName <> ALibCopy.ClassName then
    Add(Format(rsPartClassChanged, [ALibCopy.ClassName]));
  if not RatingsSame(ACopy.Needs, ALibCopy.Needs) then
    Add(rsPartRequirementsChanged);
  { a copy that never stored the revision (made before the revision was kept) is judged by what it holds only; nothing differs -> nothing to report }
  if (Result = '') and (ACopyRev <> '') and (ACopyRev <> ALibRev) then
    Result := Format(rsPartRevisionChanged, [ACopyRev, ALibRev]);
end;

{ ===========================================================================
  CheckDesignParts  (function)
  Parameters:
    ADesign: TDesignFile - the design (all its sheets)
    ALib: TPartsLibrary - the open parts library
  Returns:
    TPartCheckItemArray - the parts to report
  =========================================================================== }
function CheckDesignParts(ADesign: TDesignFile; ALib: TPartsLibrary): TPartCheckItemArray;
var
  s, i, k, Ix: Integer;
  O: TDrawingObject;
  M: TDrawMethod;
  Sym: TDesignFileSymbol;
  Info: TSymbolInfo;
  Cur: TPartCopy;
  Reason: String;
  R: String;
begin
  SetLength(Result, 0);
  for s := 0 to ADesign.SheetCount - 1 do
    for i := 0 to ADesign.Sheets[s].Drawing.Count - 1 do
    begin
      O := ADesign.Sheets[s].Drawing[i];
      if not (O is TDrawMethod) then
        Continue;
      M := TDrawMethod(O);
      Info := M.GetSymbolData;
      if not (Info is TDesignFileSymbol) then
        Continue;
      Sym := TDesignFileSymbol(Info);
      if Sym.PartInfo.IsEmpty then
        Continue;
      R := M.GetRef;
      k := 0;
      while (k < Length(Result)) and (Result[k].Sym <> Sym) do
        Inc(k);
      if k < Length(Result) then
      begin
        if R <> '' then
        begin
          if Result[k].Refs <> '' then
            Result[k].Refs := Result[k].Refs + ', ';
          Result[k].Refs := Result[k].Refs + R;
        end;
        Continue;
      end;
      Ix := ALib.FindPart(Sym.PartInfo.UID);
      if Ix < 0 then
        Reason := rsPartNotInLibrary
      else
      begin
        Cur := ALib.PartCopyOf(Ix);
        Reason := PartCopyDifference(Sym.PartInfo, Cur, Sym.PartInfo.Revision, ALib.Parts[Ix].Revision);
        if Reason = '' then
          Continue;      { (a symbol that matches is not listed) }
      end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Sym := Sym;
      Result[High(Result)].Refs := R;
      Result[High(Result)].Name := Sym.PartInfo.Name;
      Result[High(Result)].DesignRev := Sym.PartInfo.Revision;
      Result[High(Result)].InLibrary := Ix >= 0;
      if Ix >= 0 then
        Result[High(Result)].LibRev := ALib.Parts[Ix].Revision
      else
        Result[High(Result)].LibRev := '';
      Result[High(Result)].Reason := Reason;
    end;
end;

{ ===========================================================================
  UpdatePartCopies  (function)
  Parameters:
    Items: TPartCheckItemArray - from CheckDesignParts
    ALib: TPartsLibrary - the library
  Returns:
    Integer - how many copies were read again
  =========================================================================== }
function UpdatePartCopies(const Items: TPartCheckItemArray; ALib: TPartsLibrary): Integer;
var
  i, Ix: Integer;
  Keep: TPartCopy;
begin
  Result := 0;
  for i := 0 to High(Items) do
  begin
    if not Items[i].InLibrary then
      Continue;
    Ix := ALib.FindPart(Items[i].Sym.PartInfo.UID);
    if Ix < 0 then
      Continue;
    Keep := Items[i].Sym.PartInfo;
    Items[i].Sym.PartInfo := ALib.PartCopyOf(Ix);
    { what the symbol of this placement shows of the part stays as it was (the object is a choice made when it was placed) }
    Items[i].Sym.PartInfo.ObjectName := Keep.ObjectName;
    Items[i].Sym.PartInfo.ObjectKind := Keep.ObjectKind;
    Items[i].Sym.PartInfo.ObjectForm := Keep.ObjectForm;
    Items[i].Sym.PartInfo.Pins := Keep.Pins;          // the pin attributes are the placement's own (entered or taken from the library when it was placed)
    Inc(Result);
  end;
end;

end.
