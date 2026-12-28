// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Poles and Contacts dialog of the parts library editor. On the left a tree: the part, below it the coil and the poles, below each pole its contacts. On the right a grid
  with the item chosen in the tree (the part: every row; a pole: the pole and its contacts; a contact or the coil: that row), edited in place: the designator and the
  seconds typed, the form and the delay chosen from a drop-down list in the cell. A contact is moved to another pole by dragging it in the tree (onto a pole: at the end
  of it; onto a contact: in front of it), a pole among the poles the same way; Move Up / Move Down of the tree's menu (Ctrl+Up / Ctrl+Down) do it from the keyboard.
  Every change goes straight to the parts file (like the other pages of the editor) and OnChanged tells the editor to show it.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fswitching;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, ComCtrls, Grids, Menus, PopupNotifier, FDlgBase, UPartsDb;

const
  { the columns of the grid }
  SW_COL_NAME = 0;
  SW_COL_KIND = 1;
  SW_COL_DESIGNATOR = 2;
  SW_COL_FORM = 3;
  SW_COL_DELAY = 4;
  SW_COL_SECONDS = 5;

type

  { TfrmSwitching }

  TfrmSwitching = class(TfrmDialogBase)
    btnAdd: TButton;
    btnDelete: TButton;
    miAddContact: TMenuItem;
    miAddPole: TMenuItem;
    miDelete: TMenuItem;
    miMoveDown: TMenuItem;
    miMoveUp: TMenuItem;
    miSep1: TMenuItem;
    pmTree: TPopupMenu;
    pnNoDelay: TPopupNotifier;
    tmNote: TTimer;
    sgItems: TStringGrid;
    tvParts: TTreeView;
    procedure AddClick(Sender: TObject);
    procedure AddContactClick(Sender: TObject);
    procedure AddPoleClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure ItemsKeyPress(Sender: TObject; var Key: Char);
    procedure ItemsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ItemsPickListSelect(Sender: TObject);
    procedure NoteTimer(Sender: TObject);
    procedure ItemsSelectEditor(Sender: TObject; aCol, aRow: Integer; var Editor: TWinControl);
    procedure ItemsValidateEntry(Sender: TObject; aCol, aRow: Integer; const OldValue: String; var NewValue: String);
    procedure MoveDownClick(Sender: TObject);
    procedure MoveUpClick(Sender: TObject);
    procedure SwitchActivate(Sender: TObject);
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    procedure TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
    procedure TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
    procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure TreePopup(Sender: TObject);
  private
    FLib: TPartsLibrary;
    FPartID: Int64;
    FRows: TSwitchRowArray;
    FSel: Integer;                        // the row chosen in the tree (-1 = the part, or nothing)
    FGridRows: array of Integer;          // the row of FRows each grid row (from 1) shows
    FForms, FDelays, FPoleForms: TStringList;
    FDragRow: Integer;                    // the row under the mouse when a button went down (the one a drag carries)
    FFilling: Boolean;                    // the tree or the grid is being filled: their events do nothing
    FOnChanged: TNotifyEvent;
    FLastError: String;
    function RowIndexOf(ID: Int64): Integer;
    function SelectedIndex: Integer;
    function NodeIndex(Node: TTreeNode): Integer;
    function NodeOfRow(Index: Integer): TTreeNode;
    function IsKind(Index: Integer; const AKind: String): Boolean;
    function SecsOf(const S: String; out V: Double): Boolean;
    function SecsText(Index: Integer): String;
    function DropPlan(Src, Tgt: Integer; out NewParent, Before: Int64): Boolean;
    function SiblingContacts(ParentID: Int64): TInt64Array;
    function Poles: TInt64Array;
    function PlaceOf(const A: TInt64Array; ID: Int64): Integer;
    function MoveTo(ID, NewParent, Before: Int64): Boolean;
    function StoreContact(ID: Int64; const ADesignator, AForm, ADelay, ASecs: String): Boolean;
    procedure FillTree;
    procedure FillGrid;
    procedure ShowRowInGrid(GridRow, Index: Integer);
    procedure UpdateButtons;
    procedure Changed(SelectID: Int64);
    procedure ShowLastError;
    procedure ShowLastErrorAsync(Data: PtrInt);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    destructor Destroy; override;
    procedure Setup(ALib: TPartsLibrary; APartID: Int64);
    procedure Fill(SelectID: Int64);
    { choose a row (-1 = the part): the tree's node, and the grid shows it }
    procedure SelectRow(Index: Integer);
    { the actions, without their message boxes: True when the file took the change, else LastError says why }
    function DoAddPole(const AForm, ADelay, ASecs: String): Boolean;
    function DoAddContact(const AForm, ADelay, ASecs: String): Boolean;
    function DoSetContact(const ADesignator, AForm, ADelay, ASecs: String): Boolean;
    function DoSetPole(const AForm: String): Boolean;
    function DoDelete: Boolean;
    function DoDrop(Src, Tgt: Integer): Boolean;
    function DoMoveUp: Boolean;
    function DoMoveDown: Boolean;
    { a cell of the grid edited as a person does (the row chosen in the tree must show it); True when the file took it }
    function EditCell(GridRow, ACol: Integer; const AValue: String): Boolean;
    { True when the cell can be edited }
    function CellEditable(GridRow, ACol: Integer): Boolean;
    { what the file has for a cell }
    function StoredText(GridRow, ACol: Integer): String;
    { stores what the grid shows and the file has not got yet (the cell being edited too) }
    procedure CommitPending;
    { a try to type seconds into the cell: when the contact has no delay the note (pnNoDelay) says so beside the cell and True is returned }
    function NoteNoDelay(GridRow, ACol: Integer): Boolean;
    { the grid row (from 1) showing a row of Rows, -1 when it is not shown }
    function GridRowOf(Index: Integer): Integer;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property LastError: String read FLastError;
    property Rows: TSwitchRowArray read FRows;
  end;

implementation

uses UStrings, LCLType, Math;

{$R *.lfm}

{ ===========================================================================
  TfrmSwitching.Destroy  (destructor)
  Notes:
    Frees the lists of the drop-downs.
  =========================================================================== }
destructor TfrmSwitching.Destroy;
begin
  Application.RemoveAsyncCalls(Self);
  tmNote.Enabled := False;
  FForms.Free;
  FDelays.Free;
  FPoleForms.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TfrmSwitching.Setup  (procedure)
  Parameters:
    ALib: TPartsLibrary - the open parts library
    APartID: Int64 - the part
  Notes:
    Reads the values of the Form and Delay fields of the Contact kind and of the Form field of the Pole kind (the drop-downs of the grid), names the columns and fills
    the tree with the part chosen.
  =========================================================================== }
