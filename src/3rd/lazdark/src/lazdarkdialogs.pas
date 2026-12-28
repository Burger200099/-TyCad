{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkDialogs;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows;

procedure WatchPopups(Enable: Boolean);
procedure RefreshPopup(Wnd: HWND; Refresh: Boolean = False);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses LazDark, LazDarkNative, LazDarkTheme, LazDarkMenus, LazDarkDialogPaint, LazDarkEdges, LazDarkPaint;

const
  BS_TYPEMASK = $F;
  DialogID = 1;
  MenuAtom = 32768;
  DialogAtom = 32770;

type
  TDialogKind = (dkUnknown, dkColor, dkFont, dkTask, dkMessage, dkFile);

var
  Observer: HHOOK;

function DialogKind(Wnd: HWND): TDialogKind;
var
  DirectUI: HWND;
begin
  if (GetDlgItem(Wnd, 720) <> 0) and (GetDlgItem(Wnd, 721) <> 0) and
    (GetDlgItem(Wnd, 710) <> 0) then Exit(dkColor);
  if (GetDlgItem(Wnd, 1136) <> 0) and (GetDlgItem(Wnd, 1137) <> 0) and
    (GetDlgItem(Wnd, 1138) <> 0) and (GetDlgItem(Wnd, 1073) <> 0) then Exit(dkFont);
  if FindWindowExW(Wnd, 0, 'DUIViewWndClassName', nil) <> 0 then Exit(dkFile);
  DirectUI := FindWindowExW(Wnd, 0, 'DirectUIHWND', nil);
  if DirectUI <> 0 then
  begin
    if CanStyleTask(DirectUI) then Exit(dkTask);
    Exit(dkUnknown);
  end;
  if (GetDlgItem(Wnd, $FFFF) <> 0) and (FindWindowExW(Wnd, 0, 'Button', nil) <> 0)
    then Exit(dkMessage);
  Result := dkUnknown;
end;

function DialogProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
var
  Color: Integer;
begin
  if Msg = WM_NCDESTROY then UninstallSubclass(Wnd, @LazDarkDialogs.DialogProc, ID)
  else if DarkActive then
    case Msg of
      WM_DRAWITEM:
        if (TDialogKind(Data) = dkFont) and DrawFontChoice(Wnd, W, L, Result) then Exit;
      WM_CTLCOLORDLG, WM_CTLCOLORSTATIC, WM_CTLCOLORBTN, WM_CTLCOLOREDIT,
      WM_CTLCOLORLISTBOX:
        begin
          if (Msg = WM_CTLCOLOREDIT) or (Msg = WM_CTLCOLORLISTBOX) then Color := COLOR_WINDOW
          else Color := COLOR_BTNFACE;
          if Color = COLOR_WINDOW then SetBkColor(HDC(W), FieldColor)
          else SetBkColor(HDC(W), Surface);
          if IsWindowEnabled(HWND(L)) then SetTextColor(HDC(W), Foreground)
          else SetTextColor(HDC(W), DisabledText);
          Exit(LRESULT(DarkBrush(Color)));
        end;
    end;
  Result := NextSubclass(Wnd, Msg, W, L);
  if DarkActive and (TDialogKind(Data) = dkFont) and EdgeMessage(Wnd, Msg) then
    PaintEdges(Wnd, Msg, W, L, False, True, True);
end;

function StyleEnabled(Kind: TDialogKind): Boolean;
begin
  Result := DarkActive and (Kind <> dkFile);
end;

function StyleDialogChild(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  Name: array[0..63] of WideChar;
  Style: TWindowStyle;
  ButtonType: LongInt;
begin
  Result := True;
  if GetClassNameW(Wnd, @Name[0], Length(Name)) = 0 then Exit;
  if (TDialogKind(Param) = dkTask) and (lstrcmpiW(Name, 'CtrlNotifySink') = 0) then
  begin
    StyleTaskSink(Wnd);
    Exit;
  end;
  if lstrcmpiW(Name, 'Button') = 0 then
  begin
    ButtonType := GetWindowLong(Wnd, GWL_STYLE) and BS_TYPEMASK;
    if ButtonType = BS_OWNERDRAW then Exit;
    if (TDialogKind(Param) = dkTask) and (ButtonType in [BS_RADIOBUTTON, BS_AUTORADIOBUTTON]) then
    begin
      StyleTaskPart(Wnd, tpRadio);
      Exit;
    end;
    if (TDialogKind(Param) = dkTask) and (ButtonType in [BS_PUSHBUTTON, BS_DEFPUSHBUTTON]) then
      StyleTaskPart(Wnd, tpCommand);
    if ButtonType in [BS_CHECKBOX..BS_GROUPBOX, BS_AUTORADIOBUTTON] then
    begin
      StyleIndicator(Wnd, StyleEnabled(TDialogKind(Param)));
      Style := wsIndicator;
    end
    else Style := wsButton;
  end
  else if lstrcmpiW(Name, 'Edit') = 0 then Style := wsEdit
  else if lstrcmpiW(Name, 'ComboBox') = 0 then Style := wsCombo
  else if (lstrcmpiW(Name, 'ListBox') = 0) or (lstrcmpiW(Name, 'ComboLBox') = 0) then
    Style := wsListBox
  else if (TDialogKind(Param) = dkTask) and (lstrcmpiW(Name, 'DirectUIHWND') = 0) then
  begin
    StyleWindow(Wnd, wsExplorer, DarkActive);
    StyleTaskPart(Wnd, tpPanel);
    Exit;
  end
  else Exit;
  if (Style in [wsCombo, wsListBox]) or ((Style = wsEdit) and (TDialogKind(Param) = dkFont)) then
  begin
    if StyleEnabled(TDialogKind(Param)) then InstallSubclass(Wnd, @DialogProc, DialogID, Param)
    else UninstallSubclass(Wnd, @DialogProc, DialogID);
  end;
  StyleWindow(Wnd, Style, StyleEnabled(TDialogKind(Param)));
end;

function DialogUsesNativeDark(Wnd: HWND): Boolean;
var
  DC: HDC;
  Brush: HBRUSH;
  Info: Windows.TLogBrush;
  Ink: COLORREF;
begin
  Result := False;
  if not NativeSystemDark then Exit;
  DC := GetDC(Wnd);
  if DC = 0 then Exit;
  try
    SetTextColor(DC, RGB(0, 0, 0));
    Brush := HBRUSH(SendMessage(Wnd, WM_CTLCOLORDLG, WPARAM(DC), LPARAM(Wnd)));
    if (Brush = 0) or
      (Windows.GetObject(Brush, SizeOf(Info), @Info) <> SizeOf(Info)) or
      (Info.lbStyle <> BS_SOLID) then Exit;
    Ink := GetTextColor(DC);
    Result := (GetRValue(Info.lbColor) < 128) and
      (GetGValue(Info.lbColor) < 128) and (GetBValue(Info.lbColor) < 128) and
      (GetRValue(Ink) >= 160) and (GetGValue(Ink) >= 160) and (GetBValue(Ink) >= 160);
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

procedure StyleDialog(Wnd: HWND; Refresh: Boolean);
var
  Kind: TDialogKind;
  Data: PtrUInt;
begin
  if GetWindowLong(Wnd, GWL_STYLE) and WS_CHILD <> 0 then Exit;
  if QuerySubclass(Wnd, @DialogProc, DialogID, Data) then
  begin
    Kind := TDialogKind(Data);
    if StyleEnabled(Kind) then
    begin
      if not Refresh then Exit;
    end
    else UninstallSubclass(Wnd, @DialogProc, DialogID);
  end
  else
  begin
    if not DarkActive then Exit;
    Kind := DialogKind(Wnd);
    if (Kind = dkUnknown) or not StyleEnabled(Kind) or
      DialogUsesNativeDark(Wnd) or
      not InstallSubclass(Wnd, @DialogProc, DialogID, Ord(Kind)) then Exit;
  end;
  SetCaptionDark(Wnd, StyleEnabled(Kind));
  if Kind = dkTask then StyleWindow(Wnd, wsExplorer, DarkActive);
  EnumChildWindows(Wnd, @StyleDialogChild, Ord(Kind));
  RedrawWindow(Wnd, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_ERASE or RDW_ALLCHILDREN);
end;

procedure RefreshPopup(Wnd: HWND; Refresh: Boolean);
var
  Active: HWND;
begin
  case GetClassLongW(Wnd, GCW_ATOM) of
    MenuAtom:
      begin
        Active := GetActiveWindow;
        if (Active <> 0) and (GetClassLongW(Active, GCW_ATOM) = DialogAtom) and
          (DialogKind(Active) = dkFile) then Exit;
        StylePopup(Wnd);
      end;
    DialogAtom: StyleDialog(Wnd, Refresh);
  end;
end;

{ Install menu painting before Windows captures the opening animation.
  The show notifications also cover reused popup windows. }
function BeforeMessage(Code: Integer; W: WPARAM; L: LPARAM): LRESULT; stdcall;
var
  Event: PCWPStruct;
begin
  if (Code = HC_ACTION) and DarkActive then
  begin
    Event := PCWPStruct(L);
    if (Event^.message = WM_CREATE) and
      (GetClassLongW(Event^.hwnd, GCW_ATOM) = MenuAtom) then
      RefreshPopup(Event^.hwnd)
    else if ((Event^.message = WM_SHOWWINDOW) and (Event^.wParam <> 0)) or
       ((Event^.message = WM_WINDOWPOSCHANGING) and (Event^.lParam <> 0) and
        (PWindowPos(Event^.lParam)^.flags and SWP_SHOWWINDOW <> 0)) then
      RefreshPopup(Event^.hwnd);
  end;
  Result := CallNextHookEx(Observer, Code, W, L);
end;

procedure WatchPopups(Enable: Boolean);
begin
  if Enable and (Observer = 0) then
    Observer := SetWindowsHookExW(WH_CALLWNDPROC, @BeforeMessage, 0, GetCurrentThreadId)
  else if not Enable and (Observer <> 0) then
  begin
    UnhookWindowsHookEx(Observer);
    Observer := 0;
  end;
end;

{$ENDIF}

end.
