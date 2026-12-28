// SPDX-License-Identifier: LGPL-2.1-or-later
unit QFrameEditors;

{$mode ObjFPC}{$H+}

interface

uses Graphics, Classes, Controls, ComCtrls, StdCtrls, QPropFrame, UProps;

function RadioChoice(ARadio: TRadioButton; const AChoices: String): Integer;
function HexOfColor(C: TColor): String;
function ColorOfHex(const S: String): TColor;

type
  TBindFrameButton = procedure(Frame: TComponent; Button: TControl; Handler: TNotifyEvent) of object;
  TFillColorLookup = function(ATag: Integer): String of object;
  TPropEditor = record
    Def: TPropDef;
    Control: TControl;
    Mixed: Boolean;
    Shown: Double;       // for a number box: the value it was last given, so an edit that changed nothing is not applied (and rounded)
    ShownText: String;   // for a box holding text or a number as text (a font name, a size): the text it was last given
    Mode: TBindMode;     // how the control edits its choice or yes/no (bmNormal for every control BuildEditors makes)
    SliderChange: TNotifyEvent;   // update the frame's value label before committing a slider change
  end;
  PPropEditor = ^TPropEditor;
  TPropEditorArray = array of TPropEditor;

  TOwnChange = record
    Control: TTrackBar;
    Handler: TNotifyEvent;
  end;

  { The window supplies editing commands once. Frame controls are bound on demand. }
  TFrameEditors = class(TComponent)
  private
    FOwnChanges: array of TOwnChange;
    function FrameOwnChange(TB: TTrackBar): TNotifyEvent;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    FillColorOf: TFillColorLookup;
    LineHeight: Integer;
    PropNumberChange: TNotifyEvent;
    PropNumberDone: TNotifyEvent;
    PropColorChanged: TNotifyEvent;
    ColorButtonClick: TNotifyEvent;
    LineStyleDrawItem: TDrawItemEvent;
    PropChoiceChange: TNotifyEvent;
    PropComboDone: TNotifyEvent;
    PropComboKeyDown: TKeyEvent;
    PropBoolClick: TNotifyEvent;
    PropBusClick: TNotifyEvent;
    PropFillClick: TNotifyEvent;
    BindButton: TBindFrameButton;
    PropSpeedClick: TNotifyEvent;
    PropEditDone: TNotifyEvent;
    PropEditKeyDown: TKeyEvent;
    PropEditChange: TNotifyEvent;
    procedure ShowEditorValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
    procedure AttachFrameEditors(const ABind: TFrameBindings; var Items: TPropEditorArray; ATagBase, First: Integer);
  end;

implementation

uses ActnList, ExtCtrls, Spin, Dialogs, Buttons, SysUtils, Math, consts, UStrings, FFillDropDown;

{ ===========================================================================
  TFrameEditors.Notification  (procedure)
  Parameters:
    AComponent: TComponent - Component being added or removed
    Operation: TOperation - Lifetime notification from the component
  Notes:
    Forget the saved change handler when a tracked slider is removed from its frame.
  =========================================================================== }
procedure TFrameEditors.Notification(AComponent: TComponent; Operation: TOperation);
var
  i: Integer;
begin
  inherited Notification(AComponent, Operation);
  if Operation <> opRemove then Exit;
  for i := High(FOwnChanges) downto 0 do
    if FOwnChanges[i].Control = AComponent then
      Delete(FOwnChanges, i, 1);
end;

{ ===========================================================================
  TFrameEditors.AttachFrameEditors  (procedure)
  Parameters:
    const ABind: TFrameBindings - the editors of a frame that BindPropFrame linked
    var Items: TPropEditorArray - in/out: the editors of the panel; the new ones are put from First on
    ATagBase: Integer - the Tag of the editor number 0
    First: Integer - the number of the first of these editors in Items
  Notes:
    Gives each editor of a frame what BuildEditors gives its own: the entry in Items, a Tag (ATagBase + its number), the event that applies a change and the choices of a
    drop-down. ShowFrame does it for the editors of a registered frame; BuildEditors for the font group of a selection that has no frame of its own.
  =========================================================================== }
