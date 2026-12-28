// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Subpanel pane of the Enclosures ribbon (J64): the panel layout of the sheet. Terminal Blocks... (J67: enabled once the sheet has a DIN rail; the
  owner opens the Terminal Blocks window for the chosen rail or terminal blocks). The DIN Rail tool (its rails take the profile and slots chosen on the DIN
  rail pane while it is on) and the sheet's layout scale (1 : n; a change moves and resizes the subpanels and rails so they stay true). The tab is shown
  while the sheet is a layout sheet (Insert > Insert Enclosure > Subpanel..., with or without a subpanel).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QEnclPanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Buttons, Graphics, QPropBase, URibbonContext;

const
  { the scales offered (1 : n) }
  LAYOUT_SCALES: array[0..7] of Double = (1, 2, 2.5, 4, 5, 8, 10, 20);

type

  { TfrEnclPanel }

  TfrEnclPanel = class(TfmPropertyBase)
    cbScale: TComboBox;
    lbScale: TLabel;
    sbDinRail: TSpeedButton;
    sbTermBlocks: TSpeedButton;
    procedure ScaleChange(Sender: TObject);
  private
    FFilling: Boolean;
    FContext: TRibbonContext;
    procedure MakeRailGlyph;
  public
    procedure AfterCreate; override;
    { shows the sheet's scale (0: not a layout sheet; the box is dimmed) }
    procedure ShowScale(AScale: Double);
    { the scale chosen in the box (0 none) }
    function ChosenScale: Double;
    procedure Connect(AContext: TRibbonContext);
    procedure RefreshView;
  end;

{ the text of a scale: 1:4, 1:2.5 }
function LayoutScaleText(AScale: Double): String;

implementation

uses UStrings, UView;

{$R *.lfm}

{ ===========================================================================
  LayoutScaleText  (function)
  Parameters:
    AScale: Double - Scale value to display
  Notes:
    Format the layout scale for the ribbon with up to two decimal places.
  =========================================================================== }
function LayoutScaleText(AScale: Double): String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Result := Format(rsLayoutScaleItem, [FormatFloat('0.##', AScale, FS)]);
end;

{ ===========================================================================
  TfrEnclPanel.AfterCreate  (procedure)
  Parameters:  none
  Notes:
    The caption, the DIN Rail button's text and the scales.
  =========================================================================== }
procedure TfrEnclPanel.AfterCreate;
var
  i: Integer;
begin
  inherited AfterCreate;
  lbCaption.Caption := rsEnclPanelPane;
  sbDinRail.Caption := rsDinRail;

  if sbDinRail.Glyph.Empty and (sbDinRail.Images = nil) then
    MakeRailGlyph;
  lbScale.Caption := rsLayoutScale;
  FFilling := True;
  try
    cbScale.Items.Clear;
    for i := 0 to High(LAYOUT_SCALES) do
      cbScale.Items.Add(LayoutScaleText(LAYOUT_SCALES[i]));
  finally
    FFilling := False;
  end;
end;

{ ===========================================================================
  TfrEnclPanel.MakeRailGlyph  (procedure)
  Parameters:  none
  Notes:
    The DIN Rail button's picture when the designer gave it none: a short piece of upright rail (its folds and two slots), 24 x 24, drawn here.
  =========================================================================== }
procedure TfrEnclPanel.MakeRailGlyph;
var
  B: TBitmap;
  i: Integer;
begin
  B := TBitmap.Create;
  try
    B.SetSize(24, 24);
    B.Canvas.Brush.Color := clFuchsia;
    B.Canvas.FillRect(0, 0, 24, 24);
    B.Canvas.Brush.Color := $00E0E0E0;
    B.Canvas.Pen.Color := clBlack;
    B.Canvas.Rectangle(5, 1, 19, 23);
    for i := 0 to 1 do
    begin
      B.Canvas.MoveTo(7 + i * 8, 1);
      B.Canvas.LineTo(7 + i * 8, 23);
    end;
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.RoundRect(10, 4, 14, 11, 4, 4);
    B.Canvas.RoundRect(10, 13, 14, 20, 4, 4);
    B.TransparentColor := clFuchsia;
    B.Transparent := True;
    sbDinRail.Glyph.Assign(B);
  finally
    B.Free;
  end;
end;

{ ===========================================================================
  TfrEnclPanel.ShowScale  (procedure)
  Parameters:
    AScale: Double - Current sheet scale, or zero to disable the selector
  Notes:
    Select a matching preset or display the custom scale without triggering an edit. Disable the
    selector when no scale is available.
  =========================================================================== }
procedure TfrEnclPanel.ShowScale(AScale: Double);
var
  i: Integer;
begin
  FFilling := True;
  try
    cbScale.Enabled := AScale > 0;
    cbScale.ItemIndex := -1;
    for i := 0 to High(LAYOUT_SCALES) do
      if Abs(LAYOUT_SCALES[i] - AScale) < 1E-6 then
        cbScale.ItemIndex := i;
    if (cbScale.ItemIndex < 0) and (AScale > 0) then
      cbScale.Text := LayoutScaleText(AScale);
  finally
    FFilling := False;
  end;
end;

{ ===========================================================================
  TfrEnclPanel.ChosenScale  (function)
  Parameters:  none
  Notes:
    Return the scale represented by the selected preset, or zero when no preset is selected.
  =========================================================================== }
function TfrEnclPanel.ChosenScale: Double;
begin
  Result := 0;
  if (cbScale.ItemIndex >= 0) and (cbScale.ItemIndex <= High(LAYOUT_SCALES)) then
    Result := LAYOUT_SCALES[cbScale.ItemIndex];
end;

{ ===========================================================================
  TfrEnclPanel.Connect  (procedure)
  Parameters:
    AContext: TRibbonContext - Ribbon context for the owning window
  Notes:
    Initialize the Subpanel pane and link the DIN rail tool and terminal block command to the window's
    actions.
  =========================================================================== }
procedure TfrEnclPanel.Connect(AContext: TRibbonContext);
begin
  FContext := AContext;
  AfterCreate;
  FContext.BindTool(sbDinRail, vtDinRail);
  FContext.RefreshTools;
  sbTermBlocks.Action := FContext.TermBlocks;
end;

{ ===========================================================================
  TfrEnclPanel.RefreshView  (procedure)
  Parameters:  none
  Notes:
    Display the current sheet scale and enable terminal block editing only when the sheet contains a DIN
    rail.
  =========================================================================== }
procedure TfrEnclPanel.RefreshView;
var
  V: TSchematicView;
begin
  V := FContext.View;
  if (V = nil) or (V.Sheet = nil) then
  begin
    ShowScale(0);
    FContext.TermBlocks.Enabled := False;
    Exit;
  end;
  ShowScale(V.Sheet.Options.LayoutScale);
  FContext.TermBlocks.Enabled := V.DinRailCount > 0;
end;

{ ===========================================================================
  TfrEnclPanel.ScaleChange  (procedure)
  Parameters:
    Sender: TObject - Layout scale selector
  Notes:
    Apply the selected scale to the active layout while ignoring changes caused by refreshing the list.
  =========================================================================== }
procedure TfrEnclPanel.ScaleChange(Sender: TObject);
var
  V: TSchematicView;
begin
  if FFilling or (FContext = nil) or (ChosenScale <= 0) then Exit;
  V := FContext.View;
  if (V <> nil) and (V.Sheet <> nil) then
    V.SetLayoutScale(ChosenScale);
end;

end.
