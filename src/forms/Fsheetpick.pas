// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Add Symbol Rung Text On Sheet dialog (right click a symbol > Add Symbol Rung Text On Sheet...): the sheets of the document, by their tab captions; the rung
  text of the symbol goes at 0,0 of the sheet chosen (TSchematicView.AddSymbolRungTextOn). A double click on a sheet is OK.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fsheetpick;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, FDlgBase;

type

  { TfrmSheetPick }

  TfrmSheetPick = class(TfrmDialogBase)
    lblSheets: TLabel;
    lbSheets: TListBox;
    procedure lbSheetsDblClick(Sender: TObject);
  public
    { shows the sheets (Captions: one per sheet, in order) with ASheet chosen; returns the sheet chosen, or -1 when cancelled. ASymbol names the symbol in the label. }
    function Pick(Captions: TStrings; ASheet: Integer; const ASymbol: String): Integer;
  end;

var
  SheetPickAuto: Integer = -2;      // the self-test script: >= -1 is answered without showing the dialog (the sheet number, -1 = Cancel)
  SheetPickItems: String = '';      // the sheets the last dialog listed, | between them (for the script)

implementation

uses UStrings;

{$R *.lfm}

{ ===========================================================================
  TfrmSheetPick.Pick  (function)
  Parameters:
    Captions: TStrings - the captions of the sheet tabs, in order
    ASheet: Integer - the sheet chosen to start with (the one shown)
    const ASymbol: String - the symbol's reference, for the label
  Returns:
    Integer - the sheet chosen (from 0), or -1
  =========================================================================== }
function TfrmSheetPick.Pick(Captions: TStrings; ASheet: Integer; const ASymbol: String): Integer;
begin
  Result := -1;
  Caption := rsSheetPickTitle;
  lblSheets.Caption := Format(rsSheetPickLabel, [ASymbol]);
  lbSheets.Items.Assign(Captions);
  SheetPickItems := StringReplace(Trim(Captions.Text), LineEnding, '|', [rfReplaceAll]);
  if (ASheet >= 0) and (ASheet < lbSheets.Items.Count) then
    lbSheets.ItemIndex := ASheet
  else if lbSheets.Items.Count > 0 then
    lbSheets.ItemIndex := 0;
  if SheetPickAuto >= -1 then
    Result := SheetPickAuto
  else if (ShowModal = mrOK) and (lbSheets.ItemIndex >= 0) then
    Result := lbSheets.ItemIndex;
end;

{ a double click on a sheet: that one, as OK }
procedure TfrmSheetPick.lbSheetsDblClick(Sender: TObject);
begin
  if lbSheets.ItemIndex >= 0 then
    ModalResult := mrOK;
end;

end.
