unit QPowerSym;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Buttons, QPropBase, Types,
  Graphics, LCLType;

type

  { TfmPower }

  TfmPower = class(TfmPropertyBase)
    cbTextDirection: TComboBox;
    edText: TEdit;
    ilPowerGlyph: TImageList;
    lbType: TLabel;
    sbOrientation: TSpeedButton;
    procedure ChangeOrientation(Sender: TObject);
    procedure DrawType(Control: TWinControl; Index: Integer; ARect: TRect;
      State: TOwnerDrawState);
  private
    FOrientation: byte;

  public
    procedure AfterCreate;

  end;

implementation

{$R *.lfm}

{ TfmPower }

procedure TfmPower.DrawType(Control: TWinControl; Index: Integer; ARect: TRect;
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
      ((ARect.Right - ARect.Left) - ilPowerGlyph.Width) div 2;

    Y := ARect.Top +
      ((ARect.Bottom - ARect.Top) - ilPowerGlyph.Height) div 2;

    ilPowerGlyph.Draw(C, X, Y, Index, True);
  end;
end;

procedure TfmPower.AfterCreate;
begin
  FOrientation := 0;  // 0 up 1 right 2 down 3 left
end;

procedure TfmPower.ChangeOrientation(Sender: TObject);
begin
  if FOrientation = 3 then
    FOrientation := 0
  else
    inc(FOrientation);
  sbOrientation.ImageIndex := FOrientation + 5;
end;

end.

