{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkPaint;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows, Controls;

function HandleDarkMessage(Wnd: HWND; Control: TWinControl; Msg: UINT;
  W: WPARAM; L: LPARAM; out Value: LRESULT): Boolean;
procedure StyleIndicator(Wnd: HWND; Enable: Boolean);
procedure StyleUpDown(Wnd: HWND; Enable: Boolean);
procedure UpdateListBoxSelection(Wnd: HWND; Control: TWinControl; Msg: UINT;
  W: WPARAM; L: LPARAM);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Classes, Forms, ComCtrls, CommCtrl, Graphics, Themes, Win32Int, Win32WSComCtrls,
  LazUTF8, LazDarkTheme, LazDarkMenus, LazDarkNative, LazDark, Math, StdCtrls;

function UsesListBoxPalette(Wnd: HWND; Control: TWinControl): Boolean;
var
  Style: DWORD;
begin
  Result := False;
  if not DarkActive or LightDesignerContext or (Control = nil) or
    (Control.ClassType <> TListBox) or not IsWindow(Wnd) or
    (csDesigning in Control.ComponentState) or (csDestroying in Control.ComponentState) then Exit;
  Style := GetWindowLong(Wnd, GWL_STYLE);
  if Style and (LBS_OWNERDRAWFIXED or LBS_OWNERDRAWVARIABLE or LBS_NODATA or
    LBS_MULTICOLUMN or LBS_USETABSTOPS) <> 0 then Exit;
  Result := (TListBox(Control).Style = lbStandard) and
    not Assigned(TListBox(Control).OnDrawItem);
end;

procedure PaintListBoxSelection(Wnd: HWND; List: TListBox; DC: HDC);
var
  Client, Row, Visible: TRect;
  Style, TextFlags, Alignment: UINT;
  Count, Index, Selected, Caret, Len, Pad, Saved, Offset, TextX: Integer;
  Focused, Enabled, Multiple, DrawFocus: Boolean;
  Back, Ink: COLORREF;
  Text: UnicodeString;
  Font: HFONT;
begin
  if (DC = 0) or not GetClientRect(Wnd, Client) or IsRectEmpty(Client) then Exit;
  Count := SendMessage(Wnd, LB_GETCOUNT, 0, 0);
  Index := SendMessage(Wnd, LB_GETTOPINDEX, 0, 0);
  if (Count <= 0) or (Index < 0) or (Index >= Count) then Exit;
  Style := GetWindowLong(Wnd, GWL_STYLE);
  Multiple := Style and (LBS_MULTIPLESEL or LBS_EXTENDEDSEL) <> 0;
  Selected := LB_ERR;
  if not Multiple then
  begin
    Selected := SendMessage(Wnd, LB_GETCURSEL, 0, 0);
    if Selected = LB_ERR then Exit;
  end;
  Enabled := IsWindowEnabled(Wnd);
  Focused := GetFocus = Wnd;
  Caret := SendMessage(Wnd, LB_GETCARETINDEX, 0, 0);
  DrawFocus := Focused and (lboDrawFocusRect in List.Options) and
    (SendMessage(Wnd, WM_QUERYUISTATE, 0, 0) and UISF_HIDEFOCUS = 0);
  if Focused and Enabled then Back := RGB(38, 79, 120)
  else Back := RGB(65, 65, 65);
  if Enabled then Ink := RGB(255, 255, 255) else Ink := DisabledText;
  { Win32 list-box text starts three pixels in at 96 DPI. }
  Pad := Max(1, MulDiv(3, Max(96, Win32Int.GetDpiForWindow(Wnd)), 96));
  Offset := 0;
  if Style and WS_HSCROLL <> 0 then Offset := GetScrollPos(Wnd, SB_HORZ);
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, Client.Left, Client.Top, Client.Right, Client.Bottom);
    Font := HFONT(SendMessage(Wnd, WM_GETFONT, 0, 0));
    if Font <> 0 then Windows.SelectObject(DC, Font);
    SetBkColor(DC, Back);
    SetTextColor(DC, Ink);
    SetBkMode(DC, TRANSPARENT);
    Alignment := TA_TOP or TA_NOUPDATECP;
    if List.UseRightToLeftAlignment then Alignment := Alignment or TA_RIGHT
    else Alignment := Alignment or TA_LEFT;
    SetTextAlign(DC, Alignment);
    TextFlags := ETO_CLIPPED;
    if List.UseRightToLeftReading then TextFlags := TextFlags or ETO_RTLREADING;
    while Index < Count do
    begin
      if SendMessage(Wnd, LB_GETITEMRECT, Index, LPARAM(@Row)) = LB_ERR then Break;
      if Row.Top >= Client.Bottom then Break;
      if Windows.IntersectRect(Visible, Row, Client) and
        (((not Multiple) and (Index = Selected)) or
         (Multiple and (SendMessage(Wnd, LB_GETSEL, Index, 0) > 0))) then
      begin
        ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @Visible, nil, 0, nil);
        Len := SendMessageW(Wnd, LB_GETTEXTLEN, Index, 0);
        if Len > 0 then
        begin
          SetLength(Text, Len + 1);
          Len := SendMessageW(Wnd, LB_GETTEXT, Index, LPARAM(PWideChar(Text)));
          if Len > 0 then
          begin
            if List.UseRightToLeftAlignment then TextX := Row.Right - Pad + Offset
            else TextX := Row.Left + Pad - Offset;
            { DrawText would recalculate the row layout. }
            ExtTextOutW(DC, TextX, Row.Top, TextFlags, @Visible,
              PWideChar(Text), Len, nil);
          end;
        end;
        if DrawFocus and (Index = Caret) then Windows.DrawFocusRect(DC, Row);
      end;
      Inc(Index);
    end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure UpdateListBoxSelection(Wnd: HWND; Control: TWinControl; Msg: UINT;
  W: WPARAM; L: LPARAM);
var
  DC: HDC;
  Saved: Integer;
  Bounds: TRect;
  Origin: TPoint;
