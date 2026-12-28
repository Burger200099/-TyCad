// SPDX-License-Identifier: LGPL-2.1-or-later
{ The custom fields of a sheet's details: values of the types string, integer, date and graphic that a person defines on the Custom tab of the Design Details dialog and that the details block layout
  (UBlockLayout, the Details Block Layout editor) places by name: an item's Source is "custom:" followed by the field's name. They are saved in the sheet as a CUSTOMFIELDS element of its details,
  which TinyCAD skips.

  A date is kept as text in the form yyyy-mm-dd, an integer as the digits of the number; a graphic keeps the bytes and the type (the file extension) of its picture.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UCustomFields;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Contnrs, base64, UXMLReader, UXMLWriter;

type
  TCustomFieldKind = (cfString, cfInteger, cfDate, cfGraphic);

const
  CUSTOM_KIND_NAMES: array[TCustomFieldKind] of String = ('string', 'integer', 'date', 'graphic');
  CUSTOM_PREFIX = 'custom:';           // the start of the Source of an item that shows a custom field

type
  { TCustomField }

  TCustomField = class
  public
    Name: String;
    Kind: TCustomFieldKind;
    Value: String;                     // string / integer / date: the value as text (a date as yyyy-mm-dd)
    ImageType: String;                 // graphic: the file extension of the picture, without the dot
    ImageData: TBytes;                 // graphic: the picture file
    function Clone: TCustomField;
    function SameAs(Other: TCustomField): Boolean;
    function Text: String;             // what a block shows: the value, an integer or date that is not valid as an empty text
    function Source: String;           // the Source of an item that shows it
  end;

  { TCustomFields }

  TCustomFields = class
  private
    FItems: TObjectList;
    function GetCount: Integer;
    function GetItem(Index: Integer): TCustomField;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure Assign(Other: TCustomFields);
    function SameAs(Other: TCustomFields): Boolean;
    function Add(const AName: String; AKind: TCustomFieldKind): TCustomField;
    procedure Delete(Index: Integer);
    function IndexOf(const AName: String): Integer;       // not case-sensitive; -1 when there is none
    function Find(const AName: String): TCustomField;     // nil when there is none
    function FindBySource(const ASource: String): TCustomField;   // "custom:Name"; nil when it is not one or there is none
    function UniqueName(const ABase: String): String;     // ABase, or ABase with a number that no field has
    procedure WriteXML(W: TXMLWriter);
    procedure ReadXML(R: TXMLReader);                      // positioned on the CUSTOMFIELDS tag
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TCustomField read GetItem; default;
  end;

{ whether Value is acceptable for the kind: an integer is digits (with a sign), a date is yyyy-mm-dd, empty is always acceptable }
function CustomValueValid(AKind: TCustomFieldKind; const AValue: String): Boolean;
function CustomKindFromName(const S: String; out K: TCustomFieldKind): Boolean;
{ the date as the text a field keeps }
function CustomDateText(D: TDateTime): String;

implementation

function CustomDateText(D: TDateTime): String;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd', D);
end;

function CustomValueValid(AKind: TCustomFieldKind; const AValue: String): Boolean;
var
  D: TDateTime;
  I: Int64;
begin
  Result := True;
  if AValue = '' then
    Exit;
  case AKind of
    cfInteger: Result := TryStrToInt64(AValue, I);
    cfDate: Result := (Length(AValue) = 10) and TryStrToDate(AValue, D, 'yyyy-mm-dd', '-');
  end;
end;

function CustomKindFromName(const S: String; out K: TCustomFieldKind): Boolean;
var
  i: TCustomFieldKind;
begin
  Result := False;
  for i := Low(TCustomFieldKind) to High(TCustomFieldKind) do
    if SameText(S, CUSTOM_KIND_NAMES[i]) then
    begin
      K := i;
      Exit(True);
    end;
end;

function BytesToStr(const B: TBytes): String;
begin
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function StrToBytes(const S: String): TBytes;
begin
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

{ TCustomField }

function TCustomField.Clone: TCustomField;
begin
  Result := TCustomField.Create;
  Result.Name := Name;
  Result.Kind := Kind;
  Result.Value := Value;
  Result.ImageType := ImageType;
  Result.ImageData := Copy(ImageData, 0, Length(ImageData));
end;

function TCustomField.SameAs(Other: TCustomField): Boolean;
begin
  Result := (Name = Other.Name) and (Kind = Other.Kind) and (Value = Other.Value) and (ImageType = Other.ImageType) and
    (Length(ImageData) = Length(Other.ImageData)) and
    ((Length(ImageData) = 0) or CompareMem(@ImageData[0], @Other.ImageData[0], Length(ImageData)));
end;

function TCustomField.Text: String;
begin
  case Kind of
    cfGraphic: Result := '';
    cfString: Result := Value;
  else
    if CustomValueValid(Kind, Value) then
      Result := Value
    else
      Result := '';
  end;
end;

function TCustomField.Source: String;
begin
  Result := CUSTOM_PREFIX + Name;
end;

{ TCustomFields }

constructor TCustomFields.Create;
begin
  inherited Create;
  FItems := TObjectList.Create(True);
end;

destructor TCustomFields.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TCustomFields.GetCount: Integer;
begin
  Result := FItems.Count;
end;

function TCustomFields.GetItem(Index: Integer): TCustomField;
begin
  Result := TCustomField(FItems[Index]);
end;

procedure TCustomFields.Clear;
begin
  FItems.Clear;
end;

procedure TCustomFields.Assign(Other: TCustomFields);
var
  i: Integer;
begin
  Clear;
  if Other = nil then
    Exit;
  for i := 0 to Other.Count - 1 do
    FItems.Add(Other[i].Clone);
end;

function TCustomFields.SameAs(Other: TCustomFields): Boolean;
var
  i: Integer;
begin
  Result := (Other <> nil) and (Count = Other.Count);
  if Result then
    for i := 0 to Count - 1 do
      if not Items[i].SameAs(Other[i]) then
        Exit(False);
end;

function TCustomFields.Add(const AName: String; AKind: TCustomFieldKind): TCustomField;
begin
  Result := TCustomField.Create;
  Result.Name := AName;
  Result.Kind := AKind;
  FItems.Add(Result);
end;

procedure TCustomFields.Delete(Index: Integer);
begin
  FItems.Delete(Index);
end;

function TCustomFields.IndexOf(const AName: String): Integer;
var
  i: Integer;
begin
  for i := 0 to Count - 1 do
    if SameText(Items[i].Name, AName) then
      Exit(i);
  Result := -1;
end;

function TCustomFields.Find(const AName: String): TCustomField;
var
  i: Integer;
begin
  i := IndexOf(AName);
  if i < 0 then
    Result := nil
  else
    Result := Items[i];
end;

function TCustomFields.FindBySource(const ASource: String): TCustomField;
begin
  Result := nil;
  if (Length(ASource) > Length(CUSTOM_PREFIX)) and SameText(Copy(ASource, 1, Length(CUSTOM_PREFIX)), CUSTOM_PREFIX) then
    Result := Find(Copy(ASource, Length(CUSTOM_PREFIX) + 1, MaxInt));
end;

function TCustomFields.UniqueName(const ABase: String): String;
var
  n: Integer;
begin
  Result := ABase;
  n := 1;
  while IndexOf(Result) >= 0 do
  begin
    Inc(n);
    Result := ABase + ' ' + IntToStr(n);
  end;
end;

procedure TCustomFields.WriteXML(W: TXMLWriter);
var
  i: Integer;
  F: TCustomField;
begin
  W.AddTag('CUSTOMFIELDS');
  for i := 0 to Count - 1 do
  begin
    F := Items[i];
    W.AddTag('FIELD');
    W.AddAttribute('name', F.Name);
    W.AddAttribute('kind', CUSTOM_KIND_NAMES[F.Kind]);
    if F.Value <> '' then
      W.AddAttribute('value', F.Value);
    if (F.Kind = cfGraphic) and (Length(F.ImageData) > 0) then
    begin
      W.AddAttribute('imagetype', F.ImageType);
      W.AddAttribute('image', EncodeStringBase64(BytesToStr(F.ImageData)));
    end;
    W.CloseTag;
  end;
  W.CloseTag;
end;

procedure TCustomFields.ReadXML(R: TXMLReader);
var
  Nm, S: String;
  K: TCustomFieldKind;
  F: TCustomField;
begin
  Clear;
  R.IntoTag;
  while R.NextTag(Nm) do
    if Nm = 'FIELD' then
    begin
      S := 'string';
      R.GetAttribute('kind', S);
      if not CustomKindFromName(S, K) then
        K := cfString;
      S := '';
      R.GetAttribute('name', S);
      if (S <> '') and (IndexOf(S) < 0) then
      begin
        F := Add(S, K);
        S := '';
        R.GetAttribute('value', S); F.Value := S;
        S := '';
        R.GetAttribute('imagetype', S); F.ImageType := S;
        S := '';
        R.GetAttribute('image', S);
        if S <> '' then
          F.ImageData := StrToBytes(DecodeStringBase64(S));
      end;
    end;
  R.OutOfTag;
end;

end.
