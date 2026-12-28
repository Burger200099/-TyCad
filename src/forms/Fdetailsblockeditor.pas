// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Details Block Layout editor: the layout of a sheet's title block (UBlockLayout) as a hierarchy of rectangles, shown as a tree on the left (as the Lazarus object inspector shows components), as the
  rectangles themselves on the page in the middle, and the properties of the selected item on the right. Rectangles are added, removed, moved (by dragging them) and sized (by dragging their handles); text
  can have a font of its own; fixed labels and pictures are items like the others. Dragging an item in the tree to another item puts it in that group.

  The form edits a copy of the layout; OK keeps it (Layout), Cancel leaves the sheet as it was.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fdetailsblockeditor;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, ComCtrls, Math, Types,
  Buttons, FDlgBase, FSharedCtls, UBlockLayout, UBlockImage, UCustomFields, UTitleBlock, LCLType;

type
  TDragMode = (dmNone, dmMove, dmSize);

  { TfrmDetailsBlockEditor }

  TfrmDetailsBlockEditor = class(TfrmDialogBase)
    btnAddField: TBitBtn;
    btnAddFrame: TBitBtn;
    btnAddGroup: TButton;
    btnAddImage: TBitBtn;
    btnAddLabel: TBitBtn;
    btnAddMemo: TBitBtn;
    btnAddTable: TBitBtn;
    btnDelete: TButton;
    btnDown: TButton;
    btnFont: TButton;
    btnFontDefault: TButton;
    btnPicture: TButton;
    btnUp: TButton;
    cbSource: TComboBox;
    cbStart: TComboBox;
    chCentre: TCheckBox;
    btnRotCW: TSpeedButton;
    btnRotCCW: TSpeedButton;
    lblTurn: TLabel;
    chZoom: TCheckBox;
    edBottom: TEdit;
    edLeft: TEdit;
    edName: TEdit;
    edRight: TEdit;
    edShares: TEdit;
    edText: TEdit;
    edTop: TEdit;
    lblBottom: TLabel;
    lblFont: TLabel;
    lblHelp: TLabel;
    lblKind: TLabel;
    lblKindValue: TLabel;
    lblLeft: TLabel;
    lblName: TLabel;
    lblRight: TLabel;
    lblShares: TLabel;
    lblSource: TLabel;
    lblStart: TLabel;
    lblText: TLabel;
    lblTop: TLabel;
    pbPage: TPaintBox;
    pnlProps: TPanel;
    pnlTools: TPanel;
    splLeft: TSplitter;
    splRight: TSplitter;
    tvNodes: TTreeView;
    procedure AddClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure DownClick(Sender: TObject);
    procedure FontClick(Sender: TObject);
    procedure FontDefaultClick(Sender: TObject);
    procedure NodesDragDrop(Sender, Source: TObject; X, Y: Integer);
    procedure NodesDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
    procedure NodesSelectionChanged(Sender: TObject);
    procedure PageMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure PageMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure PageMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure PageMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure PagePaint(Sender: TObject);
    procedure PictureClick(Sender: TObject);
    procedure PropEditingDone(Sender: TObject);
    procedure RotateClick(Sender: TObject);
    procedure StartSelect(Sender: TObject);
    procedure UpClick(Sender: TObject);
    procedure ZoomChange(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  private
    FLayout: TBlockLayout;
    FCustom: TCustomFields;         // the sheet's custom fields (what the items can show besides the standard values)
    FSel: TBlockNode;
    FPageW, FPageH: Integer;
    FHasRulers: Boolean;
    FBusy: Boolean;
    FScale, FOX, FOY: Double;        // page units to pixels: px = FOX + u * FScale
    FZoom: Double;                   // 1 = the view that fits the page (or the layout); the wheel changes it, the middle button puts it back
    FPanX, FPanY: Double;            // the view moved by the right-button drag, pixels
    FPanning: Boolean;
    FPanFromX, FPanFromY: Integer;
    FPanStartX, FPanStartY: Double;
    FDrag: TDragMode;
    FHandle: Integer;                // 0..7 while sizing (corners and sides)
    FMoved: Boolean;                 // the mouse moved an item since the button went down
    FPendingSel: TBlockNode;         // item to select if the button comes up without a move (a press inside the selected group)
    FDownX, FDownY: Double;          // where the drag began, page units
    FStartRect: array[0..3] of Double;
    FCounter: Integer;
    procedure SetLayout(AValue: TBlockLayout);
    procedure UpdateView;
    procedure RebuildTree;
    procedure AddTreeNodes(ParentNode: TTreeNode; N: TBlockNode);
    function TreeNodeOf(N: TBlockNode): TTreeNode;
    procedure Select(N: TBlockNode);
    procedure LoadProps;
    procedure Changed;
    function KindText(K: TBlockKind): String;
    function PxX(U: Double): Integer;
    function PxY(U: Double): Integer;
    function UnitX(P: Integer): Double;
    function UnitY(P: Integer): Double;
    function HandleAt(X, Y: Integer): Integer;
    procedure HandleRect(Index: Integer; out R: TRect);
    procedure PaintNode(N: TBlockNode);
    function SnapShift(Horizontal: Boolean; const Edges: array of Double): Double;
    procedure ResetView;
    function GroupAt(N: TBlockNode; X, Y: Double): TBlockNode;
    function NewNode(K: TBlockKind): TBlockNode;
    function ParentForNew: TBlockNode;
    procedure FillSources(N: TBlockNode);
    function ParseUnits(const S: String; out V: Double): Boolean;
  public
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
    { ALayout: the layout to edit (a copy is taken); APageWidth, APageHeight: the page, in page units }
    procedure Setup(ALayout: TBlockLayout; APageWidth, APageHeight: Integer; AHasRulers: Boolean; AStyleIndex: Integer; ACustom: TCustomFields = nil);
    { the layout as edited (owned by the form) }
    property Layout: TBlockLayout read FLayout;
    { for scripts: select an item by name (False when there is none), put the selected item into the group / after the item of the name (as a drag in the tree), the tree as lines of text }
    function SelectByName(const AName: String): Boolean;
    function MoveSelectedTo(const AName: String): Boolean;
    function Dump: String;
    { for scripts: where a page point is in the paint box now, and the view: Zoom (1 = fitted), pixels per page unit }
    function ScreenPoint(UX, UY: Double): TPoint;
    function ViewInfo: String;
    property Selected: TBlockNode read FSel;
    { for scripts: a key pressed in the form (VK_DELETE does what the Delete button does) }
    procedure PressKey(Key: Word);
  end;

implementation

uses UStrings;

{$R *.lfm}

const
  HANDLE_PX = 6;
  DEFAULT_TEXT_UNITS = 13;       // the height of the sheet's text font, about, for the preview

{ ===========================================================================
  TfrmDetailsBlockEditor.Create  (constructor)
  Parameters:
    TheOwner: TComponent - the owner of the form
  Notes:
    Makes the empty layout and the copy of the custom fields; the view starts at 100 percent.
  =========================================================================== }
constructor TfrmDetailsBlockEditor.Create(TheOwner: TComponent);
begin
  inherited Create(TheOwner);
  FLayout := TBlockLayout.Create;
  FCustom := TCustomFields.Create;
  FHandle := -1;
  FZoom := 1;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.Destroy  (destructor)
  Notes:
    Frees the layout and the custom fields the form owns.
  =========================================================================== }
