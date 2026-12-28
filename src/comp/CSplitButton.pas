// SPDX-License-Identifier: LGPL-2.1-or-later
{ CSplitButton - a split button: clicking the main part runs the button's action (OnClick), clicking the arrow part opens a pop-up menu (DownArrowPopup).
  Drawn with the platform theme (ThemeServices) so it looks like the other buttons; the arrow is a small triangle drawn here, so no symbol font is needed.
  Made in code (TSplitButton.Create(Owner); Parent := ...) or put on the palette by registering the unit in a package.
  Like a TSpeedButton it has no window of its own: it can be see-through (Transparent) and it never takes the keyboard focus.
  J57: SplitButton False makes it one button that opens the menu wherever it is clicked; Layout sbGlyphTop lays it out as an office ribbon button: the image
  centred at the top, the caption under it, then a line and the arrow part along the bottom.
  DropDownVisible False: no arrow part at all (no line, no arrow, no menu): the whole button is the main part and it behaves as a TSpeedButton (OnClick, AutoCheck, Checked).
  Licence: LGPL 2.1 or later, as the rest of this port. }
unit CSplitButton;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Controls, Graphics, Menus, ImgList, Themes, LCLType, LCLIntf,
  LResources;

type
  TSplitPart = (spNone, spMain, spArrow);
  { sbGlyphLeft: image and caption side by side, the arrow part on the right; sbGlyphTop: image at the top, caption under it, the arrow part along the bottom }
  TSplitButtonLayout = (sbGlyphLeft, sbGlyphTop);

  { TSplitButton }
  TSplitButton = class(TGraphicControl)
  private
    FDownArrowPopup: TPopupMenu;
    FImages: TCustomImageList;
    FImageChangeLink: TChangeLink;   // tells the button when the pictures of its list change (a theme copies other pictures in)
    FImageIndex: Integer;
    FImageWidth: Integer;
    FArrowWidth: Integer;
    FFlat: Boolean;
    FChecked, FAutoCheck: Boolean;
    FTransparent: Boolean;
    FHot, FDown: TSplitPart;
    FOnDropDown: TNotifyEvent;
    FOnDropDownClick: TNotifyEvent;
    FShowing: Boolean;
    FAllowClick: Boolean;       // OnClick may run: only for the release on the main part (the control style also sends a Click for a release on the arrow)
    FArrowPending: Boolean;     // the arrow was pressed and the drop-down form opens when it is released
    FSplit: Boolean;            // J57: two parts (button and arrow); False: one part that drops the menu
    FLayout: TSplitButtonLayout;
    FDropDownVisible: Boolean;  // False: the button has no arrow part (a TSpeedButton)
    procedure SetDropDownVisible(AValue: Boolean);
    procedure SetSplit(AValue: Boolean);
    procedure SetLayout(AValue: TSplitButtonLayout);
    procedure SetDownArrowPopup(AValue: TPopupMenu);
    procedure ImageListChange(Sender: TObject);
    procedure SetImages(AValue: TCustomImageList);
    procedure SetImageIndex(AValue: Integer);
    procedure SetImageWidth(AValue: Integer);
    procedure SetArrowWidth(AValue: Integer);
    procedure SetFlat(AValue: Boolean);
    procedure SetChecked(AValue: Boolean);
    procedure SetTransparent(AValue: Boolean);
    procedure SetHot(AValue: TSplitPart);
    function PartAt(X, Y: Integer): TSplitPart;
    function MainRect: TRect;
    function ArrowRect: TRect;
    function ArrowPixels: Integer;
    procedure DrawPart(const R: TRect; Part: TSplitPart);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure TextChanged; override;
    procedure CMEnabledChanged(var Msg); message CM_ENABLEDCHANGED;
    class function GetControlClassDefaultSize: TSize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Opens the menu under the button (does nothing without a DownArrowPopup). }
    procedure DropDown;
    { runs OnClick only for a click on the main part (a release on the arrow opens the drop-down and is not a click) }
    procedure Click; override;
    { Where DownArrowPopup opens, in the button's own coordinates: the left edge of the arrow part, 1 pixel below the bottom. }
    function DropDownPoint: TPoint;
    property HotPart: TSplitPart read FHot;
    property DownPart: TSplitPart read FDown;
  published
    property Action;
    property Align;
    property Anchors;
    property BorderSpacing;
    property Caption;
    property Color;
    property Constraints;
    { The menu the arrow part opens on a left click. It is separate from PopupMenu (the right click menu). }
    property DownArrowPopup: TPopupMenu read FDownArrowPopup write SetDownArrowPopup;
    property Enabled;
    property Font;
    property Hint;
    property ImageIndex: Integer read FImageIndex write SetImageIndex default -1;
    property Images: TCustomImageList read FImages write SetImages;
    { Which size of the image list to draw from (a list can hold several, say 24 x 24 and 32 x 32): the image width in pixels. 0 = the list's own width. }
    property ImageWidth: Integer read FImageWidth write SetImageWidth default 0;
    property ArrowWidth: Integer read FArrowWidth write SetArrowWidth default 16;
    { Flat: no frame until the mouse is over the button or it is pressed, as a flat TSpeedButton (the toolbar look). }
    property Flat: Boolean read FFlat write SetFlat default False;
    { Checked: the main part is shown pressed in (the on state of a toggle button), also on a flat button, until it is set False again. }
    property Checked: Boolean read FChecked write SetChecked default False;
    { AutoCheck: a click on the main part turns Checked over (before OnClick runs). }
    property AutoCheck: Boolean read FAutoCheck write FAutoCheck default False;
    { Transparent (the default): nothing is painted behind the button, the parent shows through (a flat button at rest is just its image and text). False: the button is filled with Color first. }
    property Transparent: Boolean read FTransparent write SetTransparent default True;
    { SplitButton (the default): the main part runs OnClick, the arrow part drops the menu. False: one button; a click anywhere on it drops DownArrowPopup
      (OnClick does not run) }
    property SplitButton: Boolean read FSplit write SetSplit default True;
    { Layout: sbGlyphLeft (the default) image and caption side by side, the arrow part on the right (ArrowWidth wide); sbGlyphTop image centred at the top,
      caption under it, a line, and the arrow part along the bottom (ArrowWidth high) }
    property Layout: TSplitButtonLayout read FLayout write SetLayout default sbGlyphLeft;
    { DropDownVisible (the default): the arrow part is drawn and drops the menu. False: no divider line and no arrow are drawn, the whole button is the main part
      (a click anywhere runs OnClick, also when SplitButton is False), and nothing drops down: DropDown, OnDropDown and OnDropDownClick do nothing }
    property DropDownVisible: Boolean read FDropDownVisible write SetDropDownVisible default True;
    property ParentColor;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property Visible;
    property OnClick;
    property OnDropDown: TNotifyEvent read FOnDropDown write FOnDropDown;
    { the arrow part was clicked: for an owner that shows a form instead of a pop-up menu (assign no DownArrowPopup then); fires after OnDropDown }
    property OnDropDownClick: TNotifyEvent read FOnDropDownClick write FOnDropDownClick;
    property OnMouseDown;
    property OnMouseUp;
  end;

procedure Register;

implementation

procedure Register;
begin
  RegisterComponents('Additional', [TSplitButton]);
end;

{ ===========================================================================
  TSplitButton.Create  (constructor)
  Parameters:
    AOwner: TComponent - the owner
  Notes:
    Makes a split button 100 x 25 with a 16 pixel arrow part. Like a TSpeedButton it has no window of its own, so it can be see-through and does not take the focus.
  =========================================================================== }
constructor TSplitButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csCaptureMouse, csClickEvents, csSetCaption, csDoubleClicks] - [csOpaque];
  FImageIndex := -1;
  FTransparent := True;
  ParentColor := True;
  FArrowWidth := 16;
  FSplit := True;
  FDropDownVisible := True;
  FLayout := sbGlyphLeft;
  FHot := spNone;
  FDown := spNone;
  SetInitialBounds(0, 0, 100, 25);
  FImageChangeLink := TChangeLink.Create;
  FImageChangeLink.OnChange := @ImageListChange;
end;

{ ===========================================================================
  TSplitButton.Destroy  (destructor)
  Notes:
    Leaves the image list's change notices before the link is freed.
  =========================================================================== }
destructor TSplitButton.Destroy;
begin
  if FImages <> nil then
    FImages.UnRegisterChanges(FImageChangeLink);
  FImageChangeLink.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TSplitButton.ImageListChange  (procedure)
  Parameters:
    Sender: TObject - the image list
  Notes:
    The pictures of the list changed (pictures added, or a whole set copied in with Assign for the light or dark theme): the button is drawn again.
  =========================================================================== }
