{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
program ComponentCheck;

{$mode objfpc}{$H+}

uses Interfaces, Forms, Classes, Graphics, Windows, SysUtils, LazDarkComponent,
  LazDark, LazDarkNative;

{$R *.res}
{$R *.lfm}

type
  TTestWindow = class(TForm)
    Appearance: TLazDark;
  end;

  TDesignProbe = class(TLazDark)
    procedure SimulateDesigner;
  end;

procedure TDesignProbe.SimulateDesigner;
begin
  SetDesigning(True);
  Mode := dmLight;
  Renderer := drWin32;
  CaptionColor := clRed;
  Loaded;
end;

function GetGuiResources(Process: THandle; Flags: DWORD): DWORD; stdcall;
  external 'user32' name 'GetGuiResources';

procedure Check(OK: Boolean; const Reason: string);
begin
  if not OK then raise Exception.Create(Reason);
end;

procedure Run;
var
  Window: TTestWindow;
  C: TLazDark;
  Designer: TDesignProbe;
  I: Integer;
  Users, GDI: DWORD;
begin
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TTestWindow, Window);
  C := Window.Appearance;
  Check(Assigned(C) and (C.Mode = dmDark) and (LazDark.GetMode = dmDark),
    'The form did not apply its streamed mode');
  Check(C.Windows10Compatibility, 'Windows 10 compatibility disabled by default');
  if LazDark.IsSupported and not HighContrast then
    Check(LazDark.IsDark, 'Default dark mode ignored');
  Check((C.Renderer = drCustom) and (C.NativeControls = [ncButtons, ncHeaders]) and
    (NativeStyles * [wsEdit, wsCombo, wsTab, wsStatus] = []), 'Custom profile ignored');
  Check((C.Corners = dcRoundSmall) and (C.CaptionColor = clNavy) and
    (C.BorderColor = clTeal) and (C.TitleTextColor = clWhite), 'Frame settings lost');
  Check((C.VisualOptions = [doTabAccent, doFlatBevels]) and
    (GetVisualOptions = C.VisualOptions), 'Visual options were not streamed');
  C.VisualOptions := ClassicOptions;
  Check(GetVisualOptions = ClassicOptions, 'Classic preset ignored');
  C.VisualOptions := WindowsOptions;
  Check(GetVisualOptions = [doTabAccent, doHideMenuDivider,
    doCustomMainMenus, doCustomContextMenus], 'Windows preset ignored');
  C.VisualOptions := WindowsOptions - [doCustomContextMenus];
  Check((doCustomMainMenus in GetVisualOptions) and
    not (doCustomContextMenus in GetVisualOptions), 'Main menu preference ignored');
  C.VisualOptions := WindowsOptions - [doCustomMainMenus];
  Check((doCustomContextMenus in GetVisualOptions) and
    not (doCustomMainMenus in GetVisualOptions), 'Context menu preference ignored');
  C.VisualOptions := WindowsOptions - [doCustomMainMenus, doCustomContextMenus];
  Check(GetVisualOptions * [doCustomMainMenus, doCustomContextMenus] = [],
    'Both native menu preferences ignored');
  C.VisualOptions := WindowsOptions;
  Check(GetVisualOptions = WindowsOptions, 'Default menu preferences not restored');
  Window.HandleNeeded;
  Designer := TDesignProbe.Create(nil);
  try
    Designer.SimulateDesigner;
    Check(LazDark.GetMode = dmDark, 'Design-time changes affected the host');
  finally
    Designer.Free;
  end;
  C.Renderer := drNative;
  C.Mode := dmLight;
  Check(not LazDark.IsDark and (GetMode = dmLight), 'Light mode ignored');
  C.Renderer := drWin32;
  C.Mode := dmDark;
  Check((GetMode = dmDark) and (NativeStyles = []), 'Win32 profile ignored');
  if LazDark.IsSupported and not HighContrast then Check(IsDark, 'Dark mode ignored');
  C.Windows10Compatibility := False;
  if IsWindows10 then Check(not IsDark, 'Windows 10 opt-out ignored')
  else if LazDark.IsSupported and not HighContrast then Check(IsDark, 'Windows 11 dark mode changed');
  C.Windows10Compatibility := True;
  if LazDark.IsSupported and not HighContrast then Check(IsDark, 'Dark mode was not restored');
  { The component must not fight an explicit runtime override during idle
    processing, repeated assignments or edits to an inactive custom set. }
  LazDark.SetMode(dmLight);
  Application.ProcessMessages;
  Users := GetGuiResources(GetCurrentProcess, 1);
  GDI := GetGuiResources(GetCurrentProcess, 0);
  for I := 1 to 10000 do
  begin
    C.Renderer := drWin32;
    C.VisualOptions := WindowsOptions;
    C.Mode := dmDark;
    if Odd(I) then C.NativeControls := PreferNative else C.NativeControls := PreferWin32;
  end;
  Check((GetMode = dmLight) and (GetGuiResources(GetCurrentProcess, 1) = Users) and
    (GetGuiResources(GetCurrentProcess, 0) = GDI), 'Redundant component work');
  C.Apply;
  Check(GetMode = dmDark, 'Explicit apply failed');
  WriteLn('PASS  Interfaces startup, form settings, designer isolation and idle resources');
end;

begin
  try
    Run;
  except
    on E: Exception do
    begin
      WriteLn(StdErr, E.ClassName, ' ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
