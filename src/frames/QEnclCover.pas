// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Cover pane of the Enclosures ribbon: the enclosure cover chosen on the sheet (its enclosure, Change... to choose another, Layout or Stencil), buttons that
  add a penetration (16, 22, 30 mm, 1/16, 1/8, 1/4 DIN, a hole or a rectangle of any size), and the penetration chosen on the cover: its name (the legend),
  where its centre is (X and Y from the top left corner, cover units), its cutout (a hole or a rectangle of any size), its colour in the layout (these in the
  panel that drops down from Details, TfrmEnclDetailsDropDown), Delete; its
  legend plate (none, 1, 2 or 3 lines, one box each, or an emergency stop ring) and the part it is for (Link / Unlink). Labels and safety labels are added here too (Label, Safety...); Mirror makes a
  linked copy of the cover, Back view draws it from inside the door, DXF... saves its stencil.
  Every change is one undo step of the view (TSchematicView.BeginEnclEdit / EndEnclEdit).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QEnclCover;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Graphics, Menus,
  Buttons, Math, StrUtils, QPropBase, UView, UEnclosure, CSplitButton,
  ActnList, URibbonContext, FSharedCtls, FEnclDetailsDropDown;

const
  { the colours of a device face in the layout ($BBGGRR) and their names (cbColor) }
  ENCL_COLORS: array[0..7] of Cardinal = ($B0B0B0, $3CA03C, $3030D0, $30D0E0, $D06020, $F0F0F0, $303030, $2090F0);

