// SPDX-License-Identifier: LGPL-2.1-or-later
unit UStarterParts;

{$mode ObjFPC}{$H+}

{ The starter library of common electrical parts (parts plan step 8): relays, timer relays, contactors, breakers (1 to 4 poles), push buttons, an emergency stop, a selector, a
  terminal, a power supply, a proximity sensor, motors, a pilot lamp, a fuse and transformers. Each is a generic part (its coil, poles and contacts made like the Add Part wizard makes
  them, or its terminals) with IEC style schematic symbols drawn here: a relay or contactor has a coil symbol and a contact symbol for each form it has (Insert Next Free Contact
  uses those), a breaker one symbol with its poles at the bus pole pitch (so it snaps onto a bus), the others one symbol.

  The parts are data (StarterParts), so adding one is a line there. AddStarterParts adds the ones the library does not have yet (a part with that name in that class counts as there),
  and the classes they need (Switch, Motor, Lamp, Fuse, Transformer) when missing. Licence: LGPL 2.1 or later, as the rest of this port. }

interface

uses
  Classes, SysUtils, UPartsDb, UPartPresets;

type
  TStarterPart = record
    Name, ClassName, Ref, Description: String;
    Preset: String;             // the Add Part wizard preset that makes its objects: relay, contactor, timer, breaker, terminal or other
    Params: TPresetParams;
    Shape: String;              // switches and parts made of terminals only: pushbutton-no, pushbutton-nc, estop, selector, terminal, psu, sensor, motor3, motor1, lamp, fuse, transformer
    Pins: String;               // the terminals of a part with a shape (not a switch): 'name,name,...' in the order drawn, the first half on the top / left
  end;
  TStarterPartArray = array of TStarterPart;

  { called after each part with 0..100 }
  TStarterProgress = procedure(Percent: Integer) of object;

  TStarterResult = record
    Added, Existing: Integer;       // parts made / parts the library had already
    Classes: Integer;               // classes made for them
  end;

function StarterParts: TStarterPartArray;
{ adds the starter parts the library does not have to ALib (the classes first); each part is made as one piece of work }
function AddStarterParts(ALib: TPartsLibrary; AProgress: TStarterProgress = nil): TStarterResult;
{ the drawings (TinyCAD symbol XML), for the self-test }
function CoilSymbolXml(const ADelay: String): String;
function ContactSymbolXmlOf(const AForm: String): String;
function BreakerSymbolXml(APoles: Integer): String;

implementation

uses
  Math, UStrings, UDrawingObjects, UGlyph;

type
  { writes a symbol: the header the library files use, then the parts of the drawing }
  TSym = class
  private
    FBody: String;
    function N(V: Double): String;
  public
    procedure Line(X1, Y1, X2, Y2: Double);
    procedure Rect(X1, Y1, X2, Y2: Double);
    procedure Ellipse(X1, Y1, X2, Y2: Double);
    procedure Text(X, Y: Double; const S: String);
    procedure Pin(X, Y: Double; ADir: Integer; const ANum, AName: String);   // the pin leaves the body at X, Y: 0 up, 1 down, 2 left, 3 right
    function Xml: String;
  end;

function TSym.N(V: Double): String;
begin
  Result := StringReplace(FormatFloat('0.00000', V), ',', '.', []);
end;

