// SPDX-License-Identifier: LGPL-2.1-or-later
{ Enclosures in the parts libraries, for the enclosure cover (UEnclosure). An enclosure is a part whose class is Enclosure, or a class below it. Its class fields
  give the cover: CoverWidth, CoverHeight and Units (in or mm); its child objects of the kind CoverHardware (or a kind below it) are what is already on the cover
  (a door handle, the disconnect handle, a latch), each with the fields X, Y (its centre, from the top left corner of the cover), Width, Height (cover units) and
  Shape (round or rect). An enclosure's symbols have the purpose cabinet (the door: the drawing of the cover, drawn on it, its largest rectangle on the
  cover's edge) or subpanel (the drawing of the plate inside; J63).
  Safety labels are parts of the class SafetyLabel: Width, Height, Units and Text. docs/enclosures_seed.py makes a library with these classes and a few enclosures.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UEnclLib;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, UPartsDb, UEnclosure, UTermStrip;

type
  { an enclosure found in a library }
  TEnclosureInfo = record
    UID, Name, LibraryName: String;
    CoverW, CoverH: Double;
    Units: Integer;
    Hardware: TCoverHardwareArray;
    Drawing: String;         // the part's symbol of the purpose cabinet (the door; the default one when there are several), '' none
    SubpanelDrawing: String; // J63: its symbol of the purpose subpanel, '' none
    { J64: its Subpanel object (the plate inside), in the enclosure's units: HasSubpanel when it has a size }
    HasSubpanel: Boolean;
    SubW, SubH, SubUsableW, SubUsableH, SubHoleX, SubHoleY, SubHoleD: Double;
  end;
  TEnclosureInfoArray = array of TEnclosureInfo;
  { a safety label found in a library (the class SafetyLabel): its size in mm and its text }
  TSafetyLabelInfo = record
    UID, Name, Text: String;
    WidthMm, HeightMm: Double;
  end;
  TSafetyLabelInfoArray = array of TSafetyLabelInfo;
  TPartsLibArray = array of TPartsLibrary;

{ True when the part at Index of the library is an enclosure (its class is Enclosure or below it) }
function IsEnclosurePart(Lib: TPartsLibrary; Index: Integer): Boolean;
{ reads the enclosure at Index of the library: False when it is not one or its cover has no size }
function ReadEnclosure(Lib: TPartsLibrary; Index: Integer; out Info: TEnclosureInfo): Boolean;
{ True when the part's class, or a class above it, is named AClass }
function PartIsOfClass(Lib: TPartsLibrary; Index: Integer; const AClass: String): Boolean;
{ every safety label of the libraries (fields Width, Height, Units (in or mm), Text); one without a size is 4 x 6 in }
function SafetyLabelsOf(const Libs: array of TPartsLibrary): TSafetyLabelInfoArray;
{ every enclosure of the libraries, in their order }
function EnclosuresOf(const Libs: array of TPartsLibrary): TEnclosureInfoArray;
{ J70: what can go on a DIN rail (ARail 'din35' or 'din15', RailMountKey): products of that mounting type, terminal blocks with none, products fitted
  on a base of that rail, with their footprints }
function RailProductsOf(const Libs: array of TPartsLibrary; const ARail: String): TTermProductArray;
{ (the same for a 35 mm rail) }
function TermBlockProductsOf(const Libs: array of TPartsLibrary): TTermProductArray;
{ the cover takes the enclosure: its name, size, units and hardware (the penetrations stay, at the same numbers) }
procedure ApplyEnclosure(Cover: TDrawEnclCover; const Info: TEnclosureInfo);

implementation

{ a number of a field (a point or a comma for the decimals); Def when it is empty or not a number }
function Num(const S: String; Def: Double): Double;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if not TryStrToFloat(StringReplace(Trim(S), ',', '.', [rfReplaceAll]), Result, FS) then
    Result := Def;
end;

{ ===========================================================================
  IsEnclosurePart  (function)
  Parameters:
    Lib: TPartsLibrary - an open parts library; Index: Integer - a part of it
  Returns:
    Boolean - True when the part's class, or a class above it, is named Enclosure
  =========================================================================== }
function IsEnclosurePart(Lib: TPartsLibrary; Index: Integer): Boolean;
begin
  Result := PartIsOfClass(Lib, Index, 'Enclosure');
end;

{ ===========================================================================
  PartIsOfClass  (function)
  Parameters:
    Lib: TPartsLibrary; Index: Integer - the part; const AClass: String - a class name (no quotes in it)
  Returns:
    Boolean - True when the part's class, or a class above it, has that name
  =========================================================================== }
function PartIsOfClass(Lib: TPartsLibrary; Index: Integer; const AClass: String): Boolean;
var
  Rows: TStringRows;
begin
  Result := False;
  if (Lib <> nil) and (Index >= 0) and (Index < Lib.PartCount) then
  begin
    Rows := Lib.QueryRows('with recursive up(id) as (select ' + IntToStr(Lib.Parts[Index].ClassID) +
      ' union select c.ParentID from PartClass c join up on c.ClassID = up.id where c.ParentID is not null) ' +
      'select count(*) from PartClass c join up on c.ClassID = up.id where c.Name = ''' + StringReplace(AClass, '''', '', [rfReplaceAll]) + '''');
    Result := (Length(Rows) > 0) and (Length(Rows[0]) > 0) and (StrToIntDef(Rows[0][0], 0) > 0);
  end;
end;

{ ===========================================================================
  SafetyLabelsOf  (function)
  Parameters:
    const Libs: array of TPartsLibrary - the open parts libraries (nil entries are skipped)
  Returns:
    TSafetyLabelInfoArray - every part of the class SafetyLabel (or below it)
  =========================================================================== }
function SafetyLabelsOf(const Libs: array of TPartsLibrary): TSafetyLabelInfoArray;
var
  L, i, k: Integer;
  V: TValueRowArray;
  Info: TSafetyLabelInfo;
  Mm: Double;
begin
  SetLength(Result, 0);
  for L := 0 to High(Libs) do
    if Libs[L] <> nil then
      for i := 0 to Libs[L].PartCount - 1 do
        if PartIsOfClass(Libs[L], i, 'SafetyLabel') then
        begin
          Info := Default(TSafetyLabelInfo);
          Info.UID := Libs[L].Parts[i].UID;
          Info.Name := Libs[L].Parts[i].Name;
          Mm := 25.4;
          V := Libs[L].FieldValues(Libs[L].Parts[i].ID);
          for k := 0 to High(V) do
            if V[k].ObjectID = 0 then
            begin
              if SameText(V[k].FieldName, 'Width') then
                Info.WidthMm := Num(V[k].ValueText, 0)
              else if SameText(V[k].FieldName, 'Height') then
                Info.HeightMm := Num(V[k].ValueText, 0)
              else if SameText(V[k].FieldName, 'Text') then
                Info.Text := V[k].ValueText
              else if SameText(V[k].FieldName, 'Units') and SameText(Trim(V[k].ValueText), 'mm') then
                Mm := 1;
            end;
          if Info.WidthMm <= 0 then
            Info.WidthMm := 4;
          if Info.HeightMm <= 0 then
            Info.HeightMm := 6;
          Info.WidthMm := Info.WidthMm * Mm;
          Info.HeightMm := Info.HeightMm * Mm;
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Info;
        end;
end;

{ ===========================================================================
  ReadEnclosure  (function)
  Parameters:
    Lib: TPartsLibrary; Index: Integer - the part
    out Info: TEnclosureInfo - what it says
  Returns:
    Boolean - True for an enclosure with a cover size
  Notes:
    The fields are read by name: CoverWidth, CoverHeight, Units of the part; X, Y, Width, Height, Shape of each child object of the kind CoverHardware
    (or a kind below it) that has an X and a Y.
  =========================================================================== }
function ReadEnclosure(Lib: TPartsLibrary; Index: Integer; out Info: TEnclosureInfo): Boolean;
var
  V: TValueRowArray;
  i, k, N: Integer;
  Ids: array of Int64;
  Found: Boolean;
  H: TCoverHardware;
  HasX, HasY: Boolean;
  Syms: TSymbolRowArray;
  SymId: Int64;
begin
  Info := Default(TEnclosureInfo);
  Result := IsEnclosurePart(Lib, Index);
  if Result then
  begin
    Info.UID := Lib.Parts[Index].UID;
    Info.Name := Lib.Parts[Index].Name;
    Info.LibraryName := Lib.LibraryName;
    Info.Units := ENCL_UNIT_IN;
    V := Lib.FieldValues(Lib.Parts[Index].ID);
    { J64: the fields of its Subpanel object (Width, Height, UsableWidth, UsableHeight, HoleSpacingX, HoleSpacingY, HoleDiameter) }
    for i := 0 to High(V) do
      if (V[i].ObjectID <> 0) and SameText(V[i].DeclaredBy, 'Subpanel') and V[i].HasValue then
      begin
        if SameText(V[i].FieldName, 'Width') then
          Info.SubW := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'Height') then
          Info.SubH := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'UsableWidth') then
          Info.SubUsableW := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'UsableHeight') then
          Info.SubUsableH := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'HoleSpacingX') then
          Info.SubHoleX := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'HoleSpacingY') then
          Info.SubHoleY := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'HoleDiameter') then
          Info.SubHoleD := Num(V[i].ValueText, 0);
      end;
    Info.HasSubpanel := (Info.SubW > 0) and (Info.SubH > 0);
    SetLength(Ids, 0);
    for i := 0 to High(V) do
      if V[i].ObjectID = 0 then
      begin
        if SameText(V[i].FieldName, 'CoverWidth') then
          Info.CoverW := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'CoverHeight') then
          Info.CoverH := Num(V[i].ValueText, 0)
        else if SameText(V[i].FieldName, 'Units') and SameText(Trim(V[i].ValueText), 'mm') then
          Info.Units := ENCL_UNIT_MM;
      end
      else
      begin
        Found := False;
        for k := 0 to High(Ids) do
          if Ids[k] = V[i].ObjectID then
            Found := True;
        if not Found then
        begin
          SetLength(Ids, Length(Ids) + 1);
          Ids[High(Ids)] := V[i].ObjectID;
        end;
      end;
    for k := 0 to High(Ids) do
    begin
      H := Default(TCoverHardware);
      HasX := False;
      HasY := False;
      { (only the fields CoverHardware declares: a Subpanel or another object with an X and a Y is not hardware of the cover) }
      for i := 0 to High(V) do
        if (V[i].ObjectID = Ids[k]) and SameText(V[i].DeclaredBy, 'CoverHardware') then
        begin
          H.Name := V[i].ObjectName;
          if SameText(V[i].FieldName, 'X') and V[i].HasValue then
          begin
            H.X := Num(V[i].ValueText, 0);
            HasX := True;
          end
          else if SameText(V[i].FieldName, 'Y') and V[i].HasValue then
          begin
            H.Y := Num(V[i].ValueText, 0);
            HasY := True;
          end
          else if SameText(V[i].FieldName, 'Width') then
            H.W := Num(V[i].ValueText, 0)
          else if SameText(V[i].FieldName, 'Height') then
            H.H := Num(V[i].ValueText, 0)
          else if SameText(V[i].FieldName, 'Shape') and SameText(Trim(V[i].ValueText), 'rect') then
            H.Shape := HW_RECT;
        end;
      if HasX and HasY then
      begin
        if H.H <= 0 then
          H.H := H.W;
        N := Length(Info.Hardware);
        SetLength(Info.Hardware, N + 1);
        Info.Hardware[N] := H;
      end;
    end;
    { the drawing of the cover: a symbol of the part whose purpose is cabinet (panel in a file made before J63 and not upgraded the same way; the default
      one first); the drawing of the subpanel: one whose purpose is subpanel }
    Syms := Lib.SymbolRows(Lib.Parts[Index].ID);
    SymId := 0;
    for i := 0 to High(Syms) do
      if (SameText(Syms[i].Purpose, 'cabinet') or SameText(Syms[i].Purpose, 'panel')) and ((SymId = 0) or Syms[i].IsDefault) then
        SymId := Syms[i].ID;
    if SymId <> 0 then
      Info.Drawing := Lib.SymbolDrawing(SymId);
    SymId := 0;
    for i := 0 to High(Syms) do
      if SameText(Syms[i].Purpose, 'subpanel') and ((SymId = 0) or Syms[i].IsDefault) then
        SymId := Syms[i].ID;
    if SymId <> 0 then
      Info.SubpanelDrawing := Lib.SymbolDrawing(SymId);
    Result := (Info.CoverW > 0) and (Info.CoverH > 0);
  end;