procedure TfrmSwitching.Setup(ALib: TPartsLibrary; APartID: Int64);
begin
  FLib := ALib;
  FPartID := APartID;
  SetButtons([fcbOk]);
  FSel := -1;
  if FForms = nil then
  begin
    FForms := TStringList.Create;
    FDelays := TStringList.Create;
    FPoleForms := TStringList.Create;
  end;
  FForms.Delimiter := ',';
  FForms.StrictDelimiter := True;
  FForms.DelimitedText := FLib.ContactEnum('Form');
  FDelays.Delimiter := ',';
  FDelays.StrictDelimiter := True;
  FDelays.DelimitedText := FLib.ContactEnum('Delay');
  FPoleForms.Delimiter := ',';
  FPoleForms.StrictDelimiter := True;
  FPoleForms.DelimitedText := FLib.PoleFormEnum;
  sgItems.Cells[SW_COL_NAME, 0] := rsSwColName;
  sgItems.Cells[SW_COL_KIND, 0] := rsSwColKind;
  sgItems.Cells[SW_COL_DESIGNATOR, 0] := rsSwColDesignator;
  sgItems.Cells[SW_COL_FORM, 0] := rsSwColForm;
  sgItems.Cells[SW_COL_DELAY, 0] := rsSwColDelay;
  sgItems.Cells[SW_COL_SECONDS, 0] := rsSwColSeconds;
  Fill(0);
end;

{ ===========================================================================
  TfrmSwitching.RowIndexOf  (function)
  Parameters:
    ID: Int64 - an object
  Returns:
    Integer - its row in Rows, -1 when it has none
  =========================================================================== }
function TfrmSwitching.RowIndexOf(ID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FRows) do
    if FRows[i].ID = ID then
    begin
      Result := i;
      Break;
    end;
end;

{ ===========================================================================
  TfrmSwitching.SelectedIndex  (function)
  Returns:
    Integer - the row chosen in the tree, -1 for the part (or nothing)
  =========================================================================== }
function TfrmSwitching.SelectedIndex: Integer;
begin
  Result := FSel;
  if (Result < 0) or (Result > High(FRows)) then
    Result := -1;
end;

{ ===========================================================================
  TfrmSwitching.IsKind  (function)
  Parameters:
    Index: Integer - a row of Rows (any number)
    const AKind: String - Coil, Pole or Contact
  Returns:
    Boolean - True when the row exists and is of that kind
  =========================================================================== }
function TfrmSwitching.IsKind(Index: Integer; const AKind: String): Boolean;
begin
  Result := (Index >= 0) and (Index <= High(FRows)) and (FRows[Index].Kind = AKind);
end;

{ ===========================================================================
  TfrmSwitching.NodeIndex / NodeOfRow  (functions)
  Parameters:
    Node: TTreeNode - a node of the tree; Index: Integer - a row of Rows (-1 = the part)
  Returns:
    the row a node shows (-1 for the part or no node); the node showing a row (nil when there is none)
  Notes:
    A node's Data is its row + 1; the part's node has none.
  =========================================================================== }
function TfrmSwitching.NodeIndex(Node: TTreeNode): Integer;
begin
  if Node = nil then
    Result := -1
  else
    Result := PtrInt(Node.Data) - 1;
end;

function TfrmSwitching.NodeOfRow(Index: Integer): TTreeNode;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to tvParts.Items.Count - 1 do
    if NodeIndex(tvParts.Items[i]) = Index then
    begin
      Result := tvParts.Items[i];
      Break;
    end;
end;

{ ===========================================================================
  TfrmSwitching.Fill  (procedure)
  Parameters:
    SelectID: Int64 - the object to choose afterwards (0 = the part)
  Notes:
    Reads the rows from the file again and shows them in the tree and the grid.
  =========================================================================== }