destructor TfrmDetailsBlockEditor.Destroy;
begin
  FCustom.Free;
  FLayout.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.SetLayout  (procedure)
  Parameters:
    AValue: TBlockLayout - the layout to take over (this form owns it)
  Notes:
    Takes over a layout (the one held before is freed).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.SetLayout(AValue: TBlockLayout);
begin
  FLayout.Free;
  FLayout := AValue;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.Setup  (procedure)
  Parameters:
    ALayout: TBlockLayout - the layout to edit (a copy is made)
    APageWidth: Integer - width of the page in page units
    APageHeight: Integer - height of the page in page units
    AHasRulers: Boolean - True when the sheet has rulers (the block sits further in)
    AStyleIndex: Integer - the block style the sheet has now
    ACustom: TCustomFields - the sheet's custom fields (a copy is made; nil for none)
  Notes:
    Gives the editor a copy of the layout to edit, the page it is for and the custom fields a Value of box can offer; the root is selected and the whole layout is shown.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.Setup(ALayout: TBlockLayout; APageWidth, APageHeight: Integer; AHasRulers: Boolean; AStyleIndex: Integer; ACustom: TCustomFields);
var
  i: Integer;
begin
  SetLayout(ALayout.Clone);
  FCustom.Assign(ACustom);
  FPageW := APageWidth;
  FPageH := APageHeight;
  FHasRulers := AHasRulers;
  cbStart.ItemIndex := -1;
  FSel := FLayout.Root;
  RebuildTree;
  Select(FSel);
  UpdateView;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.KindText  (function)
  Parameters:
    K: TBlockKind - the kind of item
  Returns:
    String - the name of the kind
  Notes:
    The name of a kind of item as the form shows it (translated).
  =========================================================================== }
function TfrmDetailsBlockEditor.KindText(K: TBlockKind): String;
begin
  case K of
    bkGroup: Result := rsBlkGroup;
    bkFrame: Result := rsBlkFrame;
    bkLabel: Result := rsBlkLabel;
    bkField: Result := rsBlkField;
    bkMemo: Result := rsBlkMemo;
    bkTable: Result := rsBlkTable;
    bkImage: Result := rsBlkImage;
  else
    Result := '';
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.KeyDown  (procedure)
  Notes:
    The Delete key removes the selected item, as the Delete button does, unless it is being used to edit a text (a box has the focus).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) and not (ActiveControl is TCustomEdit) and not (ActiveControl is TCustomComboBox) then
  begin
    if btnDelete.Enabled then
      btnDelete.Click;
    Key := 0;
    Exit;
  end;
  inherited KeyDown(Key, Shift);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PressKey  (procedure)
  Parameters:
    Key: Word - the key (in/out for KeyDown)
  Notes:
    Sends a key to the form the way the keyboard would (used by the self-test script).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PressKey(Key: Word);
begin
  KeyDown(Key, []);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.SelectByName  (function)
  Parameters:
    AName: String - the name of the item
  Returns:
    Boolean - True when an item of that name was found and selected
  Notes:
    Selects the item with that name; False when there is none.
  =========================================================================== }
function TfrmDetailsBlockEditor.SelectByName(const AName: String): Boolean;
  function Find(N: TBlockNode): TBlockNode;
  var
    i: Integer;
  begin
    if SameText(N.Name, AName) then
      Exit(N);
    for i := 0 to N.Count - 1 do
    begin
      Result := Find(N[i]);
      if Result <> nil then
        Exit;
    end;
    Result := nil;
  end;
var
  N: TBlockNode;
begin
  N := Find(FLayout.Root);
  Result := N <> nil;
  if Result then
    Select(N);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.MoveSelectedTo  (function)
  Parameters:
    AName: String - the name of the item
  Returns:
    Boolean - True when the item was moved
  Notes:
    Puts the selected item into the group of that name, or after the item of that name when it is not a group (the tree drag and drop does the same); False when it cannot be done.
  =========================================================================== }
function TfrmDetailsBlockEditor.MoveSelectedTo(const AName: String): Boolean;
var
  Moving, Target: TBlockNode;
begin
  Result := False;
  Moving := FSel;
  if (Moving = nil) or (Moving = FLayout.Root) or not SelectByName(AName) then
    Exit;
  Target := FSel;
  FSel := Moving;
  if (Target = Moving) or Moving.IsAncestorOf(Target) then
    Exit;
  Moving.Parent.Extract(Moving);
  if Target.Kind = bkGroup then
    Target.Add(Moving)
  else
    Target.Parent.Insert(Target.Parent.IndexOf(Target) + 1, Moving);
  RebuildTree;
  Select(Moving);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.ScreenPoint  (function)
  Parameters:
    UX: Double - x in page units
    UY: Double - y in page units
  Returns:
    TPoint - the pixel
  Notes:
    The pixel in the page picture of a point of the layout (the self-test script uses it to drive the mouse).
  =========================================================================== }
function TfrmDetailsBlockEditor.ScreenPoint(UX, UY: Double): TPoint;
begin
  UpdateView;
  Result := Point(PxX(UX), PxY(UY));
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.ViewInfo  (function)
  Returns:
    String - the zoom and shift as text
  Notes:
    The zoom and shift of the view as text (for the self-test script).
  =========================================================================== }
function TfrmDetailsBlockEditor.ViewInfo: String;
begin
  UpdateView;
  Result := Format('zoom=%.4f pan=%.2f,%.2f scale=%.4f', [FZoom, FPanX, FPanY, FScale], DefaultFormatSettings);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.Dump  (function)
  Returns:
    String - the layout as text
  Notes:
    The layout as text, one item a line, indented by group (for the self-test script).
  =========================================================================== }
function TfrmDetailsBlockEditor.Dump: String;
  procedure Walk(N: TBlockNode; Depth: Integer);
  var
    i: Integer;
  begin
    Result := Result + StringOfChar(' ', Depth * 2) + Format('%s:%s:%g,%g,%g,%g', [N.Name, BLOCK_KIND_NAMES[N.Kind], N.Left, N.Top, N.Right, N.Bottom]);
    if N.FontName <> '' then
      Result := Result + Format(':font=%s/%d', [N.FontName, N.FontPoints]);
    Result := Result + '|';
    for i := 0 to N.Count - 1 do
      Walk(N[i], Depth + 1);
  end;
begin
  Result := '';
  Walk(FLayout.Root, 0);
end;

{ ---- the tree ---- }