procedure TFrameEditors.AttachFrameEditors(const ABind: TFrameBindings; var Items: TPropEditorArray; ATagBase, First: Integer);
var
  i, j, Groups: Integer;
  C: TControl;
  Sl: TStringList;
  Cb: TComboBox;
begin
  SetLength(Items, First + Length(ABind));
  for j := 0 to High(ABind) do
  begin
    i := First + j;
    C := ABind[j].Control;
    Items[i].Def := ABind[j].Def;
    Items[i].Control := C;
    Items[i].Mixed := False;
    Items[i].Mode := ABind[j].Mode;
    Items[i].SliderChange := nil;
    C.Tag := ATagBase + i;
    if C is TCustomFloatSpinEdit then
    begin
      TCustomFloatSpinEdit(C).OnChange := PropNumberChange;
      if C is TSpinEdit then
        TSpinEdit(C).OnEditingDone := PropNumberDone
      else if C is TFloatSpinEdit then
        TFloatSpinEdit(C).OnEditingDone := PropNumberDone;
    end
    else if C is TTrackBar then
    begin
      { (a slider: applied after the same short pause as a number box, so dragging it is not one undo step a pixel; the frame's own OnChange, showing the
        value beside it, is kept and called first) }
      Items[i].SliderChange := FrameOwnChange(TTrackBar(C));
      TTrackBar(C).OnChange := PropNumberChange;
    end
    else if C is TColorButton then
      begin
        TColorButton(C).OnColorChanged := PropColorChanged;
        TColorButton(C).OnClick := ColorButtonClick;
      end
    else if C is TComboBox then
    begin
      Cb := TComboBox(C);
      if ABind[j].Def.Kind = pkChoice then
      begin
        { the list is the choices of the property, unless the frame made one of its own of the right length (blank items drawn as pictures, say) }
        Sl := TStringList.Create;
        try
          Sl.Delimiter := '|'; Sl.StrictDelimiter := True; Sl.DelimitedText := ABind[j].Def.Choices;
          if Cb.Items.Count <> Sl.Count then
          begin
            if Assigned(Cb.OnDrawItem) then
            begin
              Sl.Clear;
              for Groups := 1 to ChoiceCount(ABind[j].Def.Choices) do Sl.Add('');      { (the frame draws pictures, not words) }
            end;
            Cb.Items.Assign(Sl);
          end;
        finally
          Sl.Free;
        end;
        if (ABind[j].Def.Choices = DashChoices) and not Assigned(Cb.OnDrawItem) then
        begin
          Cb.Style := csOwnerDrawFixed;
          Cb.ItemHeight := LineHeight;
          Cb.OnDrawItem := LineStyleDrawItem;
        end;
        Cb.OnSelect := PropChoiceChange;
      end
      else
      begin
        Cb.OnSelect := PropComboDone;      { a font name or a size: chosen from the list or typed }
        Cb.OnCloseUp := PropComboDone;     { (the list closed with Enter after typing, which selects nothing) }
        Cb.OnKeyDown := PropComboKeyDown;
        Cb.OnExit := PropComboDone;
      end;
    end
    else if C is TRadioButton then
      TRadioButton(C).OnClick := PropBoolClick      { (one of the radio buttons of a choice) }
    else if C is TCheckBox then
    begin
      TCheckBox(C).AllowGrayed := False;
      TCheckBox(C).OnClick := PropBoolClick;
    end
    else if (C is TSpeedButton) and (ABind[j].Mode = bmDrop) then
      TSpeedButton(C).OnClick := PropBusClick      { (the phases of the bus: the picture, and the panel it drops down) }
    else if (C is TSpeedButton) and (ABind[j].Mode = bmFill) then
      TSpeedButton(C).OnClick := PropFillClick      { (the whole fill editor: the picture of the fill, and the menu it drops down) }
    else if C is TSpeedButton then
    begin
      if ABind[j].Mode = bmNormal then
      begin
        if TSpeedButton(C).GroupIndex = 0 then
          TSpeedButton(C).GroupIndex := 100 + i;      { a button that stays down }
        TSpeedButton(C).AllowAllUp := True;
      end;
      BindButton(C.Owner, C, PropSpeedClick);
    end
    else if C is TCustomEdit then      { (a text box, or the memo of a note: several lines) }
      begin
        if C is TEdit then
          TEdit(C).OnEditingDone := PropEditDone
        else if C is TMemo then
          TMemo(C).OnEditingDone := PropEditDone;
        TCustomEdit(C).OnKeyDown := PropEditKeyDown;
        TCustomEdit(C).OnChange := PropEditChange;
      end;
  end;
