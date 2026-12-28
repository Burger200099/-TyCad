// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Check Library Integrity report: what UPartsIntegrity found in the parts file, one row for each finding (severity, area, item, problem), errors first. The controls are in
  Fintegrity.lfm (a TfrmDialogBase); only the rows are made in code.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fintegrity;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Clipbrd, FDlgBase, UPartsIntegrity;

type

  { TfrmIntegrity }

  TfrmIntegrity = class(TfrmDialogBase)
    btnCopy: TButton;
    lbHeading: TLabel;
    lvIssues: TListView;
    procedure CopyClick(Sender: TObject);
  private
    FIssues: TIntegrityIssueArray;
    procedure ShowButtons(Sender: TObject);
  public
    constructor CreateFor(AOwner: TComponent; const LibraryName: String; const AIssues: TIntegrityIssueArray);
    function RowCount: Integer;
    { another caption and heading (the merge report uses this window as well) }
    procedure SetTexts(const ATitle, AHeading: String);
  end;

implementation

{$R *.lfm}

uses UStrings;

{ ===========================================================================
  TfrmIntegrity.CreateFor  (constructor)
  Parameters:
    AOwner: TComponent - the owner
    LibraryName: String - the file, for the heading
    AIssues: TIntegrityIssueArray - the findings; the errors are listed before the warnings
  =========================================================================== }
constructor TfrmIntegrity.CreateFor(AOwner: TComponent; const LibraryName: String; const AIssues: TIntegrityIssueArray);
var
  Pass: TIntegritySeverity;
  i: Integer;
  It: TListItem;
begin
  inherited Create(AOwner);
  OnActivate := @ShowButtons;
  ShowButtons(nil);
  FIssues := AIssues;
  Caption := rsIntegrityTitle;
  lbHeading.Caption := Format(rsIntegrityHeading, [LibraryName]) + ': ' + Format(rsIntSummary, [CountIssues(AIssues, isError), CountIssues(AIssues, isWarning)]);
  lvIssues.Columns[0].Caption := rsIntegrityColSeverity;
  lvIssues.Columns[1].Caption := rsIntegrityColArea;
  lvIssues.Columns[2].Caption := rsIntegrityColItem;
  lvIssues.Columns[3].Caption := rsIntegrityColProblem;
  for Pass := isError downto isWarning do
    for i := 0 to High(AIssues) do
      if AIssues[i].Severity = Pass then
      begin
        It := lvIssues.Items.Add;
        if Pass = isError then
          It.Caption := rsIntError
        else
          It.Caption := rsIntWarning;
        It.SubItems.Add(AIssues[i].Area);
        It.SubItems.Add(AIssues[i].Item);
        It.SubItems.Add(AIssues[i].Problem);
      end;
end;

{ ===========================================================================
  TfrmIntegrity.ShowButtons  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    Only OK (it closes the report); TfrmDialogBase shows OK and Cancel each time the form is activated.
  =========================================================================== }
procedure TfrmIntegrity.ShowButtons(Sender: TObject);
begin
  SetButtons([fcbOK]);
end;

{ ===========================================================================
  TfrmIntegrity.CopyClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Puts the findings on the clipboard as text, one per line.
  =========================================================================== }
procedure TfrmIntegrity.CopyClick(Sender: TObject);
begin
  Clipboard.AsText := IntegrityReportText(FIssues);
end;

{ ===========================================================================
  TfrmIntegrity.SetTexts  (procedure)
  Parameters:
    ATitle, AHeading: String - the window caption and the line above the list
  =========================================================================== }
procedure TfrmIntegrity.SetTexts(const ATitle, AHeading: String);
begin
  Caption := ATitle;
  lbHeading.Caption := AHeading;
end;

{ ===========================================================================
  TfrmIntegrity.RowCount  (function)
  Returns:
    Integer - the number of rows listed
  =========================================================================== }
function TfrmIntegrity.RowCount: Integer;
begin
  Result := lvIssues.Items.Count;
end;

end.
