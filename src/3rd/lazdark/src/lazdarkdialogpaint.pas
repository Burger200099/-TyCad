{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkDialogPaint;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows;

type
  TTaskPart = (tpPanel, tpCommand, tpRadio);

function CanStyleTask(Wnd: HWND): Boolean;

function DrawFontChoice(Wnd: HWND; W: WPARAM; L: LPARAM; out Value: LRESULT): Boolean;
procedure StyleTaskPart(Wnd: HWND; Part: TTaskPart);
procedure StyleTaskSink(Wnd: HWND);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Types, SysUtils, Variants, Themes, UxTheme, Win32Int, LazDarkNative, LazDarkTheme;

{ FPC 3.2.2 has no OleAcc unit. These are the standard IAccessible methods
  through accLocation, in COM order. No providers are retained after paint. }
type
  IAccessible = interface(IDispatch)
    ['{618736E0-3C3D-11CF-810C-00AA00389B71}']
    function Parent(out Value: IDispatch): HRESULT; stdcall;
    function ChildCount(out Count: LongInt): HRESULT; stdcall;
    function Child(ID: OleVariant; out Value: IDispatch): HRESULT; stdcall;
    function Name(ID: OleVariant; out Text: WideString): HRESULT; stdcall;
    function GetValue(ID: OleVariant; out Text: WideString): HRESULT; stdcall;
    function Description(ID: OleVariant; out Text: WideString): HRESULT; stdcall;
    function Role(ID: OleVariant; out Value: OleVariant): HRESULT; stdcall;
    function State(ID: OleVariant; out Value: OleVariant): HRESULT; stdcall;
    function Help(ID: OleVariant; out Text: WideString): HRESULT; stdcall;
    function HelpTopic(out FileName: WideString; ID: OleVariant; out Topic: LongInt): HRESULT; stdcall;
    function KeyboardShortcut(ID: OleVariant; out Text: WideString): HRESULT; stdcall;
    function Focus(out Value: OleVariant): HRESULT; stdcall;
    function Selection(out Value: OleVariant): HRESULT; stdcall;
    function DefaultAction(ID: OleVariant; out Text: WideString): HRESULT; stdcall;
    function Select(Flags: LongInt; ID: OleVariant): HRESULT; stdcall;
    function Location(out X, Y, W, H: LongInt; ID: OleVariant): HRESULT; stdcall;
  end;
const
  IID_Acc: TGUID = '{618736E0-3C3D-11CF-810C-00AA00389B71}';
function AccessibleObjectFromWindow(Wnd: HWND; ID: DWORD; constref IID: TGUID;
  out Obj: IAccessible): HRESULT; stdcall; external 'oleacc.dll';
function AccessibleChildren(const Obj: IAccessible; Start, Count: Integer;
  Items: POleVariant; out Read: Integer): HRESULT; stdcall; external 'oleacc.dll';

type
  TTaskLabel = record
    Text: WideString;
    Bounds: TRect;
    Part, Panel: Integer;
  end;
  TTaskLabels = array of TTaskLabel;

function ReadTaskLabels(Wnd: HWND; out Labels: TTaskLabels): Boolean;
const
  OBJID_CLIENT = DWORD(-4);
  ROLE_SYSTEM_WINDOW = 9;
  ROLE_SYSTEM_STATICTEXT = 41;
  ROLE_SYSTEM_PUSHBUTTON = 43;
  ROLE_SYSTEM_CHECKBUTTON = 44;
  ROLE_SYSTEM_RADIOBUTTON = 45;
var
  Root, Child: IAccessible;
  Items: array of OleVariant;
  Count, Read, I, N, X, Y, Width, Height, Role: Integer;
  ID, Kind: OleVariant;
  Footer: Boolean;
begin
  Result := False;
  Labels := nil;
  if (AccessibleObjectFromWindow(Wnd, OBJID_CLIENT, IID_Acc, Root) <> S_OK) or
    (Root = nil) or (Root.ChildCount(Count) <> S_OK) or (Count <= 0) then Exit;
  SetLength(Items, Count);
  if AccessibleChildren(Root, 0, Count, @Items[0], Read) < 0 then Exit;
  SetLength(Labels, Read);
  N := 0;
  Footer := False;
  for I := 0 to Read - 1 do
  begin
    case VarType(Items[I]) of
      varDispatch:
        begin
          if not Supports(IDispatch(Items[I]), IAccessible, Child) then Continue;
          ID := 0;
        end;
      varInteger:
        begin
          Child := Root;
          ID := Items[I];
        end;
      else Continue;
    end;
    if (Child.Role(ID, Kind) <> S_OK) or (VarType(Kind) <> varInteger) then Continue;
    Role := Kind;
    if Role in [ROLE_SYSTEM_WINDOW, ROLE_SYSTEM_PUSHBUTTON] then Footer := True;
    if not (Role in [ROLE_SYSTEM_STATICTEXT, ROLE_SYSTEM_PUSHBUTTON, ROLE_SYSTEM_CHECKBUTTON,
      ROLE_SYSTEM_RADIOBUTTON]) then Continue;
    if (Child.Location(X, Y, Width, Height, ID) <> S_OK) or
      (Width <= 0) or (Height <= 0) then Continue;
    if (Child.Name(ID, Labels[N].Text) <> S_OK) or (Labels[N].Text = '') then Continue;
    Labels[N].Bounds := Rect(X, Y, X + Width, Y + Height);
    MapWindowPoints(0, Wnd, Labels[N].Bounds, 2);
    Labels[N].Panel := TDLG_PRIMARYPANEL;
    Labels[N].Part := TDLG_CONTENTPANE;
    if Role in [ROLE_SYSTEM_CHECKBUTTON, ROLE_SYSTEM_RADIOBUTTON] then
    begin
      if Role = ROLE_SYSTEM_CHECKBUTTON then Labels[N].Panel := TDLG_SECONDARYPANEL;
      Labels[N].Part := TDLG_VERIFICATIONTEXT;
    end
    else if Role = ROLE_SYSTEM_PUSHBUTTON then
    begin
      Labels[N].Part := TDLG_EXPANDOTEXT;
      Labels[N].Panel := TDLG_SECONDARYPANEL;
    end
    else if Footer then
    begin
      Labels[N].Part := TDLG_FOOTNOTEPANE;
      Labels[N].Panel := TDLG_FOOTNOTEPANE;
    end;
    Inc(N);
  end;
  SetLength(Labels, N);
  Result := N > 0;
end;

{ Keep the original dialog if the dark class resolves to a light theme or
  DirectUI does not expose the labels needed to paint readable text. }
function CanStyleTask(Wnd: HWND): Boolean;
var
  Theme: HTHEME;
  Back, Text: COLORREF;
  Labels: TTaskLabels;
begin
  Result := False;
  if not (Assigned(OpenThemeData) and Assigned(CloseThemeData) and
    Assigned(GetThemeColor) and Assigned(GetThemeTextExtent) and Assigned(DrawThemeText)) then Exit;
  Theme := OpenThemeData(0, 'DarkMode_Explorer::TaskDialog');
  if Theme = 0 then Exit;
  try
    if (GetThemeColor(Theme, TDLG_PRIMARYPANEL, 0, TMT_FILLCOLOR, Back) <> S_OK) or
      (GetThemeColor(Theme, TDLG_CONTENTPANE, 0, TMT_TEXTCOLOR, Text) <> S_OK) or
      (GetRValue(Back) >= 128) or (GetGValue(Back) >= 128) or (GetBValue(Back) >= 128) or
      (GetRValue(Text) < 160) or (GetGValue(Text) < 160) or (GetBValue(Text) < 160) then Exit;
  finally
    CloseThemeData(Theme);
  end;
  Result := ReadTaskLabels(Wnd, Labels);
end;

procedure DrawTaskLabels(Wnd: HWND; DC: HDC; const Labels: TTaskLabels);
var
  Theme: HTHEME;
  R, Measured: TRect;
  I, Part, Saved, Inset: Integer;
  RTL: Boolean;
  Flags, Dpi: UINT;
  Back: COLORREF;
  S: PWideChar;
begin
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  Theme := Win32Int.OpenThemeDataForDpi(Wnd, 'TaskDialog', Dpi);
  if Theme = 0 then Exit;
  try
    Saved := SaveDC(DC);
    if Saved = 0 then Exit;
    try
      SetBkMode(DC, TRANSPARENT);
      RTL := (GetWindowLong(GetParent(Wnd), GWL_EXSTYLE) and WS_EX_LAYOUTRTL <> 0) or
        (GetWindowLong(Wnd, GWL_EXSTYLE) and WS_EX_RTLREADING <> 0);
      for I := 0 to High(Labels) do
      begin
        R := Labels[I].Bounds;
        if not RectVisible(DC, R) then Continue;
        Part := Labels[I].Part;
        S := PWideChar(Labels[I].Text);
        Flags := DT_NOPREFIX or DT_WORDBREAK;
        if RTL then Flags := Flags or DT_RTLREADING or DT_RIGHT;
        if (I = 0) and (Part = TDLG_CONTENTPANE) and
          (GetThemeTextExtent(Theme, DC, TDLG_MAININSTRUCTIONPANE, 0, S, -1,
            Flags, @R, Measured) = S_OK) and (Measured.Height = R.Height) then
          Part := TDLG_MAININSTRUCTIONPANE;
        if Part in [TDLG_VERIFICATIONTEXT, TDLG_EXPANDOTEXT] then
        begin
          if Part = TDLG_EXPANDOTEXT then Inset := R.Height + MulDiv(5, Dpi, 96)
          else Inset := Win32Int.GetSystemMetricsForDpi(SM_CXMENUCHECK, Dpi) +
            2 * Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi);
          if RTL then Dec(R.Right, Inset + Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi))
          else Inc(R.Left, Inset);
          Flags := DT_SINGLELINE or DT_VCENTER or DT_HIDEPREFIX;
          if RTL then Flags := Flags or DT_RIGHT or DT_RTLREADING;
        end;
        if GetThemeColor(Theme, Labels[I].Panel, 0, TMT_FILLCOLOR, Back) <> S_OK then
          Back := Surface;
        SetBkColor(DC, Back);
        ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @R, nil, 0, nil);
        if DrawThemeText(Theme, DC, Part, 0, S, -1, Flags, 0, R) <> S_OK then
        begin
          SetTextColor(DC, Foreground);
          DrawTextW(DC, S, -1, R, Flags);
        end;
      end;
    finally
      RestoreDC(DC, Saved);
    end;
  finally
    CloseThemeData(Theme);
  end;
