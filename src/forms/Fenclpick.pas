// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Enclosure Cover dialog (Insert > Insert Enclosure > Cover..., and Change... on the Cover pane of the Enclosures ribbon): the enclosure is chosen from the
  enclosures of the open parts libraries (UEnclLib), or the size of the cover is typed in; and how the cover is shown (layout or stencil).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fenclpick;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ComCtrls, ExtCtrls, FDlgBase, UEnclosure, UEnclLib;

type

  { TfrmEnclPick }

  TfrmEnclPick = class(TfrmDialogBase)
    cbDisplay: TComboBox;
    cbUnits: TComboBox;
    edH: TEdit;
    edW: TEdit;
    lblDisplay: TLabel;
    lblH: TLabel;
    lblW: TLabel;
    lvEncl: TListView;
    rbCustom: TRadioButton;
    rbLibrary: TRadioButton;
    procedure CustomChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ListDblClick(Sender: TObject);
  private
    FList: TEnclosureInfoArray;
    FSubpanel: Boolean;          // J64: the Enclosure Subpanel dialog (SetupSubpanel)
    function NumOf(E: TEdit; out V: Double): Boolean;
  public
    { J64: the dialog for Insert > Insert Enclosure > Subpanel...: the list holds No subpanel first, then the enclosures that have a subpanel (its size);
      Custom is a plate of a typed size; the second box is the layout scale (AScale chosen, 1 : AScale) }
    procedure SetupSubpanel(const AList: TEnclosureInfoArray; AScale: Double);
    { what was chosen in it (call after OK): No subpanel (NoPlate), or the plate (Info: the enclosure, or a typed size in Info.SubW / SubH / Units);
      and the scale }
    function ChosenSubpanel(out Info: TEnclosureInfo; out NoPlate: Boolean; out AScale: Double): Boolean;
    { fills the list; Current: the UID of the cover's enclosure (chosen), CurW / CurH / CurUnits / CurDisplay: the cover as it is }
    procedure Setup(const AList: TEnclosureInfoArray; const Current: String; CurW, CurH: Double; CurUnits, CurDisplay: Integer);
    { what was chosen (call after OK): False when the input is not good (ErrorText says why) }
    function Chosen(out Info: TEnclosureInfo; out ADisplay: Integer): Boolean;
    function ErrorText: String;
  end;

implementation

uses UStrings, QEnclPanel;

{$R *.lfm}

{ ===========================================================================
  TfrmEnclPick.Setup  (procedure)
  Parameters:
    const AList: TEnclosureInfoArray - the enclosures of the open libraries
    const Current: String - the UID of the enclosure the cover has ('' typed in, or a new cover)
    CurW, CurH: Double; CurUnits, CurDisplay: Integer - the size, units and display to start with
  Notes:
    With no enclosure in the libraries the list is dimmed and the size is typed in.
  =========================================================================== }
procedure TfrmEnclPick.Setup(const AList: TEnclosureInfoArray; const Current: String; CurW, CurH: Double; CurUnits, CurDisplay: Integer);
var
  i: Integer;
  It: TListItem;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FList := AList;
  lvEncl.Items.BeginUpdate;
  try
    lvEncl.Items.Clear;
    for i := 0 to High(FList) do
    begin
      It := lvEncl.Items.Add;
      It.Caption := FList[i].Name;
      if FList[i].Units = ENCL_UNIT_MM then
        It.SubItems.Add(FormatFloat('0.#', FList[i].CoverW, FS) + ' x ' + FormatFloat('0.#', FList[i].CoverH, FS) + ' mm')
      else
        It.SubItems.Add(FormatFloat('0.##', FList[i].CoverW, FS) + ' x ' + FormatFloat('0.##', FList[i].CoverH, FS) + ' in');
      It.SubItems.Add(FList[i].LibraryName);
      if (Current <> '') and (FList[i].UID = Current) then
        lvEncl.Selected := It;
    end;
  finally
    lvEncl.Items.EndUpdate;
  end;
  edW.Text := FormatFloat('0.##', CurW, FS);
  edH.Text := FormatFloat('0.##', CurH, FS);
  cbUnits.ItemIndex := CurUnits;
  cbDisplay.ItemIndex := CurDisplay;
  rbLibrary.Enabled := Length(FList) > 0;
  lvEncl.Enabled := Length(FList) > 0;
  if (Length(FList) > 0) and ((Current <> '') or (lvEncl.Selected = nil)) then
  begin
    rbLibrary.Checked := True;
    if lvEncl.Selected = nil then
      lvEncl.Selected := lvEncl.Items[0];
  end
  else
    rbCustom.Checked := True;
  CustomChange(nil);
end;

{ the boxes of the typed in size are for the typed in size only }
procedure TfrmEnclPick.CustomChange(Sender: TObject);
begin
  edW.Enabled := rbCustom.Checked;
  edH.Enabled := rbCustom.Checked;
  cbUnits.Enabled := rbCustom.Checked;
end;

{ a click on an enclosure of the list chooses the list }
procedure TfrmEnclPick.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and rbLibrary.Enabled then
  begin
    rbLibrary.Checked := True;
    CustomChange(nil);
  end;
end;

{ ===========================================================================
  TfrmEnclPick.ListDblClick  (procedure)
  Parameters:
    Sender: TObject - the list
  Notes:
    A double click on an enclosure of the list does OK: the enclosure is chosen and the dialog closes (FormCloseQuery checks it as for OK). A double
    click on the list's empty space does nothing.
  =========================================================================== }
procedure TfrmEnclPick.ListDblClick(Sender: TObject);
var
  P: TPoint;
begin
  P := lvEncl.ScreenToClient(Mouse.CursorPos);
  if (lvEncl.GetItemAt(P.x, P.y) <> nil) and (lvEncl.Selected <> nil) and rbLibrary.Enabled then
  begin
    rbLibrary.Checked := True;
    CustomChange(nil);
    ModalResult := mrOK;
  end;
end;

{ a number in a box (a point or a comma), more than 0 }
function TfrmEnclPick.NumOf(E: TEdit; out V: Double): Boolean;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := TryStrToFloat(StringReplace(Trim(E.Text), ',', '.', []), V, FS) and (V > 0);
end;

{ ===========================================================================
  TfrmEnclPick.ErrorText / Chosen  (functions)
  Returns:
    the reason the input cannot be used ('' when it can); what was chosen
  =========================================================================== }
function TfrmEnclPick.ErrorText: String;
var
  V: Double;
begin
  Result := '';
  if FSubpanel and (cbDisplay.ItemIndex < 0) then
    Result := rsEnclNoLibrary
  else
  if rbCustom.Checked then
  begin
    if not NumOf(edW, V) then
      Result := Format(rsEnclNotANumber, [edW.Text])
    else if not NumOf(edH, V) then
      Result := Format(rsEnclNotANumber, [edH.Text]);
  end
  else if (lvEncl.Selected = nil) and (not FSubpanel) then
    Result := rsEnclNoLibrary;      // (the subpanel dialog: no row is No subpanel)
end;

function TfrmEnclPick.Chosen(out Info: TEnclosureInfo; out ADisplay: Integer): Boolean;
var
  W, H: Double;
begin
  Info := Default(TEnclosureInfo);
  ADisplay := cbDisplay.ItemIndex;
  Result := ErrorText = '';
  if Result then
  begin
    if rbCustom.Checked then
    begin
      NumOf(edW, W);
      NumOf(edH, H);
      Info.CoverW := W;
      Info.CoverH := H;
      Info.Units := cbUnits.ItemIndex;
    end
    else
      Info := FList[lvEncl.Selected.Index];
  end;
end;

{ ===========================================================================
  TfrmEnclPick.SetupSubpanel  (procedure)
  Parameters:
    const AList: TEnclosureInfoArray - the enclosures of the open libraries (those without a subpanel are left out)
    AScale: Double - the scale to start with (1 : AScale)
  Notes:
    No subpanel is chosen to start with: the devices can be laid out first and the plate added later.
  =========================================================================== }
procedure TfrmEnclPick.SetupSubpanel(const AList: TEnclosureInfoArray; AScale: Double);
var
  i: Integer;
  It: TListItem;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FSubpanel := True;
  Caption := rsSubpanelTitle;
  lvEncl.Column[1].Caption := rsSubpanelCol;
  SetLength(FList, 0);
  for i := 0 to High(AList) do
    if AList[i].HasSubpanel or (AList[i].SubpanelDrawing <> '') then
    begin
      SetLength(FList, Length(FList) + 1);
      FList[High(FList)] := AList[i];
    end;
  lvEncl.Items.BeginUpdate;
  try
    lvEncl.Items.Clear;
    It := lvEncl.Items.Add;
    It.Caption := rsNoSubpanel;
    It.SubItems.Add('');
    It.SubItems.Add('');
    for i := 0 to High(FList) do
    begin
      It := lvEncl.Items.Add;
      It.Caption := FList[i].Name;
      if FList[i].Units = ENCL_UNIT_MM then
        It.SubItems.Add(FormatFloat('0.#', FList[i].SubW, FS) + ' x ' + FormatFloat('0.#', FList[i].SubH, FS) + ' mm')
      else
        It.SubItems.Add(FormatFloat('0.##', FList[i].SubW, FS) + ' x ' + FormatFloat('0.##', FList[i].SubH, FS) + ' in');
      It.SubItems.Add(FList[i].LibraryName);
    end;
  finally
    lvEncl.Items.EndUpdate;
  end;
  lvEncl.Selected := lvEncl.Items[0];
  lvEncl.ItemIndex := 0;
  lvEncl.Items[0].Focused := True;
  rbLibrary.Enabled := True;
  lvEncl.Enabled := True;
  rbLibrary.Checked := True;
  edW.Text := '24';
  edH.Text := '30';
  cbUnits.ItemIndex := ENCL_UNIT_IN;
  lblDisplay.Caption := rsLayoutScale;
  lblDisplay.FocusControl := cbDisplay;
  cbDisplay.Items.Clear;
  for i := 0 to High(LAYOUT_SCALES) do
    cbDisplay.Items.Add(LayoutScaleText(LAYOUT_SCALES[i]));
  cbDisplay.ItemIndex := -1;
  for i := 0 to High(LAYOUT_SCALES) do
    if Abs(LAYOUT_SCALES[i] - AScale) < 1E-6 then
      cbDisplay.ItemIndex := i;
  if cbDisplay.ItemIndex < 0 then
    cbDisplay.ItemIndex := 3;     // (1:4)
  CustomChange(nil);
end;

function TfrmEnclPick.ChosenSubpanel(out Info: TEnclosureInfo; out NoPlate: Boolean; out AScale: Double): Boolean;
var
  W, H: Double;
begin
  Info := Default(TEnclosureInfo);
  NoPlate := False;
  AScale := 0;
  Result := ErrorText = '';
  if Result then
  begin
    AScale := LAYOUT_SCALES[cbDisplay.ItemIndex];
    if rbCustom.Checked then
    begin
      NumOf(edW, W);
      NumOf(edH, H);
      Info.SubW := W;
      Info.SubH := H;
      Info.Units := cbUnits.ItemIndex;
      Info.HasSubpanel := True;
    end
    else if (lvEncl.Selected = nil) or (lvEncl.Selected.Index = 0) then
      NoPlate := True
    else
      Info := FList[lvEncl.Selected.Index - 1];
  end;
end;

{ OK only with a usable choice: the reason is shown and the dialog stays }
procedure TfrmEnclPick.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if ModalResult = mrOK then
  begin
    CanClose := ErrorText = '';
    if not CanClose then
      MessageDlg(Caption, ErrorText, mtWarning, [mbOK], 0);
  end;
end;

end.
