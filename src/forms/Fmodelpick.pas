// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Existing 3D Models dialog of the parts library editor (J57): the 3D models of the other products of the library, to link one to the chosen product
  (its file used, one copy kept) or to take a copy of it. A filter narrows the list by product or file name; OK or a double click takes the model chosen.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fmodelpick;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ComCtrls, FDlgBase, UPartsDb, UModel3D;

type

  { TfrmModelPick }

  TfrmModelPick = class(TfrmDialogBase)
    edFilter: TEdit;
    lbFilter: TLabel;
    lvPick: TListView;
    procedure FilterChange(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure PickDblClick(Sender: TObject);
  private
    FModels: TModelInfoArray;
    procedure Fill;
    function GetModelID: Int64;
  public
    { the models to choose from (TPartsLibrary.AllModels); ATitle the window's caption (Link to / Copy of an existing model) }
    procedure Setup(const AModels: TModelInfoArray; const ATitle: String);
    { the model chosen (0 none) }
    property ModelID: Int64 read GetModelID;
  end;

{ the text of the Kept column of a model: in the library (its size), linked to the file of another product's model, or the file it is linked to }
function ModelKeptText(const M: TModelInfo): String;

implementation

uses UStrings;

{$R *.lfm}

{ ===========================================================================
  ModelKeptText  (function)
  Parameters:
    const M: TModelInfo - a model (TPartsLibrary.Models or AllModels)
  Returns:
    String - "in the library, 3.1 MB" (and how many other models use its file), "the file of <product>'s model" or "linked" (a file outside)
  =========================================================================== }
function ModelKeptText(const M: TModelInfo): String;
begin
  if M.LinkedTo <> 0 then
    Result := Format(rsMdKeptShared, [M.LinkedName, ByteSizeText(M.DataSize)])
  else if M.Embedded then
  begin
    Result := Format(rsMdKeptIn, [ByteSizeText(M.DataSize)]);
    if M.UsedBy > 0 then
      Result := Result + Format(rsMdKeptUsedBy, [M.UsedBy]);
  end
  else
    Result := rsMdLinked;
end;

{ ===========================================================================
  TfrmModelPick.Setup  (procedure)
  Parameters:
    const AModels: TModelInfoArray - the models to list; const ATitle: String - the caption
  =========================================================================== }
procedure TfrmModelPick.Setup(const AModels: TModelInfoArray; const ATitle: String);
begin
  FModels := AModels;
  Caption := ATitle;
  Fill;
end;

{ ===========================================================================
  TfrmModelPick.Fill  (procedure)
  Notes:
    The models whose product or file name has the filter's text (any case); the first is chosen.
  =========================================================================== }
procedure TfrmModelPick.Fill;
var
  i: Integer;
  F: String;
  It: TListItem;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  F := LowerCase(Trim(edFilter.Text));
  lvPick.Items.BeginUpdate;
  try
    lvPick.Items.Clear;
    for i := 0 to High(FModels) do
      if (F = '') or (Pos(F, LowerCase(FModels[i].ProductName + ' ' + ExtractFileName(FModels[i].FileName))) > 0) then
      begin
        It := lvPick.Items.Add;
        It.Caption := FModels[i].ProductName;
        It.SubItems.Add(ExtractFileName(FModels[i].FileName));
        It.SubItems.Add(FModels[i].Format);
        It.SubItems.Add(FormatFloat('0.##', FModels[i].Width, FS) + ' x ' + FormatFloat('0.##', FModels[i].Height, FS) + ' x ' + FormatFloat('0.##', FModels[i].Depth, FS));
        It.SubItems.Add(ModelKeptText(FModels[i]));
        It.Data := Pointer(PtrInt(i));
      end;
    if lvPick.Items.Count > 0 then
      lvPick.ItemIndex := 0;
  finally
    lvPick.Items.EndUpdate;
  end;
end;

{ ===========================================================================
  TfrmModelPick.GetModelID  (function)
  Returns:
    Int64 - the ModelID of the row chosen, 0 when none is
  =========================================================================== }
function TfrmModelPick.GetModelID: Int64;
begin
  if lvPick.Selected = nil then
    Result := 0
  else
    Result := FModels[PtrInt(lvPick.Selected.Data)].ModelID;
end;

procedure TfrmModelPick.FilterChange(Sender: TObject);
begin
  Fill;
end;

{ ===========================================================================
  TfrmModelPick.FormCloseQuery  (event handler)
  Parameters:
    Sender: TObject - the form; var CanClose: Boolean - False keeps it open
  Notes:
    OK with no model chosen does not close (Cancel always does).
  =========================================================================== }
procedure TfrmModelPick.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if (ModalResult = mrOK) and (ModelID = 0) then
    CanClose := False;
end;

{ a double click on a row takes it }
procedure TfrmModelPick.PickDblClick(Sender: TObject);
begin
  if ModelID <> 0 then
    ModalResult := mrOK;
end;

end.
