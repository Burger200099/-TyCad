unit QRectCircle;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, StdCtrls, QPropWire, Types,
  Graphics, LCLType, FSharedCtls;

type

  { TfmRectCircle }

  TfmRectCircle = class(TfmPropRibbonWire)
    cbFill: TCheckBox;
    cbFillColor: TColorButton;
    cbFillType: TComboBox;
    procedure WireTypeChange(Sender: TObject);
    procedure WireTypeDrawItem(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
    procedure FillChange(Sender: TObject);
  private

  public
    procedure AfterCreate; override;

  end;

implementation

{$R *.lfm}

{ TfmRectCircle }

procedure TfmRectCircle.FillChange(Sender: TObject);
begin
  cbFillType.Enabled := cbFill.Checked;
  cbFilLColor.Enabled := cbFill.Checked;
end;

procedure TfmRectCircle.WireTypeDrawItem(Control: TWinControl;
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

procedure TfmRectCircle.WireTypeChange(Sender: TObject);
begin

end;

procedure TfmRectCircle.AfterCreate;
begin
  inherited;
end;

end.

