// SPDX-License-Identifier: LGPL-2.1-or-later
{ The property frame of a placed generic part (a symbol that came from a parts library): everything the symbol frame (qsymbols) has, and the part's details.  Arrange the controls as
  they should look on the ribbon in the form designer; the program finds them by their names.
    lbPartName      the part's name and class (set by the program: ShowPart)
    edMfr           the manufacturer of the chosen product (typed)         sym.mfr
    edModel         the model number of the chosen product (typed)         sym.model
    btnChooseProduct  "Choose..." : the product list of the part (Choose Product window)
    lbFit           whether the chosen product fits what the part needs, in words (ShowPart); its hint lists what does not fit
  The two edits are bound to the properties by QPropFrame (registered under the key 'part', which a placed part selected on the sheet is given instead of 'method').

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QPropPart;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, qsymbols;

type

  { TfmPropPart }

  TfmPropPart = class(TfmPropSymbols)
    btnChooseProduct: TButton;
    edMfr: TEdit;
    edModel: TEdit;
    lbFit: TLabel;
    lbMfr: TLabel;
    lbModel: TLabel;
    lbPartName: TLabel;
  private
    FShifted: Boolean;      // the part's controls were moved left into the place of the hidden symbol text
  public
    procedure ControlsHidden(const AHidden: array of TControl); override;
    { shows the part (AName, AClassName: the part's own; AFit: the verdict in words; ADetail: the lines that are not met, for the hint) }
    procedure ShowPart(const AName, AClassName, AFit, ADetail: String);
  end;

implementation

{$R *.lfm}

{ ===========================================================================
  TfmPropPart.ControlsHidden  (procedure)
  Parameters:
    const AHidden: array of TControl - Controls hidden for this selection
  Notes:
    Recalculate the part frame width from the remaining visible controls after the symbol frame adjusts
    its layout. When the symbol text is hidden, the part's controls (lbPartName and everything right of it) first move left into its place, once; the frame is then
    as wide as its right-most visible control, narrower or wider than designed. With the symbol text showing, the frame only grows, when a control would be cut off.
    (This runs after BindPropFrame hid the editors; AfterCreate is too early to see them hidden.)
  =========================================================================== }
procedure TfmPropPart.ControlsHidden(const AHidden: array of TControl);
var
  i, R, Offset, PartLeft: Integer;
begin
  inherited;      // (the symbol frame narrows itself to edRef when the symbol text is hidden)
  if (not edSymbolText.Visible) and (not FShifted) then
  begin
    FShifted := True;
    PartLeft := lbPartName.Left;
    Offset := PartLeft - edSymbolText.Left;
    for i := 0 to ControlCount - 1 do
    begin
      if Controls[i].Left >= PartLeft then
        Controls[i].Left := Controls[i].Left - Offset;
    end;
  end;
  R := 0;
  for i := 0 to ControlCount - 1 do
  begin
    if Controls[i].Visible and (Controls[i].Left + Controls[i].Width > R) then
      R := Controls[i].Left + Controls[i].Width;
  end;
  if FShifted or (R > Width) then
    Width := R + Scale96toForm(8);
end;

{ ===========================================================================
  TfmPropPart.ShowPart  (procedure)
  Parameters:
    const AName: String - Part name
    const AClassName: String - Optional class name
    const AFit: String - Short product fit assessment
    const ADetail: String - Details of unmet requirements
  Notes:
    Display the part name and optional class, then set the fit summary and its explanatory hint.
  =========================================================================== }
procedure TfmPropPart.ShowPart(const AName, AClassName, AFit, ADetail: String);
begin
  if AClassName <> '' then
    lbPartName.Caption := AClassName + ': ' + AName
  else
    lbPartName.Caption := AName;
  lbPartName.Hint := lbPartName.Caption;
  lbFit.Caption := AFit;
  lbFit.Hint := ADetail;
  lbFit.ShowHint := ADetail <> '';
end;

end.