end;

{ ===========================================================================
  TFrameEditors.FrameOwnChange  (function)
  Parameters:
    TB: TTrackBar - a slider of a property frame
  Returns:
    TNotifyEvent - the frame's own OnChange of it (its .lfm or code), nil when it has none
  Notes:
    The ribbon puts PropNumberChange in its place; the frame's own is kept here (the first time the slider is seen) so it is still called each time the
    frame is shown again (the editors are made anew for every selection).
  =========================================================================== }
function TFrameEditors.FrameOwnChange(TB: TTrackBar): TNotifyEvent;
var
  i, Found: Integer;
begin
  Found := -1;
  for i := 0 to High(FOwnChanges) do
    if FOwnChanges[i].Control = TB then
      Found := i;
  if Found < 0 then
  begin
    SetLength(FOwnChanges, Length(FOwnChanges) + 1);
    Found := High(FOwnChanges);
    FOwnChanges[Found].Control := TB;
    TB.FreeNotification(Self);
    if TMethod(TB.OnChange).Code = TMethod(PropNumberChange).Code then
      FOwnChanges[Found].Handler := nil
    else
      FOwnChanges[Found].Handler := TB.OnChange;
  end;
  Result := FOwnChanges[Found].Handler;
end;

{ ===========================================================================
  RadioChoice  (function)
  Parameters:
    ARadio: TRadioButton
    const AChoices: String - text
  Returns:
    Integer
  Notes:
    The caption is the choice ('in', 'out'); an accelerator mark & is ignored and so is the
    case.
  =========================================================================== }
function RadioChoice(ARadio: TRadioButton; const AChoices: String): Integer;
begin
  Result := ChoiceIndex(AChoices, Trim(StringReplace(ARadio.Caption, '&', '', [rfReplaceAll])));
end;

{ ===========================================================================
  HexOfColor  (function)
  Parameters:
    C: TColor - the color
  Returns:
    String - six hex digits
  Notes:
    Converts a Lazarus color to RRGGBB text for properties.
  =========================================================================== }
function HexOfColor(C: TColor): String;
var
  V: Integer;
begin
  V := ColorToRGB(C);
  Result := IntToHex(V and $FF, 2) + IntToHex((V shr 8) and $FF, 2) + IntToHex((V shr 16) and $FF, 2);
end;

{ ===========================================================================
  ColorOfHex  (function)
  Parameters:
    const S: String - six hex digits
  Returns:
    TColor - the color
  Notes:
    Converts RRGGBB text to a Lazarus color.
  =========================================================================== }
function ColorOfHex(const S: String): TColor;
var
  V: Integer;
begin
  V := StrToIntDef('$' + S, 0);
  Result := TColor(((V shr 16) and $FF) or (V and $FF00) or ((V and $FF) shl 16));
end;

{ ===========================================================================
  ShowFillGlyph  (procedure)
  Parameters:
    AButton: TSpeedButton
    AChoice: Integer - whole number
    AColor: TColor
  Notes:
    Draws the fill on the button as a 32 x 32 picture (DrawFillGlyph: the pattern in the color
    inside a 1 pixel black outline), and puts what it shows in the hint.
  =========================================================================== }
