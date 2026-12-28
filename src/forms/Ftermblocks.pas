// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Terminal Blocks window (J67; the Terminal Blocks... button of the Enclosures ribbon's Subpanel pane). On the left (lvAvail: part number,
  description), what can go on the rail: a space (a gap of the length typed, in mm or inches) and the terminal block products of the open parts
  libraries that have a footprint. On the right (lvStrip: order, part number, quantity), the rows on the rail, first to last from the rail's first end;
  a row is a part number (or a space) and how many of it side by side. Add (or a double click on the left) puts the chosen product or space after the
  chosen row, or adds one to the chosen row when it is the same; Remove, Up and Down work on the chosen row. The quantity is typed in its cell: a click on
  it (or F2, or Enter) puts a spin box over it; Enter or leaving it keeps the number, Esc does not. The length of them all is shown against the rail's.
  OK draws them on the rail as one object (TDrawTermStrip: every block one item, Items).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Ftermblocks;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, ComCtrls, Spin, LCLType, FDlgBase, UTermStrip;

type
  { a row of the list on the right: an item and how many of it, side by side }
  TTermRow = record
    It: TTermItem;
    Qty: Integer;
  end;
  TTermRowArray = array of TTermRow;

  { TfrmTermBlocks }

  TfrmTermBlocks = class(TfrmDialogBase)
    btnAdd: TButton;
    btnDown: TButton;
    btnRemove: TButton;
    btnUp: TButton;
    cbGapUnits: TComboBox;
    edGap: TEdit;
    lblAvail: TLabel;
    lblGap: TLabel;
    lblNote: TLabel;
    lblStrip: TLabel;
    lblTotal: TLabel;
    lvAvail: TListView;
    lvStrip: TListView;
    seQty: TSpinEdit;
    procedure btnAddClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure btnRemoveClick(Sender: TObject);
    procedure btnUpClick(Sender: TObject);
    procedure ListChange(Sender: TObject);
    procedure lvAvailSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure lvStripKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lvStripMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure lvStripSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure seQtyExit(Sender: TObject);
    procedure seQtyKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FProducts: TTermProductArray;      // those with a footprint, in the order of lvAvail (after the Space row)
    FRows: TTermRowArray;
    FRailMm: Double;
    FQtyRow: Integer;                  // the row whose quantity is being typed (-1 none)
    FLastRow: Integer;                 // the row AddAvail added or added one to (-1 none)
    procedure ShowRows(AChosen: Integer);
    function ItemName(const It: TTermItem): String;
    function SameItem(const A, B: TTermItem): Boolean;
    function GapMm(out Mm: Double): Boolean;
    function GetItems: TTermItemArray;
  protected
    procedure DoShow; override;
  public
    { the products to choose from (those without a footprint are counted, not listed), the blocks already on the rail (each block one item: the same
      ones side by side make one row) and the rail's length (mm) }
    procedure Setup(const AProducts: TTermProductArray; const AItems: TTermItemArray; ARailMm: Double);
    { adds the row at Index of the list on the left (0 is the space, with the length typed); what Add does }
    procedure AddAvail(Index: Integer);
    function RowCount: Integer;
    { the row the last AddAvail made or added one to (-1 none) }
    property LastRow: Integer read FLastRow;
    function Row(Index: Integer): TTermRow;
    procedure ChooseRow(Index: Integer);
    procedure ClearRows;
    { the quantity of a row (at least 1) }
    procedure SetRowQty(Index, AQty: Integer);
    { the spin box over the quantity of a row; EndQtyEdit keeps its number (Keep) or not }
    procedure BeginQtyEdit(Index: Integer);
    procedure EndQtyEdit(Keep: Boolean);
    { every block and space, one item each, first to last }
    property Items: TTermItemArray read GetItems;
    function ProductCount: Integer;
    function Product(Index: Integer): TTermProduct;
  end;

{ the product of the list with that UID (Index -1 none) }
function TermProductIndex(const AProducts: TTermProductArray; const AUID: String): Integer;

var
  TermBlocksAuto: String = '';      // the self-test script: the rows to put on the rail (part numbers, space:<mm> or space:<n>in, each with *<qty> if wanted; comma between), OK without showing it
  TermBlocksAutoKeep: Boolean = False;   // ... added after the rows already there (else they replace them)

implementation

uses UStrings;

{$R *.lfm}

const
  COL_QTY = 2;       // the quantity column of lvStrip

function TermProductIndex(const AProducts: TTermProductArray; const AUID: String): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(AProducts) do
    if (Result < 0) and (AProducts[i].UID = AUID) then
      Result := i;
end;

function MmText(Mm: Double): String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := FormatFloat('0.##', Mm, FS);
end;

{ ===========================================================================
  TfrmTermBlocks.Setup  (procedure)
  Parameters:
    const AProducts: TTermProductArray - TermBlockProductsOf
    const AItems: TTermItemArray - the blocks on the rail now (none for a new strip)
    ARailMm: Double - the rail's length
  =========================================================================== }
procedure TfrmTermBlocks.Setup(const AProducts: TTermProductArray; const AItems: TTermItemArray; ARailMm: Double);
var
  i, NoFp: Integer;
  It: TListItem;
begin
  Caption := rsTermBlocksTitle;
  lblAvail.Caption := rsTermBlocksAvail;
  lblStrip.Caption := rsTermBlocksOnRail;
  lblGap.Caption := rsTermBlocksSpace;
  btnAdd.Caption := rsTermBlocksAdd;
  btnRemove.Caption := rsTermBlocksRemove;
  btnUp.Caption := rsTermBlocksUp;
  btnDown.Caption := rsTermBlocksDown;
  lvAvail.Column[0].Caption := rsTermBlocksColPart;
  lvAvail.Column[1].Caption := rsTermBlocksColDesc;
  lvStrip.Column[0].Caption := rsTermBlocksColOrder;
  lvStrip.Column[1].Caption := rsTermBlocksColPart;
  lvStrip.Column[2].Caption := rsTermBlocksColQty;
  FQtyRow := -1;
  FRailMm := ARailMm;
  { the rows: the same items side by side are one row }
  SetLength(FRows, 0);
  for i := 0 to High(AItems) do
    if (Length(FRows) > 0) and SameItem(FRows[High(FRows)].It, AItems[i]) then
      Inc(FRows[High(FRows)].Qty)
    else
    begin
      SetLength(FRows, Length(FRows) + 1);
      FRows[High(FRows)].It := AItems[i];
      FRows[High(FRows)].Qty := 1;
    end;
  SetLength(FProducts, 0);
  NoFp := 0;
  lvAvail.Items.BeginUpdate;
  try
    lvAvail.Items.Clear;
    It := lvAvail.Items.Add;
    It.Caption := rsTermBlocksSpaceRow;
    It.SubItems.Add(rsTermBlocksSpaceDesc);
    for i := 0 to High(AProducts) do
      if AProducts[i].HasFootprint then
      begin
        SetLength(FProducts, Length(FProducts) + 1);
        FProducts[High(FProducts)] := AProducts[i];
        It := lvAvail.Items.Add;
        if AProducts[i].BaseUID <> '' then
          It.Caption := AProducts[i].MPN + ' + ' + AProducts[i].BaseMPN
        else
          It.Caption := AProducts[i].MPN;
        It.SubItems.Add(AProducts[i].Desc);
      end
      else
        Inc(NoFp);
  finally
    lvAvail.Items.EndUpdate;
  end;
  if NoFp > 0 then
    lblNote.Caption := Format(rsTermBlocksNoFootprint, [NoFp])
  else if Length(FProducts) = 0 then
    lblNote.Caption := rsTermBlocksNone
  else
    lblNote.Caption := '';
  lvAvail.ItemIndex := Min(1, lvAvail.Items.Count - 1);
  if lvAvail.ItemIndex >= 0 then
    lvAvail.Selected := lvAvail.Items[lvAvail.ItemIndex];
  ShowRows(High(FRows));
end;

{ the first product chosen on the left again once the window shows (a list view's choice made before it has a window can be lost) }
procedure TfrmTermBlocks.DoShow;
begin
  inherited DoShow;
  if (lvAvail.Selected = nil) and (lvAvail.Items.Count > 0) then
    lvAvail.Selected := lvAvail.Items[Min(1, lvAvail.Items.Count - 1)];
  ListChange(nil);
end;

function TfrmTermBlocks.ProductCount: Integer;
begin
  Result := Length(FProducts);
end;

function TfrmTermBlocks.Product(Index: Integer): TTermProduct;
begin
  Result := FProducts[Index];
end;

function TfrmTermBlocks.RowCount: Integer;
begin
  Result := Length(FRows);
end;

function TfrmTermBlocks.Row(Index: Integer): TTermRow;
begin
  Result := FRows[Index];
end;

procedure TfrmTermBlocks.ChooseRow(Index: Integer);
begin
  if (Index >= 0) and (Index < lvStrip.Items.Count) then
    lvStrip.ItemIndex := Index
  else
    lvStrip.ItemIndex := -1;
  ListChange(nil);
end;

procedure TfrmTermBlocks.ClearRows;
begin
  EndQtyEdit(False);
  SetLength(FRows, 0);
  ShowRows(-1);
end;

procedure TfrmTermBlocks.SetRowQty(Index, AQty: Integer);
begin
  if (Index >= 0) and (Index <= High(FRows)) then
  begin
    FRows[Index].Qty := Max(1, AQty);
    ShowRows(Index);
  end;
end;

{ two items that make one row: the same product, or spaces of the same length }
function TfrmTermBlocks.SameItem(const A, B: TTermItem): Boolean;
begin
  Result := (A.Kind = B.Kind) and (((A.Kind = TB_BLOCK) and (ItemKey(A) = ItemKey(B))) or ((A.Kind = TB_SPACE) and (Abs(A.AlongMm - B.AlongMm) < 1E-6)));
end;

function TfrmTermBlocks.ItemName(const It: TTermItem): String;
begin
  if It.Kind = TB_SPACE then
    Result := Format(rsTermBlocksSpaceItem, [MmText(It.AlongMm)])
  else if It.BaseUID <> '' then
    Result := It.MPN + ' + ' + It.BaseMPN
  else
    Result := It.MPN;
end;

function TfrmTermBlocks.GetItems: TTermItemArray;
var
  i, k, N: Integer;
begin
  N := 0;
  for i := 0 to High(FRows) do
    N := N + FRows[i].Qty;
  SetLength(Result, N);
  N := 0;
  for i := 0 to High(FRows) do
    for k := 1 to FRows[i].Qty do
    begin
      Result[N] := FRows[i].It;
      Inc(N);
    end;
end;

{ the rows on the right again, AChosen chosen; the total length against the rail's; the buttons }
procedure TfrmTermBlocks.ShowRows(AChosen: Integer);
var
  i: Integer;
  L: Double;
  It: TListItem;
begin
  lvStrip.Items.BeginUpdate;
  try
    lvStrip.Items.Clear;
    L := 0;
    for i := 0 to High(FRows) do
    begin
      It := lvStrip.Items.Add;
      It.Caption := IntToStr(i + 1);
      It.SubItems.Add(ItemName(FRows[i].It));
      It.SubItems.Add(IntToStr(FRows[i].Qty));
      L := L + FRows[i].It.AlongMm * FRows[i].Qty;
    end;
  finally
    lvStrip.Items.EndUpdate;
  end;
  ChooseRow(AChosen);
  lblTotal.Caption := Format(rsTermBlocksTotal, [MmText(L), MmText(FRailMm)]);
  if L > FRailMm + 1E-6 then
    lblTotal.Font.Color := clRed
  else
    lblTotal.Font.Color := clDefault;
end;

procedure TfrmTermBlocks.ListChange(Sender: TObject);
begin
  btnAdd.Enabled := lvAvail.Selected <> nil;
  btnRemove.Enabled := lvStrip.ItemIndex >= 0;
  btnUp.Enabled := lvStrip.ItemIndex > 0;
  btnDown.Enabled := (lvStrip.ItemIndex >= 0) and (lvStrip.ItemIndex < lvStrip.Items.Count - 1);
end;

procedure TfrmTermBlocks.lvAvailSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  ListChange(Sender);
end;

procedure TfrmTermBlocks.lvStripSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  ListChange(Sender);
end;

{ the space typed, in mm (False when it is not a number more than 0) }
function TfrmTermBlocks.GapMm(out Mm: Double): Boolean;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := TryStrToFloat(StringReplace(Trim(edGap.Text), ',', '.', [rfReplaceAll]), Mm, FS) and (Mm > 0);
  if Result and (cbGapUnits.ItemIndex = 1) then
    Mm := Mm * 25.4;
end;

{ ===========================================================================
  TfrmTermBlocks.AddAvail  (procedure)
  Parameters:
    Index: Integer - a row of the list on the left
  Notes:
    After the chosen row on the right (at the end when none is chosen); the same item as the chosen row adds one to its quantity.
  =========================================================================== }
procedure TfrmTermBlocks.AddAvail(Index: Integer);
var
  It: TTermItem;
  Mm: Double;
  Ok: Boolean;
  At, i: Integer;
begin
  EndQtyEdit(True);
  FLastRow := -1;
  It := Default(TTermItem);
  Ok := False;
  if Index = 0 then
  begin
    Ok := GapMm(Mm);
    if Ok then
    begin
      It.Kind := TB_SPACE;
      It.AlongMm := Mm;
    end
    else if edGap.CanFocus then
    begin
      edGap.SetFocus;
      edGap.SelectAll;
    end;
  end
  else if (Index > 0) and (Index <= Length(FProducts)) then
  begin
    It.Kind := TB_BLOCK;
    It.UID := FProducts[Index - 1].UID;
    It.MPN := FProducts[Index - 1].MPN;
    It.BaseUID := FProducts[Index - 1].BaseUID;
    It.BaseMPN := FProducts[Index - 1].BaseMPN;
    It.Desc := FProducts[Index - 1].Desc;
    It.AlongMm := FProducts[Index - 1].AlongMm;
    It.AcrossMm := FProducts[Index - 1].AcrossMm;
    Ok := True;
  end;
  if Ok then
  begin
    At := lvStrip.ItemIndex;
    if (At >= 0) and (At <= High(FRows)) and SameItem(FRows[At].It, It) then
    begin
      Inc(FRows[At].Qty);
      FLastRow := At;
      ShowRows(At);
    end
    else
    begin
      if At < 0 then
        At := Length(FRows)
      else
        Inc(At);
      SetLength(FRows, Length(FRows) + 1);
      for i := High(FRows) downto At + 1 do
        FRows[i] := FRows[i - 1];
      FRows[At].It := It;
      FRows[At].Qty := 1;
      FLastRow := At;
      ShowRows(At);
    end;
  end;
end;

procedure TfrmTermBlocks.btnAddClick(Sender: TObject);
begin
  if lvAvail.Selected <> nil then
    AddAvail(lvAvail.Selected.Index);
end;

procedure TfrmTermBlocks.btnRemoveClick(Sender: TObject);
var
  At, i: Integer;
begin
  EndQtyEdit(False);
  At := lvStrip.ItemIndex;
  if (At >= 0) and (At <= High(FRows)) then
  begin
    for i := At to High(FRows) - 1 do
      FRows[i] := FRows[i + 1];
    SetLength(FRows, Length(FRows) - 1);
    ShowRows(Min(At, High(FRows)));
  end;
end;

procedure TfrmTermBlocks.btnUpClick(Sender: TObject);
var
  At: Integer;
  T: TTermRow;
begin
  EndQtyEdit(True);
  At := lvStrip.ItemIndex;
  if (At > 0) and (At <= High(FRows)) then
  begin
    T := FRows[At - 1];
    FRows[At - 1] := FRows[At];
    FRows[At] := T;
    ShowRows(At - 1);
  end;
end;

procedure TfrmTermBlocks.btnDownClick(Sender: TObject);
var
  At: Integer;
  T: TTermRow;
begin
  EndQtyEdit(True);
  At := lvStrip.ItemIndex;
  if (At >= 0) and (At < High(FRows)) then
  begin
    T := FRows[At + 1];
    FRows[At + 1] := FRows[At];
    FRows[At] := T;
    ShowRows(At + 1);
  end;
end;

{ ===========================================================================
  TfrmTermBlocks.BeginQtyEdit  (procedure)
  Parameters:
    Index: Integer - a row on the right
  Notes:
    The spin box (seQty, on the form) is put over the row's quantity cell: its left is the two columns before it, its top and height the row's.
  =========================================================================== }
procedure TfrmTermBlocks.BeginQtyEdit(Index: Integer);
var
  R: TRect;
  X0, i: Integer;
  P: TPoint;
begin
  EndQtyEdit(True);
  if (Index >= 0) and (Index <= High(FRows)) then
  begin
    ChooseRow(Index);
    lvStrip.Items[Index].MakeVisible(False);
    R := lvStrip.Items[Index].DisplayRect(drBounds);
    X0 := 0;
    for i := 0 to COL_QTY - 1 do
      X0 := X0 + lvStrip.Column[i].Width;
    FQtyRow := Index;
    seQty.Value := FRows[Index].Qty;
    { (the box is the form's, not the list view's: a list view does not show controls put in it on every widget set) }
    P := lvStrip.ClientToParent(Point(X0, R.Top), seQty.Parent);
    seQty.SetBounds(P.x, P.y, Max(48, lvStrip.Column[COL_QTY].Width), Max(R.Bottom - R.Top, seQty.Height));
    seQty.Visible := True;
    seQty.BringToFront;
    if seQty.CanFocus then
    begin
      seQty.SetFocus;
      seQty.SelectAll;
    end;
  end;
end;

procedure TfrmTermBlocks.EndQtyEdit(Keep: Boolean);
var
  Rw: Integer;
begin
  if FQtyRow >= 0 then
  begin
    Rw := FQtyRow;
    FQtyRow := -1;          // (first: hiding the box leaves it, and its OnExit comes here again)
    seQty.Visible := False;
    if Keep and (Rw <= High(FRows)) then
      SetRowQty(Rw, seQty.Value)
    else
      ChooseRow(Rw);
  end;
end;

{ a click on the quantity cell of a row: it is typed }
procedure TfrmTermBlocks.lvStripMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  It: TListItem;
  X0, i: Integer;
begin
  if Button = mbLeft then
  begin
    It := lvStrip.GetItemAt(X, Y);
    X0 := 0;
    for i := 0 to COL_QTY - 1 do
      X0 := X0 + lvStrip.Column[i].Width;
    if (It <> nil) and (X >= X0) and (X < X0 + lvStrip.Column[COL_QTY].Width) then
      BeginQtyEdit(It.Index);
  end;
end;

{ F2 or Enter on a row: its quantity is typed; Delete removes it }
procedure TfrmTermBlocks.lvStripKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if ((Key = VK_F2) or (Key = VK_RETURN)) and (lvStrip.ItemIndex >= 0) then
  begin
    BeginQtyEdit(lvStrip.ItemIndex);
    Key := 0;
  end
  else if (Key = VK_DELETE) and (lvStrip.ItemIndex >= 0) then
  begin
    btnRemoveClick(Sender);
    Key := 0;
  end;
end;

procedure TfrmTermBlocks.seQtyKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    EndQtyEdit(True);
    lvStrip.SetFocus;
    Key := 0;
  end
  else if Key = VK_ESCAPE then
  begin
    EndQtyEdit(False);
    lvStrip.SetFocus;
    Key := 0;
  end;
end;

procedure TfrmTermBlocks.seQtyExit(Sender: TObject);
begin
  EndQtyEdit(True);
end;

end.