procedure TSym.Line(X1, Y1, X2, Y2: Double);
begin
  FBody := FBody + Format('  <LINE a=''%s,%s'' b=''%s,%s'' style=''2'' />' + #10, [N(X1), N(Y1), N(X2), N(Y2)]);
end;

procedure TSym.Rect(X1, Y1, X2, Y2: Double);
begin
  FBody := FBody + Format('  <RECTANGLE a=''%s,%s'' b=''%s,%s'' style=''2'' fill=''0''></RECTANGLE>' + #10, [N(X1), N(Y1), N(X2), N(Y2)]);
end;

procedure TSym.Ellipse(X1, Y1, X2, Y2: Double);
begin
  FBody := FBody + Format('  <ELLIPSE a=''%s,%s'' b=''%s,%s'' style=''2'' fill=''0'' />' + #10, [N(X1), N(Y1), N(X2), N(Y2)]);
end;

procedure TSym.Text(X, Y: Double; const S: String);
begin
  FBody := FBody + Format('  <TEXT pos=''%s,%s'' direction=''3'' font=''1'' color=''000000''>%s</TEXT>' + #10, [N(X), N(Y), S]);
end;

procedure TSym.Pin(X, Y: Double; ADir: Integer; const ANum, AName: String);
begin
  FBody := FBody + Format('  <PIN pos=''%s,%s'' which=''0'' elec=''4'' direction=''%d'' part=''0'' number=''%s'' show=''3'' length=''15'' number_pos=''0'' centre_name=''0''>%s</PIN>' + #10,
    [N(X), N(Y), ADir, ANum, AName]);
end;

function TSym.Xml: String;
begin
  Result := '<?xml version="1.0" encoding="UTF-8"?>' + #10 + '<TinyCAD>' + #10 +
    '  <FONT id=''1''><HEIGHT>-10</HEIGHT><WIDTH>0</WIDTH><WEIGHT>400</WEIGHT><ITALIC>0</ITALIC><UNDERLINE>0</UNDERLINE><STRIKEOUT>0</STRIKEOUT><CHARSET>0</CHARSET><FACENAME>Arial</FACENAME></FONT>' + #10 +
    '  <STYLE id=''2''><STYLE>0</STYLE><COLOR>000000</COLOR><THICKNESS>1</THICKNESS></STYLE>' + #10 +
    '  <FILL id=''0''><INDEX>-1</INDEX><COLOR>000000</COLOR></FILL>' + #10 + FBody + '</TinyCAD>' + #10;
end;

{ ---- the drawings. x 0 .. 30 is the body; the pole pitch of a bus (DefaultPhaseSpacing, 20 units) is the distance between the poles of a breaker }

function CoilSymbolXml(const ADelay: String): String;
var
  S: TSym;
begin
  S := TSym.Create;
  try
    S.Rect(0, 0, 30, 20);
    S.Pin(15, 0, 0, 'A1', 'A1');
    S.Pin(15, 20, 1, 'A2', 'A2');
    if ADelay = 'on-delay' then
      S.Text(3, 5, 'ON')
    else if ADelay = 'off-delay' then
      S.Text(3, 5, 'OFF');
    Result := S.Xml;
  finally
    S.Free;
  end;
end;

{ one contact drawn the IEC way: a blade from the lower terminal that does not reach the upper one (NO), or rests on it (NC) }
procedure ContactGlyph(S: TSym; X, Y0: Double; const AForm: String; const AInNum, AOutNum: String);
begin
  S.Line(X, Y0, X, Y0 + 10);                 // the upper terminal's lead
  S.Line(X, Y0 + 40, X, Y0 + 30);            // the lower terminal's lead
  if SameText(AForm, 'NC') then
  begin
    S.Line(X, Y0 + 30, X + 8, Y0 + 12);
    S.Line(X - 4, Y0 + 10, X + 8, Y0 + 10);
  end
  else
    S.Line(X, Y0 + 30, X + 8, Y0 + 12);
  S.Pin(X, Y0, 0, AInNum, AInNum);
  S.Pin(X, Y0 + 40, 1, AOutNum, AOutNum);
end;

function ContactSymbolXmlOf(const AForm: String): String;
var
  S: TSym;
begin
  S := TSym.Create;
  try
    if SameText(AForm, 'NC') then
      ContactGlyph(S, 15, 0, 'NC', '11', '12')
    else
      ContactGlyph(S, 15, 0, 'NO', '13', '14');
    Result := S.Xml;
  finally
    S.Free;
  end;
end;

function BreakerSymbolXml(APoles: Integer): String;
var
  S: TSym;
  i: Integer;
  X: Double;
begin
  S := TSym.Create;
  try
    for i := 1 to APoles do
    begin
      X := 15 + (i - 1) * DefaultPhaseSpacing;
      ContactGlyph(S, X, 0, 'NO', IntToStr(2 * i - 1), IntToStr(2 * i));
      S.Line(X + 4, 17, X + 12, 25);          // the breaker's cross on the blade
      S.Line(X + 4, 25, X + 12, 17);
    end;
    if APoles > 1 then                         // the linkage between the poles
      S.Line(15 + 4, 21, 15 + (APoles - 1) * DefaultPhaseSpacing + 4, 21);
    Result := S.Xml;
  finally
    S.Free;
  end;
end;

function SwitchSymbolXml(const AShape: String): String;
var
  S: TSym;
begin
  S := TSym.Create;
  try
    if AShape = 'pushbutton-nc' then
      ContactGlyph(S, 15, 0, 'NC', '11', '12')
    else
      ContactGlyph(S, 15, 0, 'NO', '13', '14');
    if AShape = 'selector' then
    begin
      S.Line(23, 21, 31, 21);
      S.Line(31, 21, 31, 15);
      S.Ellipse(29, 12, 33, 16);
    end
    else
    begin
      S.Line(19, 21, 5, 21);                   // the actuator: a pull rod with the button
      S.Line(5, 17, 5, 25);
      if AShape = 'estop' then
        S.Ellipse(-2, 15, 4, 27);
    end;
    Result := S.Xml;
  finally
    S.Free;
  end;
end;

{ a body of the shape with the terminals the part has: the first half on the top, the rest on the bottom (a terminal / a power supply: left and right) }
function ShapeSymbolXml(const AShape, APins: String): String;
var
  S: TSym;
  L: TStringList;
  i, Half: Integer;
  W: Double;
  Lbl: String;
begin
  S := TSym.Create;
  L := TStringList.Create;
  try
    L.CommaText := APins;
    Half := (L.Count + 1) div 2;
    W := Max(30, Half * 20 + 10);
    Lbl := '';
    if AShape = 'motor3' then Lbl := 'M 3~'
    else if AShape = 'motor1' then Lbl := 'M 1~'
    else if AShape = 'lamp' then Lbl := 'X'
    else if AShape = 'fuse' then Lbl := 'F'
    else if AShape = 'transformer' then Lbl := 'T'
    else if AShape = 'psu' then Lbl := '24 V DC'
    else if AShape = 'sensor' then Lbl := 'B'
    else if AShape = 'terminal' then Lbl := '';
    if (AShape = 'motor3') or (AShape = 'motor1') or (AShape = 'lamp') then
      S.Ellipse(0, 0, W, 30)
    else if AShape = 'terminal' then
      S.Ellipse(5, 5, 15, 15)
    else
      S.Rect(0, 0, W, 30);
    if (AShape = 'terminal') then
    begin
      S.Pin(10, 5, 0, L[0], L[0]);
      S.Pin(10, 15, 1, L[1], L[1]);
    end
    else if (AShape = 'psu') or (AShape = 'transformer') then
    begin
      for i := 0 to L.Count - 1 do
        if i < Half then
          S.Pin(0, 5 + i * 10, 2, L[i], L[i])
        else
          S.Pin(W, 5 + (i - Half) * 10, 3, L[i], L[i]);
    end
    else
      for i := 0 to L.Count - 1 do
        if i < Half then
          S.Pin(10 + i * 20, 0, 0, L[i], L[i])
        else
          S.Pin(10 + (i - Half) * 20, 30, 1, L[i], L[i]);
    if Lbl <> '' then
      S.Text(W / 2 - 8, 11, Lbl);
    Result := S.Xml;
  finally
    L.Free;
    S.Free;
  end;
end;

{ ---- the list }

function SP(const AName, AClass, ARef, ADesc, APreset: String; const AParams: TPresetParams; const AShape, APins: String): TStarterPart;
begin
  Result.Name := AName; Result.ClassName := AClass; Result.Ref := ARef; Result.Description := ADesc; Result.Preset := APreset;
  Result.Params := AParams; Result.Shape := AShape; Result.Pins := APins;
end;

function Prm(APoles, ANO, ANC: Integer; ACoil: Boolean; const ADelay: String; ASecs: Double): TPresetParams;
begin
  Result.Poles := APoles; Result.NO := ANO; Result.NC := ANC; Result.Coil := ACoil; Result.Delay := ADelay; Result.DelaySecs := ASecs;
end;

function StarterParts: TStarterPartArray;
var
  N: Integer;
  procedure Add(const P: TStarterPart);
  begin
    SetLength(Result, N + 1);
    Result[N] := P;
    Inc(N);
  end;
var
  Z: TPresetParams;
  i: Integer;
begin
  Result := nil;
  N := 0;
  Z := Prm(0, 0, 0, False, 'none', 0);
  Add(SP('Relay 1 NO + 1 NC', 'Relay', 'K', 'Control relay, one normally open and one normally closed contact', 'relay', Prm(0, 1, 1, True, 'none', 0), '', ''));
  Add(SP('Relay 2 NO + 2 NC', 'Relay', 'K', 'Control relay, two normally open and two normally closed contacts', 'relay', Prm(0, 2, 2, True, 'none', 0), '', ''));
  Add(SP('Relay 4 NO', 'Relay', 'K', 'Control relay, four normally open contacts', 'relay', Prm(0, 4, 0, True, 'none', 0), '', ''));
  Add(SP('On-delay relay 1 NO + 1 NC', 'Relay', 'KT', 'Timer relay, contacts change after the delay when the coil is energised', 'timer', Prm(0, 1, 1, True, 'on-delay', 5), '', ''));
  Add(SP('Off-delay relay 1 NO + 1 NC', 'Relay', 'KT', 'Timer relay, contacts change after the delay when the coil is released', 'timer', Prm(0, 1, 1, True, 'off-delay', 5), '', ''));
  Add(SP('Contactor 3-pole + 1 NO', 'Contactor', 'KM', 'Three main poles and one normally open auxiliary contact', 'contactor', Prm(3, 1, 0, True, 'none', 0), '', ''));
  Add(SP('Contactor 3-pole + 1 NO + 1 NC', 'Contactor', 'KM', 'Three main poles with a normally open and a normally closed auxiliary contact', 'contactor', Prm(3, 1, 1, True, 'none', 0), '', ''));
  Add(SP('Contactor 4-pole + 1 NO', 'Contactor', 'KM', 'Four main poles and one normally open auxiliary contact', 'contactor', Prm(4, 1, 0, True, 'none', 0), '', ''));
  for i := 1 to 4 do
    Add(SP(Format('Breaker %d-pole', [i]), 'Breaker', 'Q', Format('Circuit breaker, %d pole(s)', [i]), 'breaker', Prm(i, 0, 0, False, 'none', 0), '', ''));
  Add(SP('Push button NO', 'Switch', 'S', 'Push button, normally open', 'other', Prm(0, 1, 0, False, 'none', 0), 'pushbutton-no', ''));
  Add(SP('Push button NC', 'Switch', 'S', 'Push button, normally closed', 'other', Prm(0, 0, 1, False, 'none', 0), 'pushbutton-nc', ''));
  Add(SP('Emergency stop NC', 'Switch', 'S', 'Emergency stop mushroom button, normally closed', 'other', Prm(0, 0, 1, False, 'none', 0), 'estop', ''));
  Add(SP('Selector switch NO', 'Switch', 'S', 'Selector switch, one normally open contact', 'other', Prm(0, 1, 0, False, 'none', 0), 'selector', ''));
  Add(SP('Terminal', 'TerminalBlock', 'X', 'Feed through terminal', 'terminal', Z, 'terminal', '1,2'));
  Add(SP('Power supply 24 V DC', 'PowerSupply', 'PS', 'Switched mode power supply, 24 V DC output', 'other', Z, 'psu', 'L,N,PE,+24V,0V'));
  Add(SP('Proximity sensor 3-wire', 'Sensor', 'B', 'Inductive proximity sensor, supply, signal and return', 'other', Z, 'sensor', '+,OUT,-'));
  Add(SP('Motor 3-phase', 'Motor', 'M', 'Three phase motor', 'other', Z, 'motor3', 'U1,V1,W1,PE'));
  Add(SP('Motor 1-phase', 'Motor', 'M', 'Single phase motor', 'other', Z, 'motor1', 'U1,U2'));
  Add(SP('Pilot lamp', 'Lamp', 'H', 'Indicator lamp', 'other', Z, 'lamp', '1,2'));
  Add(SP('Fuse', 'Fuse', 'F', 'Fuse', 'other', Z, 'fuse', '1,2'));
  Add(SP('Transformer 1-phase', 'Transformer', 'T', 'Single phase transformer', 'other', Z, 'transformer', '1,2,3,4'));
end;

{ ---- adding them }

{ makes a class under ParentName when the library has none called Name; returns True when it was made }
function EnsureClass(ALib: TPartsLibrary; const AName, AParentName: String): Boolean;
var
  Parent: Int64;
begin
  Result := False;
  if ClassIDOfName(ALib, AName) <> 0 then
    Exit;
  Parent := ClassIDOfName(ALib, AParentName);
  if Parent = 0 then
    Exit;
  ALib.AddClass(AName, Parent, False, '');
  Result := True;
end;

function HasPart(ALib: TPartsLibrary; const AName: String; AClassID: Int64): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to ALib.PartCount - 1 do
    if (ALib.Parts[i].ClassID = AClassID) and SameText(ALib.Parts[i].Name, AName) then
      Exit(True);
end;

procedure MakeOne(ALib: TPartsLibrary; const SPart: TStarterPart; AClassID: Int64);
var
  PartID, Terminal, SymbolID: Int64;
  Pre: TPartPreset;
  Rows: TSwitchRowArray;
  i: Integer;
  L: TStringList;
  FirstNO, FirstNC, CoilID, PoleID: Int64;
  Form: String;
begin
  Terminal := ALib.KindIDOfName('Terminal');
  if not PresetOfKey(SPart.Preset, Pre) then
    raise EPartsError.Create(rsChooseAClassForThe2);
  if SPart.Preset = 'other' then
  begin
    PartID := ALib.AddPart(SPart.Name, AClassID, SPart.Ref, SPart.Description);
    try
      if SPart.Params.NO + SPart.Params.NC > 0 then
      begin
        { a switch: one pole with its one contact }
        if SPart.Params.NO > 0 then Form := 'NO' else Form := 'NC';
        PoleID := ALib.AddSwitchPole(PartID, Form, 'none', 0);
        Rows := ALib.SwitchRows(PartID);
        for i := 0 to High(Rows) do
          if (Rows[i].ParentID = PoleID) and (Rows[i].Kind = 'Contact') then
            if Form = 'NC' then
              ALib.SetSwitchContact(Rows[i].ID, '11/12', Rows[i].Form, Rows[i].Delay, Rows[i].DelaySecs)
            else
              ALib.SetSwitchContact(Rows[i].ID, '13/14', Rows[i].Form, Rows[i].Delay, Rows[i].DelaySecs);
        SymbolID := ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name, SwitchSymbolXml(SPart.Shape));
        Rows := ALib.SwitchRows(PartID);
        for i := 0 to High(Rows) do
          if Rows[i].Kind = 'Contact' then
          begin
            ALib.SetSymbolShows(SymbolID, Rows[i].ID);
            Break;
          end;
      end
      else
      begin
        L := TStringList.Create;
        try
          L.CommaText := SPart.Pins;
          for i := 0 to L.Count - 1 do
            ALib.AddObject(PartID, 0, Terminal, L[i], L[i], '', (i + 1) * 10);
        finally
          L.Free;
        end;
        ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name, ShapeSymbolXml(SPart.Shape, SPart.Pins));
      end;
    except
      ALib.DeletePart(PartID);
      raise;
    end;
    Exit;
  end;
  PartID := BuildPresetPart(ALib, Pre, SPart.Params, SPart.Name, SPart.Ref, SPart.Description, AClassID);
  try
    if SPart.Preset = 'breaker' then
      ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name, BreakerSymbolXml(SPart.Params.Poles))
    else if SPart.Preset = 'terminal' then
    begin
      ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name, ShapeSymbolXml(SPart.Shape, SPart.Pins));
    end
    else
    begin
      { relays, timers, contactors: the coil, and a contact symbol for each form the part has }
      CoilID := 0; FirstNO := 0; FirstNC := 0;
      Rows := ALib.SwitchRows(PartID);
      for i := 0 to High(Rows) do
        if Rows[i].Kind = 'Coil' then
          CoilID := Rows[i].ID
        else if Rows[i].Kind = 'Contact' then
          if SameText(Rows[i].Form, 'NC') then
          begin
            if FirstNC = 0 then FirstNC := Rows[i].ID;
          end
          else if FirstNO = 0 then
            FirstNO := Rows[i].ID;
      if CoilID <> 0 then
      begin
        SymbolID := ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name + ' coil', CoilSymbolXml(SPart.Params.Delay));
        ALib.SetSymbolShows(SymbolID, CoilID);
      end;
      if FirstNO <> 0 then
      begin
        SymbolID := ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name + ' NO contact', ContactSymbolXmlOf('NO'));
        ALib.SetSymbolShows(SymbolID, FirstNO);
      end;
      if FirstNC <> 0 then
      begin
        SymbolID := ALib.AddSymbol(PartID, 'IEC', 'schematic', SPart.Name + ' NC contact', ContactSymbolXmlOf('NC'));
        ALib.SetSymbolShows(SymbolID, FirstNC);
      end;
    end;
  except
    ALib.DeletePart(PartID);
    raise;
  end;
