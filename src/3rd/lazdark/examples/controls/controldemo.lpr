{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
program ControlDemo;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm, DetailForm;

{$R *.res}

{ The build mode sets the preference here in the application, so that
  projects using the same installed runtime can choose different renderers. }
const
  {$if defined(LAZDARK_NATIVE) and defined(LAZDARK_WIN32)}
    {$fatal Choose only one LazDark renderer}
  {$elseif defined(LAZDARK_NATIVE)}
  NativeControls = PreferNative;
  {$elseif defined(LAZDARK_WIN32)}
  NativeControls = PreferWin32;
  {$else}
  NativeControls = DefaultNativeControls;
  {$endif}

begin
  RequireDerivedFormResource := True;
  Application.Title:='LazDark controls';
  Application.Scaled:=True;
  LazDark.Initialize(dmSystem, NativeControls);
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
