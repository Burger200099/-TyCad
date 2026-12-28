// SPDX-License-Identifier: LGPL-2.1-or-later
{ A small window with a progress bar, shown while a job that takes a while runs (Add Starter Parts, reading a large 3D model, ...). The caller makes it, calls Show, then
  SetProgress with a number from 0 to 100 as the job goes on (the window repaints each time), and frees it at the end. AllowCancel shows a Cancel button: the job looks
  at Cancelled after each SetProgress and stops when it is set.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fprogress;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ComCtrls, StdCtrls, FTyBase;

type

  { TfrmProgress }

  TfrmProgress = class(TfrmBase)
    pbProgress: TProgressBar;
    btnCancel: TButton;
    procedure btnCancelClick(Sender: TObject);
  private
    FCancelled: Boolean;
    function GetProgress: Integer;
  public
    { shows the Cancel button (hidden at first) }
    procedure AllowCancel;
    { Cancel was pressed (or Esc) }
    property Cancelled: Boolean read FCancelled;
    { shows the progress, 0..100 (a number outside is brought to the nearest end); repaints the window at once }
    procedure SetProgress(Percent: Integer);
    property Progress: Integer read GetProgress;
  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfrmProgress.SetProgress  (procedure)
  Parameters:
    Percent: Integer - how far the job is, 0..100
  =========================================================================== }
procedure TfrmProgress.SetProgress(Percent: Integer);
begin
  if Percent < 0 then
    Percent := 0;
  if Percent > 100 then
    Percent := 100;
  pbProgress.Position := Percent;
  if Visible then
  begin
    Update;
    Application.ProcessMessages;
  end;
end;

{ ===========================================================================
  TfrmProgress.AllowCancel  (procedure)
  Notes:
    Shows the Cancel button; Esc presses it.
  =========================================================================== }
procedure TfrmProgress.AllowCancel;
begin
  btnCancel.Visible := True;
  btnCancel.Cancel := True;
end;

{ ===========================================================================
  TfrmProgress.btnCancelClick  (event handler)
  Parameters:
    Sender: TObject - the button
  Notes:
    Marks the job to stop; the job stops at its next SetProgress and frees the window.
  =========================================================================== }
procedure TfrmProgress.btnCancelClick(Sender: TObject);
begin
  FCancelled := True;
  btnCancel.Enabled := False;
end;

{ ===========================================================================
  TfrmProgress.GetProgress  (function)
  Returns:
    Integer - the position of the bar, 0..100
  =========================================================================== }
function TfrmProgress.GetProgress: Integer;
begin
  Result := pbProgress.Position;
end;

end.
