unit Fbase;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls;

type

  frmControlButtons = (fcbOk, fcbCancel, fcbApply);
  TfrmControlButtons = set of frmControlButtons;

  { TfrmBase }

  TfrmBase = class(TForm)
    btnOK: TButton;
    btnCancel: TButton;
    btnApply: TButton;
    pnlButtons: TPanel;
    procedure btnApplyClick(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    FDefaultButton: frmControlButtons;
  protected
    procedure SetButtons(Buttons: TfrmControlButtons);
    procedure SetDefaultBtn(FDefBtn: frmControlButtons);
  public
    ApplyCallback: procedure;  // assigned to a callback function.
    property SetDefaultButton: frmControlButtons read FDefaultButton write SetDefaultBtn;
  end;

var
  frmBase: TfrmBase;

implementation

{$R *.lfm}

{ ===========================================================================
  TfrmBase.btnApplyClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    TfrmBase
  =========================================================================== }
procedure TfrmBase.btnApplyClick(Sender: TObject);
begin
  if Assigned(ApplyCallback) then
    ApplyCallback;
end;

{ ===========================================================================
  TfrmBase.FormActivate  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    OnActivate handler: shows the OK and Cancel buttons by default; forms that inherit from this
    one change that by calling SetButtons themselves.
  =========================================================================== }
procedure TfrmBase.FormActivate(Sender: TObject);
begin
  SetButtons([fcbOK, fcbCancel]);   // default ok & cancel, let it be changed elsewhere
end;

{ ===========================================================================
  TfrmBase.FormCreate  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    OnCreate handler of the base dialog; nothing to do here, inheriting forms add their own set-
    up.
  =========================================================================== }
procedure TfrmBase.FormCreate(Sender: TObject);
begin

end;

{ ===========================================================================
  TfrmBase.SetButtons  (procedure)
  Parameters:
    Buttons: TfrmControlButtons - the set of buttons to show
  Notes:
    Shows only the chosen buttons (OK, Cancel, Apply) at the bottom of the dialog and slides the
    visible ones to the right so no gap is left.
  =========================================================================== }
procedure TfrmBase.SetButtons(Buttons: TfrmControlButtons);
var i: integer;
begin
  btnOK.Visible := fcbOK in Buttons;
  btnApply.Visible := fcbApply in Buttons;
  btnCancel.Visible := fcbCancel in Buttons;
  i := Scale96toForm(128);
  btnCancel.Left := Width - i; //Scale96toForm(128);
  btnOk.Left := btnCancel.Left - i; //Scale96toForm(128);
  btnApply.Left := btnOk.Left - i;
  i := Scale96toForm(30);
  btnCancel.Height := i;
  btnOk.Height := i;
  btnApply.Height := i;
  btnCancel.Top := {round}((pnlButtons.Height div 2) - (btnCancel.Height div 2)) - 1;
  btnOk.Top := btnCancel.Top;
  btnApply.Top := btnOk.Top;
  if not btnCancel.Visible then
    begin
      btnApply.Left := btnOK.Left;
      btnOK.Left := btnCancel.Left;
    end
  else
    begin
      if not btnOK.Visible then
        btnApply.Left := btnOK.Left;
    end;
end;

procedure TfrmBase.SetDefaultBtn(FDefBtn: frmControlButtons);
begin
  FDefaultButton := FDefBtn;
  if fDefBtn = fcbOK then
    btnOK.Default := true
  else if fDefBtn = fcbApply then
    btnApply.Default := true
  else if fDefBtn = fcbCancel then
    btnCancel.Default := true
  else
    btnOK.Default := true;
end;

end.