{ ===========================================================================
  TfrmDetailsBlockEditor.AddTreeNodes  (procedure)
  Parameters:
    ParentNode: TTreeNode - the tree node the items go under
    N: TBlockNode - the item
  Notes:
    Adds the tree node of an item and, below it, those of everything it holds.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.AddTreeNodes(ParentNode: TTreeNode; N: TBlockNode);
var
  T: TTreeNode;
  i: Integer;
begin
  T := tvNodes.Items.AddChildObject(ParentNode, N.Name + '  (' + KindText(N.Kind) + ')', N);
  for i := 0 to N.Count - 1 do
    AddTreeNodes(T, N[i]);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.RebuildTree  (procedure)
  Notes:
    Fills the tree again from the layout and selects the item that was selected.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.RebuildTree;
var
  Keep: TBlockNode;
  T: TTreeNode;
begin
  Keep := FSel;
  FBusy := True;
  tvNodes.BeginUpdate;
  try
    tvNodes.Items.Clear;
    AddTreeNodes(nil, FLayout.Root);
    tvNodes.FullExpand;
    T := TreeNodeOf(Keep);
    if T <> nil then
      tvNodes.Selected := T;
  finally
    tvNodes.EndUpdate;
    FBusy := False;
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.TreeNodeOf  (function)
  Parameters:
    N: TBlockNode - the item
  Returns:
    TTreeNode - the tree node, nil when there is none
  Notes:
    The tree node that stands for an item; nil when there is none.
  =========================================================================== }
function TfrmDetailsBlockEditor.TreeNodeOf(N: TBlockNode): TTreeNode;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to tvNodes.Items.Count - 1 do
    if tvNodes.Items[i].Data = Pointer(N) then
      Exit(tvNodes.Items[i]);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.Select  (procedure)
  Parameters:
    N: TBlockNode - the item
  Notes:
    Makes an item the selected one: the tree, the property boxes and the picture follow.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.Select(N: TBlockNode);
var
  T: TTreeNode;
begin
  FSel := N;
  FBusy := True;
  try
    T := TreeNodeOf(N);
    if T <> nil then
      tvNodes.Selected := T;
  finally
    FBusy := False;
  end;
  LoadProps;
  pbPage.Invalidate;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.NodesSelectionChanged  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    The tree selection changed: the item chosen there is selected.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.NodesSelectionChanged(Sender: TObject);
begin
  if FBusy then
    Exit;
  if (tvNodes.Selected <> nil) and (tvNodes.Selected.Data <> nil) then
    Select(TBlockNode(tvNodes.Selected.Data));
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.NodesDragOver  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
    Source: TObject - the dragged control
    X: Integer - x of the mouse (pixels), or of the point (page units) where noted
    Y: Integer - y of the mouse (pixels), or of the point (page units) where noted
    State: TDragState - drag state
    Accept: Boolean - True when the drop is allowed (out)
  Notes:
    An item of the tree is dragged over another: it may be dropped on any item except itself or what it holds.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.NodesDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
var
  Target: TTreeNode;
begin
  Accept := False;
  if (Source <> tvNodes) or (FSel = nil) or (FSel = FLayout.Root) then
    Exit;
  Target := tvNodes.GetNodeAt(X, Y);
  if (Target = nil) or (Target.Data = nil) then
    Exit;
  Accept := (TBlockNode(Target.Data) <> FSel) and not FSel.IsAncestorOf(TBlockNode(Target.Data));
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.NodesDragDrop  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
    Source: TObject - the dragged control
    X: Integer - x of the mouse (pixels), or of the point (page units) where noted
    Y: Integer - y of the mouse (pixels), or of the point (page units) where noted
  Notes:
    An item of the tree is dropped: it goes into the group dropped on, or after the item dropped on.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.NodesDragDrop(Sender, Source: TObject; X, Y: Integer);
var
  Target, Dest: TBlockNode;
  T: TTreeNode;
  Idx: Integer;
begin
  T := tvNodes.GetNodeAt(X, Y);
  if (T = nil) or (T.Data = nil) or (FSel = nil) then
    Exit;
  Target := TBlockNode(T.Data);
  if (Target = FSel) or FSel.IsAncestorOf(Target) then
    Exit;
  FSel.Parent.Extract(FSel);
  if Target.Kind = bkGroup then
    Target.Add(FSel)
  else
  begin
    Dest := Target.Parent;
    Idx := Dest.IndexOf(Target);
    Dest.Insert(Idx + 1, FSel);
  end;
  RebuildTree;
  Changed;
end;

{ ---- properties ---- }

{ ===========================================================================
  TfrmDetailsBlockEditor.FillSources  (procedure)
  Parameters:
    N: TBlockNode - the item
  Notes:
    The values the Value of box offers for an item: a field or memo the standard values and the custom fields that are not pictures; a picture item its own picture or a custom field that is a picture.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.FillSources(N: TBlockNode);
var
  i: Integer;
begin
  cbSource.Items.Clear;
  if N.Kind = bkImage then
  begin
    cbSource.Items.Add(rsBlkOwnPicture);
    for i := 0 to FCustom.Count - 1 do
      if FCustom[i].Kind = cfGraphic then
        cbSource.Items.Add(FCustom[i].Source);
    if N.Source = '' then
      cbSource.ItemIndex := 0
    else
      cbSource.ItemIndex := cbSource.Items.IndexOf(N.Source);
  end
  else
  begin
    for i := Low(BLOCK_SOURCES) to High(BLOCK_SOURCES) do
      cbSource.Items.Add(BLOCK_SOURCES[i]);
    for i := 0 to FCustom.Count - 1 do
      if FCustom[i].Kind <> cfGraphic then
        cbSource.Items.Add(FCustom[i].Source);
    cbSource.ItemIndex := cbSource.Items.IndexOf(N.Source);
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.LoadProps  (procedure)
  Notes:
    Shows the selected item in the property boxes (without changing it).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.LoadProps;
var
  N: TBlockNode;
  function Fmt(V: Double): String;
  begin
    Result := FormatFloat('0.##', V, DefaultFormatSettings);
  end;
begin
  N := FSel;
  FBusy := True;
  try
    pnlProps.Enabled := N <> nil;
    if N = nil then
      Exit;
    edName.Text := N.Name;
    lblKindValue.Caption := KindText(N.Kind);
    FillSources(N);
    cbSource.Enabled := N.Kind in [bkField, bkMemo, bkImage];
    edText.Text := N.Text;
    edText.Enabled := N.Kind = bkLabel;
    edLeft.Text := Fmt(N.Left);
    edTop.Text := Fmt(N.Top);
    edRight.Text := Fmt(N.Right);
    edBottom.Text := Fmt(N.Bottom);
    chCentre.Checked := N.Centre;
    chCentre.Enabled := N.Kind in [bkLabel, bkField];
    btnRotCW.Enabled := True;
    btnRotCCW.Enabled := True;
    lblTurn.Caption := Format(rsBlkTurned, [((4 - N.Turn) mod 4) * 90]);
    edShares.Text := N.Shares;
    edShares.Enabled := N.Kind = bkTable;
    btnFont.Enabled := N.Kind in [bkLabel, bkField, bkMemo, bkTable];
    btnFontDefault.Enabled := btnFont.Enabled and (N.FontName <> '');
    if N.FontName = '' then
      lblFont.Caption := rsBlkSheetFont
    else
      lblFont.Caption := Format('%s, %d pt%s%s', [N.FontName, N.FontPoints, IfThen(N.FontBold, ' ' + rsBlkBold, ''), IfThen(N.FontItalic, ' ' + rsBlkItalic, '')]);
    btnPicture.Enabled := N.Kind = bkImage;
    btnDelete.Enabled := N <> FLayout.Root;
    btnUp.Enabled := (N <> FLayout.Root) and (N.Parent.IndexOf(N) > 0);
    btnDown.Enabled := (N <> FLayout.Root) and (N.Parent.IndexOf(N) < N.Parent.Count - 1);
  finally
    FBusy := False;
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.ParseUnits  (function)
  Parameters:
    S: String - the text
    V: Double - the number read (out)
  Returns:
    Boolean - True when the text is a number
  Notes:
    Reads a number typed in a box; False when it is not one.
  =========================================================================== }
