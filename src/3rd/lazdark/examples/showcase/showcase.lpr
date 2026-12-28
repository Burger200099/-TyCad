{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
program Showcase;

{$mode objfpc}{$H+}

uses Interfaces, LazDark, Forms, OptionsForm, ChapterForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  Application.Title := 'LazDark showcase';
  LazDark.Initialize(dmDark);
  Application.Initialize;
  Application.CreateForm(TOptionsWindow, OptionsWindow);
  Application.Run;
end.
