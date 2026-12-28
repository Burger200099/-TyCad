unit FSharedCtls;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, PrintersDlgs, ImgList;

type

  { TfrmSharedControls }

  TfrmSharedControls = class(TForm)
    DlgColor: TColorDialog;
    ilFillStyles: TImageList;
    ilSheetTabs: TImageList;
    ilDocTabs: TImageList;
    OpenDlg: TOpenDialog;
    SaveDlg: TSaveDialog;
    PrintDlg: TPrintDialog;
    dlgPrinterSetup: TPrinterSetupDialog;
    dlgPageSetup: TPageSetupDialog;
    ilSpeedBtn: TImageList;
    ReplaceDlg: TReplaceDialog;
    ilTinyIcons: TImageList;
    dlgExportSave: TSaveDialog;
    dlgLibAdd: TOpenDialog;
    dlgLibNew: TSaveDialog;
    ilNewDocument: TImageList;
    ilListBoxImages: TImageList;
    ilPowerGlyph: TImageList;
    ilFontGlyphs: TImageList;
  private

  public

  end;

var
  frmSharedControls: TfrmSharedControls;

implementation

{$R *.lfm}

initialization
  RegisterClasses([TPrintDialog, TPrinterSetupDialog, TPageSetupDialog]);

end.