procedure TfrmSwitching.Fill(SelectID: Int64);
begin
  CommitPending;
  SetLength(FGridRows, 0);      { (the grid's rows belong to the rows read before: nothing of them is stored after this) }
  FRows := FLib.SwitchRows(FPartID);
  FillTree;
  SelectRow(RowIndexOf(SelectID));
end;

{ ===========================================================================
  TfrmSwitching.FillTree  (procedure)
  Notes:
    The part at the top; each row below its parent (a row whose parent is not a coil, pole or contact goes below the part). All open.
  =========================================================================== }
procedure TfrmSwitching.FillTree;
var
  i, Idx, P: Integer;
  Root: TTreeNode;
  Nodes: array of TTreeNode;
  ParentNode: TTreeNode;
begin
  FFilling := True;
  tvParts.Items.BeginUpdate;
  try
    tvParts.Items.Clear;
    Idx := FLib.PartIndexOfID(FPartID);
    if Idx >= 0 then
      Root := tvParts.Items.Add(nil, FLib.Parts[Idx].Name)
    else
      Root := tvParts.Items.Add(nil, '?');
    Root.Data := nil;
    SetLength(Nodes, Length(FRows));
    for i := 0 to High(FRows) do
    begin
      P := RowIndexOf(FRows[i].ParentID);
      ParentNode := Root;
      if (P >= 0) and (P < i) and (Nodes[P] <> nil) then
        ParentNode := Nodes[P];
      Nodes[i] := tvParts.Items.AddChild(ParentNode, FRows[i].Name);
      Nodes[i].Data := Pointer(PtrInt(i + 1));
    end;
    tvParts.FullExpand;
  finally
    tvParts.Items.EndUpdate;
    FFilling := False;
  end;
end;

{ ===========================================================================
  TfrmSwitching.SelectRow  (procedure)
  Parameters:
    Index: Integer - the row (0 based), -1 for the part
  Notes:
    Chooses the row's node in the tree; the grid shows it.
  =========================================================================== }
procedure TfrmSwitching.SelectRow(Index: Integer);
var
  N: TTreeNode;
begin
  if (Index < 0) or (Index > High(FRows)) then
    FSel := -1
  else
    FSel := Index;
  if FSel < 0 then
    N := tvParts.Items.GetFirstNode
  else
    N := NodeOfRow(FSel);
  FFilling := True;
  try
    if N <> nil then
    begin
      N.Selected := True;
      N.MakeVisible;
    end;
  finally
    FFilling := False;
  end;
  FillGrid;
  UpdateButtons;
end;

{ ===========================================================================
  TfrmSwitching.TreeChange  (procedure)
  Parameters:
    Sender: TObject; Node: TTreeNode - the node chosen
  Notes:
    OnChange of the tree: the grid shows what is chosen.
  =========================================================================== }
procedure TfrmSwitching.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if not FFilling then
  begin
    FSel := NodeIndex(Node);
    FillGrid;
    UpdateButtons;
  end;
end;

{ ===========================================================================
  TfrmSwitching.SecsText  (function)
  Parameters:
    Index: Integer - a row of Rows
  Returns:
    String - the seconds shown for it: '' without a delay
  =========================================================================== }
function TfrmSwitching.SecsText(Index: Integer): String;
begin
  Result := '';
  if (FRows[Index].Delay <> '') and (FRows[Index].Delay <> 'none') then
    Result := FloatToStr(FRows[Index].DelaySecs);
end;

{ ===========================================================================
  TfrmSwitching.ShowRowInGrid  (procedure)
  Parameters:
    GridRow: Integer - the grid row (from 1)
    Index: Integer - the row of Rows it shows
  Notes:
    A contact below a pole is shown indented when the pole is in the grid too.
  =========================================================================== }
procedure TfrmSwitching.ShowRowInGrid(GridRow, Index: Integer);
var
  Pre: String;
begin
  Pre := '';
  if (GridRow > 1) and (FRows[Index].ParentID <> 0) and (RowIndexOf(FRows[Index].ParentID) >= 0) then
    Pre := '    ';
  sgItems.Cells[SW_COL_NAME, GridRow] := Pre + FRows[Index].Name;
  sgItems.Cells[SW_COL_KIND, GridRow] := FRows[Index].Kind;
  sgItems.Cells[SW_COL_DESIGNATOR, GridRow] := FRows[Index].Designator;
  sgItems.Cells[SW_COL_FORM, GridRow] := FRows[Index].Form;
  sgItems.Cells[SW_COL_DELAY, GridRow] := FRows[Index].Delay;
  sgItems.Cells[SW_COL_SECONDS, GridRow] := SecsText(Index);
end;

{ ===========================================================================
  TfrmSwitching.FillGrid  (procedure)
  Notes:
    The part chosen: every row; a pole: the pole and the rows below it; a contact or the coil: that row. In the order of the tree.
  =========================================================================== }
procedure TfrmSwitching.FillGrid;
var
  i, n, Sel: Integer;
  Take: Boolean;
begin
  CommitPending;
  FFilling := True;
  try
    if sgItems.EditorMode then
      sgItems.EditorMode := False;
    Sel := SelectedIndex;
    SetLength(FGridRows, 0);
    { in the tree's order (a contact below its pole), not the file's: a contact added or moved later may be stored after other poles }
    for n := 0 to tvParts.Items.Count - 1 do
    begin
      i := NodeIndex(tvParts.Items[n]);
      if i < 0 then
        Take := False
      else if Sel < 0 then
        Take := True
      else
        Take := (i = Sel) or (FRows[i].ParentID = FRows[Sel].ID);
      if Take then
      begin
        SetLength(FGridRows, Length(FGridRows) + 1);
        FGridRows[High(FGridRows)] := i;
      end;
    end;
    sgItems.RowCount := Length(FGridRows) + 1;
    for i := 0 to High(FGridRows) do
      ShowRowInGrid(i + 1, FGridRows[i]);
    if sgItems.RowCount > 1 then
      sgItems.Row := 1;
  finally
    FFilling := False;
  end;
end;

{ ===========================================================================
  TfrmSwitching.GridRowOf  (function)
  Parameters:
    Index: Integer - a row of Rows
  Returns:
    Integer - the grid row (from 1) showing it, -1 when the grid does not show it
  =========================================================================== }
function TfrmSwitching.GridRowOf(Index: Integer): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FGridRows) do
    if FGridRows[i] = Index then
    begin
      Result := i + 1;
      Break;
    end;
end;

{ ===========================================================================
  TfrmSwitching.StoredText  (function)
  Parameters:
    GridRow, ACol: Integer - a cell of the grid
  Returns:
    String - what the file has for the cell (as the grid shows it), '' for a cell with no row
  =========================================================================== }
function TfrmSwitching.StoredText(GridRow, ACol: Integer): String;
var
  Index: Integer;
begin
  Result := '';
  if (GridRow >= 1) and (GridRow <= Length(FGridRows)) then
  begin
    Index := FGridRows[GridRow - 1];
    case ACol of
      SW_COL_DESIGNATOR: Result := FRows[Index].Designator;
      SW_COL_FORM: Result := FRows[Index].Form;
      SW_COL_DELAY: Result := FRows[Index].Delay;
      SW_COL_SECONDS: Result := SecsText(Index);
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.CommitPending  (procedure)
  Notes:
    Before the grid is filled again (another item chosen in the tree, a change): the cell being edited is ended, and any cell whose text differs from the file
    is stored, so a choice is never lost by going elsewhere.
  =========================================================================== }