end;

{ ===========================================================================
  EnclosuresOf  (function)
  Parameters:
    const Libs: array of TPartsLibrary - the open parts libraries (nil entries are skipped)
  Returns:
    TEnclosureInfoArray - every enclosure with a cover size
  =========================================================================== }
function EnclosuresOf(const Libs: array of TPartsLibrary): TEnclosureInfoArray;
var
  L, i: Integer;
  Info: TEnclosureInfo;
begin
  SetLength(Result, 0);
  for L := 0 to High(Libs) do
    if Libs[L] <> nil then
      for i := 0 to Libs[L].PartCount - 1 do
        if ReadEnclosure(Libs[L], i, Info) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Info;
        end;
end;

{ ===========================================================================
  RailProductsOf  (function)
  Parameters:
    const Libs: array of TPartsLibrary - the open parts libraries (nil entries are skipped)
    const ARail: String - what the rail takes (MountingType.Rail: 'din35', 'din15'; RailMountKey)
  Returns:
    TTermProductArray - what can go on such a rail, by part number within each library
  Notes:
    J70. A product with a mounting type of that rail; a product with no mounting type at all whose class is TerminalBlock or below it (as before
    mounting types, J67); and a product that plugs into a base of that rail (a relay into its socket) as one item with its base, drawn with its footprint
    fitted on that base, or the base's own when it has none. In a library older than version 5 (no mounting types): the products of the class
    TerminalBlock and below it, whatever the rail.
    A footprint is a product's first Outline2D of the product alone (the lowest OutlineID): its Height is the length along the rail (its pitch) and its
    Width the width across the rail, in the outline's Units (mm, or in: made mm). A product without one is listed with HasFootprint False.
  =========================================================================== }
