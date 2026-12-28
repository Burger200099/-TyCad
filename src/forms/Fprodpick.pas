// SPDX-License-Identifier: LGPL-2.1-or-later
{ A product of the parts library chosen from a list (J70: the base a product plugs into, Products > Properties > Add Base...). The list shows the part number,
  the manufacturer, the description and the class; typing in the box above it keeps the rows that have the text in any column. OK or a double click
  chooses.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fprodpick;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, ComCtrls, FDlgBase, UPartsDb;

type

  { TfrmProdPick }

  TfrmProdPick = class(TfrmDialogBase)
    edFilter: TEdit;
    lblFilter: TLabel;
    lvProds: TListView;
    procedure edFilterChange(Sender: TObject);
    procedure lvProdsDblClick(Sender: TObject);
  private
    FRows: TProductRowArray;
    FExclude: Int64;
    procedure Fill;
  public
    { the products of Rows but ExcludeID; returns the product chosen (0 none) }
    function Pick(const ACaption: String; const Rows: TProductRowArray; ExcludeID: Int64): Int64;
  end;

var
  ProdPickAuto: String = '';      // the self-test script: the part number chosen without showing the list ('' asks; '-' Cancel)

implementation

uses UStrings;

{$R *.lfm}

procedure TfrmProdPick.Fill;
var
  i: Integer;
  F: String;
  It: TListItem;
begin
  F := LowerCase(Trim(edFilter.Text));
  lvProds.Items.BeginUpdate;
  try
    lvProds.Items.Clear;
    for i := 0 to High(FRows) do
      if (FRows[i].ID <> FExclude) and ((F = '') or (Pos(F, LowerCase(FRows[i].MPN + #1 + FRows[i].Manufacturer + #1 + FRows[i].Description + #1 + FRows[i].ClassName)) > 0)) then
      begin
        It := lvProds.Items.Add;
        It.Caption := FRows[i].MPN;
        It.SubItems.Add(FRows[i].Manufacturer);
        It.SubItems.Add(FRows[i].Description);
        It.SubItems.Add(FRows[i].ClassName);
        It.Data := Pointer(PtrInt(i));
      end;
  finally
    lvProds.Items.EndUpdate;
  end;
  if lvProds.Items.Count > 0 then
    lvProds.Selected := lvProds.Items[0];
end;

{ ===========================================================================
  TfrmProdPick.Pick  (function)
  Parameters:
    const ACaption: String - the window's title
    const Rows: TProductRowArray - the products to choose from (TPartsLibrary.ProductRows)
    ExcludeID: Int64 - one not listed (the product itself)
  Returns:
    Int64 - the ProductID chosen, or 0
  =========================================================================== }
function TfrmProdPick.Pick(const ACaption: String; const Rows: TProductRowArray; ExcludeID: Int64): Int64;
var
  i: Integer;
begin
  Result := 0;
  Caption := ACaption;
  lblFilter.Caption := rsProdPickFilter;
  lvProds.Column[0].Caption := rsTermBlocksColPart;
  lvProds.Column[1].Caption := rsProdPickMaker;
  lvProds.Column[2].Caption := rsTermBlocksColDesc;
  lvProds.Column[3].Caption := rsProdPickClass;
  FRows := Rows;
  FExclude := ExcludeID;
  Fill;
  if ProdPickAuto <> '' then
  begin
    for i := 0 to High(FRows) do
      if (Result = 0) and (FRows[i].ID <> FExclude) and SameText(FRows[i].MPN, ProdPickAuto) then
        Result := FRows[i].ID;
  end
  else if (ShowModal = mrOK) and (lvProds.Selected <> nil) then
    Result := FRows[PtrInt(lvProds.Selected.Data)].ID;
end;

procedure TfrmProdPick.edFilterChange(Sender: TObject);
begin
  Fill;
end;

procedure TfrmProdPick.lvProdsDblClick(Sender: TObject);
begin
  if lvProds.Selected <> nil then
    ModalResult := mrOK;
end;

end.