begin
  if not UsesListBoxPalette(Wnd, Control) then Exit;
  case Msg of
    WM_PAINT:
      begin
        if W <> 0 then PaintListBoxSelection(Wnd, TListBox(Control), HDC(W))
        else
        begin
          DC := GetDC(Wnd);
          if DC <> 0 then
          try
            PaintListBoxSelection(Wnd, TListBox(Control), DC);
          finally
            ReleaseDC(Wnd, DC);
          end;
        end;
      end;
    WM_PRINTCLIENT:
      PaintListBoxSelection(Wnd, TListBox(Control), HDC(W));
    WM_PRINT:
      if (W <> 0) and (L and PRF_CLIENT <> 0) and
        ((L and PRF_CHECKVISIBLE = 0) or IsWindowVisible(Wnd)) and
        GetWindowRect(Wnd, Bounds) then
      begin
        Origin := Default(TPoint);
        if not ClientToScreen(Wnd, Origin) then Exit;
        DC := HDC(W);
        Saved := SaveDC(DC);
        if Saved = 0 then Exit;
        try
          OffsetViewportOrgEx(DC, Origin.X - Bounds.Left, Origin.Y - Bounds.Top, nil);
          PaintListBoxSelection(Wnd, TListBox(Control), DC);
        finally
          RestoreDC(DC, Saved);
        end;
      end;
    WM_SETFOCUS, WM_KILLFOCUS, WM_ENABLE, WM_SETFONT, WM_UPDATEUISTATE,
    WM_KEYDOWN, WM_KEYUP, WM_CHAR, WM_LBUTTONDOWN, WM_LBUTTONUP, WM_LBUTTONDBLCLK,
    WM_CAPTURECHANGED, WM_CANCELMODE, WM_HSCROLL, WM_VSCROLL, WM_MOUSEWHEEL,
    LB_SETCURSEL, LB_SETSEL, LB_SELITEMRANGE, LB_SELITEMRANGEEX,
    LB_SETCARETINDEX, LB_SETTOPINDEX:
      InvalidateRect(Wnd, nil, False);
    WM_MOUSEMOVE:
      if W and MK_LBUTTON <> 0 then InvalidateRect(Wnd, nil, False);
  end;
end;

{ Classic BUTTON paints an embossed white shadow even when the parent
  supplies a dark background. Replace just the disabled label. }
procedure DrawIndicatorLabel(Wnd: HWND; DC: HDC; Style: UINT; Bounds: TRect;
  const Glyph: TRect; Pad: Integer; Ink: COLORREF; FullPaint: Boolean);
var
  Caption: UnicodeString;
  Flags: UINT;
  Measured: TRect;
  TextWidth, TextHeight: Integer;
begin
  if Style and (BS_BITMAP or BS_ICON or BS_PUSHLIKE) <> 0 then Exit;
  SetLength(Caption, GetWindowTextLengthW(Wnd) + 1);
  SetLength(Caption, GetWindowTextW(Wnd, PWideChar(Caption), Length(Caption)));
  if Caption = '' then Exit;
  if Style and BS_LEFTTEXT <> 0 then Bounds.Right := Glyph.Left
  else Bounds.Left := Glyph.Right;
  if not FullPaint then ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @Bounds, nil, 0, nil);
  if Style and BS_LEFTTEXT <> 0 then Dec(Bounds.Right, 2 * Pad)
  else Inc(Bounds.Left, 2 * Pad);
  Flags := DT_SINGLELINE;
  if Style and BS_MULTILINE <> 0 then Flags := DT_WORDBREAK;
  case Style and BS_CENTER of
    BS_RIGHT: Flags := Flags or DT_RIGHT;
    BS_CENTER: Flags := Flags or DT_CENTER;
  end;
  if GetWindowLong(Wnd, GWL_EXSTYLE) and WS_EX_RTLREADING <> 0 then
    Flags := Flags or DT_RTLREADING;
  if SendMessage(Wnd, WM_QUERYUISTATE, 0, 0) and UISF_HIDEACCEL <> 0 then
    Flags := Flags or DT_HIDEPREFIX;
  if IsRectEmpty(Bounds) then Exit;
  Measured := Bounds;
  DrawTextW(DC, PWideChar(Caption), Length(Caption), Measured, Flags or DT_CALCRECT);
  case Style and BS_VCENTER of
    BS_TOP: ;
    BS_BOTTOM: Bounds.Top := Bounds.Bottom - Measured.Height;
    else Inc(Bounds.Top, (Bounds.Height - Measured.Height) div 2);
  end;
  SetTextColor(DC, Ink);
  if FullPaint then SetBkMode(DC, TRANSPARENT);
  DrawTextW(DC, PWideChar(Caption), Length(Caption), Bounds, Flags);
  if FullPaint and (GetFocus = Wnd) and IsWindowEnabled(Wnd) and
    (SendMessage(Wnd, WM_QUERYUISTATE, 0, 0) and UISF_HIDEFOCUS = 0) then
  begin
    TextWidth := Min(Measured.Width, Bounds.Width);
    TextHeight := Min(Measured.Height, Bounds.Height);
    case Style and BS_CENTER of
      BS_RIGHT: Measured.Left := Bounds.Right - TextWidth;
      BS_CENTER: Measured.Left := Bounds.Left + (Bounds.Width - TextWidth) div 2;
      else Measured.Left := Bounds.Left;
    end;
    Measured.Top := Bounds.Top;
    Measured.Right := Measured.Left + TextWidth;
    Measured.Bottom := Measured.Top + TextHeight;
    InflateRect(Measured, 1, 1);
    Windows.DrawFocusRect(DC, Measured);
  end;
end;

procedure DrawIndicator(Wnd: HWND; DC: HDC; FullPaint: Boolean = False);
var
  Control: TWinControl;
  Part: TThemedButton;
  Bounds, R, CaptionGap, CaptionBand: TRect;
  Style, ButtonType, Check, State, Flags, Dpi: UINT;
  Size: TSize;
  Caption: UnicodeString;
  Pad, Saved: Integer;
  Back, Ink: COLORREF;
  Mouse: TPoint;
  Hovered: Boolean;
