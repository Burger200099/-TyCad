// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Part pane of the View ribbon (TfmPart): the part of the selected symbol, its picture, the list of its objects and where each is drawn, and the button for the chosen one.
    lbPartTitle     the part's name and reference
    pbPartGlyph     the symbol of the chosen object
    lbPartObject    the chosen object, its kind and form
    cbPartObjects   every object of the part, and where it is drawn
    spGoTo          the ribbon context's PartGo action: Goto for a drawn object (a plain button: DropDownVisible off; IMG_PART_GOTO), Place for an unused one
                    (IMG_PART_PLACE; its arrow drops pmGoTo); image on top (sbGlyphTop)
    pmGoTo          miPlaceOnClipboard: the ribbon context's PartCopy action (the symbol of the unused object on the clipboard, to paste on another sheet)

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QPart;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Menus, CSplitButton, QPropBase, UDrawingObjects, UPartsDb, UPartPreview, URibbonContext, FSharedCtls;

type

  TPartCtx = record
    Valid: Boolean;
    UID, Name, Ref, ObjName: String;
    SymbolIds: array of Integer;       // the symbols that make up the device while its reference is not numbered yet (CB?) and says nothing about which device it is
    Doc: TObject;                      // the document it was chosen in
  end;

  { one line of the Part ribbon's list: an object of the part and where it is drawn }
  TPartItem = record
    ObjectID: Int64;
    Name, Kind, Form: String;
    Placed: Boolean;
    Sheet, Line: Integer;              // 0-based sheet, ladder line (0 = none)
    Obj: TDrawMethod;
    Text: String;                      // the line as listed
  end;
  TPartItemArray = array of TPartItem;

  { TfmPart }

  TfmPart = class(TfmPropertyBase)
    cbPartObjects: TComboBox;
    lbPartObject: TLabel;
    lbPartTitle: TLabel;
    miPlaceOnClipboard: TMenuItem;
    pbPartGlyph: TPaintBox;
    pmGoTo: TPopupMenu;
    spGoTo: TSplitButton;
  private
    FContext: TRibbonContext;
    FPartCtx: TPartCtx;
    FPartItems: TPartItemArray;
    FPartPicture: TSymbolPreview;
    FFilling: Boolean;
    procedure PartGlyphPaint(Sender: TObject);
    procedure PartObjectChange(Sender: TObject);
    procedure ShowChosenPartObject;
    function PartItemsOf(PL: TPartsLibrary; Idx: Integer): TPartItemArray;
  public
    destructor Destroy; override;
    procedure Connect(AContext: TRibbonContext);
    procedure LoadPart(const Part: TPartCtx);
    procedure Pick(Index: Integer);
    function State: String;
    property Items: TPartItemArray read FPartItems;
    function SelectedIndex: Integer;
    procedure ControlsHidden(const AHidden: array of TControl); override;
    procedure DoShow; override;
  end;

implementation

uses UStrings, UContacts, StrUtils;

{$R *.lfm}

{ ===========================================================================
  TfmPart.Connect  (procedure)
  Parameters:
    AContext: TRibbonContext - Window context providing the active view, libraries and part action
  Notes:
    Initialize the part preview, object list and shared Go To or Place command when the pane is first
    needed.
  =========================================================================== }
procedure TfmPart.Connect(AContext: TRibbonContext);
begin
  FContext := AContext;
  FPartPicture := TSymbolPreview.Create;
  AfterCreate;
  lbCaption.Caption := rsPartRibbon;
  lbPartTitle.Caption := '';
  lbPartObject.Caption := '';
  pbPartGlyph.OnPaint := @PartGlyphPaint;
  pbPartGlyph.Hint := rsThePictureOfThe;
  pbPartGlyph.ShowHint := True;
  cbPartObjects.Style := csDropDownList;
  cbPartObjects.Width := Scale96ToForm(310);
  cbPartObjects.OnChange := @PartObjectChange;
  cbPartObjects.Hint := rsEveryObjectOfThePart;
  cbPartObjects.ShowHint := True;
  spGoTo.Action := FContext.PartGo;
  spGoTo.ShowHint := True;
  spGoTo.ImageIndex := IMG_PART_GOTO;
  spGoTo.DropDownVisible := False;      { (Goto: a plain button; Place shows the arrow with Place on Clipboard) }
  miPlaceOnClipboard.Action := FContext.PartCopy;
end;

{ ===========================================================================
  TfmPart.Destroy  (destructor)
  Parameters:  none
  Notes:
    Release the symbol preview before the inherited frame destructor frees its controls.
  =========================================================================== }
destructor TfmPart.Destroy;
begin
  FPartPicture.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TfmPart.SelectedIndex  (function)
  Parameters:  none
  Notes:
    Return the zero-based index of the chosen part object, or minus one when the list has no selection.
  =========================================================================== }