end;

type
  PFontMatch = ^TFontMatch;
  TFontMatch = record
    Style: PWideChar;
    Font: TLogFontW;
    Found: Boolean;
  end;

function MatchStyle(var Face: TEnumLogFontExW; var Metrics: NewTextMetricExW;
  Kind: LongInt; Param: LPARAM): LongInt; stdcall;
var
  Match: PFontMatch;
begin
  Match := PFontMatch(Param);
  if lstrcmpiW(Face.elfStyle, Match^.Style) <> 0 then Exit(1);
  Match^.Font.lfWeight := Face.elfLogFont.lfWeight;
  Match^.Font.lfItalic := Face.elfLogFont.lfItalic;
  Match^.Found := True;
  Result := 0;
end;

{ Match localized style names without interpreting private comdlg32 item data. }
function StyleFont(Wnd: HWND; DC: HDC; Base: HFONT; Style: PWideChar): HFONT;
var
  Search: TLogFontW;
  Match: TFontMatch;
begin
  Result := 0;
  if GetObjectW(Base, SizeOf(Match.Font), @Match.Font) = 0 then Exit;
  Search := Default(TLogFontW);
  Search.lfCharSet := DEFAULT_CHARSET;
  if GetDlgItemTextW(Wnd, 1136, @Search.lfFaceName[0], LF_FACESIZE) = 0 then Exit;
  Match.Style := Style;
  Match.Found := False;
  EnumFontFamiliesExW(DC, Search, @MatchStyle, LPARAM(@Match), 0);
  if Match.Found then Result := CreateFontIndirectW(@Match.Font);