begin
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    Control := FindControl(Wnd);
    Back := Surface;
    if Control <> nil then Back := Control.GetRGBColorResolvingParent;
    SelectObject(DC, HFONT(SendMessage(Wnd, WM_GETFONT, 0, 0)));
    SetBkColor(DC, Back);
    GetClientRect(Wnd, Bounds);
    if FullPaint then
    begin
      if Control <> nil then SelectObject(DC, Control.Font.Handle);
      SetTextAlign(DC, TA_LEFT or TA_TOP or TA_NOUPDATECP);
      ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @Bounds, nil, 0, nil);
    end;
    Style := GetWindowLong(Wnd, GWL_STYLE);
    ButtonType := Style and $F;
    Dpi := Win32Int.GetDpiForWindow(Wnd);
    Pad := Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi);
    if ButtonType = BS_GROUPBOX then
    begin
      { Leave the interior to the LCL, including any graphic children. }
      SetLength(Caption, GetWindowTextLengthW(Wnd) + 1);
      SetLength(Caption, GetWindowTextW(Wnd, PWideChar(Caption), Length(Caption)));
      Flags := DT_SINGLELINE;
      if SendMessage(Wnd, WM_QUERYUISTATE, 0, 0) and UISF_HIDEACCEL <> 0 then
        Flags := Flags or DT_HIDEPREFIX;
      if GetWindowLong(Wnd, GWL_EXSTYLE) and WS_EX_RTLREADING <> 0 then
        Flags := Flags or DT_RTLREADING;
      if Control <> nil then SelectObject(DC, Control.Font.Handle);
      SetTextAlign(DC, TA_LEFT or TA_TOP or TA_NOUPDATECP);
      R := Rect(0, 0, 0, 0);
      if Caption <> '' then
        DrawTextW(DC, PWideChar(Caption), Length(Caption), R, Flags or DT_CALCRECT)
      else
        DrawTextW(DC, PWideChar(UnicodeString(' ')), 1, R, Flags or DT_CALCRECT);
      CaptionBand := Bounds;
      CaptionBand.Bottom := R.Bottom + Pad;
      if CaptionBand.Bottom > Bounds.Bottom then CaptionBand.Bottom := Bounds.Bottom;
      ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @CaptionBand, nil, 0, nil);
      Bounds.Top := R.Height div 2;
      if (Caption <> '') and (R.Width > 0) then
      begin
        case Style and BS_CENTER of
          BS_RIGHT: Windows.OffsetRect(R, Bounds.Right - R.Width - 4 * Pad, 0);
          BS_CENTER: Windows.OffsetRect(R, (Bounds.Width - R.Width) div 2, 0);
          else Windows.OffsetRect(R, 4 * Pad, 0);
        end;
        CaptionGap := R;
        InflateRect(CaptionGap, Pad, Pad);
        SetBkMode(DC, TRANSPARENT);
        if not IsWindowEnabled(Wnd) then SetTextColor(DC, DisabledText)
        else if (Control <> nil) and (Control.Font.Color <> clDefault) then
          SetTextColor(DC, ColorToRGB(Control.Font.Color))
        else SetTextColor(DC, Foreground);
        R.Bottom := CaptionBand.Bottom;
        DrawTextW(DC, PWideChar(Caption), Length(Caption), R, Flags or DT_NOCLIP);
        ExcludeClipRect(DC, CaptionGap.Left, CaptionGap.Top,
          CaptionGap.Right, CaptionGap.Bottom);
      end;
      Windows.FrameRect(DC, Bounds, DarkBrush(COLOR_BTNSHADOW));
      InflateRect(Bounds, -1, -1);
      Windows.FrameRect(DC, Bounds, DarkBrush(COLOR_BTNFACE));
      Exit;
    end;

    if IsWindows10 and (Style and (BS_BITMAP or BS_ICON or BS_PUSHLIKE) <> 0) then Exit;
    Check := SendMessage(Wnd, BM_GETCHECK, 0, 0);
    State := SendMessage(Wnd, BM_GETSTATE, 0, 0);
    Hovered := State and $200 <> 0;
    if IsWindows10 and GetCursorPos(Mouse) then
      Hovered := WindowFromPoint(Mouse) = Wnd;
    if ButtonType in [BS_RADIOBUTTON, BS_AUTORADIOBUTTON] then
    begin
      if Check = BST_CHECKED then Part := tbRadioButtonCheckedNormal
      else Part := tbRadioButtonUncheckedNormal;
    end
    else case Check of
      BST_CHECKED: Part := tbCheckBoxCheckedNormal;
      BST_INDETERMINATE: Part := tbCheckBoxMixedNormal;
      else Part := tbCheckBoxUncheckedNormal;
    end;
    if not IsWindowEnabled(Wnd) then Inc(Part, 3)
    else if State and BST_PUSHED <> 0 then Inc(Part, 2)
    else if Hovered then Inc(Part);
    Size := ThemeServices.GetDetailSizeForPPI(ThemeServices.GetElementDetails(Part), Dpi);
    if FullPaint then
    begin
      if Size.cx <= 0 then Size.cx := MulDiv(13, Dpi, 96);
      if Size.cy <= 0 then Size.cy := MulDiv(13, Dpi, 96);
      Size.cx := Min(Size.cx, Bounds.Width);
      Size.cy := Min(Size.cy, Bounds.Height);
    end;
    if (Size.cx <= 0) or (Size.cy <= 0) then Exit;
    R := Bounds;
    if Style and BS_LEFTTEXT <> 0 then R.Left := R.Right - Size.cx
    else R.Right := R.Left + Size.cx;
    case Style and BS_VCENTER of
      BS_TOP: R.Top := Bounds.Top;
      BS_BOTTOM: R.Top := R.Bottom - Size.cy;
      else R.Top := (Bounds.Height - Size.cy) div 2;
    end;
    R.Bottom := R.Top + Size.cy;
    ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @R, nil, 0, nil);
    ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(Part), R);
    if FullPaint then
    begin
      Ink := Foreground;
      if not IsWindowEnabled(Wnd) then Ink := DisabledText
      else if (Control <> nil) and (Control.Font.Color <> clDefault) then
        Ink := ColorToRGB(Control.Font.Color);
      DrawIndicatorLabel(Wnd, DC, Style, Bounds, R, Pad, Ink, True);
    end
    else if not IsWindowEnabled(Wnd) then
      DrawIndicatorLabel(Wnd, DC, Style, Bounds, R, Pad, DisabledText, False);
  finally
    RestoreDC(DC, Saved);
  end;
end;

function UseIndicatorPainting(Wnd: HWND): Boolean;
begin
  Result := not (wsIndicator in NativeStyles) or
    ((doBoldCheckBoxMark in GetVisualOptions) and
    (GetWindowLong(Wnd, GWL_STYLE) and $F in
      [BS_CHECKBOX, BS_AUTOCHECKBOX, BS_3STATE, BS_AUTO3STATE]));
end;

procedure PaintLegacyButton(Wnd: HWND; DC: HDC);
var
  Bounds: TRect;
  Buffer: HDC;
  Bitmap: HBITMAP;
  Previous: HGDIOBJ;
begin
  if DC = 0 then Exit;
  if not GetClientRect(Wnd, Bounds) or IsRectEmpty(Bounds) then Exit;
  Buffer := CreateCompatibleDC(DC);
  if Buffer <> 0 then
  try
    Bitmap := CreateCompatibleBitmap(DC, Bounds.Width, Bounds.Height);
    if Bitmap <> 0 then
    try
      Previous := Windows.SelectObject(Buffer, Bitmap);
      if Previous <> 0 then
      try
        DrawIndicator(Wnd, Buffer, True);
        if Windows.BitBlt(DC, 0, 0, Bounds.Width, Bounds.Height,
          Buffer, 0, 0, SRCCOPY) then Exit;
      finally
        Windows.SelectObject(Buffer, Previous);
      end;
    finally
      Windows.DeleteObject(Bitmap);
    end;
  finally
    DeleteDC(Buffer);
  end;
  DrawIndicator(Wnd, DC, True);
end;

function LegacyIndicatorButton(Wnd: HWND): Boolean;
var
  Style: DWORD;