function TfrmDetailsBlockEditor.ParseUnits(const S: String; out V: Double): Boolean;
var
  Fs: TFormatSettings;
begin
  Fs := DefaultFormatSettings;
  Fs.DecimalSeparator := '.';
  Result := TryStrToFloat(Trim(StringReplace(S, ',', '.', [])), V, Fs);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PropEditingDone  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    A property box was left or changed: the selected item takes its values (name, source, text, centre, rectangle, columns) and the tree and picture follow.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PropEditingDone(Sender: TObject);
var
  N: TBlockNode;
  L, T, R, B, DX, DY: Double;
  OldName: String;
begin
  N := FSel;
  if FBusy or (N = nil) then
    Exit;
  OldName := N.Name;
  N.Name := Trim(edName.Text);
  if N.Name = '' then
    N.Name := OldName;
  if N.Kind in [bkField, bkMemo] then
  begin
    if cbSource.ItemIndex >= 0 then
      N.Source := cbSource.Items[cbSource.ItemIndex];
  end
  else if N.Kind = bkImage then
  begin
    if cbSource.ItemIndex = 0 then
      N.Source := ''
    else if cbSource.ItemIndex > 0 then
      N.Source := cbSource.Items[cbSource.ItemIndex];
  end;
  if N.Kind = bkLabel then
    N.Text := edText.Text;
  if N.Kind in [bkLabel, bkField] then
    N.Centre := chCentre.Checked;
  if N.Kind = bkTable then
  begin
    N.Shares := Trim(edShares.Text);
    if N.Shares = '' then
      N.Shares := '50,100,330,80';
  end;
  if ParseUnits(edLeft.Text, L) and ParseUnits(edTop.Text, T) and ParseUnits(edRight.Text, R) and ParseUnits(edBottom.Text, B) then
  begin
    if R < L then
      R := L;
    if B < T then
      B := T;
    if (N.Kind = bkGroup) and (Abs((R - L) - N.Width) < 1e-9) and (Abs((B - T) - N.Height) < 1e-9) then
    begin
      DX := L - N.Left;
      DY := T - N.Top;
      N.Move(DX, DY);
    end
    else
      N.SetRect(L, T, R, B);
  end;
  if N.Name <> OldName then
    RebuildTree;
  LoadProps;
  Changed;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.RotateClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    A rotate button: the selected item turns a quarter turn about its top left corner (Left and Top stay, width and height change places; what a group holds turns with it).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.RotateClick(Sender: TObject);
begin
  if FSel = nil then
    Exit;
  { a quarter turn about the item's top left corner: Left and Top stay, width and height change places (what the item holds turns with it) }
  FSel.RotateQuarter(Sender = btnRotCW);
  LoadProps;
  Changed;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.FontClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Asks for a font for the selected item; without one the sheet text font is used.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.FontClick(Sender: TObject);
var
  Dlg: TFontDialog;
  N: TBlockNode;
begin
  N := FSel;
  if N = nil then
    Exit;
  Dlg := TFontDialog.Create(Self);
  try
    if N.FontName <> '' then
    begin
      Dlg.Font.Name := N.FontName;
      Dlg.Font.Size := N.FontPoints;
      Dlg.Font.Style := [];
      if N.FontBold then
        Dlg.Font.Style := Dlg.Font.Style + [fsBold];
      if N.FontItalic then
        Dlg.Font.Style := Dlg.Font.Style + [fsItalic];
    end
    else
      Dlg.Font.Size := 8;
    if Dlg.Execute then
    begin
      N.FontName := Dlg.Font.Name;
      N.FontPoints := Max(Dlg.Font.Size, 4);
      N.FontBold := fsBold in Dlg.Font.Style;
      N.FontItalic := fsItalic in Dlg.Font.Style;
      LoadProps;
      Changed;
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.FontDefaultClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    The selected item goes back to the sheet text font.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.FontDefaultClick(Sender: TObject);
begin
  if FSel = nil then
    Exit;
  FSel.FontName := '';
  FSel.FontPoints := 0;
  FSel.FontBold := False;
  FSel.FontItalic := False;
  LoadProps;
  Changed;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PictureClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Asks for the picture file of the selected picture item and keeps its bytes in the item.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PictureClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  FS: TFileStream;
  Ext: String;
begin
  if (FSel = nil) or (FSel.Kind <> bkImage) then
    Exit;
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := rsBlkPictureFilter;
    if Dlg.Execute then
    begin
      FS := TFileStream.Create(Dlg.FileName, fmOpenRead or fmShareDenyWrite);
      try
        SetLength(FSel.ImageData, FS.Size);
        if FS.Size > 0 then
          FS.ReadBuffer(FSel.ImageData[0], FS.Size);
      finally
        FS.Free;
      end;
      Ext := LowerCase(Copy(ExtractFileExt(Dlg.FileName), 2, 10));
      if Ext = 'jpeg' then
        Ext := 'jpg';
      FSel.ImageType := Ext;
      Changed;
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.Changed  (procedure)
  Notes:
    Something in the layout was changed: the picture is drawn again.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.Changed;
begin
  UpdateView;
  pbPage.Invalidate;
end;

{ ---- adding, removing, ordering ---- }

{ ===========================================================================
  TfrmDetailsBlockEditor.NewNode  (function)
  Parameters:
    K: TBlockKind - the kind of item
  Returns:
    TBlockNode - the new item (not yet in the layout)
  Notes:
    Makes an item of a kind with a name that is not used yet and a rectangle near the middle of the layout.
  =========================================================================== }
function TfrmDetailsBlockEditor.NewNode(K: TBlockKind): TBlockNode;
var
  W, H, CX, CY: Double;
begin
  Inc(FCounter);
  Result := TBlockNode.Create(K, KindText(K) + IntToStr(FCounter));
  case K of
    bkLabel: begin W := 80; H := 18; end;
    bkField: begin W := 160; H := 18; Result.Source := 'title'; end;
    bkMemo: begin W := 160; H := 54; Result.Source := 'notes'; end;
    bkTable: begin W := 300; H := 108; Result.Shares := '50,100,330,80'; end;
    bkImage: begin W := 80; H := 54; end;
    bkGroup: begin W := 100; H := 36; end;
  else
    begin W := 100; H := 36; end;
  end;
  if K = bkLabel then
    Result.Text := rsBlkNewLabel;
  { in the middle of what is shown }
  CX := UnitX(pbPage.Width div 2);
  CY := UnitY(pbPage.Height div 2);
  Result.SetRect(Round(CX - W / 2), Round(CY - H / 2), Round(CX + W / 2), Round(CY + H / 2));
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.ParentForNew  (function)
  Returns:
    TBlockNode - the group that gets the new item
  Notes:
    The group a new item goes into: the selected group, the group of the selected item, or the root.
  =========================================================================== }
