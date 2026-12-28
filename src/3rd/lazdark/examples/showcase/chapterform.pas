{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit ChapterForm;

{$mode objfpc}{$H+}

interface

uses Classes, SysUtils, Forms, StdCtrls, ComCtrls, Spin;

type
  TChapterWindow = class(TForm)
    NameLabel, PagesLabel, NotesLabel, ProgressLabel: TLabel;
    ChapterName: TEdit;
    PageCount: TSpinEdit;
    Progress: TTrackBar;
    Notes: TMemo;
    SaveButton, CancelButton: TButton;
    procedure UpdateFields(Sender: TObject);
  end;

function ChapterStage(Percent: Integer): string;

implementation

{$R *.lfm}

function ChapterStage(Percent: Integer): string;
begin
  if Percent = 100 then Result := 'Final'
  else if Percent >= 75 then Result := 'Review'
  else Result := 'Draft';
end;

procedure TChapterWindow.UpdateFields(Sender: TObject);
begin
  if csLoading in ComponentState then Exit;
  SaveButton.Enabled := Trim(ChapterName.Text) <> '';
  ProgressLabel.Caption := Format('%s  (%d%%)', [ChapterStage(Progress.Position), Progress.Position]);
end;

end.