begin
  Style := GetWindowLong(Wnd, GWL_STYLE);
  Result := IsWindows10 and (Style and (BS_BITMAP or BS_ICON or BS_PUSHLIKE) = 0) and
    (Style and $F in [BS_CHECKBOX, BS_AUTOCHECKBOX, BS_3STATE, BS_AUTO3STATE,
      BS_RADIOBUTTON, BS_AUTORADIOBUTTON]);
end;

const
  IndicatorHover = 'LazDark.IndicatorHover';

function IndicatorProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
var
  DC: HDC;
  PS: TPaintStruct;
  Track: Windows.TTrackMouseEvent;
  Mouse: TPoint;
  LegacyButton, Hovered, PreviousHover: Boolean;
begin
  if Msg = WM_NCDESTROY then
  begin
    RemovePropW(Wnd, IndicatorHover);
    UninstallSubclass(Wnd, @LazDarkPaint.IndicatorProc, ID);
    Exit(NextSubclass(Wnd, Msg, W, L));
  end;
  LegacyButton := DarkActive and UseIndicatorPainting(Wnd) and LegacyIndicatorButton(Wnd);
  if LegacyButton then
    case Msg of
      WM_ERASEBKGND: Exit(1);
      WM_PAINT:
        begin
          if W <> 0 then PaintLegacyButton(Wnd, HDC(W))
          else
          begin
            DC := BeginPaint(Wnd, @PS);
            try
              PaintLegacyButton(Wnd, DC);
            finally
              EndPaint(Wnd, PS);
            end;
          end;
          Exit(0);
        end;
      WM_PRINTCLIENT:
        begin
          PaintLegacyButton(Wnd, HDC(W));
          Exit(0);
        end;
    end;
  Result := NextSubclass(Wnd, Msg, W, L);
  if not IsWindow(Wnd) or not DarkActive or not UseIndicatorPainting(Wnd) then Exit;
  if LegacyButton then
  begin
    case Msg of
      WM_MOUSEMOVE:
        begin
          PreviousHover := GetPropW(Wnd, IndicatorHover) <> 0;
          Hovered := GetCursorPos(Mouse) and (WindowFromPoint(Mouse) = Wnd);
          if Hovered <> PreviousHover then
          begin
            if Hovered then
            begin
              Track := Default(Windows.TTrackMouseEvent);
              Track.cbSize := SizeOf(Track);
              Track.dwFlags := TME_LEAVE;
              Track.hwndTrack := Wnd;
              if Windows.TrackMouseEvent(Track) then SetPropW(Wnd, IndicatorHover, 1);
            end
            else RemovePropW(Wnd, IndicatorHover);
            InvalidateRect(Wnd, nil, False);
          end;
        end;
      WM_MOUSELEAVE:
        begin
          RemovePropW(Wnd, IndicatorHover);
          InvalidateRect(Wnd, nil, False);
        end;
      WM_LBUTTONDOWN, WM_LBUTTONUP, WM_CAPTURECHANGED,
      WM_KEYDOWN, WM_KEYUP, WM_CANCELMODE, WM_ENABLE, BM_SETCHECK, BM_SETSTATE,
      WM_SETFOCUS, WM_KILLFOCUS, WM_SETTEXT, WM_SETFONT, WM_UPDATEUISTATE,
      WM_STYLECHANGED, WM_SIZE:
        InvalidateRect(Wnd, nil, False);
    end;
    Exit;
  end;
  case Msg of
    WM_PRINTCLIENT: DrawIndicator(Wnd, HDC(W));
    WM_PAINT, WM_ENABLE, BM_SETCHECK, BM_SETSTATE, WM_SETFOCUS, WM_KILLFOCUS:
      begin
        DC := GetDC(Wnd);
        if DC <> 0 then
        try
          DrawIndicator(Wnd, DC);
        finally
          ReleaseDC(Wnd, DC);
        end;
      end;
  end;
end;

procedure StyleIndicator(Wnd: HWND; Enable: Boolean);
begin
  if Enable and UseIndicatorPainting(Wnd) then InstallSubclass(Wnd, @IndicatorProc, 1, 0)
  else
  begin
    RemovePropW(Wnd, IndicatorHover);
    UninstallSubclass(Wnd, @IndicatorProc, 1);
  end;
end;

{ Both the spin edit's buddy and overflow tabs use msctls_updown32.
  Keep native capture, repeat timing, direction and range notifications. }
function UpDownProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
var
  DC: HDC;
  PS: TPaintStruct;
  Mouse: TPoint;
  First, Second: TRect;
  Track: Windows.TTrackMouseEvent;
  OwnDC: Boolean;

  procedure DrawHalf(const R: TRect; Part: TThemedSpin);
  begin
    if not IsWindowEnabled(Wnd) then Inc(Part, 3)
    else if PtInRect(R, Mouse) then
    begin
      if GetCapture = Wnd then Inc(Part, 2) else Inc(Part);
    end;
    ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(Part), R);
  end;

begin
  if Msg = WM_NCDESTROY then UninstallSubclass(Wnd, @LazDarkPaint.UpDownProc, ID)
  else if DarkActive then
    case Msg of
      WM_PAINT, WM_PRINTCLIENT:
        begin
          OwnDC := (Msg = WM_PAINT) and (W = 0);
          if OwnDC then DC := BeginPaint(Wnd, @PS) else DC := HDC(W);
          try
            GetCursorPos(Mouse);
            ScreenToClient(Wnd, Mouse);
            GetClientRect(Wnd, First);
            Second := First;
            if GetWindowLong(Wnd, GWL_STYLE) and UDS_HORZ <> 0 then
            begin
              First.Right := First.Right div 2;
              Second.Left := First.Right;
              DrawHalf(First, tsDownHorzNormal);
              DrawHalf(Second, tsUpHorzNormal);
            end
            else
            begin
              First.Bottom := First.Bottom div 2;
              Second.Top := First.Bottom;
              DrawHalf(First, tsUpNormal);
              DrawHalf(Second, tsDownNormal);
            end;
          finally
            if OwnDC then EndPaint(Wnd, @PS);
          end;
          Exit(0);
        end;
      WM_MOUSEMOVE, WM_MOUSELEAVE, WM_LBUTTONDOWN, WM_LBUTTONUP, WM_CAPTURECHANGED, WM_ENABLE:
        begin
          if Msg = WM_MOUSEMOVE then
          begin
            Track := Default(Windows.TTrackMouseEvent);
            Track.cbSize := SizeOf(Track);
            Track.dwFlags := TME_LEAVE;
            Track.hwndTrack := Wnd;
            Windows.TrackMouseEvent(Track);
          end;
          InvalidateRect(Wnd, nil, False);
        end;
    end;
  Result := NextSubclass(Wnd, Msg, W, L);
end;

