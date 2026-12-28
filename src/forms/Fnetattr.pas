// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Net Attributes dialog (D2): the signal type (a pick list of usual ones that also takes any text), the voltage and the current of one net. Every box may be left empty; a net
  with all three empty is "not set". A voltage or current that is not a number is refused when OK is pressed.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fnetattr;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, StdCtrls, Dialogs, FDlgBase, UNetAttrs;

type

  { TfrmNetAttr }

  TfrmNetAttr = class(TfrmDialogBase)
    cbSignal: TComboBox;
    edCurrent: TEdit;
    edNet: TEdit;
    edVoltage: TEdit;
    lblCurrent: TLabel;
    lblPins: TLabel;
    mmPins: TMemo;
    lblNet: TLabel;
    lblSignal: TLabel;
    lblVoltage: TLabel;
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  private
    FName: String;
    procedure ShowButtons(Sender: TObject);
  public
    constructor CreateFor(AOwner: TComponent; const AAttr: TNetAttr; const PinLines: TStringArray);
    { what the boxes say (the name is the one given to CreateFor) }
    function Attr: TNetAttr;
  end;

implementation

{$R *.lfm}

uses UStrings;

constructor TfrmNetAttr.CreateFor(AOwner: TComponent; const AAttr: TNetAttr; const PinLines: TStringArray);
var
  i: Integer;
begin
  inherited Create(AOwner);
  OnActivate := @ShowButtons;
  ShowButtons(nil);
  OnCloseQuery := @FormCloseQuery;
  FName := AAttr.Name;
  Caption := rsNetAttrTitle;
  lblNet.Caption := rsNetAttrNet;
  lblSignal.Caption := rsNetAttrSignal;
  lblVoltage.Caption := rsNetAttrVoltage;
  lblCurrent.Caption := rsNetAttrCurrent;
  lblPins.Caption := rsNetAttrPins;
  mmPins.Lines.Clear;
  for i := 0 to High(PinLines) do
    mmPins.Lines.Add(PinLines[i]);
  edNet.Text := AAttr.Name;
  edNet.ReadOnly := True;
  for i := 0 to High(NET_SIGNAL_TYPES) do
    cbSignal.Items.Add(NET_SIGNAL_TYPES[i]);
  cbSignal.Text := AAttr.Signal;
  if AAttr.HasVoltage then
    edVoltage.Text := FormatNetNumber(AAttr.Voltage);
  if AAttr.HasCurrent then
    edCurrent.Text := FormatNetNumber(AAttr.Current);
end;

procedure TfrmNetAttr.ShowButtons(Sender: TObject);
begin
  SetButtons([fcbOK, fcbCancel]);
end;

function TfrmNetAttr.Attr: TNetAttr;
begin
  Result.Name := FName;
  Result.Signal := Trim(cbSignal.Text);
  Result.HasVoltage := ParseNetNumber(edVoltage.Text, Result.Voltage);
  Result.HasCurrent := ParseNetNumber(edCurrent.Text, Result.Current);
end;

{ OK with a voltage or current that is not a number: say so and stay }
procedure TfrmNetAttr.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  V: Double;
begin
  if ModalResult <> mrOK then
    Exit;
  if (Trim(edVoltage.Text) <> '') and not ParseNetNumber(edVoltage.Text, V) then
  begin
    MessageDlg(rsNetAttrTitle, rsNetAttrBadNumber, mtWarning, [mbOK], 0);
    edVoltage.SetFocus;
    CanClose := False;
  end
  else if (Trim(edCurrent.Text) <> '') and not ParseNetNumber(edCurrent.Text, V) then
  begin
    MessageDlg(rsNetAttrTitle, rsNetAttrBadNumber, mtWarning, [mbOK], 0);
    edCurrent.SetFocus;
    CanClose := False;
  end;
end;

end.
