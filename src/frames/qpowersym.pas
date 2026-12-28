// SPDX-License-Identifier: LGPL-2.1-or-later
unit QPowerSym;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Buttons, QPropBase, Types,
  Graphics, LCLType, FSharedCtls;

type

  { TfmPropPower }

  TfmPropPower = class(TfmPropertyBase)
    cbTextDirection: TComboBox;
    edText: TEdit;
    lbType: TLabel;
    sbOrientation: TSpeedButton;
    procedure DrawType(Control: TWinControl; Index: Integer; ARect: TRect;
      State: TOwnerDrawState);

  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfmPropPower.DrawType  (procedure)
  Parameters:
    Control: TWinControl
    Index: Integer - zero-based index
    ARect: TRect
    State: TOwnerDrawState
  Notes:
    TfmPropPower
  =========================================================================== }
procedure TfmPropPower.DrawType(Control: TWinControl; Index: Integer; ARect: TRect;
  State: TOwnerDrawState);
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

//  if (Index >= 0) and (Index < ilPowerGlyph.Count) then
  begin
    X := ARect.Left +
      ((ARect.Right - ARect.Left) - frmSharedControls.ilPowerGlyph.Width) div 2;

    Y := ARect.Top +
      ((ARect.Bottom - ARect.Top) - frmSharedControls.ilPowerGlyph.Height) div 2;

    frmSharedControls.ilPowerGlyph.Draw(C, X, Y, Index, True);      { (the theme's pictures: SetIconTheme copies the light or the dark set in) }
  end;
end;

end.