type

  { TfrEnclCover }

  TfrEnclCover = class(TfmPropertyBase)

    btnChange: TButton;
    btnDxf: TButton;
    btnLink: TButton;
    btnUnlink: TButton;
    cbLegend: TComboBox;
    edLegend1: TEdit;
    edLegend2: TEdit;
    edLegend3: TEdit;
    lbLegend: TLabel;
    lbPart: TLabel;
    mi16mm: TMenuItem;
    mi22mm: TMenuItem;
    mi30mm: TMenuItem;
    miEighth: TMenuItem;
    miFourth: TMenuItem;
    miHole: TMenuItem;
    miRect: TMenuItem;
    miRotSq: TMenuItem;
    miRotPistol: TMenuItem;
    miSixteenth: TMenuItem;
    pmCircle: TPopupMenu;
    pmSquare: TPopupMenu;
    pnlSep2: TPanel;
    cbDisplay: TComboBox;
    pnlSep: TPanel;
    pnlSep3: TPanel;
    pnlSep4: TPanel;
    pnlSep5: TPanel;
    sbDimensions: TSpeedButton;
    sbCircleCutout: TSplitButton;
    sbSquareCutout: TSplitButton;
    sbMirror: TSpeedButton;
    sbBack: TSpeedButton;
    SpeedButton1: TSpeedButton;
    sbCutSheet: TSpeedButton;
    sbLabel: TSpeedButton;
    sbSafety: TSpeedButton;
    sbDelete: TSpeedButton;
    sbDetailsDown: TSplitButton;
    procedure AddClick(Sender: TObject);
    procedure ColorChange(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure DisplayChange(Sender: TObject);
    procedure FieldDone(Sender: TObject);
    procedure FieldKey(Sender: TObject; var Key: Char);
    procedure MirrorClick(Sender: TObject);
    procedure BackChange(Sender: TObject);
    procedure DimsChange(Sender: TObject);
    procedure LegendChange(Sender: TObject);
    procedure UnlinkClick(Sender: TObject);
    procedure DetailsClick(Sender: TObject);
  private
    FDetails: TfrmEnclDetailsDropDown;  // the panel of the Details button: name, X, Y, cutout and colour of the chosen penetration
    FContext: TRibbonContext;
    FFilling: Boolean;
    FLastError: String;
    function Cover: TDrawEnclCover;
    procedure DetailsColorPick(Sender: TObject);
    function NumOf(const S: String; out V: Double): Boolean;
  public
    procedure AfterCreate; override;
    { the Details panel (made in AfterCreate) }
    property Details: TfrmEnclDetailsDropDown read FDetails;
    procedure Connect(AContext: TRibbonContext; CutSheet: TBasicAction;
      ChangeEnclosure, Safety, Link, ExportDxf: TNotifyEvent);
    { the controls show the cover and penetration chosen (or are dimmed) }
    procedure UpdateFromView;
    { adds a penetration of a kind (PEN_*) to the chosen cover: right of the chosen penetration, else in the middle of the cover; it is chosen. -1 no cover }
    function AddPen(AKind: Integer): Integer;
    { sets a field of the chosen penetration as typed (name, x, y, cw, ch, color index); False with LastError when it is not taken }
    function SetPenField(const AField, AValue: String): Boolean;
    function DeletePen: Boolean;
    procedure SetDisplay(ADisplay: Integer);
    { Mirror: a linked copy of the chosen cover (it is chosen after); False without a cover }
    function Mirror: Boolean;
    procedure SetBackView(ABack: Boolean);
    { the dimensions of the penetrations drawn or not (one undo step) }
    procedure SetShowDims(AShow: Boolean);
    { a label (PEN_LABEL) or a safety label (PEN_SAFETY) of W x H mm with a name and the lines of its text (| between them), placed as AddPen places }
    function AddLabel(AKind: Integer; const AName, AText: String; WMm, HMm: Double; const APartUID: String): Integer;
    { the legend plate of the chosen penetration: Count lines (0 none), the text with | between the lines }
    function SetLegend(Count: Integer; const AText: String): Boolean;
    { the chosen penetration is for the part (UID '' unlinks) }
    function LinkPart(const AUID, AName: String): Boolean;
    { for the script: the cover and the penetration chosen as text }
    function State: String;
    property LastError: String read FLastError;
  end;

implementation

uses UStrings;

{$R *.lfm}

{ ===========================================================================
  TfrEnclCover.AfterCreate  (procedure)
  Parameters:  none
  Notes:
    The caption, the tags of the Add buttons (their kinds) and the colour names.
  =========================================================================== }
procedure TfrEnclCover.AfterCreate;
begin
  inherited AfterCreate;
  lbCaption.Caption := rsEnclCoverPane;
  { (the name, place, cutout and colour of the chosen penetration are in the Details panel) }
  FDetails := TfrmEnclDetailsDropDown.Create(Self);
  FDetails.OnFieldDone := @FieldDone;
  FDetails.OnColorPick := @DetailsColorPick;
  sbLabel.Tag := PEN_LABEL;
  { (the split buttons add the kind they show: 16 mm and 1/16 DIN until another is picked from their menus) }
  sbCircleCutout.Tag := PEN_16;
  sbSquareCutout.Tag := PEN_DIN16;
  mi16mm.Tag := PEN_16;
  mi22mm.Tag := PEN_22;
  mi30mm.Tag := PEN_30;
  miSixteenth.Tag := PEN_DIN16;
  miEighth.Tag := PEN_DIN8;
  miFourth.Tag := PEN_DIN4;
  miHole.tag := PEN_HOLE;
  miRect.Tag := PEN_SQUARE;
  miRotSq.Tag := PEN_ROTSQ;
  miRotPistol.Tag := PEN_ROTPISTOL;
end;

{ ===========================================================================
  TfrEnclCover.Connect  (procedure)
  Parameters:
    AContext: TRibbonContext - Window context providing actions and the active view
    CutSheet: TBasicAction - Existing action shared with the sheet popup
    ChangeEnclosure: TNotifyEvent - Opens the enclosure chooser
    Safety: TNotifyEvent - Offers safety labels from open libraries
    Link: TNotifyEvent - Links the selected part to the penetration
    ExportDxf: TNotifyEvent - Prompts for a DXF export file
  Notes:
    Initialize the cover pane and bind its buttons and cutout menus to the shared action list. The frame
    resolves the current view through the context.
  =========================================================================== }
procedure TfrEnclCover.Connect(AContext: TRibbonContext; CutSheet: TBasicAction;
  ChangeEnclosure, Safety, Link, ExportDxf: TNotifyEvent);
var
  Icon: Integer;
  Title: String;

  { ===========================================================================
    TfrEnclCover.Connect.BindCutouts  (procedure)
    Parameters:
      Popup: TPopupMenu - Menu containing cutout sizes and shapes
      Button: TSplitButton - Split button associated with these presets
    Notes:
      Create an action for each cutout preset and bind the split button that repeats the most recent
      choice.
    =========================================================================== }
  procedure BindCutouts(Popup: TPopupMenu; Button: TSplitButton);
  var
    I: Integer;
    Item: TMenuItem;
    A: TAction;
  begin
    for I := 0 to Popup.Items.Count - 1 do
    begin
      Item := Popup.Items[I];
      A := FContext.NewFrameAction(Self, Item, @AddClick);
      A.Caption := Item.Caption;
      A.Hint := Item.Hint;
      Item.Action := A;
    end;
    FContext.BindFrameButton(Self, Button, @AddClick);
  end;

begin
  FContext := AContext;
  AfterCreate;
  FContext.BindFrameButton(Self, btnChange, ChangeEnclosure);
  FContext.BindFrameButton(Self, btnDxf, ExportDxf);
  FContext.BindFrameButton(Self, btnLink, Link);
  FContext.BindFrameButton(Self, btnUnlink, @UnlinkClick);
  FContext.BindFrameButton(Self, sbSafety, Safety);
  FContext.BindFrameButton(Self, sbMirror, @MirrorClick);
  FContext.BindFrameButton(Self, sbBack, @BackChange);
  FContext.BindFrameButton(Self, sbDimensions, @DimsChange);
  { LCL requires a nonzero button group for Down. Keep the two toggles
    independent without adding radio groups to the shared action list. }
  sbBack.GroupIndex := 2;
  sbDimensions.GroupIndex := 3;
  FContext.BindFrameButton(Self, sbLabel, @AddClick);
  FContext.BindFrameButton(Self, sbDelete, @DeleteClick);
  FContext.BindFrameButton(Self, sbDetailsDown, @DetailsClick);
  BindCutouts(pmCircle, sbCircleCutout);
  BindCutouts(pmSquare, sbSquareCutout);
  Title := sbCutSheet.Caption;
  Icon := sbCutSheet.ImageIndex;
  sbCutSheet.Action := CutSheet;
  sbCutSheet.Caption := Title;
  sbCutSheet.ImageIndex := Icon;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.Cover  (function)
  Parameters:  none
  Notes:
    Return the enclosure cover selected in the current view, or nil if no cover is selected.
  =========================================================================== }
