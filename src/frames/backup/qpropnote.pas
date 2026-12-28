unit QPropNote;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, QPropText, Types, StdCtrls, Dialogs,
  ExtCtrls, Spin, Graphics, LCLType, FSharedCtls;

type

  { TfmPropNote }

  TfmPropNote = class(TfmPropText)
    cbFill: TCheckBox;
    cbFillColor: TColorButton;
    cbFillType: TComboBox;
    cbTextColor: TColorButton;
    cbTextColor1: TColorButton;
    cbWireType: TComboBox;
    gbFill: TGroupBox;
    lbStyle: TLabel;
    lbWidth: TLabel;
    lbFrameColor: TLabel;
    lbNote: TLabel;
    pnlNote: TPanel;
    pnlSep2: TPanel;
    seFrameWidth: TSpinEdit;
    procedure cbFontDrawItem(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
    procedure FontDrawItem(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
    procedure cbFontKeyPress(Sender: TObject; var Key: char);
    procedure DrawWireTypeItems(Control: TWinControl; Index: Integer; ARect: TRect;
      State: TOwnerDrawState);
    procedure FillChange(Sender: TObject);
  private

  public
    procedure AfterCreate; override;

  end;

implementation

{$R *.lfm}

{ TfmPropNote }

procedure TfmPropNote.FontDrawItem(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
begin
  inherited;
end;

procedure TfmPropNote.cbFontDrawItem(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
begin
  inherited;
end;

procedure TfmPropNote.cbFontKeyPress(Sender: TObject; var Key: char);
begin
  inherited;
end;

procedure TfmPropNote.DrawWireTypeItems(Control: TWinControl; Index: Integer;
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

procedure TfmPropNote.FillChange(Sender: TObject);
begin
  cbFillType.Enabled := cbFill.Checked;
  cbFillColor.Enabled := cbFill.Checked;
end;

procedure TfmPropNote.AfterCreate;
begin
  inherited;
end;

end.