end;

function DrawFontChoice(Wnd: HWND; W: WPARAM; L: LPARAM; out Value: LRESULT): Boolean;
var
  Item: PDrawItemStruct;
  DC: HDC;
  R, Swatch: TRect;
  Len, Saved, Pad: Integer;
  Text: UnicodeString;
  Font, Styled: HFONT;
  Brush: HBRUSH;
begin
  Result := False;
  Item := PDrawItemStruct(L);
  if (Item = nil) or (Item^.CtlType <> ODT_COMBOBOX) or (W < 1136) or
    (W > 1140) or (Item^.itemID = UINT(-1)) or
    (Item^.itemState and ODS_SELECTED <> 0) or
    (GetWindowLong(Item^.hwndItem, GWL_STYLE) and CBS_HASSTRINGS = 0) then Exit;
  Len := SendMessageW(Item^.hwndItem, CB_GETLBTEXTLEN, Item^.itemID, 0);
  if Len < 0 then Exit;
  SetLength(Text, Len + 1);
  Len := SendMessageW(Item^.hwndItem, CB_GETLBTEXT, Item^.itemID, LPARAM(PWideChar(Text)));
  if Len < 0 then Exit;
  DC := Item^.hDC;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  Styled := 0;
  try
    R := Item^.rcItem;
    Pad := Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Win32Int.GetDpiForWindow(Wnd));
    Windows.FillRect(DC, R, DarkBrush(COLOR_WINDOW));
    Inc(R.Left, Pad);
    if W = 1139 then
    begin
      Swatch := R;
      Swatch.Right := Swatch.Left + (R.Height - 1) * 2;
      Windows.FrameRect(DC, Swatch, DarkBrush(COLOR_BTNSHADOW));
      InflateRect(Swatch, -1, -1);
      Brush := CreateSolidBrush(COLORREF(Item^.itemData));
      if Brush <> 0 then
      begin
        Windows.FillRect(DC, Swatch, Brush);
        Windows.DeleteObject(Brush);
      end;
      R.Left := Swatch.Right + 2 * Pad;
    end;
    Font := HFONT(SendMessage(Item^.hwndItem, WM_GETFONT, 0, 0));
    if (W = 1137) and (Font <> 0) then Styled := StyleFont(Wnd, DC, Font, PWideChar(Text));
    if Styled <> 0 then Font := Styled;
    if Font <> 0 then SelectObject(DC, Font);
    SetTextColor(DC, Foreground);
    SetBkMode(DC, TRANSPARENT);
    DrawTextW(DC, PWideChar(Text), Len, R, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
    if Item^.itemState and ODS_FOCUS <> 0 then DrawFocusRect(DC, Item^.rcItem);
    Value := 1;
    Result := True;
  finally
    RestoreDC(DC, Saved);
    if Styled <> 0 then Windows.DeleteObject(Styled);
  end;
end;

procedure DrawCommandFocus(DC: HDC; const R: TRect);
var
  Brush: Windows.TLogBrush;
  Pen, OldPen: HPEN;
  OldBrush: HBRUSH;
begin
  Brush.lbStyle := BS_SOLID;
  Brush.lbColor := Foreground;
  Brush.lbHatch := 0;
  Pen := ExtCreatePen(PS_COSMETIC or PS_ALTERNATE, 1, Brush, 0, nil);
  if Pen = 0 then Exit;
  OldPen := SelectObject(DC, Pen);
  OldBrush := SelectObject(DC, GetStockObject(NULL_BRUSH));
  Windows.Rectangle(DC, R.Left, R.Top, R.Right, R.Bottom);
  SelectObject(DC, OldBrush);
  SelectObject(DC, OldPen);
  DeleteObject(Pen);
end;

procedure DrawButtonCaption(Wnd: HWND; DC: HDC; R: TRect; Center: Boolean);
var
  UI, Flags: UINT;
  Text: UnicodeString;
  Pad: Integer;
begin
  SelectObject(DC, HFONT(SendMessage(Wnd, WM_GETFONT, 0, 0)));
  SetLength(Text, GetWindowTextLengthW(Wnd) + 1);
  SetLength(Text, GetWindowTextW(Wnd, PWideChar(Text), Length(Text)));
  UI := SendMessage(Wnd, WM_QUERYUISTATE, 0, 0);
  if Center then Flags := DT_CENTER or DT_VCENTER or DT_SINGLELINE
  else
  begin
    Flags := DT_WORDBREAK;
    if GetWindowLong(Wnd, GWL_EXSTYLE) and WS_EX_RTLREADING <> 0 then
      Flags := Flags or DT_RTLREADING or DT_RIGHT;
  end;
  if UI and UISF_HIDEACCEL <> 0 then Flags := Flags or DT_HIDEPREFIX;
  if IsWindowEnabled(Wnd) then SetTextColor(DC, Foreground)
  else SetTextColor(DC, DisabledText);
  SetBkMode(DC, TRANSPARENT);
  DrawTextW(DC, PWideChar(Text), Length(Text), R, Flags);
  if (GetFocus = Wnd) and (UI and UISF_HIDEFOCUS = 0) then
  begin
    if Center then
    begin
      Pad := 2 * Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Win32Int.GetDpiForWindow(Wnd));
      InflateRect(R, -Pad, -Pad);
      DrawCommandFocus(DC, R);
    end
    else DrawFocusRect(DC, R);
  end;