procedure TfrmSwitching.CommitPending;
var
  r, c: Integer;
  V: String;
begin
  if (not FFilling) and (Length(FGridRows) > 0) then
  begin
    if sgItems.EditorMode and (sgItems.Editor is TCustomComboBox) then
      sgItems.Cells[sgItems.Col, sgItems.Row] := TCustomComboBox(sgItems.Editor).Text;
    if sgItems.EditorMode then
      sgItems.EditorMode := False;
    for r := 1 to Length(FGridRows) do
      for c := SW_COL_DESIGNATOR to SW_COL_SECONDS do
        if (r <= Length(FGridRows)) and CellEditable(r, c) then
        begin
          V := sgItems.Cells[c, r];
          if V <> StoredText(r, c) then
            if not EditCell(r, c, V) then
              Application.QueueAsyncCall(@ShowLastErrorAsync, 0);
        end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.CellEditable  (function)
  Parameters:
    GridRow, ACol: Integer - a cell of the grid
  Returns:
    Boolean - True for a contact's designator, form and delay, its seconds when it has a delay, and a pole's form
  =========================================================================== }
function TfrmSwitching.CellEditable(GridRow, ACol: Integer): Boolean;
var
  Index: Integer;
begin
  Result := False;
  if (GridRow >= 1) and (GridRow <= Length(FGridRows)) then
  begin
    Index := FGridRows[GridRow - 1];
    if FRows[Index].Kind = 'Contact' then
    begin
      if ACol in [SW_COL_DESIGNATOR, SW_COL_FORM, SW_COL_DELAY] then
        Result := True
      else if ACol = SW_COL_SECONDS then
        Result := (sgItems.Cells[SW_COL_DELAY, GridRow] <> '') and (sgItems.Cells[SW_COL_DELAY, GridRow] <> 'none');
    end
    else if FRows[Index].Kind = 'Pole' then
      Result := (ACol = SW_COL_FORM) and (FPoleForms.Count > 0);
  end;
end;

