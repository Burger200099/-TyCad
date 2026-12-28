// SPDX-License-Identifier: LGPL-2.1-or-later
unit FDetailsDropDown;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  FDropDownBase, UDesign;

type

  { TfrmDesignDetailsDropDown }

  TfrmDesignDetailsDropDown = class(TfrmDropDownBase)
    cbSheetDetailsBorder: TCheckBox;
    cbSheetDetailsShowRuler: TCheckBox;
    edSheetDetailsCols: TEdit;
    edSheetDetailsMargin: TEdit;
    edSheetDetailsRows: TEdit;
    lbSheetDetailsCols: TLabel;
    lbSheetDetailsMargin: TLabel;
    lbSheetDetailsRows: TLabel;
    Panel1: TPanel;
  public
    procedure RefreshFields(D: TDetails);
  end;

var
  frmDesignDetailsDropDown: TfrmDesignDetailsDropDown;

implementation

uses ActnList, UPaper;

{$R *.lfm}

{ ===========================================================================
  TfrmDesignDetailsDropDown.RefreshFields  (procedure)
  Parameters:
    D: TDetails - Active sheet details, or nil if there is no sheet
  Notes:
    Display the ruler counts and border margin for the current sheet. Disable fields whose feature is
    off and clear the fields when no sheet is open.
  =========================================================================== }
procedure TfrmDesignDetailsDropDown.RefreshFields(D: TDetails);
var
  Dot: TFormatSettings;
begin
  TCustomAction(cbSheetDetailsBorder.Action).Checked := (D <> nil) and D.ShowBorder;
  edSheetDetailsCols.Enabled := (D <> nil) and D.HasRulers;
  edSheetDetailsRows.Enabled := edSheetDetailsCols.Enabled;
  edSheetDetailsMargin.Enabled := (D <> nil) and D.ShowBorder;
  if D = nil then
  begin
    edSheetDetailsCols.Clear;
    edSheetDetailsRows.Clear;
    edSheetDetailsMargin.Clear;
    Exit;
  end;
  edSheetDetailsCols.Text := IntToStr(D.HorizRulerSize);
  if (D.VertRulerSize >= 1) and (D.VertRulerSize <= 26) then
    edSheetDetailsRows.Text := Chr(Ord('A') + D.VertRulerSize - 1)
  else
    edSheetDetailsRows.Clear;
  Dot := DefaultFormatSettings;
  Dot.DecimalSeparator := '.';
  edSheetDetailsMargin.Text := FormatFloat('0.##', D.BorderMargin / UNITS_PER_MM, Dot);
end;

end.

