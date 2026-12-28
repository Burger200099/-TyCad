// SPDX-License-Identifier: LGPL-2.1-or-later
{ The DIN rail pane (J64): the properties of a DIN rail (USubpanel.TDrawDinRail), shown on the Properties ribbon when a rail is chosen and while the DIN
  Rail tool is on (then for the rails it will draw: the profile and the slots). Its editors are linked by QPropFrameList (DinRailLinks):
  cbProfile = dinrail.profile, fseLength = dinrail.length (mm, the real length; typed or the ends dragged), chVertical = dinrail.vertical,
  chSlotted = dinrail.slotted.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QDRProp;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Spin, QPropBase;

type

  { TfmPropDinRail }

  TfmPropDinRail = class(TfmPropertyBase)
    cbProfile: TComboBox;
    chSlotted: TCheckBox;
    chVertical: TCheckBox;
    fseLength: TFloatSpinEdit;
    lbLength: TLabel;
    lbProfile: TLabel;
  public
    procedure AfterCreate; override;
  end;

implementation

uses UStrings;

{$R *.lfm}

{ ===========================================================================
  TfmPropDinRail.AfterCreate  (procedure)
  Notes:
    The pane's caption names the rail.
  =========================================================================== }
procedure TfmPropDinRail.AfterCreate;
begin
  inherited AfterCreate;
  lbCaption.Caption := rsDinRail;
end;

end.