type
  { to reach the protected ItemWidth of a combo box (the cell's drop-down list) }
  TComboAccess = class(TCustomComboBox);

{ ===========================================================================
  ListWidth  (procedure)
  Parameters:
    Cb: TCustomComboBox - the drop-down list of a cell
    Grid: TCustomGrid - its grid: its canvas measures the values (the list may have no window yet, and its own canvas would need one)
    MinWidth: Integer - the column's width
  Notes:
    Opens the list as wide as its longest value (make-before ...) when that is wider than the column; the cell itself keeps the column's width.
  =========================================================================== }
procedure ListWidth(Cb: TCustomComboBox; Grid: TCustomGrid; MinWidth: Integer);
var
  i, W: Integer;
begin
  W := MinWidth;
  for i := 0 to Cb.Items.Count - 1 do
    W := Max(W, Grid.Canvas.TextWidth(Cb.Items[i]) + Grid.Scale96ToScreen(24));
  TComboAccess(Cb).ItemWidth := W;
end;

{ ===========================================================================
  TfrmSwitching.ItemsSelectEditor  (procedure)
  Parameters:
    Sender: TObject; aCol, aRow: Integer - the cell; var Editor: TWinControl - the editor the grid opens (nil = the cell cannot be edited)
  Notes:
    OnSelectEditor of the grid: a drop-down list for Form (a contact's forms or a pole's) and Delay, a text box for the designator and the seconds, none elsewhere.
  =========================================================================== }
procedure TfrmSwitching.ItemsSelectEditor(Sender: TObject; aCol, aRow: Integer; var Editor: TWinControl);
var
  Index: Integer;
begin
  if not CellEditable(aRow, aCol) then
    Editor := nil
  else if aCol in [SW_COL_FORM, SW_COL_DELAY] then
  begin
    Index := FGridRows[aRow - 1];
    Editor := sgItems.EditorByStyle(cbsPickList);
    if aCol = SW_COL_DELAY then
      TCustomComboBox(Editor).Items.Assign(FDelays)
    else if FRows[Index].Kind = 'Pole' then
      TCustomComboBox(Editor).Items.Assign(FPoleForms)
    else
      TCustomComboBox(Editor).Items.Assign(FForms);
    TCustomComboBox(Editor).Style := csDropDownList;
    ListWidth(TCustomComboBox(Editor), sgItems, sgItems.ColWidths[aCol]);
  end
  else
    Editor := sgItems.EditorByStyle(cbsAuto);
end;

{ ===========================================================================
  TfrmSwitching.ItemsPickListSelect  (procedure)
  Parameters:
    Sender: TObject - the grid
  Notes:
    OnPickListSelect: a form or a delay chosen from the cell's list is stored at once.
  =========================================================================== }
procedure TfrmSwitching.ItemsPickListSelect(Sender: TObject);
var
  V: String;
begin
  if (not FFilling) and (sgItems.Editor is TCustomComboBox) then
  begin
    V := TCustomComboBox(sgItems.Editor).Text;
    if V <> StoredText(sgItems.Row, sgItems.Col) then      { (not the cell: the grid may have put the choice there already) }
      if not EditCell(sgItems.Row, sgItems.Col, V) then
        Application.QueueAsyncCall(@ShowLastErrorAsync, 0);
  end;
end;

{ ===========================================================================
  TfrmSwitching.ItemsValidateEntry  (procedure)
  Parameters:
    Sender: TObject; aCol, aRow: Integer - the cell; const OldValue: String; var NewValue: String - what was typed (set back to OldValue when it is refused)
  Notes:
    OnValidateEntry: a designator or seconds typed are stored when the cell is left (Enter, Tab, a click elsewhere); a refused value is put back and the reason shown.
    The drop-down cells are stored when chosen (ItemsPickListSelect), and here too if that did not happen (a value that differs from the file's).
  =========================================================================== }
procedure TfrmSwitching.ItemsValidateEntry(Sender: TObject; aCol, aRow: Integer; const OldValue: String; var NewValue: String);
begin
  if (not FFilling) and CellEditable(aRow, aCol) and (NewValue <> StoredText(aRow, aCol)) then
    if not EditCell(aRow, aCol, NewValue) then
    begin
      NewValue := OldValue;
      Application.QueueAsyncCall(@ShowLastErrorAsync, 0);
    end;
end;

{ ===========================================================================
  TfrmSwitching.EditCell  (function)
  Parameters:
    GridRow, ACol: Integer - the cell
    const AValue: String - its new text
  Returns:
    Boolean - True when the file took it (the row is shown again from the file), False with LastError (the row shows what the file has)
  Notes:
    A contact is stored whole (designator, form, delay, seconds). A delay chosen with no seconds gets 1 second (a delay needs a time); none clears the seconds.
  =========================================================================== }
function TfrmSwitching.EditCell(GridRow, ACol: Integer; const AValue: String): Boolean;
var
  Index: Integer;
  Des, Fm, Dl, Sc: String;
  ID: Int64;
begin
  Result := False;
  FLastError := '';
  if CellEditable(GridRow, ACol) then
  begin
    Index := FGridRows[GridRow - 1];
    ID := FRows[Index].ID;
    if FRows[Index].Kind = 'Pole' then
      Result := DoSetPole(AValue)
    else
    begin
      { the other cells as the grid shows them (one of them may be chosen but not stored yet) }
      Des := sgItems.Cells[SW_COL_DESIGNATOR, GridRow];
      Fm := sgItems.Cells[SW_COL_FORM, GridRow];
      Dl := sgItems.Cells[SW_COL_DELAY, GridRow];
      Sc := sgItems.Cells[SW_COL_SECONDS, GridRow];
      case ACol of
        SW_COL_DESIGNATOR: Des := AValue;
        SW_COL_FORM: Fm := AValue;
        SW_COL_DELAY: Dl := AValue;
        SW_COL_SECONDS: Sc := AValue;
      end;
      if (Dl = '') or (Dl = 'none') then
        Sc := ''
      else if Trim(Sc) = '' then
        Sc := '1';
      Result := StoreContact(ID, Des, Fm, Dl, Sc);
    end;
    { the row again as the file has it (the other cells may have changed: the seconds of a delay) }
    Index := RowIndexOf(ID);
    if (Index >= 0) and (GridRow <= Length(FGridRows)) then
    begin
      FFilling := True;
      try
        ShowRowInGrid(GridRow, Index);
      finally
        FFilling := False;
      end;
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.NoteNoDelay  (function)
  Parameters:
    GridRow, ACol: Integer - the cell clicked or typed into
  Returns:
    Boolean - True when it is the Seconds cell of a contact whose delay is none: the note is shown below the cell (a notification like a tray icon's balloon,
    not a dialog: nothing has to be clicked) and hides itself after tmNote's interval
  =========================================================================== }
function TfrmSwitching.NoteNoDelay(GridRow, ACol: Integer): Boolean;
var
  R: TRect;
  P: TPoint;
  Dl: String;
begin
  Result := False;
  if (ACol = SW_COL_SECONDS) and (GridRow >= 1) and (GridRow <= Length(FGridRows)) and (FRows[FGridRows[GridRow - 1]].Kind = 'Contact') then
  begin
    Dl := sgItems.Cells[SW_COL_DELAY, GridRow];
    if (Dl = '') or (Dl = 'none') then
    begin
      pnNoDelay.vNotifierForm.Height := Scale96ToScreen(72);      { (the notifier is made 110 high, for a longer text) }
      R := sgItems.CellRect(ACol, GridRow);
      P := sgItems.ClientToScreen(Point(R.Left, R.Bottom + 2));
      pnNoDelay.ShowAtPos(P.X - pnNoDelay.vNotifierForm.Width + (R.Right - R.Left), P.Y);
      tmNote.Enabled := False;
      tmNote.Enabled := True;
      Result := True;
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.ItemsKeyPress / ItemsMouseDown  (procedures)
  Parameters:
    Sender: TObject; var Key: Char - a key typed in the grid; Button, Shift, X, Y - a click in the grid
  Notes:
    Typing into or clicking the Seconds cell of a contact without a delay shows the note (NoteNoDelay); the key is dropped.
  =========================================================================== }
procedure TfrmSwitching.ItemsKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key >= ' ') and not sgItems.EditorMode then
    if NoteNoDelay(sgItems.Row, sgItems.Col) then
      Key := #0;
end;

procedure TfrmSwitching.ItemsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  C, R: Integer;
begin
  if Button = mbLeft then
  begin
    sgItems.MouseToCell(X, Y, C, R);
    NoteNoDelay(R, C);
  end;
end;

{ ===========================================================================
  TfrmSwitching.NoteTimer  (procedure)
  Parameters:
    Sender: TObject - tmNote
  Notes:
    Hides the note again.
  =========================================================================== }
procedure TfrmSwitching.NoteTimer(Sender: TObject);
begin
  tmNote.Enabled := False;
  pnNoDelay.Hide;
end;

{ ===========================================================================
  TfrmSwitching.UpdateButtons  (procedure)
  Notes:
    Add is Add Pole when the part or the coil is chosen, Add Contact when a pole or a contact is (the contact goes in that pole). Delete is for a pole or a contact.
  =========================================================================== }
procedure TfrmSwitching.UpdateButtons;
var
  I: Integer;
begin
  I := SelectedIndex;
  if IsKind(I, 'Pole') or IsKind(I, 'Contact') then
    btnAdd.Caption := rsSwAddContact
  else
    btnAdd.Caption := rsSwAddPole;
  btnAdd.Enabled := FLib <> nil;
  btnDelete.Enabled := IsKind(I, 'Pole') or IsKind(I, 'Contact');
end;

{ ===========================================================================
  TfrmSwitching.TreePopup  (procedure)
  Parameters:
    Sender: TObject - the tree's menu
  Notes:
    OnPopup: Add Contact for a pole or a contact, Delete and the moves for a pole or a contact.
  =========================================================================== }
procedure TfrmSwitching.TreePopup(Sender: TObject);
var
  I: Integer;
  Movable: Boolean;