procedure TSplitButton.ImageListChange(Sender: TObject);
begin
  Invalidate;
end;

class function TSplitButton.GetControlClassDefaultSize: TSize;
begin
  Result.cx := 100;
  Result.cy := 25;
end;

procedure TSplitButton.SetDownArrowPopup(AValue: TPopupMenu);
begin
  if FDownArrowPopup = AValue then
    Exit;
  FDownArrowPopup := AValue;
  if AValue <> nil then
    AValue.FreeNotification(Self);
end;

procedure TSplitButton.SetImages(AValue: TCustomImageList);
begin
  if FImages = AValue then
    Exit;
  if FImages <> nil then
    FImages.UnRegisterChanges(FImageChangeLink);
  FImages := AValue;
  if AValue <> nil then
  begin
    AValue.FreeNotification(Self);
    AValue.RegisterChanges(FImageChangeLink);
  end;
  Invalidate;
end;

procedure TSplitButton.SetImageIndex(AValue: Integer);
begin
  if FImageIndex = AValue then
    Exit;
  FImageIndex := AValue;
  Invalidate;
end;

procedure TSplitButton.SetImageWidth(AValue: Integer);
begin
  if AValue < 0 then
    AValue := 0;
  if FImageWidth = AValue then
    Exit;
  FImageWidth := AValue;
  Invalidate;