procedure ShowFillGlyph(AButton: TSpeedButton; AChoice: Integer; AColor: TColor);
var
  B: TBitmap;
begin
  B := TBitmap.Create;
  try
    B.SetSize(32, 32);
    DrawFillGlyph(B.Canvas, Rect(0, 0, 32, 32), AChoice, AColor);
    AButton.Glyph.Assign(B);
  finally
    B.Free;
  end;
  if AChoice < 0 then
    AButton.Hint := rsFillMixed
  else
    AButton.Hint := Format(rsFill2, [ChoiceText(FillChoices, AChoice), HexOfColor(AColor)]);
  AButton.ShowHint := True;
end;

{ ===========================================================================
  ShowBusGlyph  (procedure)
  Parameters:
    AButton: TSpeedButton
    APhases: Integer - whole number
    ASpacingMm: Double - number
  Notes:
    Draws one line, or three side by side, as a 32 x 32 picture on the button, and puts what it
    shows in the hint.
  =========================================================================== }
procedure ShowBusGlyph(AButton: TSpeedButton; APhases: Integer; ASpacingMm: Double);
var
  B: TBitmap;
  X: Integer;
begin
  B := TBitmap.Create;
  try
    B.SetSize(32, 32);
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(0, 0, 32, 32);
    B.Canvas.Pen.Color := clBlue;
    B.Canvas.Pen.Width := 3;
    if APhases >= 2 then
    begin
      for X := 0 to Min(6, APhases) - 1 do
      begin
        B.Canvas.MoveTo(5 + X * (22 div (Min(6, APhases) - 1 + Ord(APhases < 3))), 3);
        B.Canvas.LineTo(5 + X * (22 div (Min(6, APhases) - 1 + Ord(APhases < 3))), 28);
      end;
    end
    else
    begin
      B.Canvas.MoveTo(16, 3);
      B.Canvas.LineTo(16, 28);
    end;
    AButton.Glyph.Assign(B);
  finally
    B.Free;
  end;
  if APhases = 3 then
    AButton.Hint := rsBusPhase
  else if APhases >= 2 then
    AButton.Hint := Format(rsBusWires, [APhases])
  else if APhases = 1 then
    AButton.Hint := rsBusPhase2
  else
    AButton.Hint := rsBusMixed;
  AButton.ShowHint := True;
end;

{ ===========================================================================
  ShowNumberValue  (procedure)
  Parameters:
    var AEditor: TPropEditor - in/out: changed by the call
    const AValue: String - the value
    AMixed: Boolean - flag
  Notes:
    Shows a value in a number box (the caller has FUpdatingProps set, so this is not taken for
    an edit) and remembers it in AEditor.Shown, which is what CommitNumber compares with.
  =========================================================================== }
procedure ShowNumberValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
var
  Box: TCustomFloatSpinEdit;
begin
  Box := AEditor.Control as TCustomFloatSpinEdit;
  AEditor.Shown := ParseFloat(AValue, 0);
  Box.ValueEmpty := AMixed;
  if not AMixed then
    Box.Value := AEditor.Shown;
end;

{ ===========================================================================
  TFrameEditors.ShowEditorValue  (procedure)
  Parameters:
    var AEditor: TPropEditor - in/out: changed by the call
    const AValue: String - the value
    AMixed: Boolean - flag
  Notes:
    Puts a value into an editor of the selection or of the tool (the caller has FUpdatingProps
    set). What is shown depends on the control: a choice in a drop-down is selected by its
    position, in a check box it is ticked when the choice is not the first, on a button the
    picture of the direction is chosen; a yes/no in a check box is ticked, on a toggle button
    the button is pressed; a number in a number box (or as text in a drop-down); a color on a
    color button; text in a box or a drop-down.
  =========================================================================== }
procedure TFrameEditors.ShowEditorValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
var
  C: TControl;
  K: Integer;