end;

procedure DrawCommand(Wnd: HWND; DC: HDC; R: TRect);
var
  Part: TThemedButton;
  State: UINT;
  Details: TThemedElementDetails;
  Saved: Integer;
begin
  State := SendMessage(Wnd, BM_GETSTATE, 0, 0);
  if not IsWindowEnabled(Wnd) then Part := tbPushButtonDisabled
  else if State and BST_PUSHED <> 0 then Part := tbPushButtonPressed
  else if State and $200 <> 0 then Part := tbPushButtonHot
  else if GetWindowLong(Wnd, GWL_STYLE) and BS_DEFPUSHBUTTON <> 0 then Part := tbPushButtonDefaulted
  else Part := tbPushButtonNormal;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    Windows.FillRect(DC, R, DarkBrush(COLOR_BTNFACE));
    Details := ThemeServices.GetElementDetails(Part);
    ThemeServices.DrawElement(DC, Details, R);
    DrawButtonCaption(Wnd, DC, R, True);
  finally
    RestoreDC(DC, Saved);
  end;
end;

{ Task dialogs can reset the child button theme. Paint the entire row in
  one pass, leaving selection, focus and keyboard navigation to Windows. }
procedure DrawTaskRadio(Wnd: HWND; DC: HDC; R: TRect);
var
  Saved, Gap: Integer;
  Dpi, State: UINT;
  Theme: HTHEME;
  Back: COLORREF;
  Part: TThemedButton;
  Details: TThemedElementDetails;
  Size: TSize;
  Glyph: TRect;
  Metrics: TTextMetricW;