end;

procedure TSplitButton.SetArrowWidth(AValue: Integer);
begin
  if AValue < 8 then
    AValue := 8;
  if FArrowWidth = AValue then
    Exit;
  FArrowWidth := AValue;
  Invalidate;
end;

procedure TSplitButton.SetFlat(AValue: Boolean);
begin
  if FFlat = AValue then
    Exit;
  FFlat := AValue;
  Invalidate;
end;

procedure TSplitButton.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then
    Exit;
  FChecked := AValue;
  Invalidate;
end;

procedure TSplitButton.SetTransparent(AValue: Boolean);
begin
  if FTransparent = AValue then
    Exit;
  FTransparent := AValue;
  Invalidate;
end;

procedure TSplitButton.SetSplit(AValue: Boolean);
begin
  if FSplit = AValue then
    Exit;
  FSplit := AValue;
  Invalidate;
end;

{ ===========================================================================
  TSplitButton.SetDropDownVisible  (procedure)
  Parameters:
    AValue: Boolean - show the arrow part
  Notes:
    Hidden, a press that is waiting for its release on the arrow is dropped and the parts are drawn again (the main part is the whole button).
  =========================================================================== }
procedure TSplitButton.SetDropDownVisible(AValue: Boolean);
begin
  if FDropDownVisible = AValue then
    Exit;
  FDropDownVisible := AValue;
  FArrowPending := False;
  FHot := spNone;
  FDown := spNone;
  Invalidate;
end;

procedure TSplitButton.SetLayout(AValue: TSplitButtonLayout);
begin
  if FLayout = AValue then
    Exit;
  FLayout := AValue;
  Invalidate;
end;

procedure TSplitButton.SetHot(AValue: TSplitPart);
begin
  if FHot = AValue then
    Exit;
  FHot := AValue;
  Invalidate;
end;

procedure TSplitButton.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if Operation = opRemove then
  begin
    if AComponent = FDownArrowPopup then
      FDownArrowPopup := nil;
    if AComponent = FImages then
      FImages := nil;      // (a list being freed: its change notices go with it)
  end;
end;

procedure TSplitButton.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TSplitButton.CMEnabledChanged(var Msg);
begin
  Invalidate;
end;

