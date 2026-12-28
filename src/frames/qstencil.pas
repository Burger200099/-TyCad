// SPDX-License-Identifier: LGPL-2.1-or-later
unit QStencil;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ExtCtrls, QPropBase, StdCtrls, ComCtrls;

type

  { TfmPropStencil }

  { The properties of a stencil (a picture laid on the sheet to draw over): how much of it shows through (the slider) and whether it is locked in place. }
  TfmPropStencil = class(TfmPropertyBase)
    chLocked: TCheckBox;
    lbTransPct: TLabel;
    lbTransparency: TLabel;
    tbTransparency: TTrackBar;
    procedure tbTransparencyChange(Sender: TObject);
  private

  public
    procedure AfterCreate; override;
    { the slider's value beside it, as a percentage }
    procedure UpdatePct;

  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfmPropStencil.AfterCreate  (procedure)
  Parameters:  none
  Notes:
    The frame's own caption is not shown (the ribbon group is named by the selection).
  =========================================================================== }
procedure TfmPropStencil.AfterCreate;
begin
  lbCaption.Visible := False;
  UpdatePct;
end;

{ ===========================================================================
  TfmPropStencil.UpdatePct  (procedure)
  Parameters:  none
  Notes:
    Shows the slider's position as a percentage in lbTransPct.
  =========================================================================== }
procedure TfmPropStencil.UpdatePct;
begin
  if (lbTransPct <> nil) and (tbTransparency <> nil) and not (csDestroying in ComponentState) then
    lbTransPct.Caption := IntToStr(tbTransparency.Position) + '%';      // (not while the frame is being read from its form file or freed)
end;

{ ===========================================================================
  TfmPropStencil.tbTransparencyChange  (procedure)
  Parameters:
    Sender: TObject - the slider
  Notes:
    The slider's own OnChange. The ribbon puts its own handler on the slider (TfrmMain.AttachFrameEditors), which keeps this one and calls it first,
    also when the slider is given the selection's value.
  =========================================================================== }
procedure TfmPropStencil.tbTransparencyChange(Sender: TObject);
begin
  UpdatePct;
end;

end.