function TfrEnclCover.Cover: TDrawEnclCover;
begin
  if FContext.View = nil then
    Result := nil
  else
    Result := FContext.View.SelectedEnclCover;
end;

{ a number typed (a point or a comma) }
{ ===========================================================================
  TfrEnclCover.NumOf  (function)
  Parameters:
    const S: String - Text entered in a dimension field
    out V: Double - Receives the parsed number on success
  Notes:
    Parse a dimension with a comma or a point as its decimal separator. Return false if the text is
    invalid.
  =========================================================================== }
function TfrEnclCover.NumOf(const S: String; out V: Double): Boolean;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := TryStrToFloat(StringReplace(Trim(S), ',', '.', []), V, FS);
end;

{ ===========================================================================
  LegendText  (function)
  Parameters:
    C: TDrawEnclCover - Cover containing the penetration
    i: Integer - Zero-based penetration index
  Notes:
    Return the chosen penetration's legend lines joined by vertical bars.
  =========================================================================== }
function LegendText(C: TDrawEnclCover; i: Integer): String;
var
  k, N: Integer;
begin
  Result := '';
  if C.PenIsLabel(i) then
    N := LEGEND_MAX
  else if C.Pens[i].Legend <= LEGEND_MAX then
    N := C.Pens[i].Legend
  else
    N := 0;
  for k := 0 to N - 1 do
  begin
    if k > 0 then
      Result := Result + '|';
    Result := Result + C.Pens[i].Lines[k];
  end;
  { (a label's empty last lines are not shown) }
  while (Result <> '') and (Result[Length(Result)] = '|') do
    Delete(Result, Length(Result), 1);
end;

{ the lines of a text with | between them into the penetration's lines (the rest are cleared) }
{ ===========================================================================
  PutLines  (procedure)
  Parameters:
    var P: TPenetration - Penetration whose legend is being edited
    const AText: String - Legend lines separated by vertical bars
  Notes:
    Clear the old legend and copy the supplied lines into the available legend slots.
  =========================================================================== }
procedure PutLines(var P: TPenetration; const AText: String);
var
  k, Start, N: Integer;
begin
  for k := 0 to LEGEND_MAX - 1 do
    P.Lines[k] := '';
  N := 0;
  Start := 1;
  for k := 1 to Length(AText) + 1 do
    if (k > Length(AText)) or (AText[k] = '|') then
    begin
      if N < LEGEND_MAX then
        P.Lines[N] := Trim(Copy(AText, Start, k - Start));
      Inc(N);
      Start := k + 1;
    end;
end;

{ ===========================================================================
  TfrEnclCover.UpdateFromView  (procedure)
  Parameters:  none
  Notes:
    Without a cover chosen everything but the caption is dimmed and the title says how to get one; without a penetration chosen its boxes are dimmed. The
    cutout boxes are for a hole or a rectangle of any size only.
  =========================================================================== }
procedure TfrEnclCover.UpdateFromView;
var
  C: TDrawEnclCover;
  Has, HasPen, Custom: Boolean;
  i, k, N: Integer;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FFilling := True;
  try
    C := Cover;
    Has := C <> nil;
    HasPen := Has and (C.SelPen >= 0) and (C.SelPen <= High(C.Pens));
    for k := 0 to ControlCount - 1 do
    begin
      if (Controls[k] = sbDelete) or (Controls[k] = sbDetailsDown) or
         (Controls[k] = btnLink) or (Controls[k] = btnUnlink) then Continue;
      if Controls[k].Action is TCustomAction then
        TCustomAction(Controls[k].Action).Enabled := Has
      else if (Controls[k] <> lbCaption) and (Controls[k] <> pnlSep) then
        Controls[k].Enabled := Has;
    end;
    for k := 0 to pmCircle.Items.Count - 1 do
      TRibbonContext.EnableCommand(pmCircle.Items[k], Has);
    for k := 0 to pmSquare.Items.Count - 1 do
      TRibbonContext.EnableCommand(pmSquare.Items[k], Has);
    TCustomAction(sbBack.Action).Checked := Has and C.BackView;
    TCustomAction(sbDimensions.Action).Checked := Has and C.ShowDims;
    TCustomAction(sbDelete.Action).Enabled := HasPen;
    TCustomAction(sbDetailsDown.Action).Enabled := HasPen;
    TCustomAction(btnLink.Action).Enabled := HasPen and not C.PenIsLabel(C.SelPen);
    TCustomAction(btnUnlink.Action).Enabled := HasPen and (C.Pens[C.SelPen].PartUID <> '');
    if not Has then
      FDetails.Close;
    if not Has then
    begin
      { (a cover floating on the pointer, waiting to be placed: the pane says how to place it) }
      if (FContext.View <> nil) and (FContext.View.PlacingEnclCover <> nil) then
        lbCaption.Caption := rsClickToPlaceTheCover
      else
        lbCaption.Caption := rsEnclNoCover;
      FDetails.lbPen.Caption := '';
    end
    else
    begin
      if C.EnclName <> '' then
        lbCaption.Caption := C.EnclName + '   ' + C.FmtLen(C.CoverW) + ' x ' + C.FmtLen(C.CoverH) + ' ' + C.UnitName
      else
        lbCaption.Caption := rsEnclCustom + '   ' + C.FmtLen(C.CoverW) + ' x ' + C.FmtLen(C.CoverH) + ' ' + C.UnitName;
      cbDisplay.ItemIndex := C.Display;
      if FContext.View.EnclHasPartner(C) then
        lbCaption.Caption := lbCaption.Caption + '   ' + rsEnclLinked;
    end;
    if Has then
    begin
      FDetails.lbX.Caption := 'X (' + C.UnitName + '):';
      FDetails.lbY.Caption := 'Y (' + C.UnitName + '):';
    end;
    for k := 0 to ControlCount - 1 do
      if (Controls[k] = lbLegend) or (Controls[k] = cbLegend) or (Controls[k] = edLegend1) or
         (Controls[k] = edLegend2) or (Controls[k] = edLegend3) or (Controls[k] = lbPart) then
        Controls[k].Enabled := HasPen;
    { (the Details panel's boxes) }
    for k := 0 to FDetails.ControlCount - 1 do
      if FDetails.Controls[k] <> FDetails.lbPen then
        FDetails.Controls[k].Enabled := HasPen;
    if not HasPen then
      FDetails.Close;
    if HasPen then
    begin
      i := C.SelPen;
      FDetails.lbPen.Caption := C.PenSizeText(i);
      FDetails.edName.Text := C.Pens[i].Name;
      FDetails.edX.Text := C.FmtLen(C.Pens[i].X);
      FDetails.edY.Text := C.FmtLen(C.Pens[i].Y);
      FDetails.edCw.Text := FormatFloat('0.##', C.Pens[i].CutW, FS);
      FDetails.edCh.Text := FormatFloat('0.##', C.Pens[i].CutH, FS);
      { (a hole, a rectangle, the shaft hole of a rotary handle: typed; a round one has one size) }
      Custom := C.PenCutTyped(i);
      FDetails.edCw.Enabled := Custom;
      FDetails.edCh.Enabled := Custom and not C.PenRound(i);
      FDetails.lbCut.Enabled := Custom;
      FDetails.cbColor.ItemIndex := -1;
      for k := 0 to High(ENCL_COLORS) do
        if ENCL_COLORS[k] = C.Pens[i].Color then
          FDetails.cbColor.ItemIndex := k;
      { a label has no plate: its lines are under its name }
      cbLegend.Enabled := not C.PenIsLabel(i);
      if C.PenIsLabel(i) then
        cbLegend.ItemIndex := 0
      else
        cbLegend.ItemIndex := EnsureRange(C.Pens[i].Legend, 0, LEGEND_ESTOP);
      { one box per line: as many as the plate has lines (a label: all three; none for no plate or the emergency stop ring) }
      if C.PenIsLabel(i) then
        N := LEGEND_MAX
      else if C.Pens[i].Legend <= LEGEND_MAX then
        N := C.Pens[i].Legend
      else
        N := 0;
      edLegend1.Text := C.Pens[i].Lines[0];
      edLegend2.Text := C.Pens[i].Lines[1];
      edLegend3.Text := C.Pens[i].Lines[2];
      edLegend1.Visible := N >= 1;
      edLegend2.Visible := N >= 2;
      edLegend3.Visible := N >= 3;
      if C.Pens[i].PartUID <> '' then
        lbPart.Caption := C.Pens[i].PartName
      else
        lbPart.Caption := rsEnclNoPart;
    end
    else
    begin
      if Has then
        FDetails.lbPen.Caption := rsEnclNoPen;
      FDetails.edName.Text := '';
      FDetails.edX.Text := '';
      FDetails.edY.Text := '';
      FDetails.edCw.Text := '';
      FDetails.edCh.Text := '';
      FDetails.cbColor.ItemIndex := -1;
      cbLegend.ItemIndex := -1;
      edLegend1.Text := '';
      edLegend2.Text := '';
      edLegend3.Text := '';
      edLegend1.Visible := False;
      edLegend2.Visible := False;
      edLegend3.Visible := False;
      lbPart.Caption := '';
    end;
  finally
    FFilling := False;
  end;
end;

{ ===========================================================================
  TfrEnclCover.AddPen  (function)
  Parameters:
    AKind: Integer - PEN_*
  Returns:
    Integer - the new penetration, -1 when no cover is chosen
  Notes:
    Right of the chosen penetration (its face and the new one's apart by 1 inch or 25 mm, room for a legend plate, on the same centre line, kept on the cover); with none chosen in the
    middle of the cover. One undo step.
  =========================================================================== }
function TfrEnclCover.AddPen(AKind: Integer): Integer;
var
  C: TDrawEnclCover;
  X, Y, W, Up, Dn, Nw, Nh, Gap: Double;
  i: Integer;
begin
  Result := -1;
  C := Cover;
  if C <> nil then
  begin
    X := C.CoverW / 2;
    Y := C.CoverH / 2;
    FContext.View.BeginEnclEdit(rsAddPenetration);
    i := C.SelPen;
    Result := C.AddPen(AKind, X, Y);
    if AKind = PEN_LABEL then
      C.Pens[Result].Name := 'LABEL';
    if (i >= 0) and (i < Result) then
    begin
      if C.Units = ENCL_UNIT_MM then
        Gap := 25
      else
        Gap := 1;
      { (the chosen one's legend plate or ring counts: they do not overlap) }
      C.PenExtent(i, W, Up, Dn);
      C.PenFace(Result, Nw, Nh);
      X := C.Pens[i].X + W + Gap + Nw / 2;
      if C.Units = ENCL_UNIT_IN then
        X := System.Round(X * 8) / 8
      else
        X := System.Round(X);
      { (kept on the cover: a face that would go past the right edge is moved back inside it) }
      C.Pens[Result].X := Max(0, Min(X, C.CoverW - Nw / 2));
      C.Pens[Result].Y := C.Pens[i].Y;
    end;
    C.SelPen := Result;
    FContext.View.EndEnclEdit;
    UpdateFromView;
  end;
end;

{ ===========================================================================
  TfrEnclCover.SetPenField  (function)
  Parameters:
    const AField: String - Field name for the label, coordinates, dimensions or color
    const AValue: String - Text to parse or store
  Notes:
    Validate and apply a penetration field as one undo step. Return false and set LastError if the value
    cannot be used.
  =========================================================================== }
function TfrEnclCover.SetPenField(const AField, AValue: String): Boolean;
var
  C: TDrawEnclCover;
  i: Integer;
  V: Double;
  F: String;
begin
  Result := False;
  FLastError := '';
  C := Cover;
  F := LowerCase(AField);
  if (C <> nil) and (C.SelPen >= 0) and (C.SelPen <= High(C.Pens)) then
  begin
    i := C.SelPen;
    if F = 'legend' then
    begin
      if AValue <> C.Pens[i].Lines[0] + '|' + C.Pens[i].Lines[1] + '|' + C.Pens[i].Lines[2] then
      begin
        FContext.View.BeginEnclEdit(rsChangePenetration);
        PutLines(C.Pens[i], AValue);
        FContext.View.EndEnclEdit;
      end;
      Result := True;
    end
    else if F = 'name' then
    begin
      if AValue <> C.Pens[i].Name then
      begin
        FContext.View.BeginEnclEdit(rsChangePenetration);
        C.Pens[i].Name := AValue;
        FContext.View.EndEnclEdit;
      end;
      Result := True;
    end
    else if F = 'color' then
    begin
      V := StrToIntDef(AValue, -1);
      if (V >= 0) and (V <= High(ENCL_COLORS)) then
      begin
        FContext.View.BeginEnclEdit(rsChangePenetration);
        C.Pens[i].Color := ENCL_COLORS[System.Round(V)];
        FContext.View.EndEnclEdit;
        Result := True;
      end;
    end
    else if not NumOf(AValue, V) then
      FLastError := Format(rsEnclNotANumber, [AValue])
    else if ((F = 'x') and ((V < 0) or (V > C.CoverW))) or ((F = 'y') and ((V < 0) or (V > C.CoverH))) or (((F = 'cw') or (F = 'ch')) and (V <= 0)) then
      FLastError := Format(rsEnclNotANumber, [AValue])
    else
    begin
      FContext.View.BeginEnclEdit(rsChangePenetration);
      if F = 'x' then
        C.Pens[i].X := V
      else if F = 'y' then
        C.Pens[i].Y := V
      else if F = 'cw' then
      begin
        C.Pens[i].CutW := V;
        if C.PenRound(i) then
          C.Pens[i].CutH := V;
      end
      else if F = 'ch' then
        C.Pens[i].CutH := V;
      FContext.View.EndEnclEdit;
      Result := True;
    end;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.DeletePen  (function)
  Parameters:  none
  Notes:
    Delete the selected penetration as one undo step. Return false if no penetration is selected.
  =========================================================================== }
function TfrEnclCover.DeletePen: Boolean;
var
  C: TDrawEnclCover;
begin
  C := Cover;
  Result := (C <> nil) and (C.SelPen >= 0) and (C.SelPen <= High(C.Pens));
  if Result then
  begin
    FContext.View.BeginEnclEdit(rsDeletePenetration);
    C.DeletePen(C.SelPen);
    FContext.View.EndEnclEdit;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.SetDisplay  (procedure)
  Parameters:
    ADisplay: Integer - Requested enclosure display mode
  Notes:
    Switch the selected cover between layout and stencil display and refresh the pane.
  =========================================================================== }
procedure TfrEnclCover.SetDisplay(ADisplay: Integer);
var
  C: TDrawEnclCover;
begin
  C := Cover;
  if (C <> nil) and (C.Display <> ADisplay) then
  begin
    FContext.View.BeginEnclEdit(rsChangeCover);
    C.Display := ADisplay;
    FContext.View.EndEnclEdit;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.Mirror  (function)
  Parameters:  none
  Notes:
    Create and select a linked copy of the current cover. Return whether the view created the copy.
  =========================================================================== }
function TfrEnclCover.Mirror: Boolean;
begin
  Result := (FContext.View <> nil) and FContext.View.MirrorEnclCover;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.SetBackView  (procedure)
  Parameters:
    ABack: Boolean - True to view the door from the inside
  Notes:
    Change the viewing side of the selected cover and synchronize the Back View button.
  =========================================================================== }
procedure TfrEnclCover.SetBackView(ABack: Boolean);
var
  C: TDrawEnclCover;
begin
  C := Cover;
  if (C <> nil) and (C.BackView <> ABack) then
  begin
    FContext.View.BeginEnclEdit(rsChangeCover);
    C.BackView := ABack;
    FContext.View.EndEnclEdit;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.AddLabel  (function)
  Parameters:
    AKind: Integer - Label or safety label kind
    const AName: String - Label name
    const AText: String - Text lines separated by vertical bars
    WMm: Double - Width in millimetres
    HMm: Double - Height in millimetres
    const APartUID: String - Optional part identifier for a safety label
  Notes:
    Place a text or safety label on the selected cover. Return its index or minus one when placement
    fails.
  =========================================================================== }
function TfrEnclCover.AddLabel(AKind: Integer; const AName, AText: String; WMm, HMm: Double; const APartUID: String): Integer;
var
  C: TDrawEnclCover;
begin
  Result := AddPen(AKind);
  C := Cover;
  if (Result >= 0) and (C <> nil) then
  begin
    FContext.View.BeginEnclEdit(rsChangePenetration);
    if AName <> '' then
      C.Pens[Result].Name := AName;
    PutLines(C.Pens[Result], AText);
    if WMm > 0 then
      C.Pens[Result].CutW := WMm;
    if HMm > 0 then
      C.Pens[Result].CutH := HMm;
    C.Pens[Result].PartUID := APartUID;
    if APartUID <> '' then
      C.Pens[Result].PartName := AName;
    FContext.View.EndEnclEdit;
    UpdateFromView;
  end;
end;

{ ===========================================================================
  TfrEnclCover.SetLegend  (function)
  Parameters:
    Count: Integer - Requested line count or legend style
    const AText: String - Legend lines separated by vertical bars
  Notes:
    Set the chosen penetration's legend style and text in one undo step. Return false when there is no
    suitable penetration.
  =========================================================================== }
function TfrEnclCover.SetLegend(Count: Integer; const AText: String): Boolean;
var
  C: TDrawEnclCover;
  i: Integer;
begin
  C := Cover;
  Result := (C <> nil) and (C.SelPen >= 0) and (C.SelPen <= High(C.Pens)) and not C.PenIsLabel(C.SelPen);
  if Result then
  begin
    i := C.SelPen;
    FContext.View.BeginEnclEdit(rsChangePenetration);
    C.Pens[i].Legend := EnsureRange(Count, 0, LEGEND_ESTOP);
    PutLines(C.Pens[i], AText);
    { (a new plate starts with the device's name on its first line) }
    if (C.Pens[i].Legend > 0) and (C.Pens[i].Legend <= LEGEND_MAX) and (C.Pens[i].Lines[0] = '') then
      C.Pens[i].Lines[0] := C.Pens[i].Name;
    FContext.View.EndEnclEdit;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.LinkPart  (function)
  Parameters:
    const AUID: String - Part identifier, empty to unlink
    const AName: String - Part name displayed in the pane
  Notes:
    Set the part reference of the selected penetration in one undo step. Return whether a penetration
    was selected.
  =========================================================================== }
function TfrEnclCover.LinkPart(const AUID, AName: String): Boolean;
var
  C: TDrawEnclCover;
begin
  C := Cover;
  Result := (C <> nil) and (C.SelPen >= 0) and (C.SelPen <= High(C.Pens));
  if Result then
  begin
    FContext.View.BeginEnclEdit(rsEnclLinkPart);
    C.Pens[C.SelPen].PartUID := AUID;
    if AUID = '' then
      C.Pens[C.SelPen].PartName := ''
    else
      C.Pens[C.SelPen].PartName := AName;
    FContext.View.EndEnclEdit;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.MirrorClick  (procedure)
  Parameters:
    Sender: TObject - Mirror action
  Notes:
    Create a linked copy of the selected enclosure cover.
  =========================================================================== }
procedure TfrEnclCover.MirrorClick(Sender: TObject);
begin
  Mirror;
end;

{ ===========================================================================
  TfrEnclCover.SetShowDims  (procedure)
  Parameters:
    AShow: Boolean - True to display the dimensions
  Notes:
    Show or hide the selected cover's dimensions and record a change only when the setting differs.
  =========================================================================== }
procedure TfrEnclCover.SetShowDims(AShow: Boolean);
var
  C: TDrawEnclCover;
begin
  C := Cover;
  if (C <> nil) and (C.ShowDims <> AShow) then
  begin
    FContext.View.BeginEnclEdit(rsChangeCover);
    C.ShowDims := AShow;
    FContext.View.EndEnclEdit;
  end;
  UpdateFromView;
end;

{ ===========================================================================
  TfrEnclCover.DimsChange  (procedure)
  Parameters:
    Sender: TObject - Dimensions action
  Notes:
    Toggle dimension visibility using the selected cover's current setting. Ignore updates while filling
    the controls.
  =========================================================================== }
procedure TfrEnclCover.DimsChange(Sender: TObject);
var
  C: TDrawEnclCover;
begin
  C := Cover;
  if not FFilling and (C <> nil) then
    SetShowDims(not C.ShowDims);
end;

{ ===========================================================================
  TfrEnclCover.BackChange  (procedure)
  Parameters:
    Sender: TObject - Back View action
  Notes:
    Toggle the viewing side of the selected cover unless the pane is refreshing.
  =========================================================================== }
procedure TfrEnclCover.BackChange(Sender: TObject);
var
  C: TDrawEnclCover;
begin
  C := Cover;
  if not FFilling and (C <> nil) then
    SetBackView(not C.BackView);
end;

{ ===========================================================================
  TfrEnclCover.LegendChange  (procedure)
  Parameters:
    Sender: TObject - Legend style list
  Notes:
    Apply the selected legend style while retaining the current legend text.
  =========================================================================== }
procedure TfrEnclCover.LegendChange(Sender: TObject);
var
  C: TDrawEnclCover;
begin
  C := Cover;
  if (not FFilling) and (cbLegend.ItemIndex >= 0) and (C <> nil) and (C.SelPen >= 0) then
    SetLegend(cbLegend.ItemIndex, C.Pens[C.SelPen].Lines[0] + '|' + C.Pens[C.SelPen].Lines[1] + '|' + C.Pens[C.SelPen].Lines[2]);
end;

{ ===========================================================================
  TfrEnclCover.UnlinkClick  (procedure)
  Parameters:
    Sender: TObject - Unlink action
  Notes:
    Clear the part reference on the selected penetration.
  =========================================================================== }
procedure TfrEnclCover.UnlinkClick(Sender: TObject);
begin
  LinkPart('', '');
end;

{ ===========================================================================
  TfrEnclCover.State  (function)
  Parameters:  none
  Notes:
    Return a script-readable description of the selected cover, its dimensions and the currently chosen
    penetration.
  =========================================================================== }
function TfrEnclCover.State: String;
var
  C: TDrawEnclCover;
  i: Integer;
begin
  C := Cover;
  if C = nil then
    Result := 'cover=none'
  else
  begin
    Result := 'cover=' + C.EnclName + '|' + C.FmtLen(C.CoverW) + 'x' + C.FmtLen(C.CoverH) + ' ' + C.UnitName + ' display=' + IntToStr(C.Display) +
      ' link=' + IntToStr(Ord(FContext.View.EnclHasPartner(C))) + ' back=' + IntToStr(Ord(C.BackView)) + ' dims=' + IntToStr(Ord(C.ShowDims)) + '/' + IntToStr(Length(C.Measures)) +
      ' drawing=' + IntToStr(Length(C.Drawing)) +
      ' pens=' + IntToStr(Length(C.Pens)) + ' hw=' + IntToStr(Length(C.Hardware)) + ' sel=' + IntToStr(C.SelPen);
    i := C.SelPen;
    if (i >= 0) and (i <= High(C.Pens)) then
      Result := Result + ' kind=' + PenKindInfo(C.Pens[i].Kind).Key + ' x=' + C.FmtLen(C.Pens[i].X) + ' y=' + C.FmtLen(C.Pens[i].Y) + ' cw=' +
        FloatToStr(C.Pens[i].CutW) + ' ch=' + FloatToStr(C.Pens[i].CutH) + ' legend=' + IntToStr(C.Pens[i].Legend) + ' boxes=' + IntToStr(Ord(edLegend1.Visible) + Ord(edLegend2.Visible) + Ord(edLegend3.Visible)) +
        ' lines=' + LegendText(C, i) +
        ' part=' + C.Pens[i].PartName + ' name=' + C.Pens[i].Name;
  end;
end;

{ the Add buttons: their Tag is the kind (a label is named LABEL to start with) }
{ ===========================================================================
  TfrEnclCover.AddClick  (procedure)
  Parameters:
    Sender: TObject - Cutout or label action carrying the penetration kind
  Notes:
    Add the cutout identified by the action tag. On success remember the chosen size and caption on the
    corresponding split button.
  =========================================================================== }
procedure TfrEnclCover.AddClick(Sender: TObject);
var
  Kind: Integer;
  Button: TSplitButton;
begin
  Kind := TComponent(Sender).Tag;
  if AddPen(Kind) < 0 then Exit;
  if Kind in [PEN_16, PEN_22, PEN_30] then
    Button := sbCircleCutout
  else if Kind in [PEN_DIN16, PEN_DIN8, PEN_DIN4, PEN_HOLE, PEN_SQUARE, PEN_ROTSQ, PEN_ROTPISTOL] then
    Button := sbSquareCutout
  else
    Exit;
  Button.Tag := Kind;
  Button.Action.Tag := Kind;
  TCustomAction(Button.Action).Caption := PEN_TEXT[Kind];
end;

{ ===========================================================================
  TfrEnclCover.ColorChange  (procedure)
  Parameters:
    Sender: TObject - Color selection control
  Notes:
    Pass the selected color to the penetration details handler.
  =========================================================================== }
procedure TfrEnclCover.ColorChange(Sender: TObject);
begin
  DetailsColorPick(Sender);
end;

{ ===========================================================================
  TfrEnclCover.DetailsColorPick  (procedure)
  Parameters:
    Sender: TObject - the Details panel's colour box
  Notes:
    The colour chosen is the chosen penetration's (one undo step).
  =========================================================================== }
procedure TfrEnclCover.DetailsColorPick(Sender: TObject);
begin
  if (not FFilling) and (FDetails.cbColor.ItemIndex >= 0) then
    SetPenField('color', IntToStr(FDetails.cbColor.ItemIndex));
end;

{ ===========================================================================
  TfrEnclCover.DetailsClick  (event handler)
  Parameters:
    Sender: TObject - the Details button
  Notes:
    Drops the Details panel down below the button; a click on the button while it is open closes it (the click that closed it does not open it again).
  =========================================================================== }
procedure TfrEnclCover.DetailsClick(Sender: TObject);
begin
  if FDetails.Visible then
    FDetails.Close
  else if not FDetails.JustClosed then
  begin
    UpdateFromView;
    { (no penetration chosen: the button is dimmed, nothing to show) }
    if sbDetailsDown.Enabled then
      FDetails.Popup(sbDetailsDown);
  end;
end;

{ ===========================================================================
  TfrEnclCover.DeleteClick  (procedure)
  Parameters:
    Sender: TObject - Delete action
  Notes:
    Remove the selected penetration from the cover.
  =========================================================================== }
procedure TfrEnclCover.DeleteClick(Sender: TObject);
begin
  DeletePen;
end;

{ ===========================================================================
  TfrEnclCover.DisplayChange  (procedure)
  Parameters:
    Sender: TObject - Layout and stencil selector
  Notes:
    Apply the selected display mode unless the pane is loading values from the cover.
  =========================================================================== }
procedure TfrEnclCover.DisplayChange(Sender: TObject);
begin
  if (not FFilling) and (cbDisplay.ItemIndex >= 0) then
    SetDisplay(cbDisplay.ItemIndex);
end;

{ ===========================================================================
  TfrEnclCover.FieldDone  (procedure)
  Parameters:
    Sender: TObject - Editor whose value is ready to apply
  Notes:
    Commit a legend or penetration field on Enter or when focus leaves the editor. Refresh the display
    after validation.
  =========================================================================== }
procedure TfrEnclCover.FieldDone(Sender: TObject);
var
  F: String;
begin
  if not FFilling then
  begin
    if Sender = FDetails.edName then
      F := 'name'
    else if Sender = FDetails.edX then
      F := 'x'
    else if Sender = FDetails.edY then
      F := 'y'
    else if Sender = FDetails.edCw then
      F := 'cw'
    else if (Sender = edLegend1) or (Sender = edLegend2) or (Sender = edLegend3) then
      F := 'legend'
    else
      F := 'ch';
    { (the three line boxes make one text, | between the lines) }
    if F = 'legend' then
      SetPenField(F, edLegend1.Text + '|' + edLegend2.Text + '|' + edLegend3.Text)
    else
      SetPenField(F, (Sender as TEdit).Text);
  end;
end;

{ ===========================================================================
  TfrEnclCover.FieldKey  (procedure)
  Parameters:
    Sender: TObject - Editor containing the new value
    var Key: Char - Character pressed, cleared after handling Enter
  Notes:
    Commit the current field on Enter and consume that key so it does not trigger another command.
  =========================================================================== }
procedure TfrEnclCover.FieldKey(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    FieldDone(Sender);
  end;
end;

end.
