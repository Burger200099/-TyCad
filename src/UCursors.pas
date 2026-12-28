// SPDX-License-Identifier: LGPL-2.1-or-later
unit UCursors;

{ The program's own mouse cursors. They are built into the program from the files in src/cursors (UCursors.lrs, made by tools/mkcursors.py: a .cur
  file, or a .png with its hot spot in its name) and registered with Screen.Cursors by LoadAppCursors when the main window is made. A cursor that
  cannot be loaded stays the cross, so a tool always has a cursor. }

{$mode objfpc}{$H+}

interface

uses
  Controls;

const
  crDistance = TCursor(1);     // the Distance tool (cur_distance)

{ registers the built-in cursors; called once the widget set is up (TfrmMain.FormCreate) }
procedure LoadAppCursors;

implementation

uses
  Classes, SysUtils, Types, Forms, Graphics, LCLIntf, LCLType, LResources;

{ ===========================================================================
  LoadOne  (procedure)
  Parameters:
    Id: TCursor - the number the program uses for it
    const AName: String - the resource (cur_<name>)
  Notes:
    The cross takes the number when the resource is missing or cannot be read. Of the sizes the resource holds, the one nearest the system's cursor
    size is used.
  =========================================================================== }
procedure LoadOne(Id: TCursor; const AName: String);
var
  Img: TCursorImage;
  St: TLazarusResourceStream;
  OK: Boolean;
begin
  OK := False;
  if LazarusResources.Find(AName) <> nil then
  begin
    Img := TCursorImage.Create;
    try
      try
        St := TLazarusResourceStream.Create(AName, nil);
        try
          Img.LoadFromStream(St);
        finally
          St.Free;
        end;
        { (the image the size of the system's own cursor: 32 at 100 %, larger on a high DPI screen) }
        Img.Current := Img.GetBestIndexForSize(Size(GetSystemMetrics(SM_CXCURSOR), GetSystemMetrics(SM_CYCURSOR)));
        Screen.Cursors[Id] := Img.ReleaseHandle;
        OK := True;
      except
        on Exception do
          OK := False;
      end;
    finally
      Img.Free;
    end;
  end;
  if not OK then
    Screen.Cursors[Id] := Screen.Cursors[crCross];
end;

procedure LoadAppCursors;
begin
  LoadOne(crDistance, 'cur_distance');
end;

initialization
  {$I UCursors.lrs}

end.
