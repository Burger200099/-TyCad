unit QPropWire;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Dialogs, Spin, StdCtrls, QPropBase, Types, Graphics,
  LCLType, FSharedCtls;

type

  { TfmPropRibbonWire }

  TfmPropRibbonWire = class(TfmPropertyBase)
    cbWireColor: TColorButton;
    cbWireType: TComboBox;
    lbSize: TLabel;
    seWireSize: TSpinEdit;
    procedure cbWireTypeChange(Sender: TObject);
    procedure DrawWireChange(Sender: TObject);
    procedure DrawWireTypeItems(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
  private

  public
    procedure AfterCreate; override;

  end;

implementation

{$R *.lfm}

{ TfmPropRibbonWire }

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

procedure TfmPropRibbonWire.cbWireTypeChange(Sender: TObject);
begin

end;

procedure TfmPropRibbonWire.DrawWireChange(Sender: TObject);
begin

end;

procedure TfmPropRibbonWire.AfterCreate;
var i: integer;
begin
  cbWireType.Items.Clear;
  for i := 0 to frmSharedControls.ilListBoxImages.Count - 1 do
    cbWireType.Items.Add('');
end;

end.

