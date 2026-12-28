// SPDX-License-Identifier: LGPL-2.1-or-later
{ UNetAttrs - the electrical attributes of a net, kept in the design (D2).

  A net is not stored in a .dsn (it is worked out from the wires, see UNetList), so the attributes are kept by the net's NAME: the name a power symbol or a label gives it, else
  the generated name (_N_12). Each entry holds a signal type (free text, with a list of usual ones to pick from: '24 V DC', '4-20 mA', '120 V AC' ...), a voltage in volts and a
  current in amperes; each of the three may be left unset. A net with no entry, or an entry with all three unset, is "not set".

  The entries are saved at the end of the file as <NETATTRS><NET name= signal= voltage= current=/></NETATTRS>, only when there is one, so a design without them is written as
  before. Undo and redo already carry them, since a step is a copy of the whole file.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UNetAttrs;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, UXMLWriter, UXMLReader;

type
  TNetAttr = record
    Name: String;                 // the net's name
    Signal: String;               // '' = not set
    HasVoltage, HasCurrent: Boolean;
    Voltage: Double;              // V
    Current: Double;              // A
  end;
  TNetAttrArray = array of TNetAttr;

const
  { signal types offered in the pick list (the entry is free text, these are only suggestions) }
  NET_SIGNAL_TYPES: array[0..11] of String = (
    '24 V DC', '12 V DC', '5 V DC', '0 V / common', '120 V AC', '230 V AC', '400 V AC', '4-20 mA', '0-10 V', 'Digital 24 V', 'Ethernet', 'PE (earth)');

{ true when the entry says anything (a signal type, a voltage or a current) }
function NetAttrIsSet(const A: TNetAttr): Boolean;
{ the position of the entry with that name (compared ignoring case), -1 when there is none }
function FindNetAttr(const List: TNetAttrArray; const Name: String): Integer;
{ the entry for the name; an empty one carrying only the name when there is none }
function GetNetAttr(const List: TNetAttrArray; const Name: String): TNetAttr;
{ puts the entry in the list (replacing the one of that name); an entry that says nothing removes it }
procedure SetNetAttr(var List: TNetAttrArray; const A: TNetAttr);
{ 'name' -> 'name' with the three parts as a person reads them: '24 V DC, 24 V, 0.5 A' (only the parts that are set) }
function NetAttrText(const A: TNetAttr): String;
{ the library's kind of signal (digital, relay, pulse, analog_voltage, analog_current, temperature, serial) a typed signal type stands for: '4-20 mA' is analog_current, '0-10 V' analog_voltage,
  'Digital 24 V' digital, 'Ethernet' serial; the library's own words stand for themselves. '' when it says nothing about the kind of signal (a supply such as '24 V DC', or any other text) }
function SignalClassOf(const Text: String): String;
{ can the two kinds of signal be on one net? Equal ones can; digital, relay and pulse can with each other (a relay contact drives a digital input); '' fits anything }
function SignalsCompatible(const A, B: String): Boolean;
{ a number typed by a person: '24', '24V', '0.5 A', '1,5' -> the value; false when it is not a number (an empty text is not a number) }
function ParseNetNumber(const S: String; out V: Double): Boolean;
function FormatNetNumber(V: Double): String;

procedure SaveNetAttrsXml(W: TXMLWriter; const List: TNetAttrArray);
{ reads the NETATTRS element the reader is on }
procedure LoadNetAttrsXml(R: TXMLReader; out List: TNetAttrArray);

implementation

function SignalClassOf(const Text: String): String;
var
  T: String;
begin
  T := LowerCase(Trim(Text));
  Result := '';
  if T = '' then
    Exit;
  if (T = 'digital') or (T = 'relay') or (T = 'pulse') or (T = 'analog_voltage') or (T = 'analog_current') or (T = 'temperature') or (T = 'serial') then
    Exit(T);
  if Pos('digital', T) > 0 then
    Result := 'digital'
  else if (Pos(' ma', T) > 0) or (Copy(T, Length(T) - 1, 2) = 'ma') then
    Result := 'analog_current'
  else if (Pos('0-10', T) > 0) or (Pos('1-5 v', T) > 0) or (Pos('analog', T) > 0) or (Pos('+-10', T) > 0) or (Pos('+/-10', T) > 0) then
    Result := 'analog_voltage'
  else if (Pos('ethernet', T) > 0) or (Pos('profinet', T) > 0) or (Pos('modbus', T) > 0) or (Pos('rs485', T) > 0) or (Pos('rs-485', T) > 0) or (Pos('serial', T) > 0) or (Pos('can bus', T) > 0) then
    Result := 'serial'
  else if (Pos('rtd', T) > 0) or (Pos('thermocouple', T) > 0) or (Pos('pt100', T) > 0) then
    Result := 'temperature';
end;

function SignalsCompatible(const A, B: String): Boolean;
  function Group(const S: String): String;
  begin
    if (S = 'digital') or (S = 'relay') or (S = 'pulse') then
      Result := 'digital'
    else
      Result := S;
  end;
begin
  Result := (A = '') or (B = '') or (Group(A) = Group(B));
end;

function NetAttrIsSet(const A: TNetAttr): Boolean;
begin
  Result := (A.Signal <> '') or A.HasVoltage or A.HasCurrent;
end;

function FindNetAttr(const List: TNetAttrArray; const Name: String): Integer;
var
  i: Integer;
begin
  for i := 0 to High(List) do
    if SameText(List[i].Name, Name) then
      Exit(i);
  Result := -1;
end;

function GetNetAttr(const List: TNetAttrArray; const Name: String): TNetAttr;
var
  i: Integer;
begin
  i := FindNetAttr(List, Name);
  if i >= 0 then
    Result := List[i]
  else
  begin
    Result.Name := Name;
    Result.Signal := '';
    Result.HasVoltage := False;
    Result.HasCurrent := False;
    Result.Voltage := 0;
    Result.Current := 0;
  end;
end;

procedure SetNetAttr(var List: TNetAttrArray; const A: TNetAttr);
var
  i, j: Integer;
begin
  i := FindNetAttr(List, A.Name);
  if not NetAttrIsSet(A) then
  begin
    if i >= 0 then
    begin
      for j := i to High(List) - 1 do
        List[j] := List[j + 1];
      SetLength(List, Length(List) - 1);
    end;
    Exit;
  end;
  if i < 0 then
  begin
    SetLength(List, Length(List) + 1);
    i := High(List);
  end;
  List[i] := A;
end;

function FormatNetNumber(V: Double): String;
begin
  Result := FloatToStr(V);
  if DefaultFormatSettings.DecimalSeparator <> '.' then
    Result := StringReplace(Result, DefaultFormatSettings.DecimalSeparator, '.', []);
end;

function ParseNetNumber(const S: String; out V: Double): Boolean;
var
  T: String;
  i, Code: Integer;
begin
  T := Trim(S);
  Result := False;
  V := 0;
  if T = '' then
    Exit;
  { drop a unit written after the number }
  i := Length(T);
  while (i > 0) and not (T[i] in ['0'..'9', '.']) do
    Dec(i);
  if i = 0 then
    Exit;
  T := StringReplace(Copy(T, 1, i), ',', '.', []);
  Val(T, V, Code);
  Result := Code = 0;
end;

function NetAttrText(const A: TNetAttr): String;
  procedure Add(const S: String);
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + S;
  end;
begin
  Result := '';
  if A.Signal <> '' then
    Add(A.Signal);
  if A.HasVoltage then
    Add(FormatNetNumber(A.Voltage) + ' V');
  if A.HasCurrent then
    Add(FormatNetNumber(A.Current) + ' A');
end;

procedure SaveNetAttrsXml(W: TXMLWriter; const List: TNetAttrArray);
var
  i: Integer;
begin
  if Length(List) = 0 then
    Exit;
  W.AddTag('NETATTRS');
  for i := 0 to High(List) do
  begin
    W.AddTag('NET');
    W.AddAttribute('name', List[i].Name);
    if List[i].Signal <> '' then
      W.AddAttribute('signal', List[i].Signal);
    if List[i].HasVoltage then
      W.AddAttribute('voltage', List[i].Voltage);
    if List[i].HasCurrent then
      W.AddAttribute('current', List[i].Current);
    W.CloseTag;
  end;
  W.CloseTag;
end;

procedure LoadNetAttrsXml(R: TXMLReader; out List: TNetAttrArray);
var
  Name: String;
  A: TNetAttr;
  V: Double;
begin
  SetLength(List, 0);
  R.IntoTag;
  while R.NextTag(Name) do
    if Name = 'NET' then
    begin
      A := GetNetAttr(List, '');
      A.Name := '';
      R.GetAttribute('name', A.Name);
      R.GetAttribute('signal', A.Signal);
      V := 0;
      A.HasVoltage := R.GetAttribute('voltage', V);
      A.Voltage := V;
      V := 0;
      A.HasCurrent := R.GetAttribute('current', V);
      A.Current := V;
      if A.Name <> '' then
        SetNetAttr(List, A);
    end;
  R.OutOfTag;
end;

end.