function RailProductsOf(const Libs: array of TPartsLibrary; const ARail: String): TTermProductArray;
const
  DOWN = 'with recursive down(id) as (select ClassID from PartClass where Name = ''TerminalBlock'' ' +
    'union select c.ClassID from PartClass c join down on c.ParentID = down.id) ';
  COLS = 'coalesce(o.OutlineID, 0), coalesce(o.Width, 0), coalesce(o.Height, 0), coalesce(o.Units, ''mm'') ';
var
  L, i: Integer;
  Rows: TStringRows;
  P: TTermProduct;
  K: Double;
  FS: TFormatSettings;
  R, OnRail: String;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  SetLength(Result, 0);
  R := '''' + StringReplace(ARail, '''', '''''', [rfReplaceAll]) + '''';
  for L := 0 to High(Libs) do
    if Libs[L] <> nil then
    begin
      if Libs[L].SchemaVersion >= 5 then
      begin
        OnRail := 'exists (select 1 from ProductMounting m join MountingType t on t.MountingID = m.MountingID where m.ProductID = %s and t.Rail = ' + R + ')';
        Rows := Libs[L].QueryRows(DOWN +
          'select p.UID, p.MPN, p.Manufacturer, coalesce(p.Description, ''''), ' + COLS + ', '''', '''' from Product p ' +
          'left join Outline2D o on o.OutlineID = (select min(OutlineID) from Outline2D where ProductID = p.ProductID and MountProductID is null) ' +
          'where ' + Format(OnRail, ['p.ProductID']) + ' or (not exists (select 1 from ProductMounting m where m.ProductID = p.ProductID) and p.ClassID in (select id from down)) ' +
          'union all ' +
          'select p.UID, p.MPN, p.Manufacturer, coalesce(p.Description, ''''), coalesce(f.OutlineID, o.OutlineID, 0), ' +
          'case when f.OutlineID is not null then coalesce(f.Width, 0) else coalesce(o.Width, 0) end, ' +
          'case when f.OutlineID is not null then coalesce(f.Height, 0) else coalesce(o.Height, 0) end, ' +
          'case when f.OutlineID is not null then f.Units else coalesce(o.Units, ''mm'') end, b.UID, b.MPN ' +
          'from ProductMount pm join Product p on p.ProductID = pm.ProductID join Product b on b.ProductID = pm.BaseID ' +
          'left join Outline2D f on f.OutlineID = (select min(OutlineID) from Outline2D where ProductID = p.ProductID and MountProductID = b.ProductID) ' +
          'left join Outline2D o on o.OutlineID = (select min(OutlineID) from Outline2D where ProductID = b.ProductID and MountProductID is null) ' +
          'where ' + Format(OnRail, ['b.ProductID']) + ' order by 2, 10');
      end
      else
        Rows := Libs[L].QueryRows(DOWN +
          'select p.UID, coalesce(p.MPN, ''''), coalesce(p.Manufacturer, ''''), coalesce(p.Description, ''''), ' + COLS + ', '''', '''' ' +
          'from Product p left join Outline2D o on o.OutlineID = (select min(OutlineID) from Outline2D where ProductID = p.ProductID) ' +
          'where p.ClassID in (select id from down) order by p.MPN');
      for i := 0 to High(Rows) do
        if Length(Rows[i]) >= 10 then
        begin
          P := Default(TTermProduct);
          P.UID := Rows[i][0];
          P.MPN := Rows[i][1];
          P.Maker := Rows[i][2];
          P.Desc := Rows[i][3];
          P.BaseUID := Rows[i][8];
          P.BaseMPN := Rows[i][9];
          P.LibraryName := Libs[L].LibraryName;
          K := 1;
          if SameText(Trim(Rows[i][7]), 'in') then
            K := 25.4;
          P.AcrossMm := StrToFloatDef(Rows[i][5], 0, FS) * K;
          P.AlongMm := StrToFloatDef(Rows[i][6], 0, FS) * K;
          P.HasFootprint := (StrToInt64Def(Rows[i][4], 0) > 0) and (P.AlongMm > 0) and (P.AcrossMm > 0);
          if P.HasFootprint then
            P.Drawing := Libs[L].OutlineDrawing(StrToInt64Def(Rows[i][4], 0));
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := P;
        end;
    end;
end;

function TermBlockProductsOf(const Libs: array of TPartsLibrary): TTermProductArray;
begin
  Result := RailProductsOf(Libs, 'din35');
end;

{ ===========================================================================
  ApplyEnclosure  (procedure)
  Parameters:
    Cover: TDrawEnclCover - the cover; const Info: TEnclosureInfo - the enclosure
  Notes:
    The cover's rectangle keeps its width (the scale changes so the new cover fits it) and takes the new shape.
  =========================================================================== }
procedure ApplyEnclosure(Cover: TDrawEnclCover; const Info: TEnclosureInfo);
begin
  Cover.EnclUID := Info.UID;
  Cover.EnclName := Info.Name;
  Cover.CoverW := Info.CoverW;
  Cover.CoverH := Info.CoverH;
  Cover.Units := Info.Units;
  Cover.Hardware := Copy(Info.Hardware, 0, Length(Info.Hardware));
  Cover.SetDrawing(Info.Drawing);
  Cover.Fit;
end;

end.
