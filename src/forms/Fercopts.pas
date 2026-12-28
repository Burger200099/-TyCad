// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Check Design Rules dialog (TinyCAD's CDlgERCBox): eleven check boxes in two groups, the "design errors" (duplicated references, unconnected
  items, more than one item on a no-connect net, unassigned reference designators) and the "design warnings" (power connected to power, power
  connected to an output, output connected to an output, no output driving input(s), unconnected nets, multiple net names on the same net and
  non-case distinct net names). OK is called Check. The choices are kept between runs as the registry WORD "ERC" that TinyCAD uses (all on to begin
  with). The dialog only holds the values; the main form runs the check.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fercopts;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  CheckLst, FDlgBase, UErc, UAppSettings, consts;

const

    //DesignErrors
  deDupRef     = 0;
  deUnConnect  = 1;
  deNoConnect  = 2;
  deUnassigned = 3;
  //DesignWarnings
  dwPower       = 0;
  dwOutputPower = 1;
  dwOutput      = 2;
  dwNoOutput    = 3;
  dwUnConnected = 4;
  dwMultiple    = 5;
  dwNonCase     = 6;

type

  { TfrmErcOptions }

  TfrmErcOptions = class(TfrmDialogBase)
    clbWarnings: TCheckListBox;
    clbErrors: TCheckListBox;
    gbErrors: TGroupBox;
    gbWarnings: TGroupBox;
    gbParts: TGroupBox;
    cbPartCheck: TCheckBox;
    cbOversized: TCheckBox;
    cbbUnresolved: TComboBox;
    lbUnresolved: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure gbWarningsClick(Sender: TObject);
  private
    procedure ErcActivate(Sender: TObject);
    procedure PartCheckClick(Sender: TObject);
    procedure UpdatePartControls;
  public
    { start with the choices kept in the program settings }
    procedure LoadFromSettings;
    { remember the dialog's choices in the program settings (done when Check is pressed) }
    procedure KeepInSettings;
    function Options: TErcOptions;
    procedure SetOptions(const O: TErcOptions);
  end;

var
  frmErcOptions: TfrmErcOptions;

implementation


uses UStrings;

{$R *.lfm}

{ ===========================================================================
  TfrmErcOptions.FormCreate  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Makes the OK button say Check.
  =========================================================================== }
procedure TfrmErcOptions.FormCreate(Sender: TObject);
begin
  OnActivate := @ErcActivate;
  btnOK.Caption := rsCheck;
  cbPartCheck.OnClick := @PartCheckClick;
  gbParts.Caption := rsPartsFromALibrary;
  cbPartCheck.Caption := rsCheckChosenProducts;
  lbUnresolved.Caption := rsNoProductChosen;
  cbOversized.Caption := rsReportOversized;
  cbbUnresolved.Items.Clear;
  cbbUnresolved.Items.Add(rsNotReported);
  cbbUnresolved.Items.Add(rsWarningWord);
  cbbUnresolved.Items.Add(rsErrorWord);
end;

procedure TfrmErcOptions.gbWarningsClick(Sender: TObject);
begin

end;

{ ===========================================================================
  TfrmErcOptions.ErcActivate  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Shows the Check and Cancel buttons.
  =========================================================================== }
procedure TfrmErcOptions.ErcActivate(Sender: TObject);
begin
  SetButtons([fcbOK, fcbCancel]);
  btnOK.Caption := rsCheck;
end;

{ ===========================================================================
  TfrmErcOptions.SetOptions  (procedure)
  Parameters:
    const O: TErcOptions - the checks to show as on
  Notes:
    CDlgERCBox::OnInitDialog: copies the choices into the check boxes.
      DesignErrors = (deDupRef, deUnConnect, deNoConnect, deUnassigned);
      DesignWarnings = (dwPower, dwOutputPower, dwOutput, dwUnConnected, dwMultiple, dwNonCase);

  =========================================================================== }
procedure TfrmErcOptions.SetOptions(const O: TErcOptions);
begin
  clbErrors.Checked[deDupRef] := o.DupRef;
  clbErrors.Checked[deUnConnect] := O.UnConnect;
  clbErrors.Checked[deNoConnect] := O.NoConnect;
  clbWarnings.Checked[dwPower] := O.Power;
  clbWarnings.Checked[dwOutputPower] := O.OutputPwr;
  clbWarnings.Checked[dwOutput] := O.Output;
  clbWarnings.Checked[dwNoOutput] := O.NoOutput;
  clbWarnings.Checked[dwUnConnected] := O.UnConnected;
  clbWarnings.Checked[dwMultiple] := O.MultipleNetNames;
  clbWarnings.Checked[dwNonCase] := O.NonCaseDistinctNetNames;
  clbErrors.Checked[deUnassigned] := O.UnAssignedRefDes;
end;

{ ===========================================================================
  TfrmErcOptions.Options  (function)
  Parameters:  none
  Returns:
    TErcOptions - the checks that are ticked
  Notes:
    CDlgERCBox::OnOK: reads the check boxes.
  =========================================================================== }
function TfrmErcOptions.Options: TErcOptions;
begin
  Result.DupRef := clbErrors.Checked[deDupRef];
  Result.UnConnect := clbErrors.Checked[deUnConnect];
  Result.NoConnect := clbErrors.Checked[deNoConnect];
  Result.Power := clbWarnings.Checked[dwPower];
  Result.OutputPwr := clbWarnings.Checked[dwOutputPower];
  Result.Output := clbWarnings.Checked[dwOutput];
  Result.NoOutput := clbWarnings.Checked[dwNoOutput];
  result.UnConnected := clbWarnings.Checked[dwUnConnected];
  Result.MultipleNetNames := clbWarnings.Checked[dwMultiple];
  Result.NonCaseDistinctNetNames := clbWarnings.Checked[dwNonCase];
  Result.UnAssignedRefDes :=  clbErrors.Checked[deUnassigned];
end;

{ ===========================================================================
  TfrmErcOptions.LoadFromSettings  (procedure)
  Parameters:  none
  Notes:
    Fills the dialog with the choices kept in the settings (the registry WORD, all on by
    default).
  =========================================================================== }
procedure TfrmErcOptions.LoadFromSettings;
begin
  SetOptions(ErcOptionsFromWord(Word(AppSettings.ErcWord)));
  cbPartCheck.Checked := AppSettings.PartCheck;
  cbbUnresolved.ItemIndex := AppSettings.PartCheckUnresolved;
  cbOversized.Checked := AppSettings.PartCheckOversized;
  UpdatePartControls;
end;

{ ===========================================================================
  TfrmErcOptions.KeepInSettings  (procedure)
  Parameters:  none
  Notes:
    Puts the dialog's choices into the program settings as the WORD (the caller saves them).
  =========================================================================== }
procedure TfrmErcOptions.KeepInSettings;
begin
  AppSettings.ErcWord := ErcOptionsToWord(Options);
  AppSettings.PartCheck := cbPartCheck.Checked;
  if cbbUnresolved.ItemIndex >= 0 then
    AppSettings.PartCheckUnresolved := cbbUnresolved.ItemIndex;
  AppSettings.PartCheckOversized := cbOversized.Checked;
end;

{ ===========================================================================
  TfrmErcOptions.UpdatePartControls  (procedure)
  Notes:
    The two choices about the parts are dimmed while the parts check is off.
  =========================================================================== }
procedure TfrmErcOptions.UpdatePartControls;
begin
  lbUnresolved.Enabled := cbPartCheck.Checked;
  cbbUnresolved.Enabled := cbPartCheck.Checked;
  cbOversized.Enabled := cbPartCheck.Checked;
end;

procedure TfrmErcOptions.PartCheckClick(Sender: TObject);
begin
  UpdatePartControls;
end;

end.
