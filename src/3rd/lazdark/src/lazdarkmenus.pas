{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkMenus;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows, Menus;

function PaintMenuItem(Wnd: HWND; Menu: TMenu; L: LPARAM): Boolean;
procedure StylePopup(Wnd: HWND);
procedure UpdatePopupBackground(Wnd: HWND; Msg: UINT; Menu: HMENU; L: LPARAM);
procedure RestoreNativePopups;
procedure PaintMenuDivider(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Forms, Controls, Graphics, LCLProc, LazUTF8, Win32Int, Win32WSMenus,
  LazDarkTheme, LazDarkNative, LazDark, Math, Types;

type
  TArrow = record
    Bounds: TRect;
    Fill, Ink: Integer;
  end;
  TArrowList = array of TArrow;
  PArrowList = ^TArrowList;
  TNativeMenuItem = record
    Menu: HMENU;
    ID, ItemType: UINT;
    Data: PtrUInt;
    OriginalBitmap, NativeBitmap: HBITMAP;
  end;

var
  NativeMenuItems: array of TNativeMenuItem;

threadvar
  PendingArrows: PArrowList;

procedure PaintMenuDivider(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM);
const
  OBJID_MENU = -3;
var
  Bar: MENUBARINFO;
  Info: TWindowInfo;
  DC: HDC;
  R: TRect;
begin
  if (Msg = WM_PRINT) and (L and PRF_NONCLIENT = 0) then Exit;
  Bar := Default(MENUBARINFO);
  Bar.cbSize := SizeOf(Bar);
  Info := Default(TWindowInfo);
  Info.cbSize := SizeOf(Info);
  if not GetMenuBarInfo(Wnd, OBJID_MENU, 0, @Bar) or not GetWindowInfo(Wnd, @Info) then Exit;
  R := Bar.rcBar;
  R.Bottom := Info.rcClient.Top;
  R.Top := R.Bottom - 1;
  Windows.OffsetRect(R, -Info.rcWindow.Left, -Info.rcWindow.Top);
  if Msg = WM_PRINT then DC := HDC(W) else DC := GetWindowDC(Wnd);
  if DC = 0 then Exit;
  try
    if doHideMenuDivider in GetVisualOptions then
      Windows.FillRect(DC, R, DarkBrush(COLOR_MENUBAR))
    else Windows.FillRect(DC, R, DarkBrush(COLOR_BTNSHADOW));
  finally
    if Msg <> WM_PRINT then ReleaseDC(Wnd, DC);
  end;
end;

function NativeMenuBitmap(Item: TMenuItem; Dpi: Integer): HBITMAP;
var
  ScreenDC, DC: HDC;
  BlackBitmap, WhiteBitmap: HBITMAP;
  BlackBits, WhiteBits: Pointer;
  BlackPixel, WhitePixel: PDWORD;
  Previous: HGDIOBJ;
  Info: Windows.TBitmapInfo;
  Size: TPoint;
  Bounds: TRect;
  I, Count, Alpha, Difference, Red, Green, Blue: Integer;
begin
  Result := 0;
  ScreenDC := GetDC(0);
  if ScreenDC = 0 then Exit;
  try
    Size := Item.GetIconSize(ScreenDC, Dpi);
    if (Size.X <= 0) or (Size.Y <= 0) or (Size.X > 512) or (Size.Y > 512) then Exit;
    Count := Size.X * Size.Y;
    Info := Default(Windows.TBitmapInfo);
    Info.bmiHeader.biSize := SizeOf(Info.bmiHeader);
    Info.bmiHeader.biWidth := Size.X;
    Info.bmiHeader.biHeight := -Size.Y;
    Info.bmiHeader.biPlanes := 1;
    Info.bmiHeader.biBitCount := 32;
    Info.bmiHeader.biCompression := BI_RGB;
    BlackBits := nil;
    BlackBitmap := CreateDIBSection(ScreenDC, Info, DIB_RGB_COLORS, BlackBits, 0, 0);
    if BlackBitmap = 0 then Exit;
    try
      WhiteBits := nil;
      WhiteBitmap := CreateDIBSection(ScreenDC, Info, DIB_RGB_COLORS, WhiteBits, 0, 0);
      if WhiteBitmap = 0 then Exit;
      try
        if (BlackBits = nil) or (WhiteBits = nil) then Exit;
        FillChar(BlackBits^, Count * SizeOf(DWORD), 0);
        FillChar(WhiteBits^, Count * SizeOf(DWORD), $FF);
        DC := CreateCompatibleDC(ScreenDC);
        if DC = 0 then Exit;
        try
          Bounds := Rect(0, 0, 0, 0);
          Previous := Windows.SelectObject(DC, BlackBitmap);
          if Previous = 0 then Exit;
          try
            DrawMenuItemIcon(Item, DC, Bounds, False);
            GdiFlush;
            if Windows.SelectObject(DC, WhiteBitmap) = 0 then Exit;
            DrawMenuItemIcon(Item, DC, Bounds, False);
            GdiFlush;
          finally
            Windows.SelectObject(DC, Previous);
          end;
        finally
          DeleteDC(DC);
        end;
        BlackPixel := PDWORD(BlackBits);
        WhitePixel := PDWORD(WhiteBits);
        for I := 0 to Count - 1 do
        begin
          Blue := Integer(BlackPixel^ and $FF);
          Green := Integer((BlackPixel^ shr 8) and $FF);
          Red := Integer((BlackPixel^ shr 16) and $FF);
          Difference := Max(Integer(WhitePixel^ and $FF) - Blue,
            Max(Integer((WhitePixel^ shr 8) and $FF) - Green,
                Integer((WhitePixel^ shr 16) and $FF) - Red));
          Alpha := Max(Max(Red, Max(Green, Blue)), 255 - EnsureRange(Difference, 0, 255));
          BlackPixel^ := (BlackPixel^ and $00FFFFFF) or (DWORD(Alpha) shl 24);
          Inc(BlackPixel);
          Inc(WhitePixel);
        end;
        Result := BlackBitmap;
        BlackBitmap := 0;
      finally
        Windows.DeleteObject(WhiteBitmap);
      end;
    finally
      if BlackBitmap <> 0 then Windows.DeleteObject(BlackBitmap);
    end;
  finally
    ReleaseDC(0, ScreenDC);
  end;
end;

procedure RestoreNativePopup(Menu: HMENU);
var
  I, J: Integer;
  Info: Windows.TMenuItemInfoW;
  Item: TNativeMenuItem;
  ReleaseBitmap: Boolean;
begin
  for I := High(NativeMenuItems) downto 0 do
  begin
    Item := NativeMenuItems[I];
    if (Menu <> 0) and (Item.Menu <> Menu) then Continue;
    ReleaseBitmap := True;
    if IsMenu(Item.Menu) then
      for J := 0 to GetMenuItemCount(Item.Menu) - 1 do
      begin
        Info := Default(Windows.TMenuItemInfoW);
        Info.cbSize := SizeOf(Info);
        Info.fMask := MIIM_ID or MIIM_DATA or MIIM_FTYPE or MIIM_BITMAP;
        if not GetMenuItemInfoW(Item.Menu, J, True, @Info) then
        begin
          ReleaseBitmap := False;
          Continue;
        end;
        if (Info.wID <> Item.ID) or (Info.dwItemData <> Item.Data) then
        begin
          if (Item.NativeBitmap <> 0) and (Info.hbmpItem = Item.NativeBitmap) then
            ReleaseBitmap := False;
          Continue;
        end;
        Info.fMask := MIIM_FTYPE;
        Info.fType := Info.fType or (Item.ItemType and MFT_OWNERDRAW);
        if (Item.NativeBitmap <> 0) and (Info.hbmpItem = Item.NativeBitmap) then
        begin
          Info.fMask := Info.fMask or MIIM_BITMAP;
          Info.hbmpItem := Item.OriginalBitmap;
        end;
        if not SetMenuItemInfoW(Item.Menu, J, True, @Info) and
          (Info.fMask and MIIM_BITMAP <> 0) then ReleaseBitmap := False;
        Break;
      end;
    if ReleaseBitmap and (Item.NativeBitmap <> 0) then
      Windows.DeleteObject(Item.NativeBitmap);
    NativeMenuItems[I] := NativeMenuItems[High(NativeMenuItems)];
    SetLength(NativeMenuItems, Length(NativeMenuItems) - 1);
  end;
end;

procedure RestoreNativePopups;
begin
  RestoreNativePopup(0);
end;

function PopupOwner(Wnd: HWND; Menu: HMENU): TMenu;
var
  Control: TWinControl;
begin
  Result := nil;
  if (ActivePopupMenu <> nil) and
    (ActivePopupMenu.FindItem(PtrInt(Menu), fkHandle) <> nil) then
    Exit(ActivePopupMenu);
  Control := FindControl(Wnd);
  if (Control is TCustomForm) and (TCustomForm(Control).Menu <> nil) and
    (TCustomForm(Control).Menu.FindItem(PtrInt(Menu), fkHandle) <> nil) then
    Result := TCustomForm(Control).Menu;
end;

function PrepareNativePopup(Wnd: HWND; Menu: HMENU): Boolean;
var
  Popup: TMenu;
  Item: TMenuItem;
  Info: Windows.TMenuItemInfoW;
  I, Count, Index, Dpi: Integer;
  Caption: UnicodeString;
  Monitor: TMonitor;
  Bitmap: HBITMAP;
begin
  Result := False;
  Popup := PopupOwner(Wnd, Menu);
  if (Popup = nil) or Popup.OwnerDraw or Assigned(Popup.OnDrawItem) or
    Assigned(Popup.OnMeasureItem) then Exit;
  if ((Popup is TMainMenu) and (doCustomMainMenus in GetVisualOptions)) or
    ((Popup is TPopupMenu) and (doCustomContextMenus in GetVisualOptions)) then Exit;
  Count := GetMenuItemCount(Menu);
  if Count <= 0 then Exit;
  for I := 0 to Count - 1 do
  begin
    Info := Default(Windows.TMenuItemInfoW);
    Info.cbSize := SizeOf(Info);
    Info.fMask := MIIM_ID or MIIM_DATA or MIIM_FTYPE;
    if not GetMenuItemInfoW(Menu, I, True, @Info) then Exit;
    if Info.fType and MFT_OWNERDRAW = 0 then Continue;
    Item := Popup.FindItem(Info.wID, fkCommand);
    if (Item = nil) or (PtrUInt(Item) <> Info.dwItemData) or
      Assigned(Item.OnDrawItem) or Assigned(Item.OnMeasureItem) then Exit;
  end;
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  if Popup is TPopupMenu then
  begin
    Monitor := Screen.MonitorFromPoint(TPopupMenu(Popup).PopupPoint);
    if Monitor <> nil then Dpi := Monitor.PixelsPerInch
    else Dpi := Screen.MenuFont.PixelsPerInch;
  end;
  if Dpi <= 0 then Dpi := Screen.MenuFont.PixelsPerInch;
  for I := 0 to Count - 1 do
  begin
    Info := Default(Windows.TMenuItemInfoW);
    Info.cbSize := SizeOf(Info);
    Info.fMask := MIIM_ID or MIIM_DATA or MIIM_FTYPE or MIIM_BITMAP;
    if not GetMenuItemInfoW(Menu, I, True, @Info) then
    begin
      RestoreNativePopup(Menu);
      Exit;
    end;
    if Info.fType and MFT_OWNERDRAW = 0 then Continue;
    Item := Popup.FindItem(Info.wID, fkCommand);
    if (Item = nil) or (PtrUInt(Item) <> Info.dwItemData) then
    begin
      RestoreNativePopup(Menu);
      Exit;
    end;
    Bitmap := 0;
    if Item.HasIcon and (Info.fType and MFT_SEPARATOR = 0) then
    begin
      Bitmap := NativeMenuBitmap(Item, Dpi);
      if Bitmap = 0 then
      begin
        RestoreNativePopup(Menu);
        Exit;
      end;
    end;
    Index := Length(NativeMenuItems);
    SetLength(NativeMenuItems, Index + 1);
    NativeMenuItems[Index].Menu := Menu;
    NativeMenuItems[Index].ID := Info.wID;
    NativeMenuItems[Index].ItemType := Info.fType;
    NativeMenuItems[Index].Data := Info.dwItemData;
    NativeMenuItems[Index].OriginalBitmap := Info.hbmpItem;
    NativeMenuItems[Index].NativeBitmap := Bitmap;
    Info.fMask := MIIM_FTYPE;
    Info.fType := Info.fType and not UINT(MFT_OWNERDRAW);
    if Bitmap <> 0 then
    begin
      Info.fMask := Info.fMask or MIIM_BITMAP;
      Info.hbmpItem := Bitmap;
    end;
    if Info.fType and MFT_SEPARATOR = 0 then
    begin
      Caption := UTF8ToUTF16(Item.Caption);
      if Item.ShortCut <> 0 then
      begin
        Caption := Caption + #9 + UTF8ToUTF16(ShortCutToText(Item.ShortCut));
        if Item.ShortCutKey2 <> 0 then
          Caption := Caption + ', ' + UTF8ToUTF16(ShortCutToText(Item.ShortCutKey2));
      end;
      Info.fMask := Info.fMask or MIIM_STRING;
      Info.dwTypeData := PWideChar(Caption);
      Info.cch := Length(Caption);
    end;
    if not SetMenuItemInfoW(Menu, I, True, @Info) then
    begin
      RestoreNativePopup(Menu);
      Exit;
    end;
  end;
  Result := True;
end;

function PopupUsesNative(Wnd: HWND): Boolean;
const
  MN_GETHMENU = $01E1;
var
  Menu: HMENU;
  Info: Windows.TMenuItemInfoW;
  I: Integer;
begin
  Result := False;
  if not NativeSystemDark then Exit;
  Menu := HMENU(SendMessage(Wnd, MN_GETHMENU, 0, 0));
  if Menu = 0 then Exit(True);
  if not IsMenu(Menu) then Exit;
  for I := 0 to GetMenuItemCount(Menu) - 1 do
  begin
    Info := Default(Windows.TMenuItemInfoW);
    Info.cbSize := SizeOf(Info);
    Info.fMask := MIIM_FTYPE;
    if not GetMenuItemInfoW(Menu, I, True, @Info) or
      (Info.fType and MFT_OWNERDRAW <> 0) then Exit;
  end;
  Result := True;
end;

procedure UpdatePopupBackground(Wnd: HWND; Msg: UINT; Menu: HMENU; L: LPARAM);
var
  Info: Windows.TMenuInfo;
  I: Integer;
  Item: Windows.TMenuItemInfoW;
begin
  if Msg = WM_UNINITMENUPOPUP then RestoreNativePopup(Menu);
  Info := Default(Windows.TMenuInfo);
  Info.cbSize := SizeOf(Info);
  Info.fMask := MIM_BACKGROUND;
  if not GetMenuInfo(Menu, @Info) then Exit;
  if Msg = WM_UNINITMENUPOPUP then
  begin
    if not OwnsBrush(Info.hbrBack) then Exit;
    Info.hbrBack := 0;
  end
  else
  begin
    { USER32 fills the gaps around owner-drawn rows before WM_DRAWITEM.
      Leave system menus, native text and application brushes alone. }
    if not DarkActive or (HiWord(L) <> 0) or (Info.hbrBack <> 0) then Exit;
    if NativePopupMenus and PrepareNativePopup(Wnd, Menu) then Exit;
    Item := Default(Windows.TMenuItemInfoW);
    Item.cbSize := SizeOf(Item);
    Item.fMask := MIIM_FTYPE;
    for I := 0 to GetMenuItemCount(Menu) - 1 do
      if not GetMenuItemInfoW(Menu, I, True, @Item) or
        (Item.fType and (MFT_OWNERDRAW or MFT_SEPARATOR) = 0) then Exit;
    Info.hbrBack := DarkBrush(COLOR_MENU);
  end;
  SetMenuInfo(Menu, @Info);
end;

function DrawPopupFrame(Wnd: HWND; DC: HDC): Boolean;
var
  Info: TWindowInfo;
  Saved: Integer;
begin
  Result := False;
  Info := Default(TWindowInfo);
  Info.cbSize := SizeOf(Info);
  if not GetWindowInfo(Wnd, @Info) then Exit;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    with Info do
    begin
      Windows.OffsetRect(rcClient, -rcWindow.Left, -rcWindow.Top);
      Windows.OffsetRect(rcWindow, -rcWindow.Left, -rcWindow.Top);
      ExcludeClipRect(DC, rcClient.Left, rcClient.Top, rcClient.Right, rcClient.Bottom);
      Windows.FillRect(DC, rcWindow, DarkBrush(COLOR_MENU));
      Windows.FrameRect(DC, rcWindow, DarkBrush(COLOR_BTNSHADOW));
      Result := True;
    end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

{ USER32 adds its own triangle after WM_DRAWITEM. Replace the arrow slot
  once that paint completes, only for rows actually drawn by LazDark. }
procedure FinishArrows(Wnd: HWND; DC: HDC; const Arrows: TArrowList);
var
  A: TArrow;
  R: TRect;
  Size: Integer;
begin
  if DC = 0 then Exit;
  Size := MulDiv(4, Win32Int.GetDpiForWindow(Wnd), 96);
  for A in Arrows do
  begin
    R := A.Bounds;
    Windows.FillRect(DC, R, DarkBrush(A.Fill));
    if A.Ink = COLOR_GRAYTEXT then DrawChevron(DC, R, adRight, DisabledText, Size)
    else DrawChevron(DC, R, adRight, Foreground, Size);
  end;
end;

function PopupProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
var
  DC: HDC;
  Arrows: TArrowList;
  Previous: PArrowList;
begin
  if Msg = WM_NCDESTROY then UninstallSubclass(Wnd, @LazDarkMenus.PopupProc, ID)
  else if (Msg = $01E1) or PopupUsesNative(Wnd) then
    Exit(NextSubclass(Wnd, Msg, W, L));
  if DarkActive and (Msg = WM_NCPAINT) then
  begin
    DC := GetWindowDC(Wnd);
    if DC <> 0 then
    try
      if DrawPopupFrame(Wnd, DC) then Exit(0);
    finally
      ReleaseDC(Wnd, DC);
    end;
  end;
  { Selection, scrolling and opening a submenu can all draw rows outside
    WM_PAINT. Collect only synchronous draw requests for this popup. }
  Previous := PendingArrows;
  Arrows := nil;
  PendingArrows := @Arrows;
  try
    Result := NextSubclass(Wnd, Msg, W, L);
  finally
    PendingArrows := Previous;
  end;
  if not DarkActive then Exit;
  if (Length(Arrows) > 0) and IsWindow(Wnd) then
  begin
    if (Msg = WM_PRINT) or (Msg = WM_PRINTCLIENT) then FinishArrows(Wnd, HDC(W), Arrows)
    else
    begin
      DC := GetDC(Wnd);
      try
        FinishArrows(Wnd, DC, Arrows);
      finally
        ReleaseDC(Wnd, DC);
      end;
    end;
  end;
  if (Msg = WM_PRINT) and (L and PRF_NONCLIENT <> 0) then
    DrawPopupFrame(Wnd, HDC(W));
end;

procedure StylePopup(Wnd: HWND);
const
  PopupID = 1;
begin
  if DarkActive and not PopupUsesNative(Wnd) then
  begin
    if InstallSubclass(Wnd, @PopupProc, PopupID, 0) then
      SetPopupBorder(Wnd, True, EdgeColor);
  end
  else if UninstallSubclass(Wnd, @PopupProc, PopupID) then
    SetPopupBorder(Wnd, False, 0);
end;

procedure FillMenuBar(Wnd: HWND; DC: HDC);
const
  OBJID_MENU = -3;
var
  Info: MENUBARINFO;
  Bounds, Item: TRect;
  I, Saved: Integer;
begin
  Info := Default(MENUBARINFO);
  Info.cbSize := SizeOf(Info);
  if not GetMenuBarInfo(Wnd, OBJID_MENU, 0, @Info) or not GetWindowRect(Wnd, Bounds) then Exit;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    Windows.OffsetRect(Info.rcBar, -Bounds.Left, -Bounds.Top);
    for I := 0 to GetMenuItemCount(Info._hmenu) - 1 do
      if GetMenuItemRect(Wnd, Info._hmenu, I, @Item) then
      begin
        Windows.OffsetRect(Item, -Bounds.Left, -Bounds.Top);
        ExcludeClipRect(DC, Item.Left, Item.Top, Item.Right, Item.Bottom);
      end;
    Windows.FillRect(DC, Info.rcBar, DarkBrush(COLOR_MENUBAR));
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure DrawItem(Item: TMenuItem; const Draw: DRAWITEMSTRUCT; Dpi: UINT);
var
  R, IconRect, ShortcutRect: TRect;
  Size: TPoint;
  Caption, Shortcut: UnicodeString;
  DC: HDC;
  Flags: UINT;
  Hot, Bar: Boolean;
  Pad, Gutter, Fill, N: Integer;
begin
  DC := Draw.hDC;
  R := Draw.rcItem;
  Bar := Item.IsInMenuBar;
  Hot := Draw.itemState and (ODS_SELECTED or ODS_HOTLIGHT) <> 0;
  if Bar and (Draw.itemState and ODS_SELECTED <> 0) and
    not (doMatchMenuBar in GetVisualOptions) then Fill := COLOR_WINDOW
  else if Hot and Item.Enabled then Fill := COLOR_MENUHILIGHT
  else if Bar then Fill := COLOR_MENUBAR
  else Fill := COLOR_MENU;
  Windows.FillRect(DC, R, DarkBrush(Fill));
  Pad := Win32Int.GetSystemMetricsForDpi(SM_CXEDGE, Dpi) * 2;
  Gutter := Win32Int.GetSystemMetricsForDpi(SM_CXMENUCHECK, Dpi) + 2 * Pad;
  if Item.IsLine then
  begin
    Inc(R.Left, Gutter);
    R.Top := (R.Top + R.Bottom) div 2;
    R.Bottom := R.Top + MulDiv(1, Dpi, 96);
    Windows.FillRect(DC, R, DarkBrush(COLOR_BTNSHADOW));
    Exit;
  end;

  SetBkMode(DC, TRANSPARENT);
  if Item.Enabled and (Draw.itemState and (ODS_DISABLED or ODS_GRAYED or ODS_INACTIVE) = 0) then
    SetTextColor(DC, Foreground)
  else SetTextColor(DC, DisabledText);
  Flags := DT_SINGLELINE or DT_VCENTER;
  if Draw.itemState and ODS_NOACCEL <> 0 then Flags := Flags or DT_HIDEPREFIX;
  if Item.GetIsRightToLeft then Flags := Flags or DT_RTLREADING;
  if Item.Checked and not Bar then
  begin
    IconRect := R;
    IconRect.Right := IconRect.Left + Gutter;
    InflateRect(IconRect, -Pad div 2, -Pad div 2);
    if Hot then Windows.FillRect(DC, IconRect, DarkBrush(COLOR_WINDOW))
    else Windows.FillRect(DC, IconRect, DarkBrush(COLOR_MENUHILIGHT));
    Windows.FrameRect(DC, IconRect, DarkBrush(COLOR_BTNSHADOW));
  end;
  IconRect := R;
  if Item.HasIcon then
  begin
    Size := Item.GetIconSize(DC, Dpi);
    if Bar or (Size.X + Pad > Gutter) then Gutter := Size.X + Pad;
    Inc(IconRect.Left, (Gutter - Size.X) div 2);
    Inc(IconRect.Top, (R.Height - Size.Y) div 2);
    { DrawMenuItemIcon passes these fields as dimensions to ImageList_DrawEx.
      Zero selects the image list's native resolution at the menu DPI. }
    IconRect.Right := 0;
    IconRect.Bottom := 0;
    DrawMenuItemIcon(Item, DC, IconRect, Hot);
  end
  else if Item.Checked then
  begin
    IconRect.Right := IconRect.Left + Gutter;
    if Item.RadioItem then Caption := #$25CF else Caption := #$2713;
    DrawTextW(DC, PWideChar(Caption), 1, IconRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
  end;
  if not Bar or Item.HasIcon then Inc(R.Left, Gutter);
  if Bar then Flags := Flags or DT_CENTER
  else
  begin
    if Item.Count > 0 then
      Dec(R.Right, Pad + Win32Int.GetSystemMetricsForDpi(SM_CXMENUCHECK, Dpi))
    else Dec(R.Right, Pad + Gutter div 2);
    if (Item.Count > 0) and Assigned(PendingArrows) then
    begin
      N := Length(PendingArrows^);
      SetLength(PendingArrows^, N + 1);
      PendingArrows^[N].Bounds := Draw.rcItem;
      PendingArrows^[N].Bounds.Left := R.Right;
      PendingArrows^[N].Fill := Fill;
      if Item.Enabled then PendingArrows^[N].Ink := COLOR_MENUTEXT
      else PendingArrows^[N].Ink := COLOR_GRAYTEXT;
    end;
    if Item.ShortCut <> 0 then
    begin
      Shortcut := UTF8ToUTF16(ShortCutToText(Item.ShortCut));
      if Item.ShortCutKey2 <> 0 then
        Shortcut := Shortcut + ', ' + UTF8ToUTF16(ShortCutToText(Item.ShortCutKey2));
      ShortcutRect := R;
      DrawTextW(DC, PWideChar(Shortcut), Length(Shortcut), ShortcutRect,
        DT_CALCRECT or DT_SINGLELINE or DT_NOPREFIX);
      DrawTextW(DC, PWideChar(Shortcut), Length(Shortcut), R,
        DT_RIGHT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
      Dec(R.Right, ShortcutRect.Width + Pad);
      Flags := Flags or DT_END_ELLIPSIS;
    end;
  end;
  Caption := UTF8ToUTF16(Item.Caption);
  if R.Right > R.Left then DrawTextW(DC, PWideChar(Caption), Length(Caption), R, Flags);
end;

function PaintMenuItem(Wnd: HWND; Menu: TMenu; L: LPARAM): Boolean;
var
  Draw: PDrawItemStruct;
  Item: TMenuItem;
  Font: TFont;
  Dpi, Saved: Integer;
  Monitor: TMonitor;
begin
  Result := False;
  Draw := PDrawItemStruct(L);
  if (Draw = nil) or (Draw^.CtlType <> ODT_MENU) or (Draw^.itemData = 0) then Exit;
  { Win32WSMenus owns measurement. Popup menus use the application window. }
  if ActivePopupMenu <> nil then
  begin
    Item := ActivePopupMenu.FindItem(Draw^.itemID, fkCommand);
    if (Item <> nil) and (PtrUInt(Item) = Draw^.itemData) then Menu := ActivePopupMenu;
  end;
  if (Menu = nil) or Assigned(Menu.OnDrawItem) then Exit;
  Item := Menu.FindItem(Draw^.itemID, fkCommand);
  if (Item = nil) or (PtrUInt(Item) <> Draw^.itemData) or
    Assigned(Item.OnDrawItem) then Exit;
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  if Menu is TPopupMenu then
  begin
    Monitor := Screen.MonitorFromPoint(TPopupMenu(Menu).PopupPoint);
    if Monitor <> nil then Dpi := Monitor.PixelsPerInch;
  end;
  Saved := SaveDC(Draw^.hDC);
  if Saved = 0 then Exit;
  Font := nil;
  try
    if Item.IsInMenuBar and (Draw^.itemAction and ODA_DRAWENTIRE <> 0)
      and (Item.MergedParent.MergedItems.VisibleCount > 0)
      and (Item.MergedParent.MergedItems.VisibleItems[0] = Item) then
      FillMenuBar(Wnd, Draw^.hDC);
    if Item.Default or (Dpi <> Screen.MenuFont.PixelsPerInch) then
    begin
      Font := TFont.Create;
      Font.Assign(Screen.MenuFont);
      Font.PixelsPerInch := Dpi;
      if Item.Default then Font.Style := Font.Style + [fsBold];
      SelectObject(Draw^.hDC, Font.Handle);
    end
    else SelectObject(Draw^.hDC, Screen.MenuFont.Handle);
    DrawItem(Item, Draw^, Dpi);
    Result := True;
  finally
    RestoreDC(Draw^.hDC, Saved);
    Font.Free;
  end;
end;

{$ENDIF}

end.
