{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkControls;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows, Classes, Controls;

type
  TAppearanceEvent = procedure;

var
  StyleDesigner: Boolean;
  LightDesignerGrid: Boolean = False;
  LightFormEditor: Boolean = False;
  InspectorGridClass: TClass;
  TealInspectorText: Boolean = True;
  UpdateVirtualTreeGlyphs: procedure(Control: TWinControl; Dark: Boolean);

threadvar
  PaintingDesignerControl: TCustomControl;
  PaintingInspector: TCustomControl;
  DesignerBackgroundBrush: HBRUSH;

function LightDesignControl(Control: TWinControl): Boolean;
function InspectorTextColor(Color, Background: COLORREF): COLORREF;

procedure ObserveApplication(Wnd: HWND; Changed: TAppearanceEvent);
procedure StopObserving;
procedure AttachControl(Wnd: HWND; Control: TWinControl);
procedure DetachControl(Wnd: HWND);
procedure RefreshWindows;

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Forms, StdCtrls, ComCtrls, Spin, Graphics, Win32Proc, CommCtrl, Buttons, Win32WSButtons,
  LazDarkNative, LazDarkTheme, LazDarkPaint, LazDarkMenus, LazDarkDialogs,
  LazDarkEdges, Grids, GraphUtil;

const
  ApplicationID = 1;
  ControlID = 2;
  ScrollTheme = 'LazDark.ScrollTheme';
  ApplyingAppearance = 'LazDark.ApplyingAppearance';
  PendingDesignerRefresh = 'LazDark.PendingDesignerRefresh';
  PendingScrollRefresh = 'LazDark.PendingScrollRefresh';

var
  AppWindow: HWND;
  AppearanceChanged: TAppearanceEvent;
  ControlRefreshMessage: UINT;
  RefreshingWindows: Boolean;

function ApplicationProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
begin
  if Msg = WM_NCDESTROY then StopObserving
  else if DarkActive and (Msg = WM_DRAWITEM) and (W = 0) and
    PaintMenuItem(Wnd, nil, L) then Exit(1);
  Result := NextSubclass(Wnd, Msg, W, L);
  if (Msg = WM_INITMENUPOPUP) or (Msg = WM_UNINITMENUPOPUP) then
    UpdatePopupBackground(Wnd, Msg, HMENU(W), L)
  else if Msg = WM_EXITMENULOOP then RestoreNativePopups;
  if Assigned(AppearanceChanged) and
    ((Msg = WM_SETTINGCHANGE) or (Msg = WM_THEMECHANGED) or
     (Msg = WM_SYSCOLORCHANGE)) then AppearanceChanged();
end;

procedure ObserveApplication(Wnd: HWND; Changed: TAppearanceEvent);
begin
  if (Wnd <> 0) and InstallSubclass(Wnd, @ApplicationProc, ApplicationID, 0) then
  begin
    AppWindow := Wnd;
    AppearanceChanged := Changed;
    WatchPopups(DarkActive);
  end;
end;

procedure StopObserving;
begin
  WatchPopups(False);
  RestoreNativePopups;
  if AppWindow <> 0 then UninstallSubclass(AppWindow, @ApplicationProc, ApplicationID);
  AppWindow := 0;
  AppearanceChanged := nil;
end;

type
  TGridAccess = class(TCustomGrid);
  TTreeAccess = class(TCustomTreeView);
  TListAccess = class(TCustomListView);

function ApplicationDrawsView(Control: TWinControl): Boolean;
begin
  if Control is TCustomTreeView then
    with TTreeAccess(Control) do
      Exit(Assigned(OnCustomDraw) or Assigned(OnCustomDrawItem) or
        Assigned(OnAdvancedCustomDraw) or Assigned(OnAdvancedCustomDrawItem));
  if Control is TCustomListView then
    with TListAccess(Control) do Exit(OwnerDraw or IsCustomDrawn(dtControl, cdPrePaint));
  Result := (Control is TCustomGrid) and not TGridAccess(Control).DefaultDrawing;
end;

{ LCL paints the tree, blank list area and grid rules itself. Remember
  exactly which defaults we replaced, including across handle recreation. }
procedure ViewDefaults(Wnd: HWND; Control: TWinControl; Enable: Boolean);
const
  PropertyName = 'LazDark.ViewDefaults';
  WindowBack = 1;
  DefaultBack = 2;
  Lines = 4;
  Expand = 8;
  GridLines = 16;
var
  Changed: THandle;
  Tree: TCustomTreeView;
  Grid: TGridAccess;
begin
  { The form designer must never stream temporary palette values to an LFM. }
  if csDesigning in Control.ComponentState then Exit;
  Tree := nil;
  Grid := nil;
  if Control is TCustomTreeView then Tree := TCustomTreeView(Control)
  else if Control is TCustomGrid then Grid := TGridAccess(Control)
  else if not (Control is TCustomListView) then Exit;

  if Enable then
  begin
    if (GetPropW(Wnd, PropertyName) <> 0) or ApplicationDrawsView(Control) then Exit;
    Changed := 0;
    if Grid <> nil then
    begin
      if Grid.GridLineColor = clSilver then Changed := GridLines;
    end
    else
    begin
      if Control.IsParentColor then Exit;
      if Control.Color = clWindow then Changed := WindowBack
      else if Control.Color = clDefault then Changed := DefaultBack;
      if Tree <> nil then
      begin
        if Tree.TreeLineColor = clWindowFrame then Changed := Changed or Lines;
        if Tree.ExpandSignColor = clWindowFrame then Changed := Changed or Expand;
      end;
    end;
    if (Changed = 0) or not SetPropW(Wnd, PropertyName, Changed) then Exit;
    if Changed and GridLines <> 0 then Grid.GridLineColor := clBtnShadow;
    if Changed and Lines <> 0 then Tree.TreeLineColor := clGrayText;
    if Changed and Expand <> 0 then Tree.ExpandSignColor := clGrayText;
    if Changed and (WindowBack or DefaultBack) <> 0 then Control.Color := ViewBackground;
  end
  else
  begin
    Changed := RemovePropW(Wnd, PropertyName);
    if (Changed = 0) or (csDestroying in Control.ComponentState) then Exit;
    if (Changed and GridLines <> 0) and (Grid.GridLineColor = clBtnShadow) then
      Grid.GridLineColor := clSilver;
    if (Changed and Lines <> 0) and (Tree.TreeLineColor = clGrayText) then
      Tree.TreeLineColor := clWindowFrame;
    if (Changed and Expand <> 0) and (Tree.ExpandSignColor = clGrayText) then
      Tree.ExpandSignColor := clWindowFrame;
    if Control.Color = ViewBackground then
    begin
      if Changed and WindowBack <> 0 then Control.Color := clWindow
      else if Changed and DefaultBack <> 0 then Control.Color := clDefault;
    end;
  end;
end;

function IsFormEditorPage(Control: TWinControl): Boolean;
begin
  Result := (Control is TTabSheet) and (Control.Parent <> nil) and
    Control.Parent.ClassNameIs('TSourcePageControl') and
    (TTabSheet(Control).PageIndex = 1);
end;

function LightDesignControl(Control: TWinControl): Boolean;
begin
  Result := False;
  if not (StyleDesigner and LightFormEditor and DarkActive) then Exit;
  while Control <> nil do
  begin
    if (csDesigning in Control.ComponentState) or IsFormEditorPage(Control) then Exit(True);
    Control := Control.Parent;
  end;
end;

function IsDesignerSurface(Control: TWinControl): Boolean;
begin
  Result := (Control is TCustomForm) or IsFormEditorPage(Control) or
    Control.ClassNameIs('TResizer') or Control.ClassNameIs('TResizeControl') or
    Control.ClassNameIs('TResizeFormContainer') or
    ((Control.ClassType = TWinControl) and (Control.Parent <> nil) and
     Control.Parent.ClassNameIs('TResizeControl'));
end;

procedure ListColors(Wnd: HWND; Control: TWinControl);
var
  Back, Text: TColor;
begin
  Back := Control.Color;
  if Back = clDefault then Back := Control.GetDefaultColor(dctBrush);
  Text := Control.Font.Color;
  if Text = clDefault then Text := Control.GetDefaultColor(dctFont);
  if DarkActive and not LightDesignerContext and (Control.Font.Color = clDefault) and not ApplicationDrawsView(Control) then
    Text := ViewText;
  SendMessage(Wnd, LVM_SETBKCOLOR, 0, ColorToRGB(Back));
  SendMessage(Wnd, LVM_SETTEXTBKCOLOR, 0, ColorToRGB(Back));
  SendMessage(Wnd, LVM_SETTEXTCOLOR, 0, ColorToRGB(Text));
end;

function IsIndicator(Control: TWinControl): Boolean;
begin
  Result := ((Control is TCustomCheckBox) and not (Control is TToggleBox)) or
    (Control is TCustomGroupBox);
end;

function RefreshProperty(Designer: Boolean): PWideChar;
begin
  if Designer then Result := PendingDesignerRefresh
  else Result := PendingScrollRefresh;
end;

procedure QueueControlRefresh(Wnd: HWND; Designer: Boolean = False);
var
  Prop: PWideChar;
begin
  if Designer then
  begin
    if GetPropW(Wnd, ApplyingAppearance) <> 0 then Exit;
  end
  else if wsScrollBar in NativeStyles then Exit;
  if ControlRefreshMessage = 0 then
    ControlRefreshMessage := RegisterWindowMessageW('LazDark.RefreshControl');
  if ControlRefreshMessage = 0 then Exit;
  Prop := RefreshProperty(Designer);
  if (GetPropW(Wnd, Prop) <> 0) or not SetPropW(Wnd, Prop, 1) then Exit;
  if not PostMessage(Wnd, ControlRefreshMessage, NativePolicyRevision, Ord(Designer)) then
    RemovePropW(Wnd, Prop);
end;

{ SynEdit and the Object Inspector may add scrollbars after handle creation.
  Record ownership before SetWindowTheme sends WM_THEMECHANGED, which
  can trigger another nonclient paint. }
procedure StyleCustomScrollBars(Wnd: HWND; Refresh: Boolean = False);
begin
  if GetPropW(Wnd, ScrollTheme) = 0 then
  begin
    if not SetPropW(Wnd, ScrollTheme, 1) then Exit;
    StyleWindow(Wnd, wsExplorer, True);
    QueueControlRefresh(Wnd);
  end
  else if Refresh then StyleWindow(Wnd, wsExplorer, True);
end;

procedure RefreshNativeDesignerChildren(Wnd: HWND; Light: Boolean);
var
  Child, Next: HWND;
begin
  Child := GetWindow(Wnd, GW_CHILD);
  while Child <> 0 do
  begin
    Next := GetWindow(Child, GW_HWNDNEXT);
    if FindControl(Child) = nil then
    begin
      if IsLightDesignerWindow(Child) <> Light then
        ResetWindowAppearance(Child, DarkActive and not Light);
      RefreshNativeDesignerChildren(Child, Light);
    end;
    Child := Next;
  end;
end;

procedure ApplyControl(Wnd: HWND; Control: TWinControl; RefreshScroll: Boolean = False);
var
  Combo: TComboBoxInfo;
  Info: PWin32WindowInfo;
  Child: HWND;
  Dark, PreviousContext, WasLight: Boolean;
begin
  if (csDestroying in Control.ComponentState) or
    (GetPropW(Wnd, ApplyingAppearance) <> 0) or
    not SetPropW(Wnd, ApplyingAppearance, 1) then Exit;
  WasLight := IsLightDesignerWindow(Wnd);
  PreviousContext := LightDesignerContext;
  LightDesignerContext := LightDesignControl(Control);
  Dark := DarkActive and not LightDesignerContext;
  MarkLightDesignerWindow(Wnd, LightDesignerContext);
  try
    ViewDefaults(Wnd, Control, Dark);
    if not IsWindow(Wnd) or (FindControl(Wnd) <> Control) then Exit;
    if Control is TCustomForm then
    begin
      if LightDesignerContext then StyleWindow(Wnd, wsExplorer, False);
      SetCaptionDark(Wnd, Dark);
      if GetMenu(Wnd) <> 0 then DrawMenuBar(Wnd);
    end
    else if Control is TCustomComboBox then
    begin
      StyleWindow(Wnd, wsCombo, Dark);
      Combo := Default(TComboBoxInfo);
      Combo.cbSize := SizeOf(Combo);
      if GetComboBoxInfo(Wnd, @Combo) then
      begin
        StyleListBox(Combo.hwndList, Dark);
        if Combo.hwndItem <> Wnd then StyleWindow(Combo.hwndItem, wsEdit, Dark);
      end;
    end
    else if (Control is TCustomMemo) and not (wsEdit in NativeStyles) then
      StyleWindow(Wnd, wsExplorer, Dark)
    else if Control is TCustomEdit then
    begin
      StyleWindow(Wnd, wsEdit, Dark);
      if Control is TCustomFloatSpinEdit then
      begin
        Info := GetWin32WindowInfo(Wnd);
        if Info <> nil then StyleUpDown(Info^.UpDown, Dark);
      end;
    end
    else if Control is TCustomListBox then StyleListBox(Wnd, Dark)
    else if Control is TCustomTreeView then StyleWindow(Wnd, wsTreeView, Dark)
    else if Control is TCustomListView then
    begin
      StyleWindow(Wnd, wsListView, Dark);
      ListColors(Wnd, Control);
      StyleWindow(SendMessage(Wnd, LVM_GETHEADER, 0, 0), wsHeader, Dark);
      StyleWindow(SendMessage(Wnd, LVM_GETTOOLTIPS, 0, 0), wsTooltip, Dark);
    end
    else if (Control is TCustomTabControl) and
      (LightDesignerContext or not (Control is TTabControl)) then
    begin
      StyleWindow(Wnd, wsTab, Dark);
      StyleWindow(SendMessage(Wnd, TCM_GETTOOLTIPS, 0, 0), wsTooltip, Dark);
      Child := FindWindowExW(Wnd, 0, 'msctls_updown32', nil);
      StyleUpDown(Child, Dark);
    end
    else if Control is TCustomProgressBar then StyleWindow(Wnd, wsProgress, Dark)
    else if IsIndicator(Control) then
    begin
      StyleIndicator(Wnd, Dark);
      StyleWindow(Wnd, wsIndicator, Dark);
    end
    else if Control is TButtonControl then
    begin
      StyleWindow(Wnd, wsButton, Dark);
      { Win32 caches the BitBtn caption together with the glyph for each
        button state. Repainting alone reuses the previous palette. }
      if (Control is TCustomBitBtn) and Control.HandleAllocated and
        (Control.Handle = Wnd) and (TCustomBitBtn(Control).Caption <> '') then
        DrawBitBtnImage(TCustomBitBtn(Control), TCustomBitBtn(Control).Caption);
    end
    else if Control is TStatusBar then StyleWindow(Wnd, wsStatus, Dark)
    else if Control is TCustomScrollBar then StyleWindow(Wnd, wsScrollBar, Dark)
    else if Control is TToolBar then StyleWindow(Wnd, wsToolBar, Dark)
    else if (Control is TScrollingWinControl)
      or (Control is TCustomTrackBar) or (Control is TCustomGrid) then
      StyleWindow(Wnd, wsExplorer, Dark)
    else if Control is TCustomControl then
    begin
      if not Dark then
      begin
        if RemovePropW(Wnd, ScrollTheme) <> 0 then StyleWindow(Wnd, wsExplorer, False)
        else if LightDesignerContext or WasLight then ResetWindowAppearance(Wnd, False);
      end
      else if (GetWindowLong(Wnd, GWL_STYLE) and (WS_HSCROLL or WS_VSCROLL) <> 0) or
        (RefreshScroll and (GetPropW(Wnd, ScrollTheme) <> 0)) then
        StyleCustomScrollBars(Wnd, RefreshScroll)
      else if WasLight then ResetWindowAppearance(Wnd, True);
    end
    else if LightDesignerContext or WasLight then ResetWindowAppearance(Wnd, Dark);
    if IsWindow(Wnd) and (LightDesignerContext or WasLight) then
      RefreshNativeDesignerChildren(Wnd, LightDesignerContext);
  finally
    LightDesignerContext := PreviousContext;
    RemovePropW(Wnd, ApplyingAppearance);
  end;
end;

{ ComboLBox has no LCL control of its own. Supply the owning combo's colors
  for the ordinary rows and leave the selection to Windows. }
function ComboListBrush(Combo: TWinControl; DC: HDC): LRESULT;
var
  Back, Ink: COLORREF;
begin
  if (Combo.Color = clDefault) or (Combo.Color = clWindow) then
  begin
    Back := Surface;
    Result := LRESULT(DarkBrush(COLOR_BTNFACE));
  end
  else
  begin
    Back := Combo.GetRGBColorResolvingParent;
    Result := LRESULT(Combo.Brush.Reference.Handle);
  end;
  if not Combo.IsEnabled then Ink := DisabledText
  else if Combo.Font.Color <> clDefault then Ink := ColorToRGB(Combo.Font.Color)
  else if ColorToGray(Back) < 128 then Ink := Foreground
  else Ink := Surface;
  SetTextColor(DC, Ink);
  SetBkColor(DC, Back);
end;

procedure FixListText(Header: PNMHdr; DrawResult: LRESULT);
var
  View: TWinControl;
  Draw: PNMLVCustomDraw;
begin
  if (Header = nil) or (LongInt(Header^.code) <> NM_CUSTOMDRAW) or
    (DrawResult and CDRF_SKIPDEFAULT <> 0) then Exit;
  View := FindControl(Header^.hwndFrom);
  if not (View is TCustomListView) then Exit;
  Draw := PNMLVCustomDraw(Header);
  { LCL converts clDefault to black after the item callback, even when
    the handler only draws an icon, as in the IDE component palette. }
  if (Draw^.nmcd.dwDrawStage and not DWORD(CDDS_SUBITEM) <> CDDS_ITEMPREPAINT) or
    (Draw^.clrText <> 0) or (View.Font.Color <> clDefault) or
    (TListAccess(View).Canvas.Font.Color <> clDefault) or TListAccess(View).OwnerDraw or
    (Draw^.clrTextBk = CLR_NONE) or (ColorToGray(Draw^.clrTextBk) >= 128) then Exit;
  if View.IsEnabled then Draw^.clrText := ViewText else Draw^.clrText := DisabledText;
end;

function InspectorTextColor(Color, Background: COLORREF): COLORREF;
begin
  Result := Color;
  if DarkActive and TealInspectorText and (Color = clMaroon) and
    (ColorToGray(Background) < 128) then Result := $C4CB80;
end;

function IsInspectorGrid(Control: TWinControl): Boolean;
var
  GridClass: TClass;
begin
  if not (Control is TCustomControl) then Exit(False);
  if InspectorGridClass <> nil then Exit(Control is InspectorGridClass);
  GridClass := Control.ClassType;
  while GridClass <> nil do
  begin
    if GridClass.ClassNameIs('TOICustomPropertyGrid') then Exit(True);
    GridClass := GridClass.ClassParent;
  end;
  Result := False;
end;

function DesignerPaintTarget(Control: TWinControl): Boolean;
begin
  if Control is TToolBar then Exit(csDesigning in Control.ComponentState);
  Result := Control.ClassNameIs('TShadowItem') and (Control is TCustomControl) and
    Assigned(Control.Parent) and Control.Parent.ClassNameIs('TShadowBox');
end;

function DispatchControl(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT;
var
  Child: TWinControl;
  PreviousControl: TCustomControl;
  Standalone, Border, Scrolling, Edit, CustomView, Dark: Boolean;
  Track: Windows.TTrackMouseEvent;
  Prop: PWideChar;
begin
  Dark := DarkActive and not LightDesignerContext;
  if (ControlRefreshMessage <> 0) and (Msg = ControlRefreshMessage) then
  begin
    Prop := RefreshProperty(L <> 0);
    if GetPropW(Wnd, Prop) = 0 then Exit(0);
    try
      if (W = NativePolicyRevision) and
        (((L <> 0) and LightDesignerContext) or
         ((L = 0) and Dark and not (wsScrollBar in NativeStyles) and
          (GetWindowLong(Wnd, GWL_STYLE) and (WS_HSCROLL or WS_VSCROLL) <> 0))) then
      begin
        ApplyControl(Wnd, TWinControl(Data), True);
        if IsWindow(Wnd) then
          RedrawWindow(Wnd, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_NOCHILDREN);
      end;
    finally
      RemovePropW(Wnd, Prop);
    end;
    Exit(0);
  end;
  Scrolling := False;
  Standalone := False;
  if Assigned(UpdateVirtualTreeGlyphs) and ((Msg = WM_PAINT) or (Msg = WM_PRINT) or (Msg = WM_PRINTCLIENT)) then
    UpdateVirtualTreeGlyphs(TWinControl(Data), Dark);
  if LightDesignerContext and (Msg = WM_PARENTNOTIFY) and (LoWord(W) = WM_CREATE) then
    QueueControlRefresh(Wnd, True);
  if DarkActive and (Msg = WM_PARENTNOTIFY) and (LoWord(W) = WM_CREATE) and
    (TWinControl(Data) is TCustomTabControl) and
    (FindWindowExW(Wnd, 0, 'msctls_updown32', nil) = HWND(L)) then
    StyleUpDown(HWND(L), Dark);
  if Msg = WM_NCDESTROY then DetachControl(Wnd)
  else if Dark then
  begin
    { WindowFromDC cannot identify a control painting into a buffered canvas. }
    if StyleDesigner and ((Msg = WM_PAINT) or (Msg = WM_PRINTCLIENT)) and
      DesignerPaintTarget(TWinControl(Data)) then
    begin
      PreviousControl := PaintingDesignerControl;
      PaintingDesignerControl := TCustomControl(Data);
      try
        Result := NextSubclass(Wnd, Msg, W, L);
      finally
        PaintingDesignerControl := PreviousControl;
      end;
      Exit;
    end;
    if (Msg = WM_CTLCOLORLISTBOX) and (TWinControl(Data) is TCustomComboBox) and
      (GetWindowLong(Wnd, GWL_STYLE) and (CBS_OWNERDRAWFIXED or CBS_OWNERDRAWVARIABLE) = 0) then
      Exit(ComboListBrush(TWinControl(Data), HDC(W)));
    if HandleDarkMessage(Wnd, TWinControl(Data), Msg, W, L, Result) then Exit;
    Standalone := TWinControl(Data) is TCustomScrollBar;
    if Standalone and HandleScrollBarPaint(Wnd, Msg, W) then
    begin
      if Msg = WM_ERASEBKGND then Exit(1);
      Exit(0);
    end;
    if EdgeMessage(Wnd, Msg) or
      ((TWinControl(Data) is TCustomListBox) and
       not ScrollBarsOwnedByTheme(Wnd) and
       ((Msg = LB_SETTOPINDEX) or (Msg = WM_KEYDOWN) or (Msg = WM_CANCELMODE))) then
    begin
      Child := TWinControl(Data);
      Edit := Child is TCustomEdit;
      Border := (Child is TCustomListBox) or (Child is TCustomTreeView) or
        (Child is TCustomListView) or (Child is TCustomGrid) or (Child is TScrollBox) or
        (Edit and not (wsEdit in NativeStyles));
      CustomView := not Border and (Child is TCustomControl) and
        (GetWindowLong(Wnd, GWL_STYLE) and (WS_HSCROLL or WS_VSCROLL) <> 0);
      if CustomView and (Msg = WM_NCPAINT) and not (Child is TCustomTabControl) and
        not (Child is TToolBar) then StyleCustomScrollBars(Wnd);
      Border := Border or CustomView;
      Scrolling := Border or (Child is TCustomMemo);
      if Scrolling and not ScrollBarsOwnedByTheme(Wnd) and
        (Msg = WM_NCMOUSEMOVE) and ((W = HTVSCROLL) or (W = HTHSCROLL)) then
      begin
        Track := Default(Windows.TTrackMouseEvent);
        Track.cbSize := SizeOf(Track);
        Track.dwFlags := TME_NONCLIENT or TME_LEAVE;
        Track.hwndTrack := Wnd;
        Windows.TrackMouseEvent(Track);
      end;
    end;
  end;
  if Dark and TealInspectorText and
    ((Msg = WM_PAINT) or (Msg = WM_PRINT) or (Msg = WM_PRINTCLIENT)) and
    IsInspectorGrid(TWinControl(Data)) then
  begin
    PreviousControl := PaintingInspector;
    PaintingInspector := TCustomControl(Data);
    try
      Result := NextSubclass(Wnd, Msg, W, L);
    finally
      PaintingInspector := PreviousControl;
    end;
  end
  else Result := NextSubclass(Wnd, Msg, W, L);
  if ((Msg = WM_INITMENUPOPUP) and not LightDesignerContext) or (Msg = WM_UNINITMENUPOPUP) then
    UpdatePopupBackground(Wnd, Msg, HMENU(W), L)
  else if Msg = WM_EXITMENULOOP then RestoreNativePopups;
  if not DarkActive or LightDesignerContext or (Msg = WM_NCDESTROY) or
    not IsWindow(Wnd) or (FindControl(Wnd) <> TWinControl(Data)) then Exit;
  if Msg = WM_NOTIFY then FixListText(PNMHdr(L), Result);
  if TealInspectorText and ((Msg = WM_CTLCOLOREDIT) or (Msg = WM_CTLCOLORSTATIC)) and
    IsInspectorGrid(TWinControl(Data)) and (GetTextColor(HDC(W)) = clMaroon) then
    Windows.SetTextColor(HDC(W), InspectorTextColor(clMaroon, GetBkColor(HDC(W))));
  if IsWindow(Wnd) then
  begin
    if Standalone then RefreshScrollBar(Wnd, Msg, W, L)
    else if Scrolling then PaintEdges(Wnd, Msg, W, L, False, Border, Edit);
  end;
  if ((Msg = WM_NCPAINT) or (Msg = WM_NCACTIVATE) or (Msg = WM_PRINT)) and
    (GetMenu(Wnd) <> 0) then PaintMenuDivider(Wnd, Msg, W, L);
  if ((Msg = WM_CTLCOLORBTN) or (Msg = WM_CTLCOLORSTATIC))
    and not (wsIndicator in NativeStyles) then
  begin
    Child := FindControl(HWND(L));
    if IsIndicator(Child) then
    begin
      if Child is TCustomGroupBox then
      begin
        SetBkColor(HDC(W), Child.GetRGBColorResolvingParent);
        SetBkMode(HDC(W), OPAQUE);
      end;
      if Child.Font.Color = clDefault then SetTextColor(HDC(W), Foreground)
      else SetTextColor(HDC(W), ColorToRGB(Child.Font.Color));
    end;
  end;
end;

function LightListColor(Control: TWinControl; Msg: UINT; Value: LPARAM): LPARAM;
var
  Color: TColor;
  Index: Integer;
  RGB: DWORD;
begin
  Result := Value;
  case Msg of
    LVM_SETBKCOLOR, LVM_SETTEXTBKCOLOR:
      begin
        Color := Control.Color;
        if Color = clDefault then Color := Control.GetDefaultColor(dctBrush);
      end;
    LVM_SETTEXTCOLOR:
      begin
        Color := Control.Font.Color;
        if Color = clDefault then Color := Control.GetDefaultColor(dctFont);
      end;
    else Exit;
  end;
  Index := SysColorToSysColorIndex(Color);
  if (Index >= 0) and DarkColor(Index, RGB) and (COLORREF(Value) = RGB) then
    Result := ColorToRGB(Color);
end;

function ControlProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
var
  PreviousContext, ColorMessage: Boolean;
  Control: TWinControl;
  PreviousBrush: HBRUSH;
  PreviousProgress, PreviousPaintWindow: HWND;
  Bounds: TRect;
begin
  Control := TWinControl(Data);
  PreviousContext := LightDesignerContext;
  PreviousBrush := DesignerBackgroundBrush;
  PreviousProgress := PaintingProgressWindow;
  PreviousPaintWindow := PaintingControlWindow;
  if (Msg = WM_PAINT) or (Msg = WM_PRINT) or (Msg = WM_PRINTCLIENT) or
    (Msg = WM_NCPAINT) or (Msg = WM_DRAWITEM) or (Msg = WM_NOTIFY) then
    PaintingControlWindow := Wnd;
  LightDesignerContext := LightDesignControl(Control);
  DesignerBackgroundBrush := 0;
  PaintingProgressWindow := 0;
  if DarkActive and not LightDesignerContext and (Control is TCustomProgressBar) then
    PaintingProgressWindow := Wnd;
  try
    if PreviousContext and (Msg = WM_PRINTCLIENT) and (W <> 0) and
      (L = PRF_CLIENT) and Control.ClassNameIs('TSourcePageControl') and
      GetClientRect(Wnd, Bounds) then
    begin
      Windows.FillRect(HDC(W), Bounds, GetStockObject(WHITE_BRUSH));
      Exit(0);
    end;
    if DarkActive and ((Msg = WM_PAINT) or (Msg = WM_PRINTCLIENT) or
      (Msg = WM_NCPAINT) or (Msg = WM_SHOWWINDOW)) and
      (GetPropW(Wnd, ApplyingAppearance) = 0) and
      (LightDesignerContext <> IsLightDesignerWindow(Wnd)) then
    begin
      ApplyControl(Wnd, Control, True);
      if not IsWindow(Wnd) or (FindControl(Wnd) <> Control) then Exit(0);
      if LightDesignerContext then QueueControlRefresh(Wnd, True);
    end;
    ColorMessage := (Msg >= WM_CTLCOLORMSGBOX) and (Msg <= WM_CTLCOLORSTATIC);
    if DarkActive and LightFormEditor and ColorMessage and
      (IsLightDesignerWindow(HWND(L)) or LightDesignControl(FindControl(HWND(L)))) then
      LightDesignerContext := True;
    if LightDesignerContext and (Control is TCustomListView) then
      L := LightListColor(Control, Msg, L);
    if LightDesignerContext and (Msg = WM_ERASEBKGND) and IsDesignerSurface(Control) then
      case Control.Color of
        clDefault, clBtnFace, clForm:
          if (Control.Brush.Style = bsSolid) and (Control.Brush.Bitmap = nil) then
            DesignerBackgroundBrush := Control.Brush.Reference.Handle;
      end;
    Result := DispatchControl(Wnd, Msg, W, L, ID, Data);
    { Dispatch may destroy or recreate the control. }
    if (Msg = WM_NCDESTROY) or not IsWindow(Wnd) or
      (FindControl(Wnd) <> Control) then Exit;
    if Control is TListBox then
      UpdateListBoxSelection(Wnd, Control, Msg, W, L);
    if not IsWindow(Wnd) or (FindControl(Wnd) <> Control) then Exit;
    if DarkActive and not LightDesignerContext and (Msg = WM_STYLECHANGED) and
      (PtrInt(W) = GWL_STYLE) and (L <> 0) and IsWindow(Wnd) and
      (Control is TCustomProgressBar) and
      ((PStyleStruct(L)^.styleOld xor PStyleStruct(L)^.styleNew) and PBS_MARQUEE <> 0) then
      ApplyControl(Wnd, Control);
    if not IsWindow(Wnd) or (FindControl(Wnd) <> Control) then Exit;
    if LightDesignerContext and not PreviousContext and (Control is TCustomBitBtn) and
      ((Msg = BCM_SETIMAGELIST) or (Msg = BM_SETIMAGE)) and
      not (csDestroying in Control.ComponentState) then QueueControlRefresh(Wnd, True);
    if DarkActive and ColorMessage then
      if LightDesignerContext then Result := LRESULT(LightSystemBrush(HBRUSH(Result)))
      else if StyleDesigner then Result := LRESULT(DarkSystemBrush(HBRUSH(Result)));
  finally
    PaintingProgressWindow := PreviousProgress;
    PaintingControlWindow := PreviousPaintWindow;
    DesignerBackgroundBrush := PreviousBrush;
    LightDesignerContext := PreviousContext;
  end;
end;

procedure AttachControl(Wnd: HWND; Control: TWinControl);
begin
  if (GetWindowThreadProcessId(Wnd, nil) = MainThreadID) and
    InstallSubclass(Wnd, @ControlProc, ControlID, PtrUInt(Control)) and
    DarkActive then
  begin
    ApplyControl(Wnd, Control);
    if not IsWindow(Wnd) or (FindControl(Wnd) <> Control) then Exit;
    if LightDesignControl(Control) then QueueControlRefresh(Wnd, True)
    else if (GetPropW(Wnd, ScrollTheme) = 0) and not (Control is TCustomForm) and
      (GetWindowLong(Wnd, GWL_STYLE) and (WS_HSCROLL or WS_VSCROLL) <> 0) then
      QueueControlRefresh(Wnd);
  end;
end;

procedure DetachControl(Wnd: HWND);
var
  Data: PtrUInt;
begin
  if Assigned(UninstallSubclass) then
  begin
    Data := 0;
    if Assigned(QuerySubclass) then
      if not QuerySubclass(Wnd, @ControlProc, ControlID, Data) then Data := 0;
    UninstallSubclass(Wnd, @ControlProc, ControlID);
    RemovePropW(Wnd, ScrollTheme);
    RemovePropW(Wnd, ApplyingAppearance);
    RemovePropW(Wnd, PendingDesignerRefresh);
    RemovePropW(Wnd, PendingScrollRefresh);
    SetScrollBarFallback(Wnd, False);
    MarkLightDesignerWindow(Wnd, False);
    StyleIndicator(Wnd, False);
    { Restore LCL properties last: setters may recreate the window. }
    if (Data <> 0) and (FindControl(Wnd) = TWinControl(Data)) then
      ViewDefaults(Wnd, TWinControl(Data), False)
    else RemovePropW(Wnd, 'LazDark.ViewDefaults');
  end;
end;

function RefreshControl(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  Data: PtrUInt;
begin
  if (GetWindowThreadProcessId(Wnd, nil) = MainThreadID) and
    QuerySubclass(Wnd, @ControlProc, ControlID, Data) then
  begin
    ApplyControl(Wnd, TWinControl(Data), True);
    if IsWindow(Wnd) and (FindControl(Wnd) = TWinControl(Data)) and
      Assigned(UpdateVirtualTreeGlyphs) then
      UpdateVirtualTreeGlyphs(TWinControl(Data), DarkActive and not LightDesignControl(TWinControl(Data)));
  end;
  Result := True;
end;

function RefreshRoot(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  Data: PtrUInt;
begin
  if QuerySubclass(Wnd, @ControlProc, ControlID, Data) then
  begin
    ApplyControl(Wnd, TWinControl(Data), True);
    if not IsWindow(Wnd) or (FindControl(Wnd) <> TWinControl(Data)) then Exit(True);
    EnumChildWindows(Wnd, @RefreshControl, 0);
    if IsWindow(Wnd) and (FindControl(Wnd) = TWinControl(Data)) then
      RedrawWindow(Wnd, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_ERASE or RDW_ALLCHILDREN);
  end
  else RefreshPopup(Wnd, True);
  Result := True;
end;

procedure RefreshWindows;
begin
  if RefreshingWindows then Exit;
  RefreshingWindows := True;
  try
    if AppWindow <> 0 then WatchPopups(DarkActive);
    EnumThreadWindows(MainThreadID, @RefreshRoot, 0);
  finally
    RefreshingWindows := False;
  end;
end;

{$ENDIF}

end.