function TfmPart.SelectedIndex: Integer;
begin
  Result := cbPartObjects.ItemIndex;
end;

{ ===========================================================================
  TfmPart.PartItemsOf  (function)
  Parameters:
    PL: TPartsLibrary - Library containing the part
    Idx: Integer - Zero-based part index in that library
  Notes:
    Return the objects available for this part, including information about objects already placed on
    the drawing.
  =========================================================================== }
function TfmPart.PartItemsOf(PL: TPartsLibrary; Idx: Integer): TPartItemArray;
var
  Objs: TObjectRefArray;
  Placed: TPlacedObjectArray;
  i, k, N: Integer;
  Where: String;
  WholeDrawn: Boolean;
begin
  Result := nil;
  Objs := PL.PlaceableObjects(PL.Parts[Idx].ID);
  Placed := PlacedObjectsOf(FContext.View.Design, FPartCtx.UID, FPartCtx.Ref, FPartCtx.SymbolIds);
  WholeDrawn := FPartCtx.ObjName = '';
  for k := 0 to High(Placed) do
    if Placed[k].ObjectName = '' then
      WholeDrawn := True;
  SetLength(Result, Length(Objs) + Ord(WholeDrawn));
  N := 0;
  if WholeDrawn then
  begin
    Result[0].Name := rsWholeDevice;
    N := 1;
  end;
  for i := 0 to High(Objs) do
  begin
    Result[N + i].ObjectID := Objs[i].ID;
    Result[N + i].Name := Objs[i].Name;
    Result[N + i].Kind := Objs[i].Kind;
    if SameText(Objs[i].Kind, 'Contact') then
      Result[N + i].Form := PL.ContactForm(Objs[i].ID);
  end;
  for i := 0 to High(Result) do
  begin
    for k := 0 to High(Placed) do
      if SameText(Placed[k].ObjectName, Result[i].Name) or ((Result[i].ObjectID = 0) and (Placed[k].ObjectName = '')) then
      begin
        Result[i].Placed := True;
        Result[i].Sheet := Placed[k].Sheet;
        Result[i].Line := Placed[k].Line;
        Result[i].Obj := Placed[k].Obj;
        Break;
      end;
    if Result[i].Placed then
    begin
      if Result[i].Line > 0 then
        Where := Format(rsPageLine, [Result[i].Sheet + 1, Result[i].Line])
      else
        Where := Format(rsPageOnly, [Result[i].Sheet + 1]);
    end
    else
      Where := rsUnused;
    Result[i].Text := Result[i].Name;
    if Result[i].Form <> '' then
      Result[i].Text := Result[i].Text + ' (' + Result[i].Form + ')';
    Result[i].Text := Result[i].Text + '   ' + Where;
  end;
end;

{ ===========================================================================
  TfmPart.LoadPart  (procedure)
  Parameters:
    const Part: TPartCtx - Part identification and placement information for the current selection
  Notes:
    Fill the pane with the selected part and its available objects, then refresh the preview and command
    state.
  =========================================================================== }
