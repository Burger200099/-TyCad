// SPDX-License-Identifier: LGPL-2.1-or-later
{ The property frame of a placed symbol, and of the symbol being placed: TinyCAD's symbol tool options (CEditDlgMethodEdit, IDD_METHOD) as ribbon controls.
    sbRotateSymbol   a click turns the symbol Up > Right > Down > Left; its arrow drops down the menu of the four directions and Mirror
    edRef            the reference (U?)                                  sym.ref
    edSymbolText     the text of a symbol text (its Name field)          symtext.text
    sbShowRef        whether the reference is shown                       sym.showref
    sbShowPowerPins  whether the power pins are shown                     sym.showpower
    sbAllowResize    whether the symbol may be resized                    sym.canscale
    sbParameterList  split button: its left part switches "show the list of the symbol's parameters whenever a symbol is selected" on and off (Checked, AutoShow);
                     its arrow drops the list down once (TfrmSymbolPropList)
  The property binder supplies the editors. Each frame owns its rotation, mirror and parameter actions.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit qsymbols;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Menus, Buttons, StdCtrls, QPropbase, CSplitButton,
  ActnList, URibbonContext, Fsharedctls, UDrawingObjects, FSymDDD;

type
  TSymbolGetEvent = function(Sender: TObject): TMethodArray of object;
  TSymbolChangeEvent = procedure(Sender: TObject; ABefore: Boolean) of object;
  TSymbolValue = function(ATag: Integer; const AName: String): String of object;
  TSymbolCommit = procedure(ATag: Integer; const AName, AValue: String) of object;

  { TfmPropSymbols }

  TfmPropSymbols = class(TfmPropertyBase)
    edRef: TEdit;
    edSymbolText: TEdit;
    miMirror: TMenuItem;
    miSep1: TMenuItem;
    miRight: TMenuItem;
    miLeft: TMenuItem;
    miDown: TMenuItem;
    miUp: TMenuItem;
    pmRotate: TPopupMenu;
    sbRotateSymbol: TSplitButton;
    sbAllowResize: TSpeedButton;
    sbShowRef: TSpeedButton;
    sbShowPowerPins: TSpeedButton;
    sbParameterList: TSplitButton;
    procedure sbRotateSymbolClick(Sender: TObject);
    procedure ListBefore(Sender: TObject);
    procedure ListAfter(Sender: TObject);
    procedure MenuDirectionClick(Sender: TObject);
    procedure MenuMirrorClick(Sender: TObject);
    procedure ParametersClick(Sender: TObject);
    procedure DropParameters(AAnchor: TControl);
    procedure AutoShowClick(Sender: TObject);
  private
    FTagBase: Integer;
    FRead: TSymbolValue;
    FCommit: TSymbolCommit;
    FOnGetSymbol: TSymbolGetEvent;
    FOnParameterChange: TSymbolChangeEvent;
    FOnAutoShowChange: TNotifyEvent;
    FList: TfrmSymbolPropList;      // the parameter list dropped down by sbParameterList (made when first needed)
  public
    procedure AfterCreate; override;
    procedure Connect(Context: TRibbonContext; TagBase: Integer; ReadValue: TSymbolValue;
      Commit: TSymbolCommit);
    { drops the list of the parameters down (when it is not open, and there is a symbol to list) }
    procedure ShowParameters(AAnchor: TControl = nil);
    { whether the list is shown by itself when a symbol is selected: the checked state of the parameter button }
    function GetAutoShow: Boolean;
    procedure SetAutoShow(AValue: Boolean);
    property AutoShow: Boolean read GetAutoShow write SetAutoShow;
    { the parameter button was switched on or off by a click (the owner keeps the state for the next frame) }
    property OnAutoShowChange: TNotifyEvent read FOnAutoShowChange write FOnAutoShowChange;
    { Show the current direction and mirror state in the menu and button hint. }
    procedure ShowDirection(const ADirName: String; AMirror: Boolean);
    { the symbol whose parameters the list shows (the one being placed or the one selected); nil when there is none (the owner says why) }
    property OnGetSymbol: TSymbolGetEvent read FOnGetSymbol write FOnGetSymbol;
    { a parameter is about to change (ABefore) or has changed: the owner makes it an undo step }
    property OnParameterChange: TSymbolChangeEvent read FOnParameterChange write FOnParameterChange;
    { the drop-down list of the symbol's parameters (nil until it was first opened) }
    property ParameterList: TfrmSymbolPropList read FList;
    procedure ControlsHidden(const AHidden: array of TControl); override;
  end;

implementation


uses UStrings, UProps, consts;

{$R *.lfm}

{ TfmPropSymbols }

{ ===========================================================================
  MirrorWords  (function)
  Parameters:
    AMirror: Boolean - True when the symbol is mirrored
  Notes:
    Return the translated mirror indicator for the rotation hint, or an empty string for an unmirrored
    symbol.
  =========================================================================== }
function MirrorWords(AMirror: Boolean): String;
begin
  if AMirror then
    Result := rsMirrored
  else
    Result := '';
end;

{ ===========================================================================
  TfmPropSymbols.AfterCreate  (procedure)
  Parameters:  none
  Notes:
    Gives the buttons the shared pictures (and shows their hints), attaches the menu items and the parameter list button to the frame's events (they have no handlers in the designer, so the form file stays as it was drawn).
  =========================================================================== }
procedure TfmPropSymbols.AfterCreate;
var
  i: Integer;
begin
  { the pictures: the form file names frmSharedControls.ilSpeedBtn, which only the designer can resolve (the shared form is not there when this frame is read), so the
    buttons get it here; a control with a hint shows it }
  for i := 0 to ComponentCount - 1 do
  begin
    if (Components[i] is TSpeedButton) and (TSpeedButton(Components[i]).Images = nil) then
      TSpeedButton(Components[i]).Images := frmSharedControls.ilSpeedBtn;
    if (Components[i] is TSplitButton) and (TSplitButton(Components[i]).Images = nil) then
      TSplitButton(Components[i]).Images := frmSharedControls.ilSpeedBtn;
    if (Components[i] is TControl) and (TControl(Components[i]).Hint <> '') then
      TControl(Components[i]).ShowHint := True;
  end;
end;

{ ===========================================================================
  TfmPropSymbols.Connect  (procedure)
  Parameters:
    Context: TRibbonContext - Window context that registers the frame actions
    TagBase: Integer - Property tag base identifying the tool or selection
    ReadValue: TSymbolValue - Reads a named property from that target
    Commit: TSymbolCommit - Applies a named property to that target
  Notes:
    Bind rotation, direction, mirror and parameter actions to this frame. Keep the placement tool and
    selection on separate property targets.
  =========================================================================== }
procedure TfmPropSymbols.Connect(Context: TRibbonContext; TagBase: Integer;
  ReadValue: TSymbolValue; Commit: TSymbolCommit);

  { ===========================================================================
    TfmPropSymbols.Connect.BindItem  (procedure)
    Parameters:
      Item: TMenuItem - Menu item to connect
      Direction: Integer - Clockwise direction index, ignored for Mirror
      Handler: TNotifyEvent - Callback that applies the choice
    Notes:
      Create a frame-owned menu action. Direction choices use radio marks and Mirror remains an
      independent toggle.
    =========================================================================== }
  procedure BindItem(Item: TMenuItem; Direction: Integer; Handler: TNotifyEvent);
  var
    A: TAction;
  begin
    Item.Tag := Direction;
    Item.RadioItem := Item <> miMirror;
    A := Context.NewFrameAction(Self, Item, Handler);
    A.Caption := Item.Caption;
    A.Hint := Item.Hint;
    Item.Action := A;
  end;

begin
  FTagBase := TagBase;
  FRead := ReadValue;
  FCommit := Commit;
  Context.BindFrameButton(Self, sbRotateSymbol, @sbRotateSymbolClick);
  Context.BindFrameButton(Self, sbParameterList, @AutoShowClick);
  BindItem(miUp, 0, @MenuDirectionClick);
  BindItem(miRight, 1, @MenuDirectionClick);
  BindItem(miDown, 2, @MenuDirectionClick);
  BindItem(miLeft, 3, @MenuDirectionClick);
  BindItem(miMirror, 0, @MenuMirrorClick);
end;

{ ===========================================================================
  TfmPropSymbols.sbRotateSymbolClick  (procedure)
  Parameters:
    Sender: TObject - Rotate action
  Notes:
    Read the current symbol direction and advance one quarter turn clockwise, wrapping from Left to Up.
  =========================================================================== }
procedure TfmPropSymbols.sbRotateSymbolClick(Sender: TObject);
var
  Next: Integer;
begin
  Next := (ChoiceIndex(PropDirRotation, FRead(FTagBase, 'sym.dir')) + 1) mod ChoiceCount(PropDirRotation);
  FCommit(FTagBase, 'sym.dir', ChoiceText(PropDirRotation, Next));
end;

{ ===========================================================================
  TfmPropSymbols.MenuDirectionClick  (procedure)
  Parameters:
    Sender: TObject - Action whose tag identifies the clockwise direction
  Notes:
    Translate the direction index into its property value and apply it to the tool or selection.
  =========================================================================== }
procedure TfmPropSymbols.MenuDirectionClick(Sender: TObject);
begin
  FCommit(FTagBase, 'sym.dir', ChoiceText(PropDirRotation, TComponent(Sender).Tag));
end;

{ ===========================================================================
  TfmPropSymbols.MenuMirrorClick  (procedure)
  Parameters:
    Sender: TObject - Mirror action
  Notes:
    Invert the current mirror property on the symbol being placed or the selected symbols.
  =========================================================================== }
procedure TfmPropSymbols.MenuMirrorClick(Sender: TObject);
begin
  FCommit(FTagBase, 'sym.mirror', IntToStr(Ord(FRead(FTagBase, 'sym.mirror') <> '1')));
end;

{ ===========================================================================
  TfmPropSymbols.ParametersClick  (procedure)
  Parameters:
    Sender: TObject
  Notes:
    Drops the parameter list (TfrmSymbolPropList) down below the button, for the symbols the owner names (OnGetSymbol: the selected ones, or the one being placed); a click while it is open closes it. The list is made here the
    first time, and its changes are passed on through OnParameterChange.
  =========================================================================== }
procedure TfmPropSymbols.ParametersClick(Sender: TObject);
begin
  DropParameters(sbParameterList);
end;

{ the list drops from AAnchor (a button that is on the screen) }
{ ===========================================================================
  TfmPropSymbols.DropParameters  (procedure)
  Parameters:
    AAnchor: TControl - Visible control below which to position the dropdown
  Notes:
    Open or close the parameter list at the supplied anchor. Create the list only when there are symbols
    to display.
  =========================================================================== }
procedure TfmPropSymbols.DropParameters(AAnchor: TControl);
var
  M: TMethodArray;
begin
  if FList = nil then
  begin
    FList := TfrmSymbolPropList.Create(Self);
    FList.OnBeforeChange := @ListBefore;
    FList.OnAfterChange := @ListAfter;
  end;
  if FList.Visible then
  begin
    FList.Close;
    Exit;
  end;
  if FList.JustClosed then
    Exit;
  SetLength(M, 0);
  if Assigned(FOnGetSymbol) then
    M := FOnGetSymbol(Self);
  if Length(M) = 0 then
    Exit;
  FList.AttachMany(M);
  FList.Popup(AAnchor);
end;

{ ===========================================================================
  TfmPropSymbols.ShowParameters  (procedure)
  Parameters:
    AAnchor: TControl - Optional visible control under which the dropdown should open
  Notes:
    Show the parameter list unless it is already open or has just closed. Use the frame's parameter
    button when no other anchor is supplied.
  =========================================================================== }
procedure TfmPropSymbols.ShowParameters(AAnchor: TControl);
begin
  if (FList <> nil) and FList.Visible then
    Exit;
  if AAnchor = nil then
    AAnchor := sbParameterList;
  DropParameters(AAnchor);
end;

{ ===========================================================================
  TfmPropSymbols.GetAutoShow  (function)
  Parameters:  none
  Notes:
    Return whether selecting a symbol should open its parameter list automatically.
  =========================================================================== }
function TfmPropSymbols.GetAutoShow: Boolean;
begin
  Result := sbParameterList.Checked;
end;

{ ===========================================================================
  TfmPropSymbols.SetAutoShow  (procedure)
  Parameters:
    AValue: Boolean - True to enable automatic display
  Notes:
    Keep the parameter action and split button in sync without opening the list.
  =========================================================================== }
procedure TfmPropSymbols.SetAutoShow(AValue: Boolean);
begin
  TCustomAction(sbParameterList.Action).Checked := AValue;
  sbParameterList.Checked := AValue;
end;

{ ===========================================================================
  TfmPropSymbols.AutoShowClick  (procedure)
  Parameters:
    Sender: TObject - the parameter action
  Notes:
    The left part of the parameter button: on, the list opens now and with every symbol selected from now on; off, the list closes and stays closed until the arrow is used.
  =========================================================================== }
procedure TfmPropSymbols.AutoShowClick(Sender: TObject);
begin
  AutoShow := not AutoShow;
  if Assigned(FOnAutoShowChange) then
    FOnAutoShowChange(Self);
  if sbParameterList.Checked then
    ShowParameters
  else if (FList <> nil) and FList.Visible then
    FList.Close;
end;

{ ===========================================================================
  TfmPropSymbols.ListBefore  (procedure)
  Parameters:
    Sender: TObject - Parameter list starting the edit
  Notes:
    Notify the owner before a parameter edit so it can capture the undo state.
  =========================================================================== }
procedure TfmPropSymbols.ListBefore(Sender: TObject);
begin
  if Assigned(FOnParameterChange) then
    FOnParameterChange(Self, True);
end;

{ ===========================================================================
  TfmPropSymbols.ListAfter  (procedure)
  Parameters:
    Sender: TObject - Parameter list that completed the edit
  Notes:
    Notify the owner after a parameter edit so it can finish the change and refresh the view.
  =========================================================================== }
procedure TfmPropSymbols.ListAfter(Sender: TObject);
begin
  if Assigned(FOnParameterChange) then
    FOnParameterChange(Self, False);
end;

{ ===========================================================================
  TfmPropSymbols.ShowDirection  (procedure)
  Parameters:
    const ADirName: String - Up, Down, Left or Right ('' when a mixed selection has no one direction)
    AMirror: Boolean - the symbol is mirrored
  Notes:
    Ticks the direction in the menu (as radio items), the Mirror item, and tells the direction in the hint of the rotate button.
  =========================================================================== }
procedure TfmPropSymbols.ShowDirection(const ADirName: String; AMirror: Boolean);
begin
  TRibbonContext.CheckCommand(miUp, ADirName = 'Up');
  TRibbonContext.CheckCommand(miRight, ADirName = 'Right');
  TRibbonContext.CheckCommand(miDown, ADirName = 'Down');
  TRibbonContext.CheckCommand(miLeft, ADirName = 'Left');
  TRibbonContext.CheckCommand(miMirror, AMirror);
  TCustomAction(miMirror.Action).Caption := rsMirror2;
  TCustomAction(sbRotateSymbol.Action).Hint := rsRotateSymbolUpRightDown;
  if ADirName <> '' then
    TCustomAction(sbRotateSymbol.Action).Hint := Format(rsNow, [rsRotateSymbolUpRightDown, ADirName, MirrorWords(AMirror)]);
  sbRotateSymbol.ShowHint := True;
end;

{ ===========================================================================
  TfmPropSymbols.ControlsHidden  (procedure)
  Parameters:
    const AHidden: array of TControl - Controls omitted for this selection
  Notes:
    Narrow the pane to the reference field when the symbol text editor is hidden.
  =========================================================================== }
procedure TfmPropSymbols.ControlsHidden(const AHidden: array of TControl);
begin
  inherited;
  if not edSymbolText.Visible then
    Self.Width := edRef.Left + edRef.Width + Scale96toForm(8);
end;

end.