begin
  I := SelectedIndex;
  Movable := IsKind(I, 'Pole') or IsKind(I, 'Contact');
  miAddPole.Enabled := FLib <> nil;
  miAddContact.Enabled := Movable;
  miDelete.Enabled := Movable;
  miMoveUp.Enabled := Movable;
  miMoveDown.Enabled := Movable;
end;

{ the base form shows OK and Cancel when it is activated: only Close is wanted here (the changes are in the file already), and Esc closes too }
procedure TfrmSwitching.SwitchActivate(Sender: TObject);
begin
  SetButtons([fcbOk]);
end;

{ ===========================================================================
  TfrmSwitching.KeyDown  (procedure)
  Parameters:
    var Key: Word; Shift: TShiftState - the key
  Notes:
    Esc closes the dialog, unless a cell of the grid is being edited (then Esc only ends that).
  =========================================================================== }
procedure TfrmSwitching.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) and not sgItems.EditorMode then
  begin
    Key := 0;
    ModalResult := mrOK;
  end
  else
    inherited KeyDown(Key, Shift);
end;

{ ===========================================================================
  TfrmSwitching.TreeKeyDown  (procedure)
  Parameters:
    Sender: TObject; var Key: Word; Shift: TShiftState - the key pressed in the tree
  Notes:
    Ctrl+Up / Ctrl+Down move the pole or contact chosen, Delete deletes it (asking first), Insert adds as the Add button does.
  =========================================================================== }
procedure TfrmSwitching.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_UP) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    MoveUpClick(Sender);
  end
  else if (Key = VK_DOWN) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    MoveDownClick(Sender);
  end
  else if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    DeleteClick(Sender);
  end
  else if (Key = VK_INSERT) and (Shift = []) then
  begin
    Key := 0;
    AddClick(Sender);
  end;
end;

{ ===========================================================================
  TfrmSwitching.SecsOf  (function)
  Parameters:
    const S: String - seconds typed
    out V: Double - the number
  Returns:
    Boolean - True when S is empty (0) or a number; False with LastError set
  =========================================================================== }
function TfrmSwitching.SecsOf(const S: String; out V: Double): Boolean;
var
  FS: TFormatSettings;
begin
  V := 0;
  Result := True;
  if Trim(S) <> '' then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    if not TryStrToFloat(StringReplace(Trim(S), ',', '.', []), V, FS) then
    begin
      FLastError := Format(rsIsNotANumber, [Trim(S)]);
      Result := False;
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.Changed  (procedure)
  Parameters:
    SelectID: Int64 - the object to choose afterwards (0 = the part)
  Notes:
    After a change the file took: the tree and grid read again, the editor told.
  =========================================================================== }
procedure TfrmSwitching.Changed(SelectID: Int64);
begin
  Fill(SelectID);
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

{ ===========================================================================
  TfrmSwitching.DoAddPole / DoAddContact  (functions)
  Parameters:
    const AForm, ADelay, ASecs: String - the form, delay and seconds of the contact added (the buttons use the first form, NO, and no delay)
  Returns:
    Boolean - True when the library took it (the new contact is chosen), False with LastError when it refused
  Notes:
    Add Contact puts the contact in the pole chosen, or in the pole of the contact chosen.
  =========================================================================== }
function TfrmSwitching.DoAddPole(const AForm, ADelay, ASecs: String): Boolean;
var
  V: Double;
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  if SecsOf(ASecs, V) then
  begin
    try
      Id := FLib.AddSwitchPole(FPartID, AForm, ADelay, V);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
    if Result then
      Changed(Id);
  end;
end;

function TfrmSwitching.DoAddContact(const AForm, ADelay, ASecs: String): Boolean;
var
  V: Double;
  Id, Pole: Int64;
  I: Integer;
begin
  Result := False;
  FLastError := '';
  I := SelectedIndex;
  if (IsKind(I, 'Pole') or IsKind(I, 'Contact')) and SecsOf(ASecs, V) then
  begin
    if FRows[I].Kind = 'Pole' then
      Pole := FRows[I].ID
    else
      Pole := FRows[I].ParentID;
    try
      Id := FLib.AddSwitchContact(FPartID, Pole, AForm, ADelay, V);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
    if Result then
      Changed(Id);
  end;
end;

{ ===========================================================================
  TfrmSwitching.StoreContact  (function)
  Parameters:
    ID: Int64 - a contact
    const ADesignator, AForm, ADelay, ASecs: String - its new values (ASecs as typed)
  Returns:
    Boolean - True when the file took them (Rows read again, the editor told), False with LastError (nothing changed)
  =========================================================================== }
function TfrmSwitching.StoreContact(ID: Int64; const ADesignator, AForm, ADelay, ASecs: String): Boolean;
var
  V: Double;
begin
  Result := False;
  if SecsOf(ASecs, V) then
  begin
    try
      FLib.SetSwitchContact(ID, ADesignator, AForm, ADelay, V);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
    if Result then
    begin
      FRows := FLib.SwitchRows(FPartID);
      if Assigned(FOnChanged) then
        FOnChanged(Self);
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.DoSetContact / DoSetPole  (functions)
  Parameters:
    const ADesignator, AForm, ADelay, ASecs: String - the contact's new values; AForm (DoSetPole): standard or virtual
  Returns:
    Boolean - True when the file took them, False with LastError (nothing changed)
  Notes:
    For the contact or pole chosen in the tree.
  =========================================================================== }