procedure TfmPart.LoadPart(const Part: TPartCtx);
var
  PL: TPartsLibrary;
  Idx, i, Sel: Integer;
begin
  FFilling := True;
  try
    FPartCtx := Part;
    FPartItems := nil;
    cbPartObjects.Items.Clear;
    if not Part.Valid then
    begin
      FPartCtx := Default(TPartCtx);
      lbPartTitle.Caption := '';
      lbPartObject.Caption := '';
      FContext.PartGo.Caption := rsGoto;
      FContext.PartGo.Hint := '';
      FContext.PartGo.Enabled := False;
      FPartPicture.Clear;
      Exit;
    end;
    PL := FContext.LibraryFor(Part.UID);
    Idx := -1;
    if PL <> nil then
      Idx := PL.FindPart(Part.UID);
    lbPartTitle.Caption := FPartCtx.Name + '   ' + FPartCtx.Ref;
    if Idx >= 0 then
    begin
      FPartItems := PartItemsOf(PL, Idx);
      Sel := -1;
      for i := 0 to High(FPartItems) do
      begin
        cbPartObjects.Items.Add(FPartItems[i].Text);
        if SameText(FPartItems[i].Name, FPartCtx.ObjName) or ((FPartCtx.ObjName = '') and (FPartItems[i].ObjectID = 0)) then
          Sel := i;
      end;
      cbPartObjects.ItemIndex := Sel;
    end;
    cbPartObjects.Enabled := Idx >= 0;
    DoShow;      { (the list is filled: the frame sizes itself to it) }
    ShowChosenPartObject;
  finally
    FFilling := False;
  end;
end;

{ ===========================================================================
  TfmPart.ShowChosenPartObject  (procedure)
  Parameters:  none
  Notes:
    The picture, the name and the button of the Part page follow the object chosen in its list: Goto when it is drawn somewhere, Place when it is not ([unused]).
  =========================================================================== }
procedure TfmPart.ShowChosenPartObject;
var
  PL: TPartsLibrary;
  Idx: Integer;
  Xml: String;
  It: TPartItem;
begin
  PL := FContext.LibraryFor(FPartCtx.UID);
  if PL <> nil then
    Idx := PL.FindPart(FPartCtx.UID)
  else
    Idx := -1;
  Xml := '';
  if (Idx < 0) or (cbPartObjects.ItemIndex < 0) or (cbPartObjects.ItemIndex > High(FPartItems)) then
  begin
    lbPartObject.Caption := IfThen(Idx < 0, rsPartsLibraryNotOpen, '');
    FContext.PartGo.Enabled := False;
    FContext.PartGo.Caption := rsGoto;
    FContext.PartGo.Hint := '';
    spGoTo.ImageIndex := IMG_PART_GOTO;
    spGoTo.DropDownVisible := False;
    FPartPicture.Clear;
    pbPartGlyph.Invalidate;
    Exit;
  end;
  It := FPartItems[cbPartObjects.ItemIndex];
  if It.ObjectID = 0 then
    Xml := PL.SymbolXml(PL.Parts[Idx].ID)
  else
    Xml := PL.ObjectSymbolXml(PL.Parts[Idx].ID, It.ObjectID, It.Form);
  FPartPicture.SetXml(Xml, FPartCtx.Name);
  pbPartGlyph.Invalidate;
  lbPartObject.Caption := It.Name;
  if It.Kind <> '' then
    lbPartObject.Caption := It.Name + '  (' + It.Kind + IfThen(It.Form <> '', ', ' + It.Form, '') + ')';
  FContext.PartGo.Enabled := It.Placed or (Xml <> '');
  if It.Placed then
  begin
    FContext.PartGo.Caption := rsGoto;
    FContext.PartGo.Hint := rsShowWhereItIs;
    spGoTo.ImageIndex := IMG_PART_GOTO;
    spGoTo.DropDownVisible := False;
  end
  else
  begin
    FContext.PartGo.Caption := rsPlace;
    FContext.PartGo.Hint := rsPutItOnThePlaceArrow;
    spGoTo.ImageIndex := IMG_PART_PLACE;
    spGoTo.DropDownVisible := Xml <> '';
  end;