end;

function AddStarterParts(ALib: TPartsLibrary; AProgress: TStarterProgress = nil): TStarterResult;
var
  A: TStarterPartArray;
  i: Integer;
  Cid: Int64;
begin
  ALib.BackupBeforeBulk;
  Result.Added := 0; Result.Existing := 0; Result.Classes := 0;
  if EnsureClass(ALib, 'Switch', 'SwitchingDevice') then Inc(Result.Classes);
  if EnsureClass(ALib, 'Motor', 'ActivePart') then Inc(Result.Classes);
  if EnsureClass(ALib, 'Lamp', 'ActivePart') then Inc(Result.Classes);
  if EnsureClass(ALib, 'Fuse', 'PassivePart') then Inc(Result.Classes);
  if EnsureClass(ALib, 'Transformer', 'PassivePart') then Inc(Result.Classes);
  A := StarterParts;
  for i := 0 to High(A) do
  begin
    if Assigned(AProgress) then
      AProgress(i * 100 div (High(A) + 1));
    Cid := ClassIDOfName(ALib, A[i].ClassName);
    if Cid = 0 then
      raise EPartsError.Create(rsChooseAClassForThe2);
    if HasPart(ALib, A[i].Name, Cid) then
    begin
      Inc(Result.Existing);
      Continue;
    end;
    MakeOne(ALib, A[i], Cid);
    Inc(Result.Added);
  end;
  MakeMissingGlyphs(ALib);      // the pictures the Parts tab lists
  if Assigned(AProgress) then
    AProgress(100);
end;

end.