procedure StyleUpDown(Wnd: HWND; Enable: Boolean);
begin
  if Wnd = 0 then Exit;
  if Enable and not (wsUpDown in NativeStyles) then InstallSubclass(Wnd, @UpDownProc, 1, 0)
  else UninstallSubclass(Wnd, @UpDownProc, 1);
  StyleWindow(Wnd, wsUpDown, Enable);
end;

function TextColor(Control: TWinControl): COLORREF;
begin
  if not Control.IsEnabled then Exit(DisabledText);
  if Control.Font.Color = clDefault then Exit(Foreground);
  Result := ColorToRGB(Control.Font.Color);
end;

procedure DrawVerticalLabel(DC: HDC; R: TRect; Text: PWideChar; Flags: UINT; Right: Boolean);
var
  Transform: TXForm;
  Saved: Integer;
begin
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    Transform := Default(TXForm);
    if Right then
    begin
      Transform.eM12 := 1;
      Transform.eM21 := -1;
      Transform.eDx := R.Right;
      Transform.eDy := R.Top;
    end
    else
    begin
      Transform.eM12 := -1;
      Transform.eM21 := 1;
      Transform.eDx := R.Left;
      Transform.eDy := R.Bottom;
    end;
    if (SetGraphicsMode(DC, GM_ADVANCED) <> 0) and SetWorldTransform(DC, Transform) then
      R := Rect(0, 0, R.Height, R.Width);
    DrawTextW(DC, Text, -1, R, Flags);
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure DrawTabs(Wnd: HWND; Tabs: TCustomTabControl; DC: HDC);
var
  R, Face, Pane, Bounds, Stripe, Visible, Scroller, SelectedRect, FocusRect: TRect;
  Overflow: HWND;
  Hot, GrayStyle, AccentStyle, RaisedStyle, SelectedValid: Boolean;
  I, Selected, Focused, Pad, Fill, X, Y, TextWidth, Dpi, Inset, Saved: Integer;
  EdgeX, EdgeY: Integer;
  Count, Pass, ItemDC, Corner: Integer;
  Style: DWORD;
  Back, OldBrushColor: COLORREF;
  Measured: TRect;
  Item: TTCItemW;
  Text: array of WideChar;
  Images: HIMAGELIST;
  Cursor: TPoint;
  Flags: UINT;

  procedure PaintFace(Border: HBRUSH);
  var
    Interior: TRect;
  begin
    Windows.FrameRect(DC, Face, Border);
    Interior := Face;
    InflateRect(Interior, -1, -1);
    if RaisedStyle and (I = Selected) then
      case Tabs.TabPosition of
        tpTop: Interior.Bottom := Face.Bottom;
        tpBottom: Interior.Top := Face.Top;
        tpLeft: Interior.Right := Face.Right;
        tpRight: Interior.Left := Face.Left;
      end;
    if GrayStyle then
    begin
      SetDCBrushColor(DC, Back);
      Windows.FillRect(DC, Interior, GetStockObject(18));
    end
    else Windows.FillRect(DC, Interior, DarkBrush(Fill));
  end;

