// SPDX-License-Identifier: LGPL-2.1-or-later
{ UNetCheck - Check Nets (D2): which nets of the design that have a pin of a placed part on them say nothing about their signal (UNetAttrs), and what to select to show a net.

  The nets are worked out with UNetList, the root design only (as the design rules check does). A net counts when at least one pin on it belongs to a symbol that is a placed part
  (the symbol keeps a copy of a library part); nets of plain symbols are left alone, since those pins carry no electrical data. A net is "not set" when its name has no entry in the
  design's NetAttrs, or the entry says nothing.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UNetCheck;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, UDrawTypes, UDrawingObjects, USymbols, UDesign, UNetList, UNetAttrs, UPartData;

type
  { one object of a net: the sheet (0-based) and the object's id }
  TNetRef = record
    Sheet, Id: Integer;
  end;
  TNetRefArray = array of TNetRef;

  TNetInfo = record
    Name: String;
    Pins: Integer;          // pins of placed parts on the net
    Attr: TNetAttr;         // what was typed for it (Name only when nothing)
    PinSignal: String;      // the kind of signal the part pins on it state (when they agree), '' = none stated
    PinLines: TStringArray; // one line for each part pin: 'K1 pin 1+ (CH1+): analog_current, input'
    Problems: TStringArray; // what is wrong: pins that cannot be on one net, or a pin that does not suit the signal typed for the net
    IsSet: Boolean;         // the net says what its signal is: typed, or stated by its pins
    Refs: TNetRefArray;     // the wires, pins' symbols, power symbols and labels that make the net
  end;
  TNetInfoArray = array of TNetInfo;
  TNetIdArray = array of Integer;

{ the nets with a pin of a placed part on them, in the order of the netlist; only the ones with a problem (not set, or with Problems) when OnlyProblems.
  A net is set when an entry was typed for it or when its pins state a kind of signal (a voltage or current is never worked out from the pins: they are ratings).
  Problems (D2c): the pins state kinds of signal that cannot be on one net (analog_current with analog_voltage, with digital ...), or a pin states one that does not fit the signal typed
  for the net ('4-20 mA' with a digital pin). Pins that are an earth or a shield, and a pin that states nothing, are not judged. }
function ListPartNets(Design: TDesignFile; OnlyProblems: Boolean): TNetInfoArray;
{ true when the id is in the list }
function IndexInIds(const Ids: TNetIdArray; Id: Integer): Boolean;
{ the sheet that holds most of the net's objects, and those objects of it }
function NetObjectsOnBestSheet(const N: TNetInfo; out Sheet: Integer): TNetIdArray;

implementation

uses UStrings;

{ ===========================================================================
  IsPartPin  (function)
  Parameters:
    const Nd: TNetListNode - a node of the netlist
  Returns:
    Boolean - True when the node is a pin of a symbol that is a placed part
  =========================================================================== }
function IsPartPin(const Nd: TNetListNode): Boolean;
var
  D: TObject;
begin
  Result := False;
  if (Nd.Method = nil) or (Nd.Pin = '') then
    Exit;
  D := Nd.Method.GetSymbolData;
  Result := (D is TDesignFileSymbol) and not TDesignFileSymbol(D).PartInfo.IsEmpty;
end;

function ListPartNets(Design: TDesignFile; OnlyProblems: Boolean): TNetInfoArray;
var
  NL: TNetList;
  Ni, Vi, Pins, k, j, Cnt: Integer;
  V: TNodeVector;
  Info: TNetInfo;
  Nm, Line, Typed: String;
  Dup: Boolean;
  PP: TPartPin;
  Judged: array of record Who, Sig: String; end;

  procedure AddProblem(const T: String);
  begin
    SetLength(Info.Problems, Length(Info.Problems) + 1);
    Info.Problems[High(Info.Problems)] := T;
  end;

  { the pin data a node's pin has in its symbol's part copy; False when the copy has no entry for it }
  function PinOf(const Nd: TNetListNode; out P: TPartPin): Boolean;
  var
    m: Integer;
    Pc: TPartCopy;
  begin
    Result := False;
    Pc := TDesignFileSymbol(Nd.Method.GetSymbolData).PartInfo;
    for m := 0 to High(Pc.Pins) do
      if SameText(Pc.Pins[m].Pin, Nd.Pin) then
      begin
        P := Pc.Pins[m];
        Exit(True);
      end;
  end;

begin
  SetLength(Result, 0);
  NL := TNetList.Create;
  try
    NL.FollowImports := False;
    NL.MakeNet(Design);
    for Ni := 0 to NL.Nets.Count - 1 do
    begin
      V := NL.Nets.Vec(Ni);
      Pins := 0;
      Nm := '';
      for Vi := 0 to High(V) do
      begin
        if IsPartPin(V[Vi]) then
          Inc(Pins);
        if Nm = '' then
          Nm := NodePreferredLabel(V[Vi]);
      end;
      if (Pins = 0) or (Nm = '') then
        Continue;
      Info.Name := Nm;
      Info.Pins := Pins;
      Info.Attr := GetNetAttr(Design.NetAttrs, Nm);
      SetLength(Info.PinLines, 0);
      SetLength(Info.Problems, 0);
      SetLength(Judged, 0);
      for Vi := 0 to High(V) do
        if IsPartPin(V[Vi]) then
        begin
          Line := V[Vi].Method.GetRef + ' ' + V[Vi].Pin;
          if PinOf(V[Vi], PP) then
          begin
            if PP.ObjectName <> '' then
              Line := Line + ' (' + PP.ObjectName + ')';
            Line := Line + ':';
            if PP.Signal <> '' then Line := Line + ' ' + PP.Signal;
            if PP.Direction <> '' then Line := Line + ', ' + PP.Direction;
            if PP.Func <> '' then Line := Line + ', ' + PP.Func;
            if PP.Signal + PP.Direction + PP.Func = '' then Line := Line + ' -';
            if (PP.Signal <> '') and not SameText(PP.Func, 'PE') and not SameText(PP.Func, 'shield') then
            begin
              SetLength(Judged, Length(Judged) + 1);
              Judged[High(Judged)].Who := V[Vi].Method.GetRef + ' ' + V[Vi].Pin;
              Judged[High(Judged)].Sig := PP.Signal;
            end;
          end
          else
            Line := Line + ' -';
          SetLength(Info.PinLines, Length(Info.PinLines) + 1);
          Info.PinLines[High(Info.PinLines)] := Line;
        end;
      { the kind of signal the pins state, and whether they agree }
      Info.PinSignal := '';
      if Length(Judged) > 0 then
        Info.PinSignal := Judged[0].Sig;
      for j := 1 to High(Judged) do
        if not SignalsCompatible(Judged[0].Sig, Judged[j].Sig) then
        begin
          AddProblem(Format(rsNetCheckPinsDisagree, [Judged[0].Who, Judged[0].Sig, Judged[j].Who, Judged[j].Sig]));
          Break;
        end;
      Typed := SignalClassOf(Info.Attr.Signal);
      if Typed <> '' then
        for j := 0 to High(Judged) do
          if not SignalsCompatible(Typed, Judged[j].Sig) then
          begin
            AddProblem(Format(rsNetCheckPinVsNet, [Judged[j].Who, Judged[j].Sig, Info.Attr.Signal]));
            Break;
          end;
      Info.IsSet := NetAttrIsSet(Info.Attr) or (Info.PinSignal <> '');
      if OnlyProblems and Info.IsSet and (Length(Info.Problems) = 0) then
        Continue;
      SetLength(Info.Refs, 0);
      for Vi := 0 to High(V) do
      begin
        { the object that made the node: a pin's node is the pin of a placed symbol, so the symbol is what is shown }
        if V[Vi].Method <> nil then
          Continue;
        if (V[Vi].Parent = nil) or (V[Vi].Parent.Id = 0) then
          Continue;
        Dup := False;
        for k := 0 to High(Info.Refs) do
          if (Info.Refs[k].Id = V[Vi].Parent.Id) then
            Dup := True;
        if Dup then
          Continue;
        SetLength(Info.Refs, Length(Info.Refs) + 1);
        Info.Refs[High(Info.Refs)].Sheet := V[Vi].Sheet - 1;
        Info.Refs[High(Info.Refs)].Id := V[Vi].Parent.Id;
      end;
      for Vi := 0 to High(V) do
        if (V[Vi].Method <> nil) and (V[Vi].Method.Id <> 0) then
        begin
          Dup := False;
          for k := 0 to High(Info.Refs) do
            if Info.Refs[k].Id = V[Vi].Method.Id then
              Dup := True;
          if not Dup then
          begin
            SetLength(Info.Refs, Length(Info.Refs) + 1);
            Info.Refs[High(Info.Refs)].Sheet := V[Vi].Sheet - 1;
            Info.Refs[High(Info.Refs)].Id := V[Vi].Method.Id;
          end;
        end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Info;
    end;
  finally
    NL.Free;
  end;
end;

function IndexInIds(const Ids: TNetIdArray; Id: Integer): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(Ids) do
    if Ids[i] = Id then
      Exit(True);
  Result := False;
end;

function NetObjectsOnBestSheet(const N: TNetInfo; out Sheet: Integer): TNetIdArray;
var
  i, Best, BestCount, c, j: Integer;
begin
  SetLength(Result, 0);
  Sheet := -1;
  BestCount := 0;
  Best := -1;
  for i := 0 to High(N.Refs) do
  begin
    c := 0;
    for j := 0 to High(N.Refs) do
      if N.Refs[j].Sheet = N.Refs[i].Sheet then
        Inc(c);
    if c > BestCount then
    begin
      BestCount := c;
      Best := N.Refs[i].Sheet;
    end;
  end;
  if Best < 0 then
    Exit;
  Sheet := Best;
  for i := 0 to High(N.Refs) do
    if N.Refs[i].Sheet = Best then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := N.Refs[i].Id;
    end;
end;

end.