begin
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  if SendMessage(Wnd, BM_GETCHECK, 0, 0) = BST_CHECKED then Part := tbRadioButtonCheckedNormal
  else Part := tbRadioButtonUncheckedNormal;
  State := SendMessage(Wnd, BM_GETSTATE, 0, 0);
  if not IsWindowEnabled(Wnd) then Inc(Part, 3)
  else if State and BST_PUSHED <> 0 then Inc(Part, 2)
  else if State and $200 <> 0 then Inc(Part);
  Details := ThemeServices.GetElementDetails(Part);
  Size := ThemeServices.GetDetailSizeForPPI(Details, Dpi);
  if (Size.cx <= 0) or (Size.cy <= 0) then
  begin
    Size.cx := Win32Int.GetSystemMetricsForDpi(SM_CXMENUCHECK, Dpi);
    Size.cy := Size.cx;
  end;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    Theme := OpenThemeData(0, 'DarkMode_Explorer::TaskDialog');
    Back := FieldColor;
    if Theme <> 0 then
    try
      if GetThemeColor(Theme, TDLG_PRIMARYPANEL, 0, TMT_FILLCOLOR, Back) <> S_OK then
        Back := FieldColor;
    finally
      CloseThemeData(Theme);
    end;
    SetBkColor(DC, Back);
    ExtTextOutW(DC, 0, 0, ETO_OPAQUE, @R, nil, 0, nil);
    Gap := 2 * Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi);
    Glyph := R;
    if GetWindowLong(Wnd, GWL_STYLE) and BS_LEFTTEXT <> 0 then
    begin
      Glyph.Left := R.Right - Size.cx;
      R.Right := Glyph.Left - Gap;
    end
    else
    begin
      Glyph.Right := R.Left + Size.cx;
      R.Left := Glyph.Right + Gap;
    end;
    { Align with the first line of a wrapped caption. }
    SelectObject(DC, HFONT(SendMessage(Wnd, WM_GETFONT, 0, 0)));
    if GetTextMetricsW(DC, @Metrics) and (Metrics.tmHeight > Size.cy) then
      Inc(Glyph.Top, (Metrics.tmHeight - Size.cy) div 2);
    Glyph.Bottom := Glyph.Top + Size.cy;
    ThemeServices.DrawElement(DC, Details, Glyph);
    DrawButtonCaption(Wnd, DC, R, False);
  finally
    RestoreDC(DC, Saved);
  end;
