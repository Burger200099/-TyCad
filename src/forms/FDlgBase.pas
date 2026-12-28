// SPDX-License-Identifier: LGPL-2.1-or-later
unit FDlgBase;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, LCLType, ExtCtrls, StdCtrls, FTyBase;

type

  frmControlButtons = (fcbOk, fcbCancel, fcbApply);
  TfrmControlButtons = set of frmControlButtons;

  TCustomCallback = procedure (Sender: TObject) of Object;

  { TfrmDialogBase }

  TfrmDialogBase = class(TfrmBase)
    btnOK: TButton;
    btnCancel: TButton;
    btnApply: TButton;
    pnlButtons: TPanel;
    procedure btnApplyClick(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    FDefaultButton: frmControlButtons;
    FCustomButton: TButton;
    FCustomCallback: TCustomCallback;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure SetButtons(Buttons: TfrmControlButtons);
    procedure SetDefaultBtn(FDefBtn: frmControlButtons);
  public
    ApplyCallback: procedure;  // assigned to a callback function.
    property DefaultButton: frmControlButtons read FDefaultButton write SetDefaultBtn;
    property CustomButton: TButton read FCustomButton;   // the button AddCustomButton made (nil before)
    procedure AddCustomButton(ACaption: string; AResult :TModalResult; Callback: TCustomCallback = nil);
  end;

var
  frmDialogBase: TfrmDialogBase;

implementation

{$R *.lfm}

{ ===========================================================================
  TfrmDialogBase.btnApplyClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    TfrmDialogBase
  =========================================================================== }
procedure TfrmDialogBase.btnApplyClick(Sender: TObject);
begin
  if Assigned(ApplyCallback) then
    ApplyCallback;
end;

{ ===========================================================================
  TfrmDialogBase.FormActivate  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    OnActivate handler: shows the OK and Cancel buttons by default; forms that inherit from this
    one change that by calling SetButtons themselves.
  =========================================================================== }
procedure TfrmDialogBase.FormActivate(Sender: TObject);
begin
  SetButtons([fcbOK, fcbCancel]);   // default ok & cancel, let it be changed elsewhere
end;

{ ===========================================================================
  TfrmDialogBase.FormCreate  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    OnCreate handler of the base dialog; nothing to do here, inheriting forms add their own set-
    up.
  =========================================================================== }
procedure TfrmDialogBase.FormCreate(Sender: TObject);
begin

end;

{ ===========================================================================
  TfrmDialogBase.KeyDown  (procedure)
  Parameters:
    var Key: Word
    Shift: TShiftState
  Notes:
    Esc presses the Cancel button (when it is shown and enabled), whichever control has the focus (KeyPreview is on).
  =========================================================================== }
procedure TfrmDialogBase.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key = VK_ESCAPE) and (Shift = []) and btnCancel.Visible and btnCancel.Enabled then
  begin
    Key := 0;
    btnCancel.Click;
  end;
end;

{ ===========================================================================
  TfrmDialogBase.SetButtons  (procedure)
  Parameters:
    Buttons: TfrmControlButtons - the set of buttons to show
  Notes:
    Shows only the chosen buttons (OK, Cancel, Apply) at the bottom of the dialog and slides the
    visible ones to the right so no gap is left.
  =========================================================================== }
procedure TfrmDialogBase.SetButtons(Buttons: TfrmControlButtons);
var i: integer;
begin
  btnOK.Visible := fcbOK in Buttons;
  btnApply.Visible := fcbApply in Buttons;
  btnCancel.Visible := fcbCancel in Buttons;
  if Assigned(FCustomButton) then
    FCustomButton.Visible := true;  // why assign it then hide it?  may be a use for this in the future
  pnlButtons.Height := Scale96toForm(58);
{  btnCancel.Width := Scale96toForm(82);
  btnOK.Width := btnCancel.Width;
  btnApply.Width := btnOk.Width; }
  i := Scale96toForm(128);
  btnCancel.Left := Width - i; //Scale96toForm(128);
  btnOk.Left := btnCancel.Left - i; //Scale96toForm(128);
  btnApply.Left := btnOk.Left - i;
  if Assigned(FCustomButton) then
    FCustomButton.Left := btnApply.Left - i;
  i := Scale96toForm(30);
  btnCancel.Height := i;
  btnOk.Height := i;
  btnApply.Height := i;
  if Assigned(FCustomButton) then
    FCustomButton.Height := i;
  btnCancel.Top := {round}((pnlButtons.Height div 2) - (btnCancel.Height div 2)) - 1;
  btnOk.Top := btnCancel.Top;
  btnApply.Top := btnOk.Top;
  if Assigned(FCustomButton) then
    FCustomButton.Top := btnApply.Top;
  if not btnCancel.Visible then
    begin
      if Assigned(FCustomButton) then
        FCustomButton.Left := btnApply.Left;
      btnApply.Left := btnOK.Left;
      btnOK.Left := btnCancel.Left;
    end;
  if not btnOK.Visible then
    if not btnOK.Visible then
      begin
        if Assigned(FCustomButton) then
          FCustomButton.Left := btnApply.Left;
        btnApply.Left := btnOK.Left;
      end;
  if not btnApply.Visible then
    begin
      if Assigned(FCustomButton) then
        FCustomButton.Left := btnApply.Left;
    end;
end;

{ ===========================================================================
  TfrmDialogBase.SetDefaultBtn  (procedure)
  Parameters:
    FDefBtn: frmControlButtons - the button Enter presses (OK, Cancel or Apply)
  Notes:
    The write method of DefaultButton. Only that button is the default: the other two are turned off (and so is the custom button of AddCustomButton, which a form
    makes the default itself with CustomButton.Default := True).
  =========================================================================== }
procedure TfrmDialogBase.SetDefaultBtn(FDefBtn: frmControlButtons);
begin
  FDefaultButton := FDefBtn;
  btnOK.Default := FDefBtn = fcbOK;
  btnApply.Default := FDefBtn = fcbApply;
  btnCancel.Default := FDefBtn = fcbCancel;
  if Assigned(FCustomButton) then
    FCustomButton.Default := False;
end;

{ ===========================================================================
  TfrmDialogBase.AddCustomButton  (procedure)
  Parameters:
    ACaption: string - caption text
    AResult: TModalResult
    Callback: TCustomCallback
  Notes:
    Must call this procedure before SetButtons.
  =========================================================================== }
procedure TfrmDialogBase.AddCustomButton(ACaption: string; AResult: TModalResult;
  Callback: TCustomCallback);
begin
  FCustomButton := TButton.Create(Self);
  FCustomButton.Parent := pnlButtons;
  FCustomButton.Color := btnApply.Color;
  FCustomButton.ParentDoubleBuffered := true;
  FCustomButton.Enabled := true;
  FCustomButton.ParentFont := true;
  FCustomButton.TabStop := true;
  FCustomButton.TabOrder := btnApply.TabOrder + 1;
  FCustomButton.Height := btnApply.Height;
  FCustomButton.Width := btnApply.Width;
//  FCustomButton.Assign(btnApply);
  if Assigned(Callback) then
    FCustomButton.OnClick := Callback;
  FCustomButton.ModalResult := AResult;
  FCustomButton.Caption := ACaption;;
//  SetButtons;
end;

end.

