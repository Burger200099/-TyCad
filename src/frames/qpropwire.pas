// SPDX-License-Identifier: LGPL-2.1-or-later
unit QPropWire;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, Spin, StdCtrls, ExtCtrls, QPropBase, Types, Graphics,
  LCLType, FSharedCtls, UEdit, UProps;

type

  { TfmPropRibbonWire }

  TfmPropRibbonWire = class(TfmPropertyBase)
    cbWireColor: TColorButton;
    cbWireType: TComboBox;
    cbAngle: TComboBox;
    edWireNumber: TEdit;
    lbSize: TLabel;
    lbNumber: TLabel;
    pnNumber: TPanel;
    seWireSize: TSpinEdit;
    procedure DrawWireTypeItems(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
    procedure pnNumberPaint(Sender: TObject);
    procedure pnNumberResize(Sender: TObject);
  private

  public
    procedure AfterCreate; override;
    procedure ControlsHidden(const AHidden: array of TControl); override;

  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfmPropRibbonWire.DrawWireTypeItems  (procedure)
  Parameters:
    Control: TWinControl
    Index: Integer - zero-based index
    ARect: TRect
    State: TOwnerDrawState
  Notes:
    TfmPropRibbonWire
  =========================================================================== }
procedure TfmPropRibbonWire.DrawWireTypeItems(Control: TWinControl;
  Index: Integer; ARect: TRect; State: TOwnerDrawState);
var
  X, Y: Integer;
  C: TCanvas;
begin
  if not (Control is TComboBox) then
    Exit;

  C := TComboBox(Control).Canvas;

  if odSelected in State then
  begin
    C.Brush.Color := clHighlight;
    C.Font.Color := clHighlightText;
  end
  else
  begin
    C.Brush.Color := clWindow;
    C.Font.Color := clWindowText;
  end;

  C.FillRect(ARect);

  if (Index >= 0) and (Index < frmSharedControls.ilListBoxImages.Count) then
  begin
    X := ARect.Left +
      ((ARect.Right - ARect.Left) - frmSharedControls.ilListBoxImages.Width) div 2;

    Y := ARect.Top +
      ((ARect.Bottom - ARect.Top) - frmSharedControls.ilListBoxImages.Height) div 2;

    frmSharedControls.ilListBoxImages.Draw(C, X, Y, Index, True);
  end;
end;

{ ===========================================================================
  TfmPropRibbonWire.pnNumberPaint  (procedure)
  Parameters:
    Sender: TObject - the wire number panel (pnNumber)
  Notes:
    Draws the panel as a rounded box: the corners in the colour of what is behind it (the frame), the box in the panel's own colour (the theme's, set by
    TfrmBase.ThemeOne) with a one pixel border in the shadow colour.
  =========================================================================== }
procedure TfmPropRibbonWire.pnNumberPaint(Sender: TObject);
var
  P: TPanel;
  Radius: Integer;
begin
  P := TPanel(Sender);
  Radius := 8;
  with P.Canvas do
  begin
    // Clear the corners
    Brush.Style := bsSolid;
    Brush.Color := P.Parent.Color;
    FillRect(P.ClientRect);
    // Draw rounded background
    Brush.Color := P.Color;
    // Draw border
    Pen.Style := psSolid;
    Pen.Width := 1;
    Pen.Color := clBtnShadow;  // draw drop shadow
    RoundRect(1, 1, P.ClientWidth, P.ClientHeight, Radius * 2, Radius * 2);
//    Brush.Style := bsClear;
//    Pen.Color := clBtnHighlight;  // draw rect
//    RoundRect(0, 0, P.ClientWidth - 1, P.ClientHeight - 1, Radius * 2, Radius * 2);
  end;
end;

{ ===========================================================================
  TfmPropRibbonWire.pnNumberResize  (procedure)
  Parameters:
    Sender: TObject - the wire number panel (pnNumber)
  Notes:
    Nothing yet (not linked in the form file).
  =========================================================================== }
procedure TfmPropRibbonWire.pnNumberResize(Sender: TObject);
begin
end;

{ ===========================================================================
  TfmPropRibbonWire.AfterCreate  (procedure)
  Parameters:  none
  Notes:
    Populate the owner-drawn line styles and the wire drawing angle choices in their expected order.
  =========================================================================== }
procedure TfmPropRibbonWire.AfterCreate;
var i: integer;
begin
  cbWireType.Items.Clear;
  for i := 0 to frmSharedControls.ilListBoxImages.Count - 1 do
    cbWireType.Items.Add('');
  { the angle list: one item for each way of drawing (UProps.AngleChoices, in the order of UEdit.TAngleMode) }
  cbAngle.Items.Clear;
  for i := 0 to ChoiceCount(AngleChoices) - 1 do
    cbAngle.Items.Add(ChoiceText(AngleChoices, i));
  cbAngle.ItemIndex := 0;
end;

{ ===========================================================================
  TfmPropRibbonWire.ControlsHidden  (procedure)
  Parameters:
    const AHidden: array of TControl - Controls hidden for this tool or selection
  Notes:
    The wire number (pnNumber, right of the other editors) is there for a chosen wire only: the wire tool, a line or a bus has none, and the frame is
    then as narrow as the editors left of it.
  =========================================================================== }
procedure TfmPropRibbonWire.ControlsHidden(const AHidden: array of TControl);
begin
  inherited ControlsHidden(AHidden);
  if not edWireNumber.Visible then
    pnNumber.Visible := False;
  if not pnNumber.Visible then
    Width := pnNumber.Left + Scale96toForm(4);
end;

end.