end;

{ ===========================================================================
  TfmPart.PartObjectChange  (procedure)
  Parameters:
    Sender: TObject - Part object selector
  Notes:
    Update the preview and command when the user selects another object. Ignore events while populating
    the list.
  =========================================================================== }
procedure TfmPart.PartObjectChange(Sender: TObject);
begin
  if not FFilling then ShowChosenPartObject;
end;

{ ===========================================================================
  TfmPart.PartGlyphPaint  (procedure)
  Parameters:
    Sender: TObject - Preview paint box
  Notes:
    Draw the current symbol preview in the available area of the paint box.
  =========================================================================== }
procedure TfmPart.PartGlyphPaint(Sender: TObject);
begin
  FPartPicture.Paint(pbPartGlyph.Canvas, Rect(0, 0, pbPartGlyph.Width, pbPartGlyph.Height));
end;

{ ===========================================================================
  TfmPart.Pick  (procedure)
  Parameters:
    Index: Integer - Zero-based position in the object list
  Notes:
    Select an object by index and refresh its preview. Ignore indices outside the list.
  =========================================================================== }
procedure TfmPart.Pick(Index: Integer);
begin
  if (Index >= 0) and (Index < cbPartObjects.Items.Count) then
  begin
    cbPartObjects.ItemIndex := Index;
    ShowChosenPartObject;
  end;
end;

{ ===========================================================================
  TfmPart.State  (function)
  Parameters:  none
  Notes:
    Return the pane visibility, labels, action state, preview status and list contents for scripted
    checks.
  =========================================================================== }
function TfmPart.State: String;
var
  i: Integer;
  L: String;
begin
  L := '';
  for i := 0 to cbPartObjects.Items.Count - 1 do
    L := L + IfThen(i > 0, '|', '') + cbPartObjects.Items[i];
  Result := 'visible=' + IntToStr(Ord(Visible)) + ' title=[' + lbPartTitle.Caption + '] object=[' + lbPartObject.Caption + '] button=[' + FContext.PartGo.Caption +
    '] enabled=' + IntToStr(Ord(FContext.PartGo.Enabled)) + ' dropdown=' + IntToStr(Ord(spGoTo.DropDownVisible)) + ' index=' + IntToStr(cbPartObjects.ItemIndex) + ' glyph=' + IntToStr(Ord(FPartPicture.HasSymbol)) + ' items=[' + L + ']';
end;

{ TfmPart }

{ ===========================================================================
  TfmPart.ControlsHidden  (procedure)
  Parameters:
    const AHidden: array of TControl - Controls omitted for this selection
  Notes:
    Pass the list of hidden controls to the property frame's standard layout handler.
  =========================================================================== }
procedure TfmPart.ControlsHidden(const AHidden: array of TControl);
begin
  inherited ControlsHidden(AHidden);
end;

{ ===========================================================================
  TfmPart.DoShow  (procedure)
  Parameters:  none
  Notes:
    Measure the object names and size the selector to accommodate the longest entry.
  =========================================================================== }
procedure TfmPart.DoShow;
var i, j, textlen: integer;
begin
  inherited DoShow;
  textlen := 0;
  for i := 0 to cbPartObjects.Items.Count - 1 do
    begin
      j := cbPartObjects.Canvas.TextExtent(cbPartObjects.Items[i]).Width;
      if j > textlen then
        textlen := j;
    end;
  cbPartObjects.Width := textlen + Scale96toForm(40);
  spGoTo.Left := cbPartObjects.Left + cbPartObjects.Width + Scale96toForm(8);
  Self.Width := spGoTo.Left + spGoTo.Width + Scale96toForm(4);
end;

end.