begin
  if not GetClientRect(Wnd, Bounds) or IsRectEmpty(Bounds) then Exit;
  Windows.FillRect(DC, Bounds, DarkBrush(COLOR_BTNFACE));
  if not Tabs.ShowTabs then Exit;
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  if Dpi = 0 then Dpi := 96;
  EdgeX := Max(1, Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi));
  EdgeY := Max(1, Win32Int.GetSystemMetricsForDpi(SM_CYEDGE, Dpi));
  Pad := EdgeX;
  Inset := Max(1, MulDiv(2, Dpi, 96));
  GrayStyle := doLightGrayTabs in GetVisualOptions;
  AccentStyle := (doTabAccent in GetVisualOptions) and not GrayStyle;
  Style := GetWindowLong(Wnd, GWL_STYLE);
  RaisedStyle := (AccentStyle or GrayStyle) and (Style and TCS_BUTTONS = 0);
  Count := SendMessage(Wnd, TCM_GETITEMCOUNT, 0, 0);
  Selected := SendMessage(Wnd, TCM_GETCURSEL, 0, 0);
  SelectedRect := Default(TRect);
  SelectedValid := (Selected >= 0) and (Selected < Count) and
    (SendMessage(Wnd, TCM_GETITEMRECT, Selected, LPARAM(@SelectedRect)) <> 0) and
    not IsRectEmpty(SelectedRect);
  Pane := Bounds;
  if RaisedStyle and SelectedValid then
  begin
    { The pane starts at the native tab row. The expanded selected
      face overlaps its border, rather than shifting the page. }
    case Tabs.TabPosition of
      tpTop: Pane.Top := SelectedRect.Bottom - 1;
      tpBottom: Pane.Bottom := SelectedRect.Top + 1;
      tpLeft: Pane.Left := SelectedRect.Right - 1;
      tpRight: Pane.Right := SelectedRect.Left + 1;
    end;
  end
  else
  begin
    SendMessage(Wnd, TCM_ADJUSTRECT, 0, LPARAM(@Pane));
    InflateRect(Pane, Pad, Pad);
  end;
  if not IsRectEmpty(Pane) then
  begin
    Saved := 0;
    if RaisedStyle and not IsWindows10 then Saved := SaveDC(DC);
    if Saved <> 0 then
    try
      Corner := Max(1, MulDiv(4, Dpi, 96));
      SelectObject(DC, GetStockObject(19)); // DC_PEN
      SetDCPenColor(DC, EdgeColor);
      SelectObject(DC, GetStockObject(NULL_BRUSH));
      Windows.RoundRect(DC, Pane.Left, Pane.Top, Pane.Right, Pane.Bottom, Corner, Corner);
    finally
      RestoreDC(DC, Saved);
    end
    else Windows.FrameRect(DC, Pane, DarkBrush(COLOR_BTNSHADOW));
  end;
  { Tabs can extend under the native scroll buttons. }
  Visible := Bounds;
  Overflow := FindWindowExW(Wnd, 0, 'msctls_updown32', nil);
  if (Overflow <> 0) and IsWindowVisible(Overflow) and GetWindowRect(Overflow, Scroller) then
  begin
    MapWindowPoints(0, Wnd, Scroller, 2);
    if Scroller.Left > Bounds.Width div 2 then Visible.Right := Scroller.Left
    else Visible.Left := Scroller.Right;
  end;
  Focused := -1;
  Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_CENTER;
  if SendMessage(Wnd, WM_QUERYUISTATE, 0, 0) and UISF_HIDEACCEL <> 0 then
    Flags := Flags or DT_HIDEPREFIX;
  if (GetFocus = Wnd) and (SendMessage(Wnd, WM_QUERYUISTATE, 0, 0) and UISF_HIDEFOCUS = 0) then
    Focused := SendMessage(Wnd, TCM_GETCURFOCUS, 0, 0);
  GetCursorPos(Cursor);
  ScreenToClient(Wnd, Cursor);
  Images := HIMAGELIST(SendMessage(Wnd, TCM_GETIMAGELIST, 0, 0));
  SetLength(Text, 128);
  Item := Default(TTCItemW);
  Item.mask := TCIF_TEXT or TCIF_IMAGE;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, Visible.Left, Visible.Top, Visible.Right, Visible.Bottom);
    for Pass := 0 to Count - 1 do
    begin
      I := Pass;
      if (Selected >= 0) and (Selected < Count) then
      begin
        if Pass = Count - 1 then I := Selected
        else if Pass >= Selected then Inc(I);
      end;
      if SendMessage(Wnd, TCM_GETITEMRECT, I, LPARAM(@R)) = 0 then Continue;
      Face := R;
      if RaisedStyle and (I = Selected) then
      begin
        InflateRect(Face, EdgeX, EdgeY);
        case Tabs.TabPosition of
          tpTop: Face.Bottom := R.Bottom;
          tpBottom: Face.Top := R.Top;
          tpLeft: Face.Right := R.Right;
          tpRight: Face.Left := R.Left;
        end;
      end;
      if IsRectEmpty(Face) or not RectVisible(DC, Face) then Continue;
      repeat
        Item.pszText := @Text[0];
        Item.cchTextMax := Length(Text);
        if SendMessageW(Wnd, TCM_GETITEMW, I, LPARAM(@Item)) = 0 then
        begin
          Item.pszText := nil;
          Break;
        end;
        if (Item.pszText = nil) or (lstrlenW(Item.pszText) < Item.cchTextMax - 1) then Break;
        SetLength(Text, 2 * Length(Text));
      until False;
      if Item.pszText = nil then Continue;
      Hot := Tabs.IsEnabled and PtInRect(R, Cursor) and PtInRect(Visible, Cursor);
      if I = Selected then Fill := COLOR_BTNFACE
      else if Hot then Fill := COLOR_MENUHILIGHT
      else Fill := COLOR_WINDOW;
      if (I <> Selected) and not Hot and Tabs.IsEnabled and (Tabs.Font.Color = clDefault) then
        SetTextColor(DC, ItemText)
      else SetTextColor(DC, TextColor(Tabs));
      if GrayStyle then
      begin
        if I = Selected then Back := RGB(93, 93, 93)
        else if Hot then Back := RGB(106, 106, 106)
        else Back := RGB(62, 62, 62);
        OldBrushColor := SetDCBrushColor(DC, RGB(85, 85, 85));
        try
          PaintFace(GetStockObject(18));
        finally
          SetDCBrushColor(DC, OldBrushColor);
        end;
      end
      else PaintFace(DarkBrush(COLOR_BTNSHADOW));
      if AccentStyle and (I = Selected) and Tabs.IsEnabled then
      begin
        Stripe := Face;
        InflateRect(Stripe, -1, -1);
        case Tabs.TabPosition of
          tpTop: Stripe.Bottom := Min(Stripe.Bottom, Stripe.Top + Inset);
          tpBottom: Stripe.Top := Max(Stripe.Top, Stripe.Bottom - Inset);
          tpLeft: Stripe.Right := Min(Stripe.Right, Stripe.Left + Inset);
          tpRight: Stripe.Left := Max(Stripe.Left, Stripe.Right - Inset);
        end;
        Windows.FillRect(DC, Stripe, DarkBrush(COLOR_HOTLIGHT));
      end;
      ItemDC := SaveDC(DC);
      if ItemDC = 0 then Continue;
      try
        IntersectClipRect(DC, Face.Left, Face.Top, Face.Right, Face.Bottom);
        if RaisedStyle then
        begin
          { Clipping or expanding the tab face must not move its label. }
          InflateRect(R, -1, -1);
          if Tabs.TabPosition in [tpTop, tpBottom] then Inc(R.Right)
          else Inc(R.Bottom);
        end
        else
        begin
          R := Face;
          if not IntersectRect(R, R, Visible) then Continue;
          InflateRect(R, -Pad, -Pad);
        end;
        if IsRectEmpty(R) then Continue;
        if Tabs.TabPosition in [tpLeft, tpRight] then
        begin
          if (Images <> 0) and (Item.iImage >= 0) and ImageList_GetIconSize(Images, X, Y) then
          begin
            ImageList_Draw(Images, Item.iImage, DC, R.Left + (R.Width - X) div 2,
              R.Top, ILD_TRANSPARENT);
            Inc(R.Top, Y + Pad);
          end;
          DrawVerticalLabel(DC, R, Item.pszText, Flags, Tabs.TabPosition = tpRight);
        end
        else
        begin
          if (Images <> 0) and (Item.iImage >= 0) and ImageList_GetIconSize(Images, X, Y) and
            (R.Width >= X) then
          begin
            if RaisedStyle then
            begin
              ImageList_Draw(Images, Item.iImage, DC, R.Left + Pad,
                R.Top + (R.Height - Y) div 2, ILD_TRANSPARENT);
              Inc(R.Left, X + Pad);
            end
            else
            begin
              Measured := Rect(0, 0, 0, 0);
              DrawTextW(DC, Item.pszText, -1, Measured, DT_CALCRECT or DT_SINGLELINE);
              TextWidth := Measured.Width;
              if TextWidth + X + Pad < R.Width then Inc(R.Left, (R.Width - TextWidth - X - Pad) div 2);
              ImageList_Draw(Images, Item.iImage, DC, R.Left, R.Top + (R.Height - Y) div 2, ILD_TRANSPARENT);
              Inc(R.Left, X + Pad);
              if TextWidth < R.Width then R.Right := R.Left + TextWidth;
            end;
          end;
          if not IsRectEmpty(R) then DrawTextW(DC, Item.pszText, -1, R, Flags);
        end;
        if I = Focused then
        begin
          FocusRect := Face;
          if AccentStyle and (I = Selected) then
            case Tabs.TabPosition of
              tpTop: Inc(FocusRect.Top, Inset + 1);
              tpBottom: Dec(FocusRect.Bottom, Inset + 1);
              tpLeft: Inc(FocusRect.Left, Inset + 1);
              tpRight: Dec(FocusRect.Right, Inset + 1);
            end;
          if RaisedStyle then InflateRect(FocusRect, -2, -1)
          else InflateRect(FocusRect, -Pad, -Pad);
          if not IsRectEmpty(FocusRect) then DrawFocusRect(DC, FocusRect);
        end;
      finally
        RestoreDC(DC, ItemDC);
      end;
    end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure PaintBufferedTabs(Wnd: HWND; Tabs: TCustomTabControl; DC: HDC);