end;

function SinkProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
begin
  if DarkActive and (Msg = WM_CTLCOLORSTATIC) then
  begin
    SetTextColor(HDC(W), Foreground);
    SetBkMode(HDC(W), TRANSPARENT);
    Exit(LRESULT(GetStockObject(NULL_BRUSH)));
  end;
  if Msg = WM_NCDESTROY then UninstallSubclass(Wnd, @LazDarkDialogPaint.SinkProc, ID);
  Result := NextSubclass(Wnd, Msg, W, L);
end;

procedure StyleTaskSink(Wnd: HWND);
begin
  if not DarkActive then UninstallSubclass(Wnd, @SinkProc, 1)
  else if FindWindowExW(Wnd, 0, 'SysLink', nil) <> 0 then InstallSubclass(Wnd, @SinkProc, 1, 0);
end;

procedure RepairTaskPanelOutline(Bits: Pointer; Width, Height: Integer);
var
  Theme: HTHEME;
  Back, PixelColor: COLORREF;
  X, Y, FirstLeft, FirstRight: Integer;

  function Pixel(X, Y: Integer): PDWORD;
  begin
    Result := PDWORD(PtrUInt(Bits) + (PtrUInt(Y) * PtrUInt(Width) + PtrUInt(X)) * 4);
  end;

  function ReadPixel(X, Y: Integer): DWORD;
  begin
    Result := Pixel(X, Y)^ and $FFFFFF;
  end;

  procedure ReplacePixel(X, Y: Integer);
  var
    P: PDWORD;
  begin
    P := Pixel(X, Y);
    P^ := (P^ and $FF000000) or PixelColor;
  end;

begin
  if (Bits = nil) or (Width < 4) or (Height < 4) or
    not (Assigned(OpenThemeData) and Assigned(CloseThemeData) and
      Assigned(GetThemeColor)) then Exit;
  Theme := OpenThemeData(0, 'DarkMode_Explorer::TaskDialog');
  if Theme = 0 then Exit;
  try
    if GetThemeColor(Theme, TDLG_SECONDARYPANEL, 0, TMT_FILLCOLOR, Back) <> S_OK then Exit;
  finally
    CloseThemeData(Theme);
  end;
  if (Back = RGB(0, 0, 0)) or (GetRValue(Back) >= 128) or
    (GetGValue(Back) >= 128) or (GetBValue(Back) >= 128) then Exit;

  PixelColor := (DWORD(GetRValue(Back)) shl 16) or
    (DWORD(GetGValue(Back)) shl 8) or DWORD(GetBValue(Back));
  FirstLeft := -1;
  FirstRight := -1;
  for Y := 0 to Height - 2 do
  begin
    if (ReadPixel(0, Y) = 0) and (ReadPixel(1, Y) = PixelColor) then
    begin
      if FirstLeft < 0 then FirstLeft := Y;
      ReplacePixel(0, Y);
    end;
    if (ReadPixel(Width - 1, Y) = 0) and (ReadPixel(Width - 2, Y) = PixelColor) then
    begin
      if FirstRight < 0 then FirstRight := Y;
      ReplacePixel(Width - 1, Y);
    end;
  end;

  X := Width div 2;
  if (ReadPixel(X, Height - 1) = 0) and
    (ReadPixel(X, Height - 2) = PixelColor) then
    for X := 0 to Width - 1 do ReplacePixel(X, Height - 1);

  if (FirstLeft > 0) and (FirstLeft = FirstRight) then
  begin
    Y := FirstLeft - 1;
    if (ReadPixel(Width div 2, Y) = 0) and
      (ReadPixel(Width div 4, Y) = 0) and
      (ReadPixel(Width - 1 - Width div 4, Y) = 0) then
      for X := 0 to Width - 1 do ReplacePixel(X, Y);
  end;
end;

function GdiGetLayout(DC: HDC): DWORD; stdcall; external 'gdi32' name 'GetLayout';
function GdiSetLayout(DC: HDC; Layout: DWORD): DWORD; stdcall; external 'gdi32' name 'SetLayout';

