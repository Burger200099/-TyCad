// SPDX-License-Identifier: LGPL-2.1-or-later
unit FSharedCtls;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, PrintersDlgs, ImgList, StdCtrls, FTyBase;

const
  IMG_DOWNSHOWARROW = 92;
  IMG_UPHIDEARROW   = 91;
  IMG_PART_GOTO     = 94;      // the Part pane's button: Goto (the object is drawn)
  IMG_PART_PLACE    = 95;      // and Place (it is not)

type

  { TfrmSharedControls }

  TfrmSharedControls = class(TfrmBase)
    DlgColor: TColorDialog;
    ilFillStyles: TImageList;
    ilFillStylesLt: TImageList;
    ilFillStylesDk: TImageList;
    ilFontGlyphsDk: TImageList;
    ilFontGlyphsLt: TImageList;
    ilListBoxImagesDk: TImageList;
    ilListBoxImagesLt: TImageList;
    ilPowerGlyphDk: TImageList;
    ilPowerGlyphLt: TImageList;
    ilSheetTabs: TImageList;
    ilDocTabs: TImageList;
    OpenDlg: TOpenDialog;
    SaveDlg: TSaveDialog;
    PrintDlg: TPrintDialog;
    dlgPrinterSetup: TPrinterSetupDialog;
    dlgPageSetup: TPageSetupDialog;
    ilSpeedBtn: TImageList;
    ilSpeedBtnDk: TImageList;
    ilSpeedBtnLt: TImageList;
    Label1: TLabel;                 // a note for the designer: the light and dark lists are copied into ilSpeedBtn and must mirror each other
    ReplaceDlg: TReplaceDialog;
    ilTinyIcons: TImageList;
    dlgExportSave: TSaveDialog;
    dlgLibAdd: TOpenDialog;
    dlgLibNew: TSaveDialog;
    ilNewDocument: TImageList;
    ilListBoxImages: TImageList;
    ilPowerGlyph: TImageList;
    ilFontGlyphs: TImageList;
    procedure FormCreate(Sender: TObject);
  private
    FIconsDark: Boolean;
    FIconsSet: Boolean;             // SetIconTheme has copied a set in (the first call always copies)
  public
    { the pictures of the theme: ilSpeedBtn, ilPowerGlyph, ilFontGlyphs, ilListBoxImages and ilFillStyles, which the buttons, menus and lists use, get
      the pictures of their ...Dk or ...Lt list; the controls that use them are told and draw again, nothing of theirs changes }
    procedure SetIconTheme(Dark: Boolean);
    { the pictures ilSpeedBtn has now are the dark ones }
    property IconsDark: Boolean read FIconsDark;
    { a sum of the colours of picture AIndex of ilSpeedBtn (as drawn at its 32 pixel size): tells one set of pictures from the other (the self-test script) }
    function IconSum(AIndex: Integer): Int64;
    { the same for every picture of a list, added up (the self-test script: which set a theme's list holds) }
    function ListSum(AList: TCustomImageList): Int64;
  end;

var
  frmSharedControls: TfrmSharedControls;

implementation

{$R *.lfm}

{ TfrmSharedControls }

{ ===========================================================================
  TfrmSharedControls.FormCreate  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    Nothing to set up: the theme's pictures are copied in by SetIconTheme (TfrmMain.ApplyTheme, at start-up and at each change of theme).
  =========================================================================== }
procedure TfrmSharedControls.FormCreate(Sender: TObject);
begin
end;

{ ===========================================================================
  TfrmSharedControls.IconSum  (function)
  Parameters:
    AIndex: Integer - the picture
  Returns:
    Int64 - the sum of its colours on white (0 for no such picture)
  =========================================================================== }
function TfrmSharedControls.IconSum(AIndex: Integer): Int64;
var
  B: TBitmap;
  x, y: Integer;
begin
  Result := 0;
  if (AIndex >= 0) and (AIndex < ilSpeedBtn.Count) then
  begin
    B := TBitmap.Create;
    try
      B.SetSize(ilSpeedBtn.Width, ilSpeedBtn.Height);
      B.Canvas.Brush.Color := clWhite;
      B.Canvas.FillRect(0, 0, B.Width, B.Height);
      ilSpeedBtn.Draw(B.Canvas, 0, 0, AIndex);
      for y := 0 to B.Height - 1 do
        for x := 0 to B.Width - 1 do
          Result := Result + ColorToRGB(B.Canvas.Pixels[x, y]);
    finally
      B.Free;
    end;
  end;
end;

{ ===========================================================================
  TfrmSharedControls.ListSum  (function)
  Parameters:
    AList: TCustomImageList - an image list
  Returns:
    Int64 - the sum of the colours of all its pictures, each drawn on white at the list's own size
  =========================================================================== }
function TfrmSharedControls.ListSum(AList: TCustomImageList): Int64;
var
  B: TBitmap;
  i, x, y: Integer;
begin
  Result := 0;
  B := TBitmap.Create;
  try
    B.SetSize(AList.Width, AList.Height);
    for i := 0 to AList.Count - 1 do
    begin
      B.Canvas.Brush.Color := clWhite;
      B.Canvas.FillRect(0, 0, B.Width, B.Height);
      AList.Draw(B.Canvas, 0, 0, i);
      for y := 0 to B.Height - 1 do
        for x := 0 to B.Width - 1 do
          Result := Result + ColorToRGB(B.Canvas.Pixels[x, y]);
    end;
  finally
    B.Free;
  end;
end;

{ ===========================================================================
  TfrmSharedControls.SetIconTheme  (procedure)
  Parameters:
    Dark: Boolean - the dark pictures (False: the light ones)
  Notes:
    TCustomImageList.Assign copies every size of the list (32 and 24 pixels) in one update, and at its end the list tells every control linked to it
    (speed buttons, split buttons, menus, the ribbon's tabs), which draw again with the same ImageIndex. Both lists hold the same pictures in the same
    order, so a picture added to one must be added to the other at the same index; ilSpeedBtn itself only holds what was copied in last (the
    form file's pictures are there for the designer). The same for each pair: ilPowerGlyph, ilFontGlyphs, ilListBoxImages and ilFillStyles.
  =========================================================================== }
procedure TfrmSharedControls.SetIconTheme(Dark: Boolean);
begin
  if (Dark <> FIconsDark) or (not FIconsSet) then
  begin
    if Dark then
      begin
        ilSpeedBtn.Assign(ilSpeedBtnDk);
        ilPowerGlyph.Assign(ilPowerGlyphDk);
        ilFontGlyphs.Assign(ilFontGlyphsDk);
        ilListBoxImages.Assign(ilListBoxImagesDk);
        ilFillStyles.Assign(ilFillStylesDk);
      end
    else
      begin
        ilSpeedBtn.Assign(ilSpeedBtnLt);
        ilPowerGlyph.Assign(ilPowerGlyphLt);
        ilFontGlyphs.Assign(ilFontGlyphsLt);
        ilListBoxImages.Assign(ilListBoxImagesLt);
        ilFillStyles.Assign(ilFillStylesLt);
      end;
    FIconsDark := Dark;
    FIconsSet := True;
  end;
end;

initialization
  RegisterClasses([TPrintDialog, TPrinterSetupDialog, TPageSetupDialog]);

end.

