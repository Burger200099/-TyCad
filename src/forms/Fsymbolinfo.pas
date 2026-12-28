// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Symbol Properties dialog of the parts library editor: drawing standard, purpose and name of one symbol of a part. What is allowed is checked by the library
  (TPartsLibrary.AddSymbol / UpdateSymbolInfo), which explains a refusal.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fsymbolinfo;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, FDlgBase, UPartsDb;

type

  { TfrmSymbolInfo }

  TfrmSymbolInfo = class(TfrmDialogBase)
    cbPurpose: TComboBox;
    cbStandard: TComboBox;
    edName: TEdit;
    cbShows: TComboBox;
    lblName: TLabel;
    lblShows: TLabel;
    lblPurpose: TLabel;
    lblStandard: TLabel;
  private
    FShowsIds: array of Int64;     // cbShows.Items[i + 1] is the object FShowsIds[i]; item 0 is the whole device
    FAll: TObjectRefArray;         // with SetupShows: every object a symbol can show ...
    FUsed: TShowsUseArray;         // ... and those the part's other symbols show, with their standard and purpose
    FFiltered: Boolean;
    procedure FillShows(AShowsID: Int64);
    procedure StandardOrPurposeChange(Sender: TObject);
    function GetShowsID: Int64;
    function GetStandard: String;
    function GetPurpose: String;
    function GetSymName: String;
  public
    { fills the dialog (a new symbol passes IEC, schematic and the part's name) }
    procedure Setup(const AStandard, APurpose, AName: String); overload;
    procedure Setup(const AStandard, APurpose, AName: String; const Choices: TObjectRefArray; AShowsID: Int64); overload;
    { Shows offers every object that no other symbol of the same drawing standard and purpose shows (a coil can have an IEC and an ANSI symbol); the list follows the
      standard and purpose chosen in the dialog }
    procedure SetupShows(const AStandard, APurpose, AName: String; const AAll: TObjectRefArray; const AUsed: TShowsUseArray; AShowsID: Int64);
    { J63: only these purposes are offered (TPartsLibrary.SymbolPurposes: an enclosure's symbols are cabinet or subpanel); the one chosen stays when it
      is one of them, else the first. Call after Setup / SetupShows. }
    procedure LimitPurposes(const AList: array of String);
    property Standard: String read GetStandard;
    property Purpose: String read GetPurpose;
    property SymName: String read GetSymName;
    { the object of the part the symbol draws (0 = the whole device) }
    property ShowsID: Int64 read GetShowsID;
  end;

implementation

{$R *.lfm}

uses UStrings;

{ ===========================================================================
  TfrmSymbolInfo.Setup  (procedure)
  Parameters:
    const AStandard, APurpose, AName: String - the values now
    const Choices: TObjectRefArray - the coil, pole and contact objects of the part (TPartsLibrary.FunctionObjects)
    AShowsID: Int64 - the one the symbol draws now (0 = the whole device)
  Notes:
    The standard is chosen from a list (IEC, ANSI, JIC, DIN; one the file already has is added); the purpose is one of schematic, oneline, panel, block. Shows lists the whole device and then each choice by name.
  =========================================================================== }
{ ===========================================================================
  TfrmSymbolInfo.Setup  (procedure)
  Parameters:
    const AStandard, APurpose, AName: String - the values now
  Notes:
    For a new or imported symbol: what it shows is set afterwards (Symbols page > Properties), so the Shows line is hidden.
  =========================================================================== }
procedure TfrmSymbolInfo.Setup(const AStandard, APurpose, AName: String);
begin
  Setup(AStandard, APurpose, AName, nil, 0);
  lblShows.Visible := False;
  cbShows.Visible := False;
end;

procedure TfrmSymbolInfo.Setup(const AStandard, APurpose, AName: String; const Choices: TObjectRefArray; AShowsID: Int64);
var
  i: Integer;
begin
  cbShows.Items.Clear;
  cbShows.Items.Add(rsWholeDevice);
  SetLength(FShowsIds, Length(Choices));
  for i := 0 to High(Choices) do
  begin
    FShowsIds[i] := Choices[i].ID;
    cbShows.Items.Add(Choices[i].Name + ' (' + Choices[i].Kind + ')');
    if Choices[i].ID = AShowsID then
      cbShows.ItemIndex := i + 1;
  end;
  if (cbShows.ItemIndex < 0) or (AShowsID = 0) then
    cbShows.ItemIndex := 0;
  { a standard stored in the file that is not one of the usual ones stays choosable }
  if (AStandard <> '') and (cbStandard.Items.IndexOf(AStandard) < 0) then
    cbStandard.Items.Add(AStandard);
  cbStandard.ItemIndex := cbStandard.Items.IndexOf(AStandard);
  if cbStandard.ItemIndex < 0 then
    cbStandard.ItemIndex := 0;
  cbPurpose.ItemIndex := cbPurpose.Items.IndexOf(APurpose);
  if cbPurpose.ItemIndex < 0 then
    cbPurpose.ItemIndex := 0;
  edName.Text := AName;
end;

{ ===========================================================================
  TfrmSymbolInfo.LimitPurposes  (procedure)
  Parameters:
    const AList: array of String - the purposes the part's symbols may have
  =========================================================================== }
procedure TfrmSymbolInfo.LimitPurposes(const AList: array of String);
var
  Keep: String;
  i: Integer;
begin
  Keep := cbPurpose.Text;
  cbPurpose.Items.Clear;
  for i := 0 to High(AList) do
    cbPurpose.Items.Add(AList[i]);
  cbPurpose.ItemIndex := cbPurpose.Items.IndexOf(Keep);
  if (cbPurpose.ItemIndex < 0) and (cbPurpose.Items.Count > 0) then
    cbPurpose.ItemIndex := 0;
  if FFiltered then
    StandardOrPurposeChange(cbPurpose);      // (what Shows offers depends on the purpose)
end;

{ ===========================================================================
  TfrmSymbolInfo.SetupShows  (procedure)
  Parameters:
    const AStandard, APurpose, AName: String - the values now
    const AAll: TObjectRefArray - the objects a symbol of the part can show (TPartsLibrary.PlaceableObjects)
    const AUsed: TShowsUseArray - what the part's other symbols show (TPartsLibrary.ShowsInUse)
    AShowsID: Int64 - the one the symbol draws now (0 = the whole device)
  Notes:
    An object already shown by another symbol is offered again for a symbol of another drawing standard or purpose, so a coil can have an IEC symbol and an ANSI symbol.
    Changing the standard or the purpose in the dialog fills Shows again (keeping the choice when it is still free).
  =========================================================================== }
procedure TfrmSymbolInfo.SetupShows(const AStandard, APurpose, AName: String; const AAll: TObjectRefArray; const AUsed: TShowsUseArray; AShowsID: Int64);
begin
  DefaultButton := fcbOK;
  Setup(AStandard, APurpose, AName, nil, 0);
  FAll := AAll;
  FUsed := AUsed;
  FFiltered := True;
  FillShows(AShowsID);
  cbStandard.OnChange := @StandardOrPurposeChange;
  cbPurpose.OnChange := @StandardOrPurposeChange;
end;

{ ===========================================================================
  TfrmSymbolInfo.FillShows  (procedure)
  Parameters:
    AShowsID: Int64 - the object to choose when it is offered (0 = the whole device)
  Notes:
    Lists the whole device, then each object that no other symbol of the standard and purpose now chosen shows.
  =========================================================================== }
procedure TfrmSymbolInfo.FillShows(AShowsID: Int64);
var
  i, k, N: Integer;
  Taken: Boolean;
begin
  cbShows.Items.Clear;
  cbShows.Items.Add(rsWholeDevice);
  SetLength(FShowsIds, 0);
  for i := 0 to High(FAll) do
  begin
    Taken := False;
    for k := 0 to High(FUsed) do
      if (FUsed[k].ObjectID = FAll[i].ID) and SameText(FUsed[k].Standard, Standard) and SameText(FUsed[k].Purpose, Purpose) then
        Taken := True;
    if Taken then
      Continue;
    N := Length(FShowsIds);
    SetLength(FShowsIds, N + 1);
    FShowsIds[N] := FAll[i].ID;
    cbShows.Items.Add(FAll[i].Name + ' (' + FAll[i].Kind + ')');
    if FAll[i].ID = AShowsID then
      cbShows.ItemIndex := N + 1;
  end;
  if (cbShows.ItemIndex < 0) or (AShowsID = 0) then
    cbShows.ItemIndex := 0;
end;

procedure TfrmSymbolInfo.StandardOrPurposeChange(Sender: TObject);
begin
  if FFiltered then
    FillShows(ShowsID);
end;

function TfrmSymbolInfo.GetShowsID: Int64;
begin
  Result := 0;
  if (cbShows.ItemIndex > 0) and (cbShows.ItemIndex - 1 <= High(FShowsIds)) then
    Result := FShowsIds[cbShows.ItemIndex - 1];
end;

function TfrmSymbolInfo.GetStandard: String;
begin
  Result := Trim(cbStandard.Text);
end;

function TfrmSymbolInfo.GetPurpose: String;
begin
  Result := cbPurpose.Text;
end;

function TfrmSymbolInfo.GetSymName: String;
begin
  Result := Trim(edName.Text);
end;

end.
