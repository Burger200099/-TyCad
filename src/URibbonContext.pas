// SPDX-License-Identifier: LGPL-2.1-or-later
unit URibbonContext;

{$mode ObjFPC}{$H+}

interface

uses Classes, Controls, StdCtrls, ActnList, Buttons, Menus, UView, UPartsDb, QFrameEditors;

type
  TCommandRequirement = (crAlways, crDesign, crSheet, crSelection);
  TGridChanged = procedure of object;
  TCurrentRibbonView = function: TSchematicView of object;
  TRibbonLibrary = function(const UID: String): TPartsLibrary of object;

  { One per window. Resolve the view and library on use, never retain a document. }
  TRibbonContext = class(TComponent)
  private
    FView: TCurrentRibbonView;
    FLibrary: TRibbonLibrary;
    FEditors: TFrameEditors;
    FActions: TActionList;
    FSnap, FGrid, FGridSize, FGridUp, FGridCycle: TAction;
    FGridChanged: TGridChanged;
    FRequiredActions: array[TCommandRequirement] of array of TAction;
    FTools: array[TViewTool] of TAction;
    FButtons: array of TSpeedButton;
    FExecuteTool: TNotifyEvent;
    FPartGo, FPartCopy, FTermBlocks: TAction;
    function NewAction(const AName: String; Handler: TNotifyEvent; Requirement: TCommandRequirement = crAlways): TAction;
    function GetView: TSchematicView;
    procedure GridUp(Sender: TObject);
    procedure GridCycle(Sender: TObject);
  public
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    constructor Create(AOwner: TComponent; AView: TCurrentRibbonView;
      ALibrary: TRibbonLibrary; ATool, APart, APartCopy, ATerm: TNotifyEvent); reintroduce;
    function LibraryFor(const UID: String): TPartsLibrary;
    procedure BindFrameButton(Frame: TComponent; Button: TControl; Handler: TNotifyEvent);
    function NewFrameAction(Frame, Client: TComponent; Handler: TNotifyEvent): TAction;
    function BindCommand(const AName: String; Handler: TNotifyEvent; Primary: TMenuItem;
      const Clients: array of TComponent; Requirement: TCommandRequirement = crAlways): TAction;
    procedure BindCheckBox(const AName: String; Box: TCheckBox; Handler: TNotifyEvent; Requirement: TCommandRequirement);
    procedure BindMenu(Item: TMenuItem; Handler: TNotifyEvent; Requirement: TCommandRequirement = crAlways);
    class procedure ShowCommand(Item: TMenuItem; Show: Boolean); static;
    class procedure CheckCommand(Item: TMenuItem; Checked: Boolean); static;
    class procedure EnableCommand(Item: TMenuItem; Available: Boolean); static;
    procedure BindGrid(SnapMenu, GridMenu: TMenuItem; SnapButton, PositionSnap,
      GridButton: TSpeedButton; ToggleSnap, ToggleGrid: TNotifyEvent);
    procedure BindGridSizes(SizeButton, UpButton, CycleButton: TSpeedButton;
      ShowMenu: TNotifyEvent; Changed: TGridChanged);
    procedure RefreshGrid(HaveSheet: Boolean);
    procedure RefreshAvailability(HasDesign: Boolean);
    procedure BindTool(Button: TSpeedButton; Tool: TViewTool; Menu: TMenuItem = nil; Group: Integer = 1);
    procedure RefreshTools;
    property View: TSchematicView read GetView;
    property Editors: TFrameEditors read FEditors;
    property Actions: TActionList read FActions;
    property PartGo: TAction read FPartGo;
    { Place on Clipboard: the arrow of the Part pane's Place button }
    property PartCopy: TAction read FPartCopy;
    property TermBlocks: TAction read FTermBlocks;
  end;

implementation

uses TypInfo, UStrings, SysUtils, CSplitButton, consts, UOptions, UPaper, UDrawingObjects;

{ ===========================================================================
  TRibbonContext.Create  (constructor)
  Parameters:
    AOwner: TComponent - Window that owns the context
    AView: TCurrentRibbonView - Returns the active schematic view
    ALibrary: TRibbonLibrary - Finds an open parts library by identifier
    ATool: TNotifyEvent - Runs a drawing tool
    APart: TNotifyEvent - Navigates to or places the selected part object
    APartCopy: TNotifyEvent - Puts the selected unused part object on the clipboard (Place on Clipboard)
    ATerm: TNotifyEvent - Opens the terminal block editor
  Notes:
    Create the window's action list and property editor bindings. Keep callbacks for the active view and
    libraries so document changes do not leave stale references.
  =========================================================================== }
constructor TRibbonContext.Create(AOwner: TComponent; AView: TCurrentRibbonView;
  ALibrary: TRibbonLibrary; ATool, APart, APartCopy, ATerm: TNotifyEvent);
begin
  inherited Create(AOwner);
  FView := AView;
  FLibrary := ALibrary;
  FExecuteTool := ATool;
  FEditors := TFrameEditors.Create(Self);
  FEditors.BindButton := @BindFrameButton;
  FActions := TActionList.Create(Self);
  FPartGo := NewAction('actPartGo', APart);
  FPartGo.Caption := rsGoto;
  FPartGo.Enabled := False;
  FPartCopy := NewAction('actPartCopy', APartCopy);
  FPartCopy.Caption := rsPlaceOnClipboard;
  FPartCopy.Hint := rsPlaceOnClipboardHint;
  FTermBlocks := NewAction('actTermBlocks', ATerm);
  FTermBlocks.Caption := rsTermBlocksButton;
  FTermBlocks.Hint := rsTermBlocksButtonHint;
  FTermBlocks.Enabled := False;
end;

{ ===========================================================================
  TRibbonContext.NewAction  (function)
  Parameters:
    const AName: String - Unique action name
    Handler: TNotifyEvent - Callback that executes the command
    Requirement: TCommandRequirement - Condition required to enable the action
  Notes:
    Create and register a window command. If it depends on a design, sheet or selection, include it in
    the matching availability group.
  =========================================================================== }
function TRibbonContext.NewAction(const AName: String; Handler: TNotifyEvent; Requirement: TCommandRequirement): TAction;
begin
  Result := TAction.Create(FActions);
  Result.Name := AName;
  Result.ActionList := FActions;
  Result.OnExecute := Handler;
  if Requirement <> crAlways then
  begin
    SetLength(FRequiredActions[Requirement], Length(FRequiredActions[Requirement]) + 1);
    FRequiredActions[Requirement][High(FRequiredActions[Requirement])] := Result;
  end;
end;

{ ===========================================================================
  TRibbonContext.GetView  (function)
  Parameters:  none
  Notes:
    Ask the window for the view that is current at the time of the call.
  =========================================================================== }
function TRibbonContext.GetView: TSchematicView;
begin
  Result := FView();
end;

{ ===========================================================================
  TRibbonContext.LibraryFor  (function)
  Parameters:
    const UID: String - Library identifier to look up
  Notes:
    Return the open parts library matching the supplied identifier.
  =========================================================================== }
function TRibbonContext.LibraryFor(const UID: String): TPartsLibrary;
begin
  Result := FLibrary(UID);
end;

{ Frame handlers must not outlive the frame that implements them. }
{ ===========================================================================
  TRibbonContext.NewFrameAction  (function)
  Parameters:
    Frame: TComponent - Frame that owns the action
    Client: TComponent - Control or menu item supplying its name and tag
    Handler: TNotifyEvent - Callback that runs the command
  Notes:
    Register an action on the shared list and give ownership to the frame. The action inherits the
    control's tag and is freed with the frame.
  =========================================================================== }
function TRibbonContext.NewFrameAction(Frame, Client: TComponent; Handler: TNotifyEvent): TAction;
begin
  Result := TAction.Create(Frame);
  Result.Name := 'act_' + Client.Name;
  Result.ActionList := FActions;
  Result.Tag := Client.Tag;
  Result.OnExecute := Handler;
end;

{ ===========================================================================
  TRibbonContext.BindFrameButton  (procedure)
  Parameters:
    Frame: TComponent - Owner of the new action
    Button: TControl - Control that invokes the command
    Handler: TNotifyEvent - Callback invoked on execution
  Notes:
    Connect a frame button to its action while preserving its caption, hint, image and initial state.
    Keep speed button groups local to the frame.
  =========================================================================== }
procedure TRibbonContext.BindFrameButton(Frame: TComponent; Button: TControl; Handler: TNotifyEvent);
var
  A: TAction;
  Group: Integer;
begin
  A := NewFrameAction(Frame, Button, Handler);
  A.Caption := Button.Caption;
  A.Hint := Button.Hint;
  A.Enabled := Button.Enabled;
  A.Visible := Button.Visible;
  if Button is TSpeedButton then
  begin
    Group := TSpeedButton(Button).GroupIndex;
    A.ImageIndex := TSpeedButton(Button).ImageIndex;
    A.Checked := TSpeedButton(Button).Down;
    Button.Action := A;
    TSpeedButton(Button).GroupIndex := Group;
  end
  else
  begin
    if Button is TSplitButton then
      A.ImageIndex := TSplitButton(Button).ImageIndex;
    Button.Action := A;
  end;
end;

{ Each client keeps its designer caption, icon and hint. A popup may have
  a different shortcut from the main menu. }
{ ===========================================================================
  TRibbonContext.BindCommand  (function)
  Parameters:
    const AName: String - Unique action name
    Handler: TNotifyEvent - Callback that executes the command
    Primary: TMenuItem - Menu item supplying the command defaults
    const Clients: array of TComponent - Additional buttons and menu items for the same command
    Requirement: TCommandRequirement - Condition required to enable the command
  Notes:
    Create one action from the primary menu item and attach its other controls. Preserve each client's
    presentation and any alternate menu shortcut. Return the shared action.
  =========================================================================== }
function TRibbonContext.BindCommand(const AName: String; Handler: TNotifyEvent;
  Primary: TMenuItem; const Clients: array of TComponent; Requirement: TCommandRequirement): TAction;
var
  A: TAction;
  Client: TComponent;
  Title, Help: String;
  Icon, Group: Integer;
  Key: TShortCut;
  B: TSpeedButton;
  M: TMenuItem;
  Split: TSplitButton;
  WasVisible: Boolean;
begin
  A := NewAction(AName, Handler, Requirement);
  Result := A;
  A.Tag := Primary.Tag;
  A.Checked := Primary.Checked;
  A.AutoCheck := Primary.AutoCheck;
  A.GroupIndex := Primary.GroupIndex;
  A.Visible := Primary.Visible;
  A.Caption := Primary.Caption;
  A.Hint := Primary.Hint;
  A.ShortCut := Primary.ShortCut;
  A.ImageIndex := Primary.ImageIndex;
  A.Enabled := Primary.Enabled;
  Primary.Action := A;
  for Client in Clients do
    if Client is TSpeedButton then
    begin
      B := TSpeedButton(Client);
      Title := B.Caption;
      Help := B.Hint;
      Icon := B.ImageIndex;
      Group := B.GroupIndex;
      B.Action := A;
      B.GroupIndex := Group;
      if Group <> 0 then B.Down := A.Checked;
      B.Caption := Title;
      B.Hint := Help;
      B.ImageIndex := Icon;
    end
    else if Client is TSplitButton then
    begin
      Split := TSplitButton(Client);
      Title := Split.Caption;
      Help := Split.Hint;
      Icon := Split.ImageIndex;
      Split.Action := A;
      Split.Caption := Title;
      Split.Hint := Help;
      Split.ImageIndex := Icon;
    end
    else if Client is TCheckBox then
    begin
      Title := TCheckBox(Client).Caption;
      Help := TCheckBox(Client).Hint;
      TCheckBox(Client).Action := A;
      TCheckBox(Client).Caption := Title;
      TCheckBox(Client).Hint := Help;
    end
    else if Client is TMenuItem then
    begin
      M := TMenuItem(Client);
      Title := M.Caption;
      Help := M.Hint;
      Icon := M.ImageIndex;
      Key := M.ShortCut;
      WasVisible := M.Visible;
      M.Action := A;
      M.Caption := Title;
      M.Hint := Help;
      M.ImageIndex := Icon;
      M.ShortCut := Key;
      M.Visible := WasVisible;
    end
    else
      raise EArgumentException.Create(AName + ' cannot bind ' + Client.Name);
end;

{ ===========================================================================
  TRibbonContext.BindCheckBox  (procedure)
  Parameters:
    const AName: String - Unique action name
    Box: TCheckBox - Checkbox that displays and invokes the command
    Handler: TNotifyEvent - Callback that handles a toggle
    Requirement: TCommandRequirement - Condition required to enable the command
  Notes:
    Create a command for a checkbox that has no primary menu item. Copy its label, hint and initial
    check mark before linking it.
  =========================================================================== }
procedure TRibbonContext.BindCheckBox(const AName: String; Box: TCheckBox;
  Handler: TNotifyEvent; Requirement: TCommandRequirement);
var
  A: TAction;
begin
  A := NewAction(AName, Handler, Requirement);
  A.Caption := Box.Caption;
  A.Hint := Box.Hint;
  A.Checked := Box.Checked;
  Box.Action := A;
end;

{ ===========================================================================
  TRibbonContext.BindMenu  (procedure)
  Parameters:
    Item: TMenuItem - Menu item to bind
    Handler: TNotifyEvent - Callback invoked by the action
    Requirement: TCommandRequirement - Condition required to enable the command
  Notes:
    Bind a single menu item using its component name to generate the action name.
  =========================================================================== }
procedure TRibbonContext.BindMenu(Item: TMenuItem; Handler: TNotifyEvent; Requirement: TCommandRequirement);
begin
  BindCommand('act_' + Item.Name, Handler, Item, [], Requirement);
end;

{ ===========================================================================
  TRibbonContext.ShowCommand  (procedure)
  Parameters:
    Item: TMenuItem - Menu item identifying the command
    Show: Boolean - True to show the command
  Notes:
    Show or hide all clients of a shared action. Update the item directly if it has no action yet.
  =========================================================================== }
class procedure TRibbonContext.ShowCommand(Item: TMenuItem; Show: Boolean);
begin
  if Item.Action is TCustomAction then
    TCustomAction(Item.Action).Visible := Show
  else
    Item.Visible := Show;
end;

{ ===========================================================================
  TRibbonContext.CheckCommand  (procedure)
  Parameters:
    Item: TMenuItem - Menu item identifying the command
    Checked: Boolean - True when the option is selected
  Notes:
    Set the check mark on the shared action, or directly on an unbound menu item.
  =========================================================================== }
class procedure TRibbonContext.CheckCommand(Item: TMenuItem; Checked: Boolean);
begin
  if Item.Action is TCustomAction then
    TCustomAction(Item.Action).Checked := Checked
  else
    Item.Checked := Checked;
end;

{ ===========================================================================
  TRibbonContext.EnableCommand  (procedure)
  Parameters:
    Item: TMenuItem - Menu item identifying the command
    Available: Boolean - True when the command can run
  Notes:
    Update command availability for all linked controls, including a menu item still awaiting its action
    during startup.
  =========================================================================== }
class procedure TRibbonContext.EnableCommand(Item: TMenuItem; Available: Boolean);
begin
  { Some menu state is set before the form has finished attaching actions. }
  if Item.Action is TCustomAction then
    TCustomAction(Item.Action).Enabled := Available
  else
    Item.Enabled := Available;
end;

{ ===========================================================================
  TRibbonContext.BindGrid  (procedure)
  Parameters:
    SnapMenu: TMenuItem - Snap menu item
    GridMenu: TMenuItem - Grid visibility menu item
    SnapButton: TSpeedButton - Ribbon snap button
    PositionSnap: TSpeedButton - Position bar snap button
    GridButton: TSpeedButton - Ribbon grid visibility button
    ToggleSnap: TNotifyEvent - Toggles snapping
    ToggleGrid: TNotifyEvent - Toggles grid visibility
  Notes:
    Connect the grid visibility and snap commands to their menus, ribbon buttons and position bar
    controls.
  =========================================================================== }
procedure TRibbonContext.BindGrid(SnapMenu, GridMenu: TMenuItem; SnapButton,
  PositionSnap, GridButton: TSpeedButton; ToggleSnap, ToggleGrid: TNotifyEvent);
begin
  FSnap := BindCommand('actSnap', ToggleSnap, SnapMenu, [SnapButton, PositionSnap]);
  FGrid := BindCommand('actGrid', ToggleGrid, GridMenu, [GridButton]);
end;

{ ===========================================================================
  TRibbonContext.BindGridSizes  (procedure)
  Parameters:
    SizeButton: TSpeedButton - Button displaying the current spacing
    UpButton: TSpeedButton - Button for the next larger preset
    CycleButton: TSpeedButton - Position bar button for finer spacings
    ShowMenu: TNotifyEvent - Opens the spacing menu
    Changed: TGridChanged - Refreshes the view after a change
  Notes:
    Create the spacing commands and keep the callback used to refresh the display after a grid change.
  =========================================================================== }
procedure TRibbonContext.BindGridSizes(SizeButton, UpButton, CycleButton: TSpeedButton;
  ShowMenu: TNotifyEvent; Changed: TGridChanged);

  { ===========================================================================
    TRibbonContext.BindGridSizes.BindButton  (function)
    Parameters:
      const ActionName: String - Unique action name
      Button: TSpeedButton - Grid control to bind
      Handler: TNotifyEvent - Callback for this grid operation
    Notes:
      Create the grid button's action using its existing appearance and return the action for later
      updates.
    =========================================================================== }
  function BindButton(const ActionName: String; Button: TSpeedButton; Handler: TNotifyEvent): TAction;
  begin
    Result := NewAction(ActionName, Handler);
    Result.Caption := Button.Caption;
    Result.Hint := Button.Hint;
    Result.ImageIndex := Button.ImageIndex;
    Button.Action := Result;
  end;

begin
  FGridChanged := Changed;
  FGridSize := BindButton('actGridSize', SizeButton, ShowMenu);
  FGridUp := BindButton('actGridSizeUp', UpButton, @GridUp);
  FGridCycle := BindButton('actGridCycle', CycleButton, @GridCycle);
end;

{ The ribbon advances to the next larger preset and wraps to the smallest. }
{ ===========================================================================
  TRibbonContext.GridUp  (procedure)
  Parameters:
    Sender: TObject - Grid increase action
  Notes:
    Select the next larger grid preset. Wrap to the smallest preset after the largest and refresh the
    grid controls.
  =========================================================================== }
procedure TRibbonContext.GridUp(Sender: TObject);
var
  V: TSchematicView;
  Current: Double;
  Size, NextSize: Integer;
begin
  V := View;
  if (V = nil) or (V.Sheet = nil) then Exit;
  Current := V.GridMm;
  NextSize := GridSizeMM[Low(GridSizeMM)];
  for Size in GridSizeMM do
    if Size / 1000 > Current + 0.0005 then
    begin
      NextSize := Size;
      Break;
    end;
  V.GridMm := NextSize / 1000;
  FGridChanged();
end;

{ The position bar cycles towards finer grid spacings. }
{ ===========================================================================
  TRibbonContext.GridCycle  (procedure)
  Parameters:
    Sender: TObject - Position bar grid action
  Notes:
    Advance the active sheet to the next finer grid setting and notify the window of the change.
  =========================================================================== }
procedure TRibbonContext.GridCycle(Sender: TObject);
var
  V: TSchematicView;
begin
  V := View;
  if (V = nil) or (V.Sheet = nil) then Exit;
  V.GridMm := NextGridUnits(V.Sheet.Snap.Grid) / UNITS_PER_MM;
  FGridChanged();
end;

{ ===========================================================================
  TRibbonContext.RefreshGrid  (procedure)
  Parameters:
    HaveSheet: Boolean - True when a sheet is available for editing
  Notes:
    Display the current spacing in the appropriate units and synchronize the snap and grid actions with
    the view.
  =========================================================================== }
procedure TRibbonContext.RefreshGrid(HaveSheet: Boolean);
var
  Units: Integer;
begin
  FGridSize.Enabled := HaveSheet;
  FGridUp.Enabled := HaveSheet;
  FGridCycle.Enabled := HaveSheet;
  if HaveSheet then
    Units := View.Sheet.Options.Units
  else
    Units := EditDefaults.Units;
  FGridSize.Caption := Format(rsGrid, [LengthText(View.GridMm, Units)]);
  FSnap.Enabled := HaveSheet;
  FSnap.Checked := HaveSheet and View.SnapEnabled;
  FGrid.Enabled := HaveSheet;
  FGrid.Checked := HaveSheet and View.ShowGrid;
end;

{ ===========================================================================
  TRibbonContext.RefreshAvailability  (procedure)
  Parameters:
    HasDesign: Boolean - True when the current document has a design
  Notes:
    Evaluate design, sheet and selection requirements against the current view and update the affected
    commands.
  =========================================================================== }
procedure TRibbonContext.RefreshAvailability(HasDesign: Boolean);
var
  Current: TSchematicView;
  HasSheet: Boolean;

  { ===========================================================================
    TRibbonContext.RefreshAvailability.SetAvailable  (procedure)
    Parameters:
      Requirement: TCommandRequirement - Group of actions to update
      Available: Boolean - True to enable the group
    Notes:
      Set the enabled state of every action registered for one requirement.
    =========================================================================== }
  procedure SetAvailable(Requirement: TCommandRequirement; Available: Boolean);
  var
    A: TAction;
  begin
    for A in FRequiredActions[Requirement] do
      A.Enabled := Available;
  end;

begin
  Current := View;
  HasSheet := HasDesign and (Current <> nil) and (Current.Sheet <> nil);
  SetAvailable(crDesign, HasDesign);
  SetAvailable(crSheet, HasSheet);
  SetAvailable(crSelection, HasSheet and (Current.SelectedCount > 0));
end;

{ ===========================================================================
  TRibbonContext.BindTool  (procedure)
  Parameters:
    Button: TSpeedButton - Optional tool button
    Tool: TViewTool - Drawing tool identified by the action tag
    Menu: TMenuItem - Optional menu item supplying the caption and shortcut
    Group: Integer - Local group for mutually exclusive buttons
  Notes:
    Reuse the action for a drawing tool or create it on first use. Link the supplied menu item and
    button and track the button until it is freed.
  =========================================================================== }
procedure TRibbonContext.BindTool(Button: TSpeedButton; Tool: TViewTool; Menu: TMenuItem; Group: Integer);
var
  A: TAction;
  Title: String;
  Icon: Integer;
begin
  A := FTools[Tool];
  if A = nil then
  begin
    A := NewAction('act' + GetEnumName(TypeInfo(TViewTool), Ord(Tool)), FExecuteTool);
    A.Tag := Ord(Tool);
    if Button <> nil then
    begin
      A.Hint := Button.Hint;
      A.Caption := Button.Caption;
    end
    else
      A.Hint := Menu.Hint;
    FTools[Tool] := A;
  end;
  if Menu <> nil then
  begin
    A.Caption := Menu.Caption;
    A.ShortCut := Menu.ShortCut;
    Menu.Tag := A.Tag;
    Menu.OnClick := nil;
    Menu.Action := A;
    if Tool <> vtSelect then
    begin
      Menu.GroupIndex := 2;
      Menu.RadioItem := True;
    end;
  end;
  if Button = nil then Exit;
  Title := Button.Caption;
  Icon := Button.ImageIndex;
  SetLength(FButtons, Length(FButtons) + 1);
  FButtons[High(FButtons)] := Button;
  Button.FreeNotification(Self);
  Button.Tag := A.Tag;
  Button.OnClick := nil;
  Button.Action := A;
  Button.Caption := Title;
  Button.ImageIndex := Icon;
  Button.GroupIndex := Group;
  Button.AllowAllUp := True;
end;

{ ===========================================================================
  TRibbonContext.Notification  (procedure)
  Parameters:
    AComponent: TComponent - Component whose lifetime changed
    Operation: TOperation - Component insertion or removal notification
  Notes:
    Remove destroyed tool buttons from the refresh list so closing a frame cannot leave a dangling
    control reference.
  =========================================================================== }
procedure TRibbonContext.Notification(AComponent: TComponent; Operation: TOperation);
var
  i: Integer;
begin
  inherited Notification(AComponent, Operation);
  if Operation = opRemove then
    for i := High(FButtons) downto 0 do
      if FButtons[i] = AComponent then Delete(FButtons, i, 1);
end;

{ ===========================================================================
  TRibbonContext.RefreshTools  (procedure)
  Parameters:  none
  Notes:
    Match the tool actions and button states to the active view. Restore the pressed state when a click
    on the current tool released its button.
  =========================================================================== }
procedure TRibbonContext.RefreshTools;
var
  T: TViewTool;
  Active: TViewTool;
  Button: TSpeedButton;
begin
  Active := View.Tool;
  for T := Low(TViewTool) to High(TViewTool) do
    if FTools[T] <> nil then
      FTools[T].Checked := T = Active;
  { LCL toggles Down before executing even when clicking the active tool again. }
  for Button in FButtons do
    Button.Down := Button.Tag = Ord(Active);
end;

end.
