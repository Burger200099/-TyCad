// SPDX-License-Identifier: LGPL-2.1-or-later
{ TfrmBase: the form every window of the program is made from (the main window, the dialogs through TfrmDialogBase, the drop-downs, the shared
  controls). What all of them share goes here; for now that is the theme: SetTheme gives the form and every control on it, down through panels,
  pages, group boxes and frames, the light or the dark colours of consts.RibbonThemes.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit FTyBase;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls, Buttons, Grids, consts, UAppSettings;

type

  { TfrmBase }

  TfrmBase = class(TForm)
  private
    FTheme: TLDTheme;
    procedure ThemeOne(AControl: TControl; const Colors: TRibbonTheme);
  protected
    { a form that draws a control itself, or wants other colours for one, does it here and returns True (the control's children are still themed);
      the default does nothing and returns False }
    function ThemeControl(AControl: TControl; ATheme: TLDTheme): Boolean; virtual;
    { each time the form is shown it takes the program's theme (AppSettings.Theme), before its OnShow: a dialog made after the theme was changed
      opens in it }
    procedure DoShow; override;
  public
    { gives the form and every control on it (and their child controls, all the way down) the colours of the theme: the light theme gives each its
      system colours back (clDefault), the dark theme the dark content colours (the background and text of the ribbon's pages; text boxes, lists and
      grids a shade darker). Buttons, pictures and controls that draw themselves (paint boxes, the drawing area, the rulers) are left as they are }
    procedure SetTheme(ATheme: TLDTheme); overload;
    { gives the form and its controls the theme it has (Theme) again: for controls added since, or a form shown after the theme was set }
    procedure SetTheme; overload;
    { the theme SetTheme gave last (light until it is called) }
    property Theme: TLDTheme read FTheme;
  end;

var
  frmBase: TfrmBase;

implementation

{$R *.lfm}

{ ===========================================================================
  TfrmBase.ThemeControl  (function)
  Parameters:
    AControl: TControl - a control of the form; ATheme: TLDTheme - the theme being set
  Returns:
    Boolean - True when the form has given the control its colours itself (SetTheme then leaves it alone)
  =========================================================================== }
function TfrmBase.ThemeControl(AControl: TControl; ATheme: TLDTheme): Boolean;
begin
  Result := False;
end;

{ ===========================================================================
  TfrmBase.ThemeOne  (procedure)
  Parameters:
    AControl: TControl - the form or one of its controls
    const Colors: TRibbonTheme - the dark theme's colours (not used for the light theme)
  Notes:
    The control, then its children. Text boxes, lists, trees and grids (the "window" controls) get the darker background in the dark theme; panels,
    pages, labels, check boxes and the like the content colour. Buttons keep the system's look (Windows draws them itself).
  =========================================================================== }
procedure TfrmBase.ThemeOne(AControl: TControl; const Colors: TRibbonTheme);
var
  i: Integer;
  Skip, IsWindow: Boolean;
begin
  Skip := ThemeControl(AControl, FTheme);
  { (pictures and controls that paint themselves keep their colours; buttons are drawn by the system) }
  if (AControl is TPaintBox) or (AControl is TImage) or (AControl is TShape) or (AControl is TBevel) or (AControl is TCustomButton) or
     (AControl is TCustomSpeedButton) then
    Skip := True;
  if (AControl is TCustomControl) and not ((AControl is TCustomPanel) or (AControl is TCustomGrid) or (AControl is TCustomListBox) or
     (AControl is TScrollingWinControl) or (AControl is TCustomGroupBox)) then
    Skip := True;
  if not Skip then
  begin
    IsWindow := (AControl is TCustomEdit) or (AControl is TCustomListBox) or (AControl is TCustomComboBox) or (AControl is TCustomListView) or
      (AControl is TCustomTreeView) or (AControl is TCustomGrid);
    if FTheme = themeDark then
    begin
      if IsWindow then
        AControl.Color := Colors.HeaderColor
      else
        AControl.Color := Colors.ContentColor;
      AControl.Font.Color := Colors.ContentTextColor;
    end
    else
    begin
      AControl.Color := clDefault;
      AControl.Font.Color := clDefault;
    end;
  end;
  if AControl is TWinControl then
    for i := 0 to TWinControl(AControl).ControlCount - 1 do
      ThemeOne(TWinControl(AControl).Controls[i], Colors);
end;

{ ===========================================================================
  TfrmBase.SetTheme  (procedure)
  Parameters:
    ATheme: TLDTheme - themeLight or themeDark
  Notes:
    Walks the form and all its controls (ThemeOne). A form that draws something itself adds to it by overriding ThemeControl.
  =========================================================================== }
procedure TfrmBase.SetTheme(ATheme: TLDTheme);
begin
  FTheme := ATheme;
  ThemeOne(Self, RibbonThemes[Ord(ATheme)]);
  Invalidate;
end;

{ ===========================================================================
  TfrmBase.DoShow  (procedure)
  Notes:
    An override, not an OnShow / OnActivate handler: the forms set those for themselves (in their .lfm or code), which would replace one set here.
    Shown, not activated: activating happens at every switch between windows, and the theme only changes through ApplyTheme.
  =========================================================================== }
procedure TfrmBase.DoShow;
begin
  if AppSettings <> nil then
    SetTheme(AppSettings.Theme)
  else
    SetTheme;
  inherited DoShow;
end;

{ ===========================================================================
  TfrmBase.SetTheme  (procedure)
  Parameters:  none
  Notes:
    SetTheme(Theme): the form's own theme again.
  =========================================================================== }
procedure TfrmBase.SetTheme;
begin
  SetTheme(FTheme);
end;

end.
