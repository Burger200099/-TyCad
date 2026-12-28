// SPDX-License-Identifier: LGPL-2.1-or-later
unit QRectCircle;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, QPropWire, Types,
  Graphics, LCLType, Buttons, FSharedCtls;

type

  { TfmPropRectCircle }

  TfmPropRectCircle = class(TfmPropRibbonWire)
    sbFill: TSpeedButton;
    procedure WireTypeDrawItem(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
  private
  public
    procedure AfterCreate; override;

  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfmPropRectCircle.WireTypeDrawItem  (procedure)
  Parameters:
    Control: TWinControl
    Index: Integer - zero-based index
    ARect: TRect
    State: TOwnerDrawState
  Notes:
    TfmPropRectCircle
  =========================================================================== }
procedure TfmPropRectCircle.WireTypeDrawItem(Control: TWinControl;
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
  TfmPropRectCircle.AfterCreate  (procedure)
  Parameters:  none
  Notes:
    Initialize the inherited wire controls and hide the line angle selector for rectangles and circles.
  =========================================================================== }
procedure TfmPropRectCircle.AfterCreate;
begin
  inherited;
  { (the Free / 45 / 90 drawing angle of the wire pane it comes from is for lines, not for a rectangle or a circle) }
  cbAngle.Visible := False;
end;

end.