var
  Dirty, Bounds: TRect;
  Buffer: HDC;
  Bitmap: HBITMAP;
  Previous: HGDIOBJ;
  Region: Integer;
begin
  { Buffer only the dirty rectangle, retaining client coordinates and
    the target DC's actual update region on the final blit. }
  if (GetMapMode(DC) = MM_TEXT) and
    (GetWindowLong(Wnd, GWL_EXSTYLE) and WS_EX_LAYOUTRTL = 0) and
    GetClientRect(Wnd, Bounds) then
  begin
    Region := GetClipBox(DC, @Dirty);
    if Region = NULLREGION then Exit;
    if (Region <> ERROR) and IntersectRect(Dirty, Dirty, Bounds) then
    begin
      Buffer := CreateCompatibleDC(DC);
      if Buffer <> 0 then
      try
        Bitmap := CreateCompatibleBitmap(DC, Dirty.Width, Dirty.Height);
        if Bitmap <> 0 then
        try
          Previous := Windows.SelectObject(Buffer, Bitmap);
          if Previous <> 0 then
          try
            if SetViewportOrgEx(Buffer, -Dirty.Left, -Dirty.Top, nil) then
            begin
              SelectObject(Buffer, Tabs.Font.Handle);
              SetBkMode(Buffer, TRANSPARENT);
              SetTextColor(Buffer, TextColor(Tabs));
              DrawTabs(Wnd, Tabs, Buffer);
              if Windows.BitBlt(DC, Dirty.Left, Dirty.Top, Dirty.Width, Dirty.Height,
                Buffer, Dirty.Left, Dirty.Top, SRCCOPY) then Exit;
            end;
          finally
            Windows.SelectObject(Buffer, Previous);
          end;
        finally
          Windows.DeleteObject(Bitmap);
        end;
      finally
        DeleteDC(Buffer);
      end;
    end;
  end;
  DrawTabs(Wnd, Tabs, DC);
end;

procedure DrawStatusGrip(DC: HDC; const Bounds: TRect; Dpi: UINT);
var
  Row, Col, X, Y, Dot: Integer;
  R: TRect;
begin
  Dot := MulDiv(2, Dpi, 96);
  SetBkColor(DC, DisabledText);
  for Row := 0 to 2 do
  begin
    Y := Bounds.Bottom - MulDiv(2 + Row * 3, Dpi, 96);
    for Col := 0 to 2 - Row do
    begin
      X := Bounds.Right - MulDiv(2 + Col * 3, Dpi, 96);
      R := Rect(X - Dot, Y - Dot, X, Y);
      ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @R, nil, 0, nil);
    end;
  end;
end;

type
  TStatusBarAccess = class(TStatusBar);

procedure DrawStatusOwnerPanel(Bar: TStatusBar; Panel: TStatusPanel;
  DC: HDC; const Bounds: TRect);
var
  Previous: HDC;
  Saved: Integer;
begin
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    if IntersectClipRect(DC, Bounds.Left, Bounds.Top, Bounds.Right,
      Bounds.Bottom) = NULLREGION then Exit;
    if Bar.Canvas.HandleAllocated then Previous := Bar.Canvas.Handle
    else Previous := 0;
    Bar.Canvas.Handle := DC;
    try
      TStatusBarAccess(Bar).DrawPanel(Panel, Bounds);
    finally
      Bar.Canvas.Handle := Previous;
    end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure DrawStatus(Wnd: HWND; Bar: TStatusBar; DC: HDC);
const
  AlignFlags: array[TAlignment] of UINT = (DT_LEFT, DT_RIGHT, DT_CENTER);
var
  Bounds, R: TRect;
  I, Index, Pad: Integer;
  Flags, Dpi: UINT;
  Text: UnicodeString;
  Panel: TStatusPanel;
begin
  GetClientRect(Wnd, Bounds);
  if doNoStatusBarFill in GetVisualOptions then
    ThemeServices.DrawParentBackground(Wnd, DC, nil, False, @Bounds)
  else
  begin
    SetBkColor(DC, StatusBarColor);
    ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @Bounds, nil, 0, nil);
  end;
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  Pad := Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi);
  if GetWindowLong(Wnd, GWL_STYLE) and SBARS_SIZEGRIP <> 0 then
  begin
    DrawStatusGrip(DC, Bounds, Dpi);
    Dec(Bounds.Right, Bounds.Height);
  end;
  Flags := DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS;
  if Bar.UseRightToLeftReading then Flags := Flags or DT_RTLREADING;
  if Bar.SimplePanel then
  begin
    Text := UTF8ToUTF16(Bar.SimpleText);
    Inc(Bounds.Left, Pad);
    DrawTextW(DC, PWideChar(Text), Length(Text), Bounds, Flags);
    Exit;
  end;
  for I := 0 to Bar.Panels.Count - 1 do
  begin
    if SendMessage(Wnd, SB_GETRECT, I, LPARAM(@R)) = 0 then Continue;
    if Bar.UseRightToLeftAlignment then Index := Bar.Panels.Count - 1 - I else Index := I;
    Panel := Bar.Panels[Index];
    if R.Right > Bounds.Right then R.Right := Bounds.Right;
    if R.Left < Bounds.Left then R.Left := Bounds.Left;
    if IsRectEmpty(R) then Continue;
    if Panel.Bevel <> pbNone then
      Windows.FillRect(DC, Rect(R.Right - 1, R.Top, R.Right, R.Bottom), DarkBrush(COLOR_BTNSHADOW));
    if Panel.Style = psOwnerDraw then
    begin
      DrawStatusOwnerPanel(Bar, Panel, DC, R);
      Continue;
    end;
    InflateRect(R, -Pad, 0);
    Text := UTF8ToUTF16(Panel.Text);
    if R.Right > R.Left then
      DrawTextW(DC, PWideChar(Text), Length(Text), R, Flags or AlignFlags[Panel.Alignment]);
  end;
end;

type
  TTabAccess = class(TCustomTabControl);

function PaintCommonControl(Wnd: HWND; Control: TWinControl; Msg: UINT; W: WPARAM): Boolean;
var
  DC: HDC;
  PS: TPaintStruct;
  Saved: Integer;
  OwnDC: Boolean;