{ ===========================================================================
  TSplitButton.MainRect / ArrowRect / PartAt  (geometry)
  Notes:
    The arrow part is the last ArrowWidth pixels (at 100 percent screen scaling; scaled for the screen) on the right, the main part is the rest; with
    Layout sbGlyphTop the arrow part is the bottom ArrowWidth pixels. Not split (SplitButton False), the whole button is the arrow part: a click anywhere
    drops the menu. DropDownVisible False: the whole button is the main part and the arrow part is empty.
  =========================================================================== }
function TSplitButton.MainRect: TRect;
begin
  if not FDropDownVisible then
    Result := ClientRect
  else if FLayout = sbGlyphTop then
    Result := Rect(0, 0, Width, Height - ArrowPixels)
  else
    Result := Rect(0, 0, Width - ArrowPixels, Height);
end;

{ the arrow part's width in pixels: ArrowWidth is its width at 100 percent, scaled for the screen (150 percent: 16 is 24) }
function TSplitButton.ArrowPixels: Integer;
begin
  Result := Scale96ToScreen(FArrowWidth);
end;

function TSplitButton.ArrowRect: TRect;
begin
  if not FDropDownVisible then
    Result := Rect(Width, Height, Width, Height)
  else if FLayout = sbGlyphTop then
    Result := Rect(0, Height - ArrowPixels, Width, Height)
  else
    Result := Rect(Width - ArrowPixels, 0, Width, Height);
end;

function TSplitButton.PartAt(X, Y: Integer): TSplitPart;
begin
  if (X < 0) or (X >= Width) or (Y < 0) or (Y >= Height) then
    Result := spNone
  else if not FDropDownVisible then
    Result := spMain
  else if not FSplit then
    Result := spArrow
  else if (FLayout = sbGlyphTop) and (Y >= Height - ArrowPixels) then
    Result := spArrow
  else if (FLayout = sbGlyphLeft) and (X >= Width - ArrowPixels) then
    Result := spArrow
  else
    Result := spMain;
end;

{ ===========================================================================
  TSplitButton.DrawPart  (procedure)
  Parameters:
    const R: TRect - where the part goes
    Part: TSplitPart - which part (decides the state it is drawn in)
  Notes:
    Draws one half: the theme's button for the whole control, clipped to the half, in the state of that half
    (hot or pressed only for the half the mouse is on); the other half stays normal, as in office style split buttons.
    A flat button uses the tool bar button parts, as a flat TSpeedButton does, so with LazDark it is drawn dark like
    the speed buttons beside it; a non flat one uses the push button parts.
  =========================================================================== }
procedure TSplitButton.DrawPart(const R: TRect; Part: TSplitPart);
var
  Det: TThemedElementDetails;
  Mouse: Boolean;
begin
  Mouse := FHot <> spNone;      // (the pointer is over the button, either part)
  if FFlat then
  begin
    { a flat button is drawn as a tool bar button, as TSpeedButton draws a flat one (ToolButtonPart in LCL's speedbutton.inc): so it looks like the
      speed buttons beside it in every theme (LazDark draws the tool bar parts dark: checked $626262 with the accent edge) }
    if not Enabled then
      Det := ThemeServices.GetElementDetails(ttbButtonDisabled)
    else if (Part = spMain) and FChecked then
    begin
      if Mouse then
        Det := ThemeServices.GetElementDetails(ttbButtonCheckedHot)
      else
        Det := ThemeServices.GetElementDetails(ttbButtonChecked);
    end
    else if FDown = Part then
      Det := ThemeServices.GetElementDetails(ttbButtonPressed)
    else if (FHot = Part) and (FDown = spNone) then
      Det := ThemeServices.GetElementDetails(ttbButtonHot)
    else
      Det := ThemeServices.GetElementDetails(ttbButtonNormal);
  end
  else if not Enabled then
    Det := ThemeServices.GetElementDetails(tbPushButtonDisabled)
  else if (FDown = Part) or ((Part = spMain) and FChecked) then
    Det := ThemeServices.GetElementDetails(tbPushButtonPressed)
  else if (FHot = Part) and (FDown = spNone) then
    Det := ThemeServices.GetElementDetails(tbPushButtonHot)
  else
    Det := ThemeServices.GetElementDetails(tbPushButtonNormal);
  { the whole button is drawn, clipped to the part, so the frame is one frame round both parts and not one each }
  Canvas.ClipRect := R;
  Canvas.Clipping := True;
  ThemeServices.DrawElement(Canvas.Handle, Det, ClientRect, nil);
  Canvas.Clipping := False;
end;

{ ===========================================================================
  TSplitButton.Paint  (procedure)
  Notes:
    Draws both halves (one, not split), the image and caption centred in the main half (side by side, or the image over the caption with Layout
    sbGlyphTop), a small filled triangle in the arrow half, and the line between the halves.
  =========================================================================== }
procedure TSplitButton.Paint;
var
  M, A: TRect;
  TW, TH, IW, IH, X, Y, CX, CY, S: Integer;
  Cap: String;
  Res: TScaledImageListResolution;
begin
  M := MainRect;
  A := ArrowRect;
  { Transparent: what is behind the button is the parent's (nothing is painted); otherwise the control is filled with Color first }
  if not FTransparent then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := Color;
    Canvas.FillRect(ClientRect);
  end;
  { a flat button at rest has no frame: only what is under it }
  if not (FFlat and Enabled and (FHot = spNone) and (FDown = spNone) and not FChecked) then
  begin
    if not FDropDownVisible then
      { (no arrow part: one button, in the state of the main part) }
      DrawPart(ClientRect, spMain)
    else if FSplit then
    begin
      DrawPart(M, spMain);
      DrawPart(A, spArrow);
      { the divider between the parts, a little shorter than the button (across it when the arrow part is at the bottom) }
      Canvas.Pen.Color := clBtnShadow;
      if FLayout = sbGlyphTop then
        Canvas.Line(4, A.Top, Width - 4, A.Top)
      else
        Canvas.Line(A.Left, 4, A.Left, Height - 4);
    end
    else
      { (one button: drawn whole, in the state of its one part) }
      DrawPart(ClientRect, spArrow);
  end;
  Canvas.Font.Assign(Font);
  if Enabled then
    Canvas.Font.Color := clBtnText
  else
    Canvas.Font.Color := clGrayText;
  Canvas.Brush.Style := bsClear;
  { (an accelerator's & is not drawn; && is one &) }
  Cap := StringReplace(StringReplace(StringReplace(Caption, '&&', #1, [rfReplaceAll]), '&', '', [rfReplaceAll]), #1, '&', [rfReplaceAll]);
  TW := 0;
  if Cap <> '' then
    TW := Canvas.TextWidth(Cap);
  TH := Canvas.TextHeight('Wg');
  IW := 0;
  IH := 0;
  if (FImages <> nil) and (FImageIndex >= 0) and (FImageIndex < FImages.Count) then
  begin
    { the size asked for (ImageWidth), scaled for the screen's resolution by the list itself }
    Res := FImages.ResolutionForPPI[FImageWidth, Font.PixelsPerInch, 1.0];
    IW := Res.Width;
    IH := Res.Height;
  end;
  if FLayout = sbGlyphTop then
  begin
    { image centred at the top of the main part, the caption centred under it }
    Y := M.Top + ((M.Bottom - M.Top) - (IH + TH + Ord((IH > 0) and (TW > 0)) * 2)) div 2;
    if Y < M.Top + 2 then
      Y := M.Top + 2;
    if (FDown = spMain) or ((FDown = spArrow) and not FSplit) then
      Inc(Y);
    if IW > 0 then
    begin
      Res.Draw(Canvas, M.Left + ((M.Right - M.Left) - IW) div 2, Y, FImageIndex, Enabled);
      Inc(Y, IH + 2);
    end;
    if TW > 0 then
      Canvas.TextOut(M.Left + ((M.Right - M.Left) - TW) div 2, Y, Cap);
  end
  else
  begin
    X := M.Left + ((M.Right - M.Left) - (IW + TW + Ord((IW > 0) and (TW > 0)) * 4)) div 2;
    if X < M.Left + 2 then
      X := M.Left + 2;
    if IW > 0 then
    begin
      Res.Draw(Canvas, X, (Height - Res.Height) div 2, FImageIndex, Enabled);
      Inc(X, IW + 4);
    end;
    if TW > 0 then
    begin
      Y := (Height - TH) div 2;
      if FDown = spMain then
      begin
        Inc(X);
        Inc(Y);
      end;
      Canvas.TextOut(X, Y, Cap);
    end;
  end;
  { the arrow: a filled triangle in the middle of the arrow part; its size follows the button so it stays right at any scaling (none without an arrow part) }
  if not FDropDownVisible then
    Exit;      // (nothing more to draw)
  if FLayout = sbGlyphTop then
    S := (A.Bottom - A.Top) div 4
  else
    S := Height div 8;
  if S < 2 then
    S := 2;
  CX := A.Left + (A.Right - A.Left) div 2;
  CY := A.Top + (A.Bottom - A.Top) div 2;
  if FDown = spArrow then
    Inc(CY);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Canvas.Font.Color;
  Canvas.Pen.Color := Canvas.Font.Color;
  Canvas.Polygon([Point(CX - S, CY - S div 2), Point(CX + S, CY - S div 2), Point(CX, CY - S div 2 + S)]);
end;

{ ===========================================================================
  TSplitButton.DropDown  (procedure)
  Notes:
    Fires OnDropDown (so the menu can be filled in first) and OnDropDownClick (for an owner that shows its own form), then opens (when DownArrowPopup is assigned) DownArrowPopup at DropDownPoint: level with the left edge of the arrow part, 1 pixel below the button.
    The arrow shows pressed while the menu is open.
  =========================================================================== }
function TSplitButton.DropDownPoint: TPoint;
begin
  { (under the left edge of the arrow part; the whole button's left edge when the arrow part is along the bottom or the button is not split) }
  if (FLayout = sbGlyphTop) or not FSplit then
    Result := Point(0, Height + 1)
  else
    Result := Point(Width - ArrowPixels, Height + 1);
end;

procedure TSplitButton.DropDown;
var
  P: TPoint;
begin
  if FShowing or not FDropDownVisible then
    Exit;      // (already open, or the button has no arrow part)
  if Assigned(FOnDropDown) then
    FOnDropDown(Self);
  if Assigned(FOnDropDownClick) then
    FOnDropDownClick(Self);
  if FDownArrowPopup = nil then
    Exit;
  FShowing := True;
  FDown := spArrow;
  Invalidate;
  Update;
  try
    P := ControlToScreen(DropDownPoint);
    FDownArrowPopup.PopUp(P.X, P.Y);
  finally
    FShowing := False;
    FDown := spNone;
    FHot := spNone;
    Invalidate;
  end;
end;

procedure TSplitButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button <> mbLeft) or not Enabled then
    Exit;
  case PartAt(X, Y) of
    spMain:
      begin
        FDown := spMain;
        Invalidate;
      end;
    spArrow:
      { a menu opens at once, as any menu button; a form of the owner's opens when the button is released (opened under the pressed mouse, it would be deactivated by the release) }
      if (FDownArrowPopup <> nil) or not Assigned(FOnDropDownClick) then
        DropDown
      else
        FArrowPending := True;
  end;
end;

procedure TSplitButton.Click;
begin
  if FAllowClick then
    inherited Click;
end;

procedure TSplitButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Was: TSplitPart;
begin
  Was := FDown;
  if FArrowPending then
  begin
    FArrowPending := False;
    if (Button = mbLeft) and (PartAt(X, Y) = spArrow) then
      DropDown;
  end;
  if (Button = mbLeft) and (Was = spMain) then
  begin
    FDown := spNone;
    Invalidate;
    { the main action only when the button is released over the main part, as any button }
    if PartAt(X, Y) = spMain then
    begin
      if FAutoCheck then
        Checked := not FChecked;
      FAllowClick := True;
      try
        Click;
      finally
        FAllowClick := False;
      end;
    end;
  end;
  inherited MouseUp(Button, Shift, X, Y);
end;

procedure TSplitButton.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  SetHot(PartAt(X, Y));
end;

procedure TSplitButton.MouseLeave;
begin
  inherited MouseLeave;
  SetHot(spNone);
end;

initialization
  { the palette icon (24 x 24 PNG, made with lazres from tsplitbutton.png): found by the class name }
  {$I CSplitButton.lrs}

end.
