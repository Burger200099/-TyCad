// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Check Nets window (D2): stays open beside the sheet and lists the nets that have a pin of a placed part on them and no signal type, voltage or current. Choosing a net
  (a click or the arrow keys) raises OnNetChosen; the main form selects the net on the drawing and asks for its data. The window only holds the list and raises events.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fnetcheck;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, UNetCheck, FTyBase;

type
  TNetChosenEvent = procedure(Sender: TObject; Index: Integer) of object;

  { TfrmNetCheck }

  TfrmNetCheck = class(TfrmBase)
    btnClose: TButton;
    btnEdit: TButton;
    btnRecheck: TButton;
    lblHeading: TLabel;
    lvNets: TListView;
    pnlButtons: TPanel;
    procedure CloseClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure NetsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure RecheckClick(Sender: TObject);
  private
    FStop: Boolean;
    FOnChosen: TNetChosenEvent;
    FOnRecheck, FOnClose: TNotifyEvent;
  public
    constructor Create(AOwner: TComponent); override;
    { empty the list and put the nets in }
    procedure Fill(const Nets: TNetInfoArray);
    { what choosing line Index does (the user's click, for the self-test) }
    procedure ChooseItem(Index: Integer);
    function ItemCount: Integer;
    function ItemText(Index: Integer): String;
    property OnNetChosen: TNetChosenEvent read FOnChosen write FOnChosen;
    property OnRecheck: TNotifyEvent read FOnRecheck write FOnRecheck;
    property OnCloseRequest: TNotifyEvent read FOnClose write FOnClose;
  end;

implementation

{$R *.lfm}

uses UStrings;

constructor TfrmNetCheck.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Caption := rsNetCheckTitle;
  btnEdit.Caption := rsNetCheckEdit;
  btnRecheck.Caption := rsNetCheckRecheck;
  btnClose.Caption := rsNetCheckClose;
  lvNets.Columns[0].Caption := rsNetCheckColNet;
  lvNets.Columns[1].Caption := rsNetCheckColPins;
  lvNets.Columns[2].Caption := rsNetCheckColAttrs;
end;

procedure TfrmNetCheck.Fill(const Nets: TNetInfoArray);
var
  i: Integer;
  It: TListItem;
begin
  FStop := True;
  try
    lvNets.Items.Clear;
    for i := 0 to High(Nets) do
    begin
      It := lvNets.Items.Add;
      It.Caption := Nets[i].Name;
      It.SubItems.Add(IntToStr(Nets[i].Pins));
      if Length(Nets[i].Problems) > 0 then
        It.SubItems.Add(Nets[i].Problems[0])
      else
        It.SubItems.Add(rsNetCheckNotSet);
    end;
    if Length(Nets) = 0 then
      lblHeading.Caption := rsNetCheckAllSet
    else
      lblHeading.Caption := Format(rsNetCheckProblemCount, [Length(Nets)]);
  finally
    FStop := False;
  end;
end;

procedure TfrmNetCheck.NetsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FStop or not Selected or (Item = nil) then
    Exit;
  if Assigned(FOnChosen) then
    FOnChosen(Self, Item.Index);
end;

procedure TfrmNetCheck.ChooseItem(Index: Integer);
begin
  if (Index >= 0) and (Index < lvNets.Items.Count) and Assigned(FOnChosen) then
    FOnChosen(Self, Index);
end;

procedure TfrmNetCheck.EditClick(Sender: TObject);
begin
  if lvNets.ItemIndex >= 0 then
    ChooseItem(lvNets.ItemIndex);
end;

procedure TfrmNetCheck.RecheckClick(Sender: TObject);
begin
  if Assigned(FOnRecheck) then
    FOnRecheck(Self);
end;

procedure TfrmNetCheck.CloseClick(Sender: TObject);
begin
  if Assigned(FOnClose) then
    FOnClose(Self)
  else
    Hide;
end;

function TfrmNetCheck.ItemCount: Integer;
begin
  Result := lvNets.Items.Count;
end;

function TfrmNetCheck.ItemText(Index: Integer): String;
begin
  Result := lvNets.Items[Index].Caption;
end;

end.