begin
  Result := False;
  if Control is TStatusBar then
    TWin32WSStatusBar.DoUpdate(TStatusBar(Control))
  else if not (Control is TCustomTabControl) or (Control is TTabControl) or
    TTabAccess(Control).OwnerDraw or
    (GetWindowLong(Wnd, GWL_STYLE) and TCS_OWNERDRAWFIXED <> 0) then Exit;

  OwnDC := (Msg = WM_PAINT) and (W = 0);
  if OwnDC then DC := BeginPaint(Wnd, @PS) else DC := HDC(W);
  try
    if DC = 0 then Exit;
    Saved := SaveDC(DC);
    if Saved = 0 then Exit;
    try
      SelectObject(DC, Control.Font.Handle);
      SetBkMode(DC, TRANSPARENT);
      SetTextColor(DC, TextColor(Control));
      if Control is TStatusBar then DrawStatus(Wnd, TStatusBar(Control), DC)
      else if OwnDC and (GetVisualOptions * [doTabAccent, doLightGrayTabs] <> []) then
        PaintBufferedTabs(Wnd, TCustomTabControl(Control), DC)
      else DrawTabs(Wnd, TCustomTabControl(Control), DC);
      Result := True;
    finally
      RestoreDC(DC, Saved);
    end;
  finally
    if OwnDC then EndPaint(Wnd, @PS);
  end;
end;

type
  TListViewAccess = class(TCustomListView);

function DrawListCheck(View: TListViewAccess; Draw: PNMCustomDraw;
  out Value: LRESULT): Boolean;
var
  Wnd: HWND;
  Item, Icon: TRect;
  Images: HIMAGELIST;
  Width, Height, Index, State: Integer;
  OldBack: COLORREF;
  Part: TThemedButton;
begin
  Result := False;
  if not View.Checkboxes or View.OwnerDraw or Assigned(View.StateImages) or
    View.IsCustomDrawn(dtControl, cdPrePaint) then Exit;
  Wnd := Draw^.hdr.hwndFrom;
  case Draw^.dwDrawStage of
    CDDS_PREPAINT: Value := CDRF_NOTIFYITEMDRAW;
    CDDS_ITEMPREPAINT: Value := CDRF_NOTIFYPOSTPAINT;
    CDDS_ITEMPOSTPAINT:
      begin
        if Draw^.dwItemSpec > High(Integer) then Exit;
        Index := Draw^.dwItemSpec;
        State := SendMessage(Wnd, LVM_GETITEMSTATE, Index, LVIS_STATEIMAGEMASK) shr 12;
        if not (State in [1, 2]) then Exit;
        Images := HIMAGELIST(SendMessage(Wnd, LVM_GETIMAGELIST, LVSIL_STATE, 0));
        if (Images = 0) or not ImageList_GetIconSize(Images, Width, Height) then Exit;
        Icon.Left := LVIR_ICON;
        Item.Left := LVIR_BOUNDS;
        if (SendMessage(Wnd, LVM_GETITEMRECT, Index, LPARAM(@Icon)) = 0) or
          (SendMessage(Wnd, LVM_GETITEMRECT, Index, LPARAM(@Item)) = 0) then Exit;
        if Icon.Left - Item.Left < Width then Exit;
        Inc(Item.Left, (Icon.Left - Item.Left - Width) div 2);
        Item.Top := Icon.Top + (Icon.Height - Height) div 2;
        Item.Right := Item.Left + Width;
        Item.Bottom := Item.Top + Height;
        if State = 2 then Part := tbCheckBoxCheckedNormal
        else Part := tbCheckBoxUncheckedNormal;
        if not View.IsEnabled then Inc(Part, 3)
        else if Draw^.uItemState and CDIS_HOT <> 0 then Inc(Part);
        OldBack := SetBkColor(Draw^.hdc, COLORREF(SendMessage(Wnd, LVM_GETBKCOLOR, 0, 0)));
        ExtTextOutW(Draw^.hdc, 0, 0, ETO_OPAQUE, @Item, nil, 0, nil);
        SetBkColor(Draw^.hdc, OldBack);
        ThemeServices.DrawElement(Draw^.hdc, ThemeServices.GetElementDetails(Part), Item);
        Value := CDRF_DODEFAULT;
      end;
    else Exit;
  end;
  Result := True;
end;

function CustomDraw(Wnd: HWND; Control: TWinControl; Draw: PNMCustomDraw;
  out Value: LRESULT): Boolean;
var
  Source: TWinControl;
begin
  Result := False;
  if (Draw = nil) or (LongInt(Draw^.hdr.code) <> NM_CUSTOMDRAW) then Exit;
  Source := FindControl(Draw^.hdr.hwndFrom);
  if Source is TCustomListView then
    Exit(DrawListCheck(TListViewAccess(Source), Draw, Value));
  if (Control is TCustomListView) and
    (Draw^.hdr.hwndFrom = HWND(SendMessage(Wnd, LVM_GETHEADER, 0, 0))) then
  begin
    case Draw^.dwDrawStage of
      CDDS_PREPAINT: Value := CDRF_NOTIFYITEMDRAW;
      CDDS_ITEMPREPAINT:
        begin
          if not Control.IsEnabled then SetTextColor(Draw^.hdc, DisabledText)
          else SetTextColor(Draw^.hdc, ItemText);
          Value := CDRF_NEWFONT;
        end;
      else Exit;
    end;
    Result := True;
  end
  else if Source is TCustomTrackBar then
  begin
    if IsWindows10 and (Draw^.dwDrawStage = CDDS_PREPAINT) then
    begin
      Value := CDRF_NOTIFYITEMDRAW;
      Exit(True);
    end;
    if (Draw^.dwDrawStage <> CDDS_ITEMPREPAINT) or
      (Draw^.dwItemSpec <> TBCD_CHANNEL) then Exit;
    if SendMessage(Draw^.hdr.hwndFrom, TBM_GETSELSTART, 0, 0) <>
       SendMessage(Draw^.hdr.hwndFrom, TBM_GETSELEND, 0, 0) then Exit;
    Windows.FillRect(Draw^.hdc, Draw^.rc, DarkBrush(COLOR_BTNSHADOW));
    Value := CDRF_SKIPDEFAULT;
    Result := True;
  end;
end;

function HandleDarkMessage(Wnd: HWND; Control: TWinControl; Msg: UINT;
  W: WPARAM; L: LPARAM; out Value: LRESULT): Boolean;
begin
  Result := False;
  case Msg of
    WM_PAINT, WM_PRINTCLIENT:
      if ((Control is TCustomTabControl) and (not (wsTab in NativeStyles) or
        (TCustomTabControl(Control).TabPosition in [tpLeft, tpRight]))) or
        ((Control is TStatusBar) and (not (wsStatus in NativeStyles) or
          (GetWindowLong(Wnd, GWL_STYLE) and SBARS_SIZEGRIP <> 0) or
          (doNoStatusBarFill in GetVisualOptions))) then
      begin
        Value := 0;
        Result := PaintCommonControl(Wnd, Control, Msg, W);
      end;
    WM_NOTIFY: Result := CustomDraw(Wnd, Control, PNMCustomDraw(L), Value);
    WM_DRAWITEM:
      if (W = 0) and (Control is TCustomForm) and
        PaintMenuItem(Wnd, TCustomForm(Control).Menu, L) then
      begin
        Value := 1;
        Result := True;
      end;
  end;
end;

{$ENDIF}

end.