function TfrmDetailsBlockEditor.ParentForNew: TBlockNode;
begin
  Result := FSel;
  if Result = nil then
    Exit(FLayout.Root);
  if Result.Kind <> bkGroup then
    Result := Result.Parent;
  if Result = nil then
    Result := FLayout.Root;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.AddClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    An Add button: a new item of that kind is added and selected.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.AddClick(Sender: TObject);
var
  K: TBlockKind;
  N: TBlockNode;
begin
  if Sender = btnAddFrame then
    K := bkFrame
  else if Sender = btnAddLabel then
    K := bkLabel
  else if Sender = btnAddField then
    K := bkField
  else if Sender = btnAddMemo then
    K := bkMemo
  else if Sender = btnAddTable then
    K := bkTable
  else if Sender = btnAddImage then
    K := bkImage
  else
    K := bkGroup;
  N := NewNode(K);
  ParentForNew.Add(N);
  FSel := N;
  RebuildTree;
  Select(N);
  Changed;
  if (K = bkImage) and Visible then
    PictureClick(nil);                 // (a new picture item asks for its picture)
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.DeleteClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Removes the selected item and what it holds (the root cannot be removed).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.DeleteClick(Sender: TObject);
var
  P: TBlockNode;
  Idx: Integer;
begin
  if (FSel = nil) or (FSel = FLayout.Root) then
    Exit;
  P := FSel.Parent;
  Idx := P.IndexOf(FSel);
  P.Extract(FSel).Free;
  if P.Count > 0 then
    FSel := P[Min(Idx, P.Count - 1)]
  else
    FSel := P;
  RebuildTree;
  Select(FSel);
  Changed;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.UpClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Moves the selected item one place earlier in its group (it is drawn earlier).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.UpClick(Sender: TObject);
var
  P: TBlockNode;
  Idx: Integer;
begin
  if (FSel = nil) or (FSel = FLayout.Root) then
    Exit;
  P := FSel.Parent;
  Idx := P.IndexOf(FSel);
  if Idx <= 0 then
    Exit;
  P.Extract(FSel);
  P.Insert(Idx - 1, FSel);
  RebuildTree;
  LoadProps;
  Changed;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.DownClick  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Moves the selected item one place later in its group (it is drawn later).
  =========================================================================== }
procedure TfrmDetailsBlockEditor.DownClick(Sender: TObject);
var
  P: TBlockNode;
  Idx: Integer;
begin
  if (FSel = nil) or (FSel = FLayout.Root) then
    Exit;
  P := FSel.Parent;
  Idx := P.IndexOf(FSel);
  if Idx >= P.Count - 1 then
    Exit;
  P.Extract(FSel);
  P.Insert(Idx + 1, FSel);
  RebuildTree;
  LoadProps;
  Changed;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.StartSelect  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Start from: the layout is replaced by the standard one of a block style, after a question when it has items.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.StartSelect(Sender: TObject);
var
  Fresh: TBlockLayout;
begin
  if cbStart.ItemIndex < 0 then
    Exit;
  if MessageDlg(rsBlkReplaceLayout, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
  begin
    cbStart.ItemIndex := -1;
    Exit;
  end;
  Fresh := TBlockLayout.Create;
  Fresh.FromStyle(TBlockStyle(cbStart.ItemIndex), FPageW, FPageH, FHasRulers);
  SetLayout(Fresh);
  FSel := FLayout.Root;
  RebuildTree;
  Select(FSel);
  cbStart.ItemIndex := -1;
  Changed;
end;

{ ---- the page ---- }

{ ===========================================================================
  TfrmDetailsBlockEditor.ZoomChange  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    The Zoom to the layout box: the view is fitted to the layout again.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.ZoomChange(Sender: TObject);
begin
  ResetView;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.GroupAt  (function)
  Parameters:
    N: TBlockNode - the item
    X: Double - x of the mouse (pixels), or of the point (page units) where noted
    Y: Double - y of the mouse (pixels), or of the point (page units) where noted
  Returns:
    TBlockNode - the group, nil when there is none
  Notes:
    The deepest group other than the root whose rectangle holds the point, nil when none.
  =========================================================================== }
function TfrmDetailsBlockEditor.GroupAt(N: TBlockNode; X, Y: Double): TBlockNode;
var
  i: Integer;
begin
  Result := nil;
  for i := N.Count - 1 downto 0 do
  begin
    Result := GroupAt(N[i], X, Y);
    if Result <> nil then
      Exit;
  end;
  if (N.Kind = bkGroup) and (N <> FLayout.Root) and N.Contains(X, Y) then
    Result := N;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.ResetView  (procedure)
  Notes:
    The view that fits what is shown, in the middle of the window.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.ResetView;
begin
  FZoom := 1;
  FPanX := 0;
  FPanY := 0;
  pbPage.Invalidate;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.SnapShift  (function)
  Parameters:
    Horizontal: Boolean - True for the x direction (vertical edges), False for y
    const Edges: array of Double - the edges of the selected item that are moving, page units
  Returns:
    Double - how much to add to them so that the nearest one lies on an edge of another item, when that is within 5 pixels; 0 otherwise
  Notes:
    The items that count are all but the selected one and what it holds (they move with it) and the whole block's own group.
  =========================================================================== }
function TfrmDetailsBlockEditor.SnapShift(Horizontal: Boolean; const Edges: array of Double): Double;
var
  Limit, Best, D: Double;
  i: Integer;
  procedure Visit(N: TBlockNode);
  var
    j: Integer;
    T: array[0..1] of Double;
    k: Integer;
  begin
    if (N <> FSel) and not FSel.IsAncestorOf(N) then
    begin
      if N <> FLayout.Root then
      begin
        if Horizontal then begin T[0] := N.Left; T[1] := N.Right; end
        else begin T[0] := N.Top; T[1] := N.Bottom; end;
        for k := 0 to 1 do
          for j := 0 to High(Edges) do
          begin
            D := T[k] - Edges[j];
            if Abs(D) < Abs(Best) then
              Best := D;
          end;
      end;
      for j := 0 to N.Count - 1 do
        Visit(N[j]);
    end;
  end;
