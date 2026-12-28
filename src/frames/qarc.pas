// SPDX-License-Identifier: LGPL-2.1-or-later
unit QArc;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, Buttons, Spin,
  QPropBase, Types, Graphics, LCLType, FSharedCtls;

type

  { TfmArc }

  TfmArc = class(TfmPropertyBase)
    bbFill: TSpeedButton;
    cbWireColor: TColorButton;
    cbWireType: TComboBox;
    lbArcType: TLabel;
    lbWidth: TLabel;
    rbArcOut: TRadioButton;
    rbArcIn: TRadioButton;
    seWidth: TSpinEdit;
    procedure DrawWireTypeItems(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfmArc.DrawWireTypeItems  (procedure)
  Parameters:
    Control: TWinControl - Line style combo box
    Index: Integer - Style image index
    ARect: TRect - Bounds of the list item
    State: TOwnerDrawState - Drawing flags including selection state
  Notes:
    Draw a line style sample in the arc style list using the appropriate selection colors.
  =========================================================================== }
procedure TfmArc.DrawWireTypeItems(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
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

end.