begin
  C := AEditor.Control;
  AEditor.ShownText := '';
  case AEditor.Def.Kind of
    pkChoice:
      begin
        K := -1;
        if not AMixed then
          K := ChoiceIndex(AEditor.Def.Choices, AValue);
        if C is TComboBox then
          TComboBox(C).ItemIndex := K
        else if C is TRadioButton then
          TRadioButton(C).Checked := (K >= 0) and (K = RadioChoice(TRadioButton(C), AEditor.Def.Choices))
        else if C is TCheckBox then
          TCheckBox(C).Checked := K > 0
        else if (C is TSpeedButton) and (AEditor.Mode = bmDrop) then
          ShowBusGlyph(TSpeedButton(C), IfThen(K >= 0, K + 1, 0), 0)
        else if (C is TSpeedButton) and (AEditor.Mode = bmFill) then
          ShowFillGlyph(TSpeedButton(C), K, ColorOfHex(FillColorOf(C.Tag)))
        else if C is TSpeedButton then
        begin
          if AEditor.Def.Choices = DirChoices then // up/down/left/right direction choices
            K := ChoiceIndex(PropDirRotation, AValue)
          else
            K := ChoiceIndex(AEditor.Def.Choices, AValue);
          if K >= 0 then
          begin
            { (the list's pictures are the theme's: frmSharedControls.SetIconTheme copies the light or the dark set in) }
            if C.Action is TCustomAction then
              TCustomAction(C.Action).ImageIndex := PropDirGlyph + K
            else
              TSpeedButton(C).ImageIndex := PropDirGlyph + K;
          end;
        end;
      end;
    pkInt, pkFloat:
      if C is TCustomComboBox then
      begin
        if AMixed then
          AEditor.ShownText := ''
        else
          AEditor.ShownText := IntToStr(Round(ParseFloat(AValue, 0)));
        TCustomComboBox(C).Text := AEditor.ShownText;
      end
      else if C is TTrackBar then
      begin
        AEditor.Shown := ParseFloat(AValue, 0);
        if not AMixed then
          TTrackBar(C).Position := Round(AEditor.Shown);
      end
      else
        ShowNumberValue(AEditor, AValue, AMixed);
    pkBool:
      begin
        if C is TCheckBox then
        begin
          if AMixed then
            TCheckBox(C).State := cbGrayed
          else
            TCheckBox(C).Checked := AValue = '1';
        end
        else if C is TSpeedButton then
        begin
          if C.Action is TCustomAction then
            TCustomAction(C.Action).Checked := (not AMixed) and (AValue = '1');
          TSpeedButton(C).Down := (not AMixed) and (AValue = '1');
        end;
      end;
    pkColor:
      begin
        if AMixed then
          (C as TColorButton).ButtonColor := clBtnFace
        else
          (C as TColorButton).ButtonColor := ColorOfHex(AValue);
        (C as TColorButton).Hint := AValue;
        (C as TColorButton).ShowHint := True;
      end;
  else
    begin
      if AMixed then
        AEditor.ShownText := ''
      else if C is TCustomMemo then
        AEditor.ShownText := StringReplace(AValue, #10, LineEnding, [rfReplaceAll])      { (a memo shows the lines as they are) }
      else
        AEditor.ShownText := StringReplace(AValue, #10, '\n', [rfReplaceAll]);
      if C is TCustomComboBox then
      begin
        TCustomComboBox(C).Text := AEditor.ShownText;
        K := TCustomComboBox(C).Items.IndexOf(AEditor.ShownText);
        if K >= 0 then
          TCustomComboBox(C).ItemIndex := K;
      end
      else if C is TCustomEdit then
      begin
        TCustomEdit(C).Text := AEditor.ShownText;
        if C is TCustomMemo then
          AEditor.ShownText := TCustomEdit(C).Text      { (as the memo holds it, so that an untouched box is known by what it shows) }
        else
          TCustomEdit(C).TextHint := rsMixed2;
      end;
    end;
  end;
end;

end.