function TfrmSwitching.DoSetContact(const ADesignator, AForm, ADelay, ASecs: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  FLastError := '';
  I := SelectedIndex;
  if IsKind(I, 'Contact') then
    Result := StoreContact(FRows[I].ID, ADesignator, AForm, ADelay, ASecs);
end;

function TfrmSwitching.DoSetPole(const AForm: String): Boolean;
var
  I: Integer;
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  I := SelectedIndex;
  if IsKind(I, 'Pole') then
    Id := FRows[I].ID
  else if (sgItems.Row >= 1) and (sgItems.Row <= Length(FGridRows)) and IsKind(FGridRows[sgItems.Row - 1], 'Pole') then
    Id := FRows[FGridRows[sgItems.Row - 1]].ID
  else
    Id := 0;
  if Id <> 0 then
  begin
    try
      FLib.SetPoleForm(Id, AForm);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
    if Result then
    begin
      FRows := FLib.SwitchRows(FPartID);
      if Assigned(FOnChanged) then
        FOnChanged(Self);
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.DoDelete  (function)
  Returns:
    Boolean - True when the pole (with its contacts) or contact chosen was deleted; False with LastError (refused while a symbol shows it)
  =========================================================================== }
function TfrmSwitching.DoDelete: Boolean;
var
  I: Integer;
  After: Int64;
begin
  Result := False;
  FLastError := '';
  I := SelectedIndex;
  if IsKind(I, 'Pole') or IsKind(I, 'Contact') then
  begin
    After := FRows[I].ParentID;      { (the pole of a deleted contact is chosen afterwards; the part when a pole goes) }
    try
      FLib.DeleteObject(FRows[I].ID);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
    if Result then
      Changed(After);
  end;
end;

{ ===========================================================================
  TfrmSwitching.DropPlan  (function)
  Parameters:
    Src, Tgt: Integer - the row dragged and the row it is dropped on (-1 = the part)
    out NewParent, Before: Int64 - where it goes (as MoveSwitchObject takes them)
  Returns:
    Boolean - True when it can go there: a contact onto a pole (at its end) or onto another contact (in front of it, in its pole); a pole onto another pole (in front of
    it), onto a contact of another pole (in front of that pole) or onto the part (after the last pole)
  =========================================================================== }
function TfrmSwitching.DropPlan(Src, Tgt: Integer; out NewParent, Before: Int64): Boolean;
var
  P: Integer;
begin
  Result := False;
  NewParent := 0;
  Before := 0;
  if IsKind(Src, 'Contact') and (Tgt <> Src) then
  begin
    if IsKind(Tgt, 'Pole') then
    begin
      NewParent := FRows[Tgt].ID;
      Result := True;
    end
    else if IsKind(Tgt, 'Contact') then
    begin
      NewParent := FRows[Tgt].ParentID;
      Before := FRows[Tgt].ID;
      Result := True;
    end;
  end
  else if IsKind(Src, 'Pole') and (Tgt <> Src) then
  begin
    if Tgt < 0 then
      Result := True
    else if IsKind(Tgt, 'Pole') then
    begin
      Before := FRows[Tgt].ID;
      Result := True;
    end
    else if IsKind(Tgt, 'Contact') then
    begin
      P := RowIndexOf(FRows[Tgt].ParentID);
      if IsKind(P, 'Pole') and (P <> Src) then
      begin
        Before := FRows[P].ID;
        Result := True;
      end;
    end;
  end;
end;

{ ===========================================================================
  TfrmSwitching.MoveTo  (function)
  Parameters:
    ID, NewParent, Before: Int64 - as MoveSwitchObject
  Returns:
    Boolean - True when the file took it (the object stays chosen); False with LastError
  =========================================================================== }