begin
  Result := 0;
  if FSel = nil then
    Exit;
  Limit := 5 / FScale;
  Best := Limit + 1;
  Visit(FLayout.Root);
  if Abs(Best) <= Limit then
    Result := Best;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PageMouseWheel  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
    Shift: TShiftState - the shift keys held
    WheelDelta: Integer - wheel movement
    MousePos: TPoint - where the mouse is
    Handled: Boolean - set True when the wheel was used
  Notes:
    The mouse wheel zooms the picture about the point under the mouse.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PageMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
var
  Z, NewZ: Double;
  Cx, Cy: Double;
begin
  Handled := True;
  Z := FZoom;
  if WheelDelta > 0 then
    NewZ := Z * 1.2
  else
    NewZ := Z / 1.2;
  NewZ := Max(0.1, Min(NewZ, 40));
  { the point of the page under the pointer stays under it }
  Cx := pbPage.Width / 2;
  Cy := pbPage.Height / 2;
  FPanX := MousePos.X - Cx - (MousePos.X - Cx - FPanX) * NewZ / Z;
  FPanY := MousePos.Y - Cy - (MousePos.Y - Cy - FPanY) * NewZ / Z;
  FZoom := NewZ;
  pbPage.Invalidate;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.UpdateView  (procedure)
  Notes:
    Works out the scale and shift of the picture from the zoom, the pan and the size of the box.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.UpdateView;
var
  L, T, R, B, M: Double;
  W, H: Integer;
  procedure Grow(N: TBlockNode);
  var
    i: Integer;
  begin
    L := Min(L, N.Left); T := Min(T, N.Top); R := Max(R, N.Right); B := Max(B, N.Bottom);
    for i := 0 to N.Count - 1 do
      Grow(N[i]);
  end;
begin
  if (FDrag <> dmNone) and (FScale > 0) then
    Exit;                // the view stays where it is while an item is dragged (also off the page); it is fitted again when the button comes up
  W := Max(pbPage.Width, 50);
  H := Max(pbPage.Height, 50);
  L := 0; T := 0; R := FPageW; B := FPageH;
  if chZoom.Checked and (FLayout.Root.Count > 0) then
  begin
    L := 1e9; T := 1e9; R := -1e9; B := -1e9;
    Grow(FLayout.Root);
    if R <= L then begin L := 0; R := FPageW; end;
    if B <= T then begin T := 0; B := FPageH; end;
    M := 20;
    L := L - M; T := T - M; R := R + M; B := B + M;
  end;
  FScale := Min(W / (R - L), H / (B - T));
  FOX := (W - (R - L) * FScale) / 2 - L * FScale;
  FOY := (H - (B - T) * FScale) / 2 - T * FScale;
  { the zoom is about the middle of the window, the pan then moves the view }
  FOX := W / 2 + (FOX - W / 2) * FZoom + FPanX;
  FOY := H / 2 + (FOY - H / 2) * FZoom + FPanY;
  FScale := FScale * FZoom;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PxX  (function)
  Parameters:
    U: Double - a value in page units (or pixels where noted)
  Returns:
    Integer - the pixel column
  Notes:
    The pixel column of a page x.
  =========================================================================== }
function TfrmDetailsBlockEditor.PxX(U: Double): Integer;
begin
  Result := Round(FOX + U * FScale);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PxY  (function)
  Parameters:
    U: Double - a value in page units (or pixels where noted)
  Returns:
    Integer - the pixel row
  Notes:
    The pixel row of a page y.
  =========================================================================== }
function TfrmDetailsBlockEditor.PxY(U: Double): Integer;
begin
  Result := Round(FOY + U * FScale);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.UnitX  (function)
  Parameters:
    P: Integer - a pixel position
  Returns:
    Double - x in page units
  Notes:
    The page x of a pixel column.
  =========================================================================== }
function TfrmDetailsBlockEditor.UnitX(P: Integer): Double;
begin
  Result := (P - FOX) / FScale;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.UnitY  (function)
  Parameters:
    P: Integer - a pixel position
  Returns:
    Double - y in page units
  Notes:
    The page y of a pixel row.
  =========================================================================== }
function TfrmDetailsBlockEditor.UnitY(P: Integer): Double;
begin
  Result := (P - FOY) / FScale;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.HandleRect  (procedure)
  Parameters:
    Index: Integer - the handle: 0..7, clockwise from the top left
    R: TRect - the rectangle of the handle (out)
  Notes:
    The rectangle of one of the eight size handles of the selected item.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.HandleRect(Index: Integer; out R: TRect);
var
  X, Y: Integer;
  L, T, Rt, B, MX, MY: Integer;
begin
  L := PxX(FSel.Left); T := PxY(FSel.Top); Rt := PxX(FSel.Right); B := PxY(FSel.Bottom);
  MX := (L + Rt) div 2; MY := (T + B) div 2;
  case Index of
    0: begin X := L; Y := T; end;
    1: begin X := MX; Y := T; end;
    2: begin X := Rt; Y := T; end;
    3: begin X := Rt; Y := MY; end;
    4: begin X := Rt; Y := B; end;
    5: begin X := MX; Y := B; end;
    6: begin X := L; Y := B; end;
  else
    begin X := L; Y := MY; end;
  end;
  R := Rect(X - HANDLE_PX div 2, Y - HANDLE_PX div 2, X + HANDLE_PX div 2 + 1, Y + HANDLE_PX div 2 + 1);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.HandleAt  (function)
  Parameters:
    X: Integer - x of the mouse (pixels), or of the point (page units) where noted
    Y: Integer - y of the mouse (pixels), or of the point (page units) where noted
  Returns:
    Integer - the handle 0..7, -1 for none
  Notes:
    The size handle of the selected item under the pixel, -1 when there is none.
  =========================================================================== }
function TfrmDetailsBlockEditor.HandleAt(X, Y: Integer): Integer;
var
  i: Integer;
  R: TRect;
begin
  Result := -1;
  if (FSel = nil) or (FSel = FLayout.Root) then
    Exit;
  for i := 0 to 7 do
  begin
    HandleRect(i, R);
    InflateRect(R, 2, 2);
    if PtInRect(R, Point(X, Y)) then
      Exit(i);
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PaintNode  (procedure)
  Parameters:
    N: TBlockNode - the item
  Notes:
    Draws one item (and, for a frame, label, field, memo, table or picture, what it shows) in the item's own coordinates, turned as the item is.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PaintNode(N: TBlockNode);