function PaintTaskPanel(Wnd: HWND; DC: HDC; const R: TRect;
  const Labels: TTaskLabels): Boolean;
var
  Buffer: HDC;
  Info: TBitmapInfo;
  Bitmap: HBITMAP;
  Previous: HGDIOBJ;
  Bits: Pointer;
  Layout: DWORD;
begin
  Result := False;
  if (DC = 0) or (R.Width <= 0) or (R.Height <= 0) then Exit;
  Layout := GdiGetLayout(DC);
  if Layout = DWORD($FFFFFFFF) then Exit;
  Buffer := CreateCompatibleDC(DC);
  if Buffer = 0 then Exit;
  try
    Info := Default(TBitmapInfo);
    Info.bmiHeader.biSize := SizeOf(TBitmapInfoHeader);
    Info.bmiHeader.biWidth := R.Width;
    Info.bmiHeader.biHeight := -R.Height;
    Info.bmiHeader.biPlanes := 1;
    Info.bmiHeader.biBitCount := 32;
    Info.bmiHeader.biCompression := BI_RGB;
    Bits := nil;
    Bitmap := Windows.CreateDIBSection(DC, Info, DIB_RGB_COLORS, Bits, 0, 0);
    if Bitmap = 0 then Exit;
    try
      if Bits = nil then Exit;
      Previous := Windows.SelectObject(Buffer, Bitmap);
      if (Previous = 0) or (Previous = HGDIOBJ(High(PtrUInt))) then Exit;
      try
        if GdiSetLayout(Buffer, Layout) = DWORD($FFFFFFFF) then Exit;
        Windows.FillRect(Buffer, R, DarkBrush(COLOR_WINDOW));
        NextSubclass(Wnd, WM_PRINTCLIENT, WPARAM(Buffer), PRF_CLIENT or PRF_ERASEBKGND);
        if GdiFlush then RepairTaskPanelOutline(Bits, R.Width, R.Height);
        DrawTaskLabels(Wnd, Buffer, Labels);
        Result := Windows.BitBlt(DC, R.Left, R.Top, R.Width, R.Height,
          Buffer, 0, 0, SRCCOPY);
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

function TaskProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
var
  DC: HDC;
  PS: TPaintStruct;
  R: TRect;
  OwnDC: Boolean;
  Labels: TTaskLabels;
begin
  if Msg = WM_NCDESTROY then UninstallSubclass(Wnd, @LazDarkDialogPaint.TaskProc, ID)
  else if DarkActive and ((Msg = WM_PAINT) or (Msg = WM_PRINTCLIENT)) then
  begin
    if (TTaskPart(Data) = tpPanel) and not ReadTaskLabels(Wnd, Labels) then
      Exit(NextSubclass(Wnd, Msg, W, L));
    OwnDC := (Msg = WM_PAINT) and (W = 0);
    if OwnDC then DC := BeginPaint(Wnd, @PS) else DC := HDC(W);
    try
      GetClientRect(Wnd, R);
      if TTaskPart(Data) = tpRadio then DrawTaskRadio(Wnd, DC, R)
      else if TTaskPart(Data) = tpCommand then DrawCommand(Wnd, DC, R)
      else if not PaintTaskPanel(Wnd, DC, R, Labels) then
      begin
        NextSubclass(Wnd, WM_PRINTCLIENT, WPARAM(DC), PRF_CLIENT or PRF_ERASEBKGND);
        DrawTaskLabels(Wnd, DC, Labels);
      end;
      Exit(0);
    finally
      if OwnDC then EndPaint(Wnd, @PS);
    end;
  end;
  Result := NextSubclass(Wnd, Msg, W, L);
  if DarkActive and (TTaskPart(Data) = tpRadio) then
    case Msg of
      BM_SETCHECK, BM_SETSTATE, WM_ENABLE, WM_SETFOCUS, WM_KILLFOCUS, WM_UPDATEUISTATE:
        InvalidateRect(Wnd, nil, False);
    end;
end;

procedure StyleTaskPart(Wnd: HWND; Part: TTaskPart);
begin
  if DarkActive then InstallSubclass(Wnd, @TaskProc, 1, Ord(Part))
  else UninstallSubclass(Wnd, @TaskProc, 1);
end;

{$ENDIF}

end.