function TfrmSwitching.MoveTo(ID, NewParent, Before: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.MoveSwitchObject(ID, NewParent, Before);
    Result := True;
  except
    on E: EPartsError do
      FLastError := E.Message;
  end;
  if Result then
    Changed(ID);
end;

{ ===========================================================================
  TfrmSwitching.DoDrop  (function)
  Parameters:
    Src, Tgt: Integer - the row dragged and the row it is dropped on (-1 = the part)
  Returns:
    Boolean - True when it was moved; False with LastError (rsSwCannotMoveThere when it cannot go there)
  =========================================================================== }
function TfrmSwitching.DoDrop(Src, Tgt: Integer): Boolean;
var
  NewParent, Before: Int64;
begin
  if DropPlan(Src, Tgt, NewParent, Before) then
    Result := MoveTo(FRows[Src].ID, NewParent, Before)
  else
  begin
    Result := False;
    FLastError := rsSwCannotMoveThere;
  end;
end;

{ ===========================================================================
  TfrmSwitching.SiblingContacts / Poles / PlaceOf  (functions)
  Parameters:
    ParentID: Int64 - a pole (0 = the part); const A: TInt64Array; ID: Int64
  Returns:
    the contacts in the pole, in order; the poles of the part, in order; where ID is in A (-1 when not)
  =========================================================================== }
function TfrmSwitching.SiblingContacts(ParentID: Int64): TInt64Array;
var
  i: Integer;
begin
  SetLength(Result, 0);
  for i := 0 to High(FRows) do
    if (FRows[i].Kind = 'Contact') and (FRows[i].ParentID = ParentID) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FRows[i].ID;
    end;
end;

function TfrmSwitching.Poles: TInt64Array;
var
  i: Integer;
begin
  SetLength(Result, 0);
  for i := 0 to High(FRows) do
    if FRows[i].Kind = 'Pole' then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FRows[i].ID;
    end;
end;

function TfrmSwitching.PlaceOf(const A: TInt64Array; ID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(A) do
    if A[i] = ID then
    begin
      Result := i;
      Break;
    end;
end;

{ ===========================================================================
  TfrmSwitching.DoMoveUp / DoMoveDown  (functions)
  Returns:
    Boolean - True when the pole or contact chosen moved; False when it is at the end already (or the file refused, LastError)
  Notes:
    A contact moves past the contact before / after it in its pole; the first contact of a pole moving up goes to the end of the pole before, the last moving down to the
    start of the pole after. A pole moves past the pole before / after it.
  =========================================================================== }
function TfrmSwitching.DoMoveUp: Boolean;
var
  I, k: Integer;
  Sib, Pl: TInt64Array;
begin
  Result := False;
  FLastError := '';
  I := SelectedIndex;
  Pl := Poles;
  if IsKind(I, 'Contact') then
  begin
    Sib := SiblingContacts(FRows[I].ParentID);
    k := PlaceOf(Sib, FRows[I].ID);
    if k > 0 then
      Result := MoveTo(FRows[I].ID, FRows[I].ParentID, Sib[k - 1])
    else
    begin
      k := PlaceOf(Pl, FRows[I].ParentID);
      if k > 0 then
        Result := MoveTo(FRows[I].ID, Pl[k - 1], 0);
    end;
  end
  else if IsKind(I, 'Pole') then
  begin
    k := PlaceOf(Pl, FRows[I].ID);
    if k > 0 then
      Result := MoveTo(FRows[I].ID, 0, Pl[k - 1]);
  end;
end;

function TfrmSwitching.DoMoveDown: Boolean;
var
  I, k: Integer;
  Sib, Pl, NextSib: TInt64Array;
begin
  Result := False;
  FLastError := '';
  I := SelectedIndex;
  Pl := Poles;
  if IsKind(I, 'Contact') then
  begin
    Sib := SiblingContacts(FRows[I].ParentID);
    k := PlaceOf(Sib, FRows[I].ID);
    if (k >= 0) and (k < High(Sib) - 1) then
      Result := MoveTo(FRows[I].ID, FRows[I].ParentID, Sib[k + 2])
    else if (k >= 0) and (k = High(Sib) - 1) then
      Result := MoveTo(FRows[I].ID, FRows[I].ParentID, 0)
    else
    begin
      k := PlaceOf(Pl, FRows[I].ParentID);
      if (k >= 0) and (k < High(Pl)) then
      begin
        NextSib := SiblingContacts(Pl[k + 1]);
        if Length(NextSib) > 0 then
          Result := MoveTo(FRows[I].ID, Pl[k + 1], NextSib[0])
        else
          Result := MoveTo(FRows[I].ID, Pl[k + 1], 0);
      end;
    end;
  end
  else if IsKind(I, 'Pole') then
  begin
    k := PlaceOf(Pl, FRows[I].ID);
    if (k >= 0) and (k < High(Pl) - 1) then
      Result := MoveTo(FRows[I].ID, 0, Pl[k + 2])
    else if (k >= 0) and (k = High(Pl) - 1) then
      Result := MoveTo(FRows[I].ID, 0, 0);
  end;
end;

{ ===========================================================================
  TfrmSwitching.TreeDragOver / TreeDragDrop  (procedures)
  Parameters:
    Sender, Source: TObject; X, Y: Integer - where the mouse is; State: TDragState; var Accept: Boolean
  Notes:
    A pole or contact dragged in the tree is accepted where DropPlan says it can go, and moved there when dropped.
  =========================================================================== }
procedure TfrmSwitching.TreeDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
var
  NewParent, Before: Int64;
begin
  Accept := (Source = tvParts) and DropPlan(FDragRow, NodeIndex(tvParts.GetNodeAt(X, Y)), NewParent, Before);
end;

procedure TfrmSwitching.TreeDragDrop(Sender, Source: TObject; X, Y: Integer);
var
  Tgt: TTreeNode;
begin
  Tgt := tvParts.GetNodeAt(X, Y);
  if (Source = tvParts) and (Tgt <> nil) then
    if not DoDrop(FDragRow, NodeIndex(Tgt)) then
      ShowLastError;
end;

{ ===========================================================================
  TfrmSwitching.TreeMouseDown  (procedure)
  Parameters:
    Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer - where the button went down
  Notes:
    Keeps the row under the mouse: a drag that starts here carries it (the tree may not have chosen it yet when the drag starts).
  =========================================================================== }
procedure TfrmSwitching.TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDragRow := NodeIndex(tvParts.GetNodeAt(X, Y));
end;

{ ===========================================================================
  TfrmSwitching.ShowLastError / ShowLastErrorAsync  (procedures)
  Parameters:
    Data: PtrInt - not used
  Notes:
    The reason a change was refused, in a message box (the async one after the grid has finished with its editor).
  =========================================================================== }
procedure TfrmSwitching.ShowLastError;
begin
  if FLastError <> '' then
    MessageDlg(Caption, FLastError, mtError, [mbOK], 0);
end;

procedure TfrmSwitching.ShowLastErrorAsync(Data: PtrInt);
begin
  ShowLastError;
end;

{ ===========================================================================
  The buttons and the tree's menu
  Notes:
    Add: Add Pole or Add Contact (UpdateButtons says which); a new pole or contact starts as NO without a delay, and is chosen so it can be edited in the grid.
    Delete asks first.
  =========================================================================== }
procedure TfrmSwitching.AddClick(Sender: TObject);
var
  I: Integer;
begin
  I := SelectedIndex;
  if IsKind(I, 'Pole') or IsKind(I, 'Contact') then
    AddContactClick(Sender)
  else
    AddPoleClick(Sender);
end;

procedure TfrmSwitching.AddPoleClick(Sender: TObject);
var
  Fm: String;
begin
  Fm := '';
  if FForms.Count > 0 then
    Fm := FForms[0];
  if not DoAddPole(Fm, 'none', '') then
    ShowLastError;
end;

procedure TfrmSwitching.AddContactClick(Sender: TObject);
var
  Fm: String;
begin
  Fm := '';
  if FForms.Count > 0 then
    Fm := FForms[0];
  if not DoAddContact(Fm, 'none', '') then
    ShowLastError;
end;

procedure TfrmSwitching.DeleteClick(Sender: TObject);
var
  I: Integer;
begin
  I := SelectedIndex;
  if IsKind(I, 'Pole') or IsKind(I, 'Contact') then
    if MessageDlg(rsDeleteObject, Format(rsDeleteTheObject, [FRows[I].Name]), mtConfirmation, [mbYes, mbNo], 0) = mrYes then
      if not DoDelete then
        ShowLastError;
end;

procedure TfrmSwitching.MoveUpClick(Sender: TObject);
begin
  if not DoMoveUp then
    ShowLastError;
end;

procedure TfrmSwitching.MoveDownClick(Sender: TObject);
begin
  if not DoMoveDown then
    ShowLastError;
end;

end.
