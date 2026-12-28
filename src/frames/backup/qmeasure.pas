unit QMeasure;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ExtCtrls, QPropBase, Types, StdCtrls,
  Buttons, Graphics, LCLType, Dialogs, FSharedCtls;

type

  { TfmMeasure }

  TfmMeasure = class(TfmPropertyBase)
    cbFont: TComboBox;
    cbFontSize: TComboBox;
    cbFontColor: TColorButton;
    Label1: TLabel;
    lbFont: TLabel;
    plSep1: TPanel;
    plHmm: TPanel;
    plFont: TPanel;
    sbBold: TSpeedButton;
    sbItalic: TSpeedButton;
    procedure DrawFonts(Control: TWinControl; Index: Integer;
      ARect: TRect; State: TOwnerDrawState);
    procedure FontKeyPress(Sender: TObject; var Key: char);
  private
    FFontSearch: string;
    FFontSearchTick: QWord;

  public
    procedure AfterCreate;

  end;

implementation

{$R *.lfm}

{ TfmMeasure }

procedure TfmMeasure.DrawFonts(Control: TWinControl; Index: Integer;
  ARect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  S: String;
  X, Y: Integer;
  TH: Integer;
begin
  if (not (Control is TComboBox)) or (Index < 0) or (Index >= cbFont.Items.Count) then
    Exit;

  C := TComboBox(Control).Canvas;
  S := cbFont.Items[Index];

  { Background }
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

  { Draw the font name using that font }
  C.Font.Name := S;
  C.Font.Size := 11;

  { Vertically center it in the 32px item }
  TH := C.TextHeight(S);

  X := ARect.Left + 6;
  Y := ARect.Top + ((ARect.Bottom - ARect.Top - TH) div 2);

  C.TextOut(X, Y, S);

end;

procedure TfmMeasure.FontKeyPress(Sender: TObject; var Key: char);
var
  NowTick: QWord;
  I: Integer;
  S: string;
begin
  NowTick := GetTickCount64;
  { Reset search if user paused too long }
  if (NowTick - FFontSearchTick) > 1000 then
    FFontSearch := '';
  FFontSearchTick := NowTick;
  { Only process printable characters }
  if Key >= ' ' then
  begin
    FFontSearch := FFontSearch + Key;
    for I := 0 to cbFont.Items.Count - 1 do
    begin
      S := cbFont.Items[I];
      if CompareText(Copy(S, 1, Length(FFontSearch)), FFontSearch) = 0 then
      begin
        cbFont.ItemIndex := I;
        Break;
      end;
    end;
    { Stop the native combo-box search from also processing the key }
    Key := #0;
  end;
end;

procedure TfmMeasure.AfterCreate;
begin
  lbCaption.Visible := false;
  cbFont.Items.BeginUpdate;
  try
    cbFont.Items.Clear;
    cbFont.Items.Assign(Screen.Fonts);

    cbFont.Style := csOwnerDrawFixed;
    cbFont.ItemHeight := 26;
  finally
    cbFont.Items.EndUpdate;
  end;
end;

end.