var
  C: TCanvas;
  R: TRect;
  i, Px, Col, TH: Integer;
  Bmp: TBitmap;
  CF: TCustomField;
  Txt: String;
  Sh: array[0..3] of Double;
  Total, Acc, LW, LHt: Double;
  Units: Double;
  { the page point of (u, v) of the item's own coordinates; a rotated item's u runs up from the bottom edge, its v across from the left edge }
  function Pt(U, V: Double): TPoint;
  begin
    case N.Turn of
      1: Result := Point(PxX(N.Left + V), PxY(N.Bottom - U));
      2: Result := Point(PxX(N.Right - U), PxY(N.Bottom - V));
      3: Result := Point(PxX(N.Right - V), PxY(N.Top + U));
    else
      Result := Point(PxX(N.Left + U), PxY(N.Top + V));
    end;
  end;
  procedure Seg(U1, V1, U2, V2: Double);
  var
    A, B: TPoint;
  begin
    A := Pt(U1, V1); B := Pt(U2, V2);
    C.MoveTo(A.X, A.Y);
    C.LineTo(B.X, B.Y);
  end;
  procedure Outline;
  begin
    Seg(0, 0, LW, 0); Seg(LW, 0, LW, LHt); Seg(LW, LHt, 0, LHt); Seg(0, LHt, 0, 0);
  end;
begin
  C := pbPage.Canvas;
  R := Rect(PxX(N.Left), PxY(N.Top), PxX(N.Right), PxY(N.Bottom));
  if N.Turn in [1, 3] then
  begin
    LW := N.Bottom - N.Top;
    LHt := N.Right - N.Left;
  end
  else
  begin
    LW := N.Right - N.Left;
    LHt := N.Bottom - N.Top;
  end;
  C.Brush.Style := bsClear;
  case N.Kind of
    bkFrame:
      begin
        C.Pen.Color := clBlack;
        C.Pen.Style := psSolid;
        Outline;
      end;
    bkLabel, bkField:
      begin
        if N.Kind = bkLabel then
        begin
          Txt := N.Text;
          C.Font.Color := clBlack;
        end
        else
        begin
          Txt := '<' + N.Source + '>';
          C.Font.Color := clGray;
        end;
        if N.FontName <> '' then
        begin
          C.Font.Name := N.FontName;
          Units := N.FontPoints * 96 / 72;
          C.Font.Style := [];
          if N.FontBold then
            C.Font.Style := C.Font.Style + [fsBold];
          if N.FontItalic then
            C.Font.Style := C.Font.Style + [fsItalic];
        end
        else
        begin
          C.Font.Name := 'default';
          Units := DEFAULT_TEXT_UNITS;
          C.Font.Style := [];
          if N.Kind = bkField then
            C.Font.Style := [fsItalic];
        end;
        C.Font.Height := -Max(Round(Units * FScale), 5);
        Px := 0;
        if N.Centre then
          Px := Round((LW * FScale - C.TextWidth(Txt)) / 2);
        TH := C.TextHeight(Txt);
        case N.Turn of
          1: begin C.Font.Orientation := 900;  C.TextOut(R.Right - TH, R.Bottom - Px, Txt); end;
          2: begin C.Font.Orientation := 1800; C.TextOut(R.Right - Px, R.Top + TH, Txt); end;
          3: begin C.Font.Orientation := 2700; C.TextOut(R.Left + TH, R.Top + Px, Txt); end;
        else
          C.Font.Orientation := 0;
          C.TextRect(R, R.Left + Px, R.Bottom - TH, Txt);
        end;
        C.Font.Orientation := 0;
        C.Pen.Color := clSilver;
        C.Pen.Style := psDot;
        C.Rectangle(R);
        C.Pen.Style := psSolid;
      end;
    bkMemo:
      begin
        C.Pen.Color := clSilver;
        C.Pen.Style := psDot;
        C.Rectangle(R);
        C.Pen.Style := psSolid;
        C.Pen.Color := clGray;
        Acc := TB_LINE_HEIGHT;
        while Acc < LHt - 2 do
        begin
          Seg(4 / Max(FScale, 0.01), Acc, LW - 4 / Max(FScale, 0.01), Acc);
          Acc := Acc + TB_LINE_HEIGHT;
        end;
        C.Font.Color := clGray;
        C.Font.Style := [];
        C.Font.Height := -Max(Round(DEFAULT_TEXT_UNITS * FScale), 5);
        TH := C.TextHeight('A');
        case N.Turn of
          1: begin C.Font.Orientation := 900;  C.TextOut(R.Right - TH - 1, R.Bottom - 2, '<' + N.Source + '>'); end;
          2: begin C.Font.Orientation := 1800; C.TextOut(R.Right - 2, R.Top + TH + 1, '<' + N.Source + '>'); end;
          3: begin C.Font.Orientation := 2700; C.TextOut(R.Left + TH + 1, R.Top + 2, '<' + N.Source + '>'); end;
        else
          C.TextOut(R.Left + 2, R.Top + 1, '<' + N.Source + '>');
        end;
        C.Font.Orientation := 0;
      end;
    bkTable:
      begin
        C.Pen.Color := clBlack;
        C.Pen.Style := psSolid;
        Outline;
        for i := 1 to TB_ROWS - 1 do
          Seg(0, LHt * i / TB_ROWS, LW, LHt * i / TB_ROWS);
        ParseShares(N.Shares, Sh);
        Total := Sh[0] + Sh[1] + Sh[2] + Sh[3];
        Acc := 0;
        for Col := 0 to 2 do
        begin
          Acc := Acc + Sh[Col];
          Seg(LW * Acc / Total, 0, LW * Acc / Total, LHt);
        end;
      end;
    bkImage:
      begin
        C.Pen.Color := clSilver;
        C.Pen.Style := psDot;
        C.Rectangle(R);
        C.Pen.Style := psSolid;
        CF := FCustom.FindBySource(N.Source);
        if (CF <> nil) and (CF.Kind = cfGraphic) then
          Bmp := BitmapOfData(CF.ImageType, CF.ImageData, N.Turn)
        else
          Bmp := NodeBitmap(N);                      // (turned as the item is)
        if Bmp <> nil then
        begin
          try
            C.StretchDraw(R, Bmp);
          finally
            Bmp.Free;
          end;
        end
        else
        begin
          C.Line(R.Left, R.Top, R.Right, R.Bottom);
          C.Line(R.Left, R.Bottom, R.Right, R.Top);
        end;
      end;
  end;
  for i := 0 to N.Count - 1 do
    PaintNode(N[i]);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PagePaint  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
  Notes:
    Draws the page: the outline of the sheet, every item, and the selected one with its handles.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PagePaint(Sender: TObject);
var
  C: TCanvas;
  R: TRect;
  i: Integer;
begin
  C := pbPage.Canvas;
  UpdateView;
  C.Brush.Style := bsSolid;
  C.Brush.Color := RGBToColor(235, 235, 235);
  C.FillRect(0, 0, pbPage.Width, pbPage.Height);
  { the page }
  C.Brush.Color := clWhite;
  C.Pen.Color := clGray;
  C.Pen.Style := psSolid;
  C.Rectangle(PxX(0), PxY(0), PxX(FPageW) + 1, PxY(FPageH) + 1);
  C.Brush.Style := bsClear;
  PaintNode(FLayout.Root);
  { the selection }
  if (FSel <> nil) and (FSel <> FLayout.Root) then
  begin
    C.Pen.Color := clBlue;
    C.Pen.Style := psDash;
    C.Rectangle(PxX(FSel.Left), PxY(FSel.Top), PxX(FSel.Right) + 1, PxY(FSel.Bottom) + 1);
    C.Pen.Style := psSolid;
    C.Brush.Style := bsSolid;
    C.Brush.Color := clBlue;
    for i := 0 to 7 do
    begin
      HandleRect(i, R);
      C.FillRect(R);
    end;
  end;
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PageMouseDown  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
    Button: TMouseButton - the mouse button
    Shift: TShiftState - the shift keys held
    X: Integer - x of the mouse (pixels), or of the point (page units) where noted
    Y: Integer - y of the mouse (pixels), or of the point (page units) where noted
  Notes:
    Left: starts moving the selected item (a press inside a selected group moves that group), or sizing it by a handle (Ctrl picks the group). Right: starts panning. Middle: the view goes back to 100 percent, centred.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PageMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  H: Integer;
  N: TBlockNode;
begin
  if not (ActiveControl is TCustomEdit) or (Button = mbLeft) then
    ActiveControl := tvNodes;                      // (so that the Delete key is the item's, not a box's)
  if Button = mbMiddle then
  begin
    ResetView;
    Exit;
  end;
  if Button = mbRight then
  begin
    FPanning := True;
    FPanFromX := X; FPanFromY := Y;
    FPanStartX := FPanX; FPanStartY := FPanY;
    SetCaptureControl(pbPage);
    Exit;
  end;
  if Button <> mbLeft then
    Exit;
  H := HandleAt(X, Y);
  if H >= 0 then
  begin
    FDrag := dmSize;
    FHandle := H;
  end
  else if (FSel <> nil) and (FSel.Kind = bkGroup) and (FSel <> FLayout.Root) and FSel.Contains(UnitX(X), UnitY(Y)) and not (ssCtrl in Shift) then
  begin
    { a press inside the selected group moves the group (it was chosen in the tree, say); without a move it selects what is under the mouse as before }
    FPendingSel := FLayout.NodeAt(UnitX(X), UnitY(Y));
    if FPendingSel = FSel then
      FPendingSel := nil;
    FDrag := dmMove;
  end
  else
  begin
    N := FLayout.NodeAt(UnitX(X), UnitY(Y));
    if N = nil then
      N := GroupAt(FLayout.Root, UnitX(X), UnitY(Y));       // (nothing drawn there: the group whose rectangle it is in)
    if (N = nil) or (N = FLayout.Root) then
    begin
      Select(FLayout.Root);
      Exit;
    end;
    { a click inside a group selects what is under it; Ctrl-click gives the group itself }
    if (ssCtrl in Shift) and (N.Parent <> nil) and (N.Parent <> FLayout.Root) then
      N := N.Parent;
    Select(N);
    FDrag := dmMove;
  end;
  FMoved := False;
  FDownX := UnitX(X);
  FDownY := UnitY(Y);
  FStartRect[0] := FSel.Left; FStartRect[1] := FSel.Top; FStartRect[2] := FSel.Right; FStartRect[3] := FSel.Bottom;
  SetCaptureControl(pbPage);
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PageMouseMove  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
    Shift: TShiftState - the shift keys held
    X: Integer - x of the mouse (pixels), or of the point (page units) where noted
    Y: Integer - y of the mouse (pixels), or of the point (page units) where noted
  Notes:
    Pans, moves or sizes while a button is down (sides snap to other items within 5 pixels unless Alt is held); with no button down the cursor shows the size handle under it.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PageMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  DX, DY, L, T, R, B: Double;
begin
  if FPanning then
  begin
    FPanX := FPanStartX + X - FPanFromX;
    FPanY := FPanStartY + Y - FPanFromY;
    pbPage.Invalidate;
    Exit;
  end;
  if (FDrag = dmNone) or (FSel = nil) then
  begin
    case HandleAt(X, Y) of
    0, 4: pbPage.Cursor := crSizeNWSE;
    1, 5: pbPage.Cursor := crSizeNS;
    2, 6: pbPage.Cursor := crSizeNESW;
    3, 7: pbPage.Cursor := crSizeWE;
    else
      pbPage.Cursor := crDefault;
    end;
    Exit;
  end;
  DX := Round(UnitX(X) - FDownX);
  DY := Round(UnitY(Y) - FDownY);
  if (DX <> 0) or (DY <> 0) then
    FMoved := True;
  L := FStartRect[0]; T := FStartRect[1]; R := FStartRect[2]; B := FStartRect[3];
  if FDrag = dmMove then
  begin
    { the sides of the item snap to the sides of the others within 5 pixels (not with Alt held) }
    if not (ssAlt in Shift) then
    begin
      DX := DX + SnapShift(True, [L + DX, R + DX]);
      DY := DY + SnapShift(False, [T + DY, B + DY]);
    end;
    FSel.Move(L + DX - FSel.Left, T + DY - FSel.Top);     // (what it holds moves with it)
  end
  else
  begin
    case FHandle of
      0: begin L := L + DX; T := T + DY; end;
      1: T := T + DY;
      2: begin R := R + DX; T := T + DY; end;
      3: R := R + DX;
      4: begin R := R + DX; B := B + DY; end;
      5: B := B + DY;
      6: begin L := L + DX; B := B + DY; end;
    else
      L := L + DX;
    end;
    if not (ssAlt in Shift) then
    begin
      { only the edges that the handle moves snap }
      if FHandle in [0, 6, 7] then
        L := L + SnapShift(True, [L]);
      if FHandle in [2, 3, 4] then
        R := R + SnapShift(True, [R]);
      if FHandle in [0, 1, 2] then
        T := T + SnapShift(False, [T]);
      if FHandle in [4, 5, 6] then
        B := B + SnapShift(False, [B]);
    end;
    if R < L then
      R := L;
    if B < T then
      B := T;
    FSel.SetRect(L, T, R, B);
  end;
  LoadProps;
  pbPage.Repaint;                 // (at once: Invalidate alone waits for the message loop, and the drag is not drawn while the mouse moves)
end;

{ ===========================================================================
  TfrmDetailsBlockEditor.PageMouseUp  (procedure)
  Parameters:
    Sender: TObject - the control that sent the event
    Button: TMouseButton - the mouse button
    Shift: TShiftState - the shift keys held
    X: Integer - x of the mouse (pixels), or of the point (page units) where noted
    Y: Integer - y of the mouse (pixels), or of the point (page units) where noted
  Notes:
    Ends a drag or a pan.
  =========================================================================== }
procedure TfrmDetailsBlockEditor.PageMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  SetCaptureControl(nil);
  FPanning := False;
  FDrag := dmNone;
  FHandle := -1;
  if (FPendingSel <> nil) and not FMoved then
    Select(FPendingSel);
  FPendingSel := nil;
  UpdateView;                     // (the view is fitted again now the drag is over)
  pbPage.Invalidate;
end;

end.
