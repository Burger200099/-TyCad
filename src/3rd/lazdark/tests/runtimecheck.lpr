{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
program RuntimeCheck;

{$mode objfpc}{$H+}

uses
  LazDark, LCLType, LCLIntf, Themes, Windows, CommCtrl, SysUtils, Forms, Controls, Graphics, StdCtrls,
  Dialogs, ComCtrls, ToolWin, Buttons, Win32Int, MainForm, DetailForm, LazDarkNative, LazDarkControls,
  LazDarkTheme, UxTheme, TmSchema, Types;

{$R *.res}

function GetGuiResources(Process: THandle; Flags: DWORD): DWORD; stdcall;
  external 'user32' name 'GetGuiResources';

procedure Check(Condition: Boolean; const Reason: string);
begin
  if not Condition then raise Exception.Create(Reason);
end;

procedure CheckMode(Mode: TDarkMode);
var
  Brush: TBrush;
  Info: Windows.TLogBrush;
begin
  LazDark.SetMode(Mode);
  Check(LazDark.GetMode = Mode, 'Requested mode changed');
  Check(LazDark.IsDark = (Mode = dmDark), 'Unexpected active theme');
  Check((ColorToRGB(clWindow) = Windows.GetSysColor(COLOR_WINDOW)) = (Mode = dmLight),
    'Stale LCL window color');
  Brush := TBrush.Create;
  try
    Brush.Color := clWindow;
    Check(Windows.GetObject(Brush.Reference.Handle, SizeOf(Info), @Info) <> 0,
      'Missing LCL window brush');
    Check(Info.lbColor = ColorToRGB(clWindow), 'Stale cached window brush');
  finally
    Brush.Free;
  end;
end;

type
  TTestToolButton = class(TToolButton);
  TDesignToolbar = class(TToolBar)
  public
    procedure EnableDesign;
  end;

  TDesignHost = class(TCustomControl)
  public
    procedure EnableDesign;
  end;

procedure TDesignToolbar.EnableDesign;
begin
  SetDesigning(True);
end;

procedure TDesignHost.EnableDesign;
begin
  SetDesigning(True);
end;

procedure CheckDesignerRefresh;
var
  Host: TDesignHost;
  Button: TBitBtn;
  Wnd, Child: HWND;
  Refresh: UINT;
  I: Integer;
  Msg: Windows.TMsg;
  OldDesigner, OldLight: Boolean;

  procedure DrainRefreshes;
  var
    Count: Integer;
  begin
    Count := 0;
    while Windows.PeekMessage(Msg, Wnd, Refresh, Refresh, PM_REMOVE) do
    begin
      Inc(Count);
      Check(Count <= 2, 'Designer refresh did not coalesce');
      Windows.DispatchMessage(Msg);
    end;
  end;

begin
  OldDesigner := StyleDesigner;
  OldLight := LightFormEditor;
  Host := TDesignHost.Create(nil);
  try
    StyleDesigner := True;
    LightFormEditor := True;
    Host.EnableDesign;
    Host.Parent := MainWindow;
    Wnd := Host.Handle;
    Button := TBitBtn.Create(Host);
    Button.Parent := Host;
    Button.Caption := 'Test';
    Button.HandleNeeded;
    Refresh := RegisterWindowMessageW('LazDark.RefreshControl');
    Check(Refresh <> 0, 'Cannot register refresh message');
    DrainRefreshes;
    for I := 1 to 8 do
    begin
      Child := CreateWindowExW(0, 'STATIC', nil, WS_CHILD, 0, 0, 10, 10,
        Wnd, 0, HInstance, nil);
      Check(Child <> 0, 'Cannot create native designer child');
    end;
    DrainRefreshes;
    Check(IsLightDesignerWindow(Child), 'Native designer child was not refreshed');
    for I := 1 to 3 do
    begin
      LightFormEditor := False;
      RefreshWindows;
      Check(not IsLightDesignerWindow(Button.Handle), 'Designer button stayed light');
      LightFormEditor := True;
      RefreshWindows;
      DrainRefreshes;
      Check(IsLightDesignerWindow(Button.Handle), 'Designer button stayed dark');
    end;
    Check(not IsLightDesignerWindow(MainWindow.Handle), 'IDE host became light');
  finally
    Host.Free;
    StyleDesigner := OldDesigner;
    LightFormEditor := OldLight;
  end;
end;

procedure CheckSystemPens;
var
  Bar: TCoolBar;
  Tools: TToolBar;
  Image: TBitmap;
  Held: TPen;
  Old, Returned: HGDIOBJ;

  procedure CheckPixels;
  var
    DC: HDC;
    Old: HGDIOBJ;
    X: Integer;
  begin
    Bar.PaintTo(Image.Canvas, 0, 0);
    DC := Image.Canvas.Handle;
    X := Bar.Bands[0].Left + TCoolBand.cGrabIndent;
    Check(GetPixel(DC, X, 10) = COLORREF(ColorToRGB(clBtnHighlight)), 'Stale CoolBar highlight');
    Check(GetPixel(DC, X + 1, 10) = COLORREF(ColorToRGB(clBtnShadow)), 'Stale CoolBar shadow');
    Old := LCLIntf.SelectObject(DC, Held.Reference.Handle);
    try
      Windows.MoveToEx(DC, 30, 2, nil);
      Windows.LineTo(DC, 30, 18);
      Check(GetPixel(DC, 30, 10) = COLORREF(ColorToRGB(clGrayText)), 'Stale wide system pen');
    finally
      LCLIntf.SelectObject(DC, Old);
    end;
    Image.Canvas.Pen.Color := clBtnText;
    Image.Canvas.Line(40, 2, 40, 18);
    Check(GetPixel(DC, 40, 10) = COLORREF(ColorToRGB(clBtnText)), 'Stale button pen');
    Image.Canvas.Pen.Color := $345678;
    Image.Canvas.Line(42, 2, 42, 18);
    Check(GetPixel(DC, 42, 10) = $345678, 'Explicit pen color changed');
  end;

begin
  Bar := TCoolBar.Create(nil);
  Image := TBitmap.Create;
  Held := TPen.Create;
  try
    Bar.Parent := MainWindow;
    Bar.EdgeInner := esNone;
    Bar.EdgeOuter := esNone;
    Bar.FixedSize := True;
    Bar.GrabStyle := gsDouble;
    Bar.GrabWidth := 5;
    Tools := TToolBar.Create(Bar);
    Tools.Parent := Bar;
    Image.SetSize(Bar.Width, Bar.Height);
    Held.Color := clGrayText;
    Held.Width := 3;
    CheckPixels;
    CheckMode(dmLight);
    CheckPixels;
    { A canvas may keep a replacement selected through a palette change. }
    Old := LCLIntf.SelectObject(Image.Canvas.Handle, Held.Reference.Handle);
    try
      CheckMode(dmDark);
    finally
      Returned := LCLIntf.SelectObject(Image.Canvas.Handle, Old);
    end;
    Check(Returned = Held.Reference.Handle, 'Lost selected pen during theme switch');
    CheckPixels;
    LazDark.SetVisualOptions(ClassicOptions);
    CheckPixels;
    LazDark.SetVisualOptions(WindowsOptions);
    CheckPixels;
  finally
    Held.Free;
    Image.Free;
    Bar.Free;
  end;
end;

procedure CheckDesignerToolbar;
var
  Bar: TDesignToolbar;
  Image: TBitmap;
  DC: HDC;
begin
  Bar := TDesignToolbar.Create(nil);
  Image := TBitmap.Create;
  try
    Bar.EnableDesign;
    Bar.Align := alNone;
    Bar.SetBounds(0, 0, 160, 32);
    Bar.Parent := MainWindow;
    Image.SetSize(Bar.ClientWidth, Bar.ClientHeight);
    DC := Image.Canvas.Handle;
    StyleDesigner := True;
    SendMessage(Bar.Handle, WM_PAINT, WPARAM(DC), 0);
    Check(GetPixel(DC, 0, 10) = $525252, 'Designer toolbar left edge');
    Check(GetPixel(DC, 40, Bar.ClientHeight - 1) = $525252, 'Designer toolbar bottom edge');
  finally
    StyleDesigner := False;
    Image.Free;
    Bar.Free;
  end;
end;

procedure CheckToolbar;
var
  Image: TBitmap;
  Button: TTestToolButton;
  Normal, Hot: COLORREF;
  X, Y: Integer;
begin
  Button := TTestToolButton(MainWindow.ViewButton);
  Image := TBitmap.Create;
  try
    Image.SetSize(MainWindow.Toolbar.Width, MainWindow.Toolbar.Height);
    X := Button.Left + Button.Width div 10;
    Y := Button.Top + Button.Height div 2;
    Button.MouseLeave;
    MainWindow.Toolbar.PaintTo(Image.Canvas, 0, 0);
    Normal := GetPixel(Image.Canvas.Handle, X, Y);
    Button.MouseEnter;
    MainWindow.Toolbar.PaintTo(Image.Canvas, 0, 0);
    Hot := GetPixel(Image.Canvas.Handle, X, Y);
    Check((Hot <> Normal) and (GetGValue(Hot) < 128), 'Missing or light toolbar hover fill');
  finally
    Button.MouseLeave;
    Image.Free;
  end;
end;

{ Exercise the menu designer's paint path without linking IDE units. }
type
  TShadowBox = class(TCustomControl);
  TShadowItem = class(TCustomControl)
  public
    Ink: TColor;
    procedure Paint; override;
  end;

procedure TShadowItem.Paint;
begin
  Canvas.Pen.Color := Ink;
  Canvas.Brush.Color := Ink;
  Canvas.Polygon([Point(8, 9), Point(12, 12), Point(8, 15), Point(8, 9)]);
end;

procedure CheckDesignerArrow;
var
  Box: TShadowBox;
  Item: TShadowItem;
  Image: TBitmap;
  function ArrowPixel: COLORREF;
  begin
    SendMessage(Item.Handle, WM_PAINT, WPARAM(Image.Canvas.Handle), 0);
    Result := GetPixel(Image.Canvas.Handle, 9, 12);
  end;
begin
  Box := TShadowBox.Create(nil);
  Image := TBitmap.Create;
  try
    Image.SetSize(60, 25);
    Box.SetBounds(0, 0, 60, 25);
    Box.Parent := MainWindow;
    Item := TShadowItem.Create(Box);
    Item.SetBounds(0, 0, 60, 25);
    Item.DoubleBuffered := True;
    Item.Parent := Box;
    Item.Ink := clBlack;
    Check(ArrowPixel = 0, 'Runtime polygon changed');
    StyleDesigner := True;
    Check(ArrowPixel = $E0E0E0, 'Designer arrow lacks contrast');
    Item.Ink := clWhite;
    Check(ArrowPixel = $FFFFFF, 'Selected arrow changed');
  finally
    StyleDesigner := False;
    Image.Free;
    Box.Free;
  end;
end;

procedure CheckDockDrawing;
var
  Image: TBitmap;
  Bounds, Clip: TRect;
  DC: HDC;
  Normal, Hot: COLORREF;
  I: Integer;
begin
  Image := TBitmap.Create;
  try
    Image.SetSize(80, 20);
    Image.Canvas.Brush.Color := clWhite;
    Image.Canvas.FillRect(Image.Canvas.ClipRect);
    Bounds := Rect(0, 0, 80, 20);
    Image.Canvas.Frame3D(Bounds, 1, bvLowered);
    Image.Canvas.Frame3D(Bounds, 3, bvRaised);
    Check(EqualRect(Bounds, Rect(4, 4, 76, 16)), 'Frame3D did not shrink dock bounds');
    DC := Image.Canvas.Handle;
    for I := 0 to 3 do
      Check(GetGValue(GetPixel(DC, 40, I)) < 128, 'Light docking bevel');
    Check(GetPixel(DC, 40, 4) = $FFFFFF, 'Bevel crossed the content boundary');
    LCLIntf.DrawEdge(DC, Bounds, EDGE_SUNKEN, BF_TOP or BF_ADJUST);
    Check(EqualRect(Bounds, Rect(4, 6, 76, 16)), 'Partial edge adjusted the wrong sides');

    Bounds := Rect(5, 2, 20, 17);
    ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(twCloseButtonNormal), Bounds);
    Normal := GetPixel(DC, 6, 3);
    Check((GetGValue(Normal) < 128) and (GetGValue(GetPixel(DC, 12, 9)) > 160),
      'Dock close glyph lacks contrast');
    Clip := Rect(5, 2, 10, 17);
    ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(twCloseButtonHot), Bounds, @Clip);
    Hot := GetPixel(DC, 6, 3);
    Check((Hot <> Normal) and (GetGValue(Hot) < 128) and (GetPixel(DC, 18, 3) = Normal),
      'Dock hover color or clip bounds incorrect');
    Bounds := Rect(0, 0, 80, 20);
    ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(tmBarBackgroundActive), Bounds);
    Check(GetGValue(GetPixel(DC, 60, 10)) < 128, 'Light designer menu bar');
  finally
    Image.Free;
  end;
end;

procedure CheckVisualOptions;
var
  Image: TBitmap;
  Bounds: TRect;
  NativeBefore: TWindowStyles;
  DC: HDC;
  Index: Integer;
  Tab: HWND;
  Options: TDarkOptions;
begin
  NativeBefore := NativeStyles;
  Check(GetVisualOptions = [doTabAccent, doHideMenuDivider,
    doCustomMainMenus, doCustomContextMenus], 'Unexpected default visual options');
  MainWindow.Pages.ActivePage := MainWindow.Overview;
  Tab := MainWindow.Pages.Handle;
  Image := TBitmap.Create;
  try
    Image.SetSize(MainWindow.Pages.Width, MainWindow.Pages.Height);
    DC := Image.Canvas.Handle;
    for Index := 0 to 2 do
    begin
      case Index of
        0: Options := ClassicOptions;
        1: Options := [doMatchMenuBar];
        else Options := WindowsOptions;
      end;
      LazDark.SetVisualOptions(Options);
      Check(GetVisualOptions = Options, 'Lost individual visual options');
      Bounds := Rect(0, 0, 80, 20);
      ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(tmBarBackgroundActive), Bounds);
      if doMatchMenuBar in Options then
        Check(GetPixel(DC, 60, 10) = $2C2C2C, 'Menu bar does not match status bar')
      else Check(GetPixel(DC, 60, 10) = $202020, 'Menu bar color was not restored');
      Check(ColorToRGB(clMenu) = $202020, 'Popup menu color changed');
      if doOriginalColors in Options then
        Check(ColorToRGB(clWindow) = $383838, 'Original window color was not restored')
      else Check(ColorToRGB(clWindow) = $2D2D2D, 'Stale original window color');
      Check((NativeStyles * [wsButton, wsHeader, wsScrollBar]) =
        (NativeBefore * [wsButton, wsHeader, wsScrollBar]), 'Unrelated styles changed');
      Check(MainWindow.Pages.Handle = Tab, 'Changing accents recreated tabs');
      MainWindow.Pages.PaintTo(Image.Canvas, 0, 0);
      Check(SendMessage(Tab, TCM_GETITEMRECT, 0, LPARAM(@Bounds)) <> 0, 'Missing tab');
      Check((GetPixel(DC, Bounds.CenterPoint.X, Bounds.Top+1) = $FFCD60) =
        (doTabAccent in Options), 'Wrong selected tab stripe');
      Bounds := Rect(0, 0, 20, 20);
      Image.Canvas.Frame3D(Bounds, 1, bvRaised);
      Check((GetPixel(DC, 10, 0) = GetPixel(DC, 10, 19)) =
        (doFlatBevels in Options), 'Bevel direction ignored');
    end;
    Check(NativeStyles = NativeBefore, 'Native styles were not restored');
  finally
    LazDark.SetVisualOptions(WindowsOptions);
    Image.Free;
  end;
end;

procedure CheckViewDefaults;
var
  Color: TColor;
begin
  MainWindow.Pages.ActivePage := MainWindow.Extra;
  MainWindow.Table.HandleNeeded;
  Check(MainWindow.Table.GridLineColor = clBtnShadow, 'Grid lines stayed light');
  MainWindow.Pages.ActivePage := MainWindow.DataPage;
  Application.ProcessMessages;
  Color := MainWindow.Browser.Color;
  Check(Color = $2A2A2A, 'Expected neutral tree background');
  Check(Color = MainWindow.Report.Color, 'Tree and list backgrounds differ');
  Check(ColorToRGB(Color) = SendMessage(MainWindow.Report.Handle, LVM_GETBKCOLOR, 0, 0),
    'List rows and empty area have different backgrounds');
  RecreateWnd(MainWindow.Browser);
  Check(MainWindow.Browser.Color = Color, 'Tree lost its color on recreation');
  CheckMode(dmLight);
  Check(MainWindow.Browser.Color = clWindow, 'Tree color was not restored');
  Check(MainWindow.Table.GridLineColor = clSilver, 'Grid lines were not restored');
  CheckMode(dmDark);
  MainWindow.Browser.Color := clNavy;
  CheckMode(dmLight);
  Check(MainWindow.Browser.Color = clNavy, 'Explicit tree color was overwritten');
  MainWindow.Browser.Color := clWindow;
  CheckMode(dmDark);
end;

procedure CheckList;
var
  Wnd: HWND;
  First: LRESULT;
begin
  MainWindow.Pages.ActivePage := MainWindow.DataPage;
  Application.ProcessMessages;
  CheckToolbar;
  Wnd := MainWindow.Report.Handle;
  SendMessage(Wnd, LVM_SCROLL, 0, 140);
  First := SendMessage(Wnd, LVM_GETTOPINDEX, 0, 0);
  Check(First > 0, 'List did not scroll');
  CheckMode(dmLight);
  CheckMode(dmDark);
  MainWindow.Report.Repaint;
  Check(MainWindow.Report.Handle = Wnd, 'List handle changed');
  Check(SendMessage(Wnd, LVM_GETTOPINDEX, 0, 0) = First, 'List scroll position changed');
  Check(MainWindow.Report.Items[2].Checked, 'List check state changed');
  MainWindow.Pages.ActivePage := MainWindow.Overview;
end;

procedure CheckListBoxScrollBars;
var
  Image: TBitmap;
  OriginalCount, I: Integer;

  procedure CheckScrollTrack(Wnd: HWND);
  var
    Info: TWindowInfo;
    X, Y, FirstY, LastY, LightPixels: Integer;
    Color: COLORREF;
  begin
    Info := Default(TWindowInfo);
    Info.cbSize := SizeOf(Info);
    Check(GetWindowInfo(Wnd, @Info), 'Cannot read list box bounds');
    Check(Info.dwStyle and WS_VSCROLL <> 0, 'List box has no vertical scrollbar');
    Image.SetSize(Info.rcWindow.Width, Info.rcWindow.Height);
    X := (Info.rcClient.Right + Info.rcWindow.Right) div 2 - Info.rcWindow.Left;
    FirstY := Info.rcClient.Top - Info.rcWindow.Top;
    LastY := Info.rcClient.Bottom - Info.rcWindow.Top - 1;
    PatBlt(Image.Canvas.Handle, 0, 0, Image.Width, Image.Height, WHITENESS);
    SendMessage(Wnd, WM_PRINT, WPARAM(Image.Canvas.Handle),
      PRF_NONCLIENT or PRF_CLIENT or PRF_ERASEBKGND);
    LightPixels := 0;
    for Y := FirstY to LastY do
    begin
      Color := GetPixel(Image.Canvas.Handle, X, Y);
      Check(Color <> CLR_INVALID, 'Missing scrollbar pixel');
      if (GetRValue(Color) >= 192) and (GetGValue(Color) >= 192) and
        (GetBValue(Color) >= 192) then Inc(LightPixels);
    end;
    Check(LightPixels < (LastY - FirstY + 1) div 4, 'Light list box scrollbar');
  end;

  procedure CheckSelection(Wnd: HWND; Index: Integer; Expected: COLORREF);
  var
    Info: TWindowInfo;
    Item: TRect;
    Color: COLORREF;
  begin
    Info := Default(TWindowInfo);
    Info.cbSize := SizeOf(Info);
    Check(GetWindowInfo(Wnd, @Info), 'Cannot read list box bounds');
    Check(SendMessage(Wnd, LB_GETITEMRECT, Index, LPARAM(@Item)) <> LB_ERR,
      'Cannot read selected list box item bounds');
    Image.SetSize(Info.rcWindow.Width, Info.rcWindow.Height);
    PatBlt(Image.Canvas.Handle, 0, 0, Image.Width, Image.Height, WHITENESS);
    SendMessage(Wnd, WM_PRINT, WPARAM(Image.Canvas.Handle),
      PRF_NONCLIENT or PRF_CLIENT or PRF_ERASEBKGND);
    Color := GetPixel(Image.Canvas.Handle,
      Info.rcClient.Left - Info.rcWindow.Left + Item.Right - 8,
      Info.rcClient.Top - Info.rcWindow.Top + (Item.Top + Item.Bottom) div 2);
    Check(Color <> CLR_INVALID, 'Missing list box selection pixel');
    Check(Color = Expected, 'Unexpected list box selection color');
  end;

begin
  Image := TBitmap.Create;
  OriginalCount := MainWindow.Steps.Items.Count;
  try
    MainWindow.Pages.ActivePage := MainWindow.Overview;
    for I := 1 to 30 do MainWindow.Steps.Items.Add('Scroll test ' + IntToStr(I));
    MainWindow.Steps.HandleNeeded;
    CheckScrollTrack(MainWindow.Steps.Handle);
    SendMessage(MainWindow.Steps.Handle, LB_SETTOPINDEX, 5, 0);
    Check(SendMessage(MainWindow.Steps.Handle, LB_GETTOPINDEX, 0, 0) = 5,
      'Checklist did not scroll');
    CheckScrollTrack(MainWindow.Steps.Handle);
    CheckMode(dmLight);
    Check(not ScrollBarsOwnedByTheme(MainWindow.Steps.Handle),
      'List box scrollbar theme survived light mode');
    CheckMode(dmDark);
    CheckScrollTrack(MainWindow.Steps.Handle);
    MainWindow.Pages.ActivePage := MainWindow.Extra;
    MainWindow.Items.HandleNeeded;
    CheckScrollTrack(MainWindow.Items.Handle);
    Check(MainWindow.Items.Style = lbStandard, 'List box style property changed');
    Check(MainWindow.Items.Handle <> 0, 'List box handle missing');
    MainWindow.Items.ItemIndex := 0;
    MainWindow.Items.TopIndex := 0;
    MainWindow.EditNotes.SetFocus;
    CheckSelection(MainWindow.Items.Handle, 0, RGB(65, 65, 65));
    MainWindow.Items.SetFocus;
    if GetFocus = MainWindow.Items.Handle then
      CheckSelection(MainWindow.Items.Handle, 0, RGB(38, 79, 120));
    CheckMode(dmLight);
    Check(MainWindow.Items.ItemIndex = 0, 'Selection lost in light mode');
    CheckMode(dmDark);
    RecreateWnd(MainWindow.Items);
    MainWindow.Items.HandleNeeded;
    Application.ProcessMessages;
    CheckScrollTrack(MainWindow.Items.Handle);
    Check(MainWindow.Items.ItemIndex = 0, 'Selection lost on handle recreation');
    MainWindow.EditNotes.SetFocus;
    CheckSelection(MainWindow.Items.Handle, 0, RGB(65, 65, 65));
  finally
    MainWindow.Pages.ActivePage := MainWindow.Overview;
    while MainWindow.Steps.Items.Count > OriginalCount do
      MainWindow.Steps.Items.Delete(MainWindow.Steps.Items.Count - 1);
    Image.Free;
  end;
end;

type
  TInitialScrollControl = class(TCustomControl)
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  end;

procedure TInitialScrollControl.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.Style := Params.Style or WS_VSCROLL;
end;

function ScrollThemeCheckProc(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  ID, Data: PtrUInt): LRESULT; stdcall;
begin
  if Msg = WM_THEMECHANGED then Inc(PInteger(Data)^);
  Result := NextSubclass(Wnd, Msg, W, L);
end;

procedure CheckDeferredScrollTheme(Wnd: HWND);
var
  Changes: Integer;
  Info: Windows.TScrollInfo;
begin
  if wsScrollBar in NativeStyles then Exit;
  Changes := 0;
  Check(InstallSubclass(Wnd, @ScrollThemeCheckProc, 1, PtrUInt(@Changes)),
    'Could not observe scrollbar theme changes');
  try
    Info := Default(Windows.TScrollInfo);
    Info.cbSize := SizeOf(Info);
    Info.fMask := SIF_RANGE or SIF_PAGE or SIF_POS or SIF_DISABLENOSCROLL;
    Info.nMax := 1000;
    Info.nPage := 100;
    Windows.SetScrollInfo(Wnd, SB_VERT, @Info, True);
    Changes := 0;
    Application.ProcessMessages;
    Check(Changes > 0, 'Scrollbar theme was not refreshed after initialization');
    Changes := 0;
    Info.fMask := SIF_POS;
    Info.nPos := 50;
    Windows.SetScrollInfo(Wnd, SB_VERT, @Info, True);
    SendMessage(Wnd, WM_VSCROLL, SB_THUMBPOSITION, 0);
    Application.ProcessMessages;
    Check(Changes = 0, 'Scrollbar theme reapplied during scrolling');
  finally
    UninstallSubclass(Wnd, @ScrollThemeCheckProc, 1);
  end;
end;

procedure CheckCustomScrollBars;
const
  ThemeMarker = 'LazDark.ScrollTheme';
var
  Pane: TCustomControl;
  Wnd: HWND;
begin
  Pane := TCustomControl.Create(MainWindow);
  try
    Pane.SetBounds(0, 0, 100, 100);
    Pane.Parent := MainWindow;
    Wnd := Pane.Handle;
    Check(GetPropW(Wnd, ThemeMarker) = 0, 'Unrelated custom control was restyled');
    Windows.ShowScrollBar(Wnd, SB_VERT, True);
    SendMessage(Wnd, WM_NCPAINT, 1, 0);
    Check(GetPropW(Wnd, ThemeMarker) <> 0, 'Late scrollbar was missed');
    CheckDeferredScrollTheme(Wnd);
    CheckMode(dmLight);
    Check(GetPropW(Wnd, ThemeMarker) = 0, 'Custom scroll theme was not released');
    CheckMode(dmDark);
    Check(GetPropW(Wnd, ThemeMarker) <> 0, 'Custom scroll theme was not restored');
  finally
    Pane.Free;
  end;
  Pane := TInitialScrollControl.Create(MainWindow);
  try
    Pane.SetBounds(0, 0, 100, 100);
    Pane.Parent := MainWindow;
    Wnd := Pane.Handle;
    Check(GetPropW(Wnd, ThemeMarker) <> 0, 'Initial scrollbar was missed');
    CheckDeferredScrollTheme(Wnd);
  finally
    Pane.Free;
  end;
end;

procedure CheckSwitching;
var
  I: Integer;
  Edit: TEdit;
  Secondary: TDetailsWindow;
  EditHandle, FormHandle: HWND;
  Gdi, User: DWORD;
  Color: TColor;
begin
  Secondary := TDetailsWindow.Create(MainWindow);
  try
    Secondary.HandleNeeded;
    RecreateWnd(Secondary);
    FormHandle := Secondary.Handle;
    MainWindow.RecreateButton.Click;
    EditHandle := MainWindow.TaskName.Handle;
    Color := RGBToColor(8, 78, 101);
    MainWindow.TaskName.Color := Color;
    MainWindow.TaskName.SelStart := 2;
    MainWindow.TaskName.SelLength := 4;
    for I := 1 to 50 do
    begin
      Edit := TEdit.Create(nil);
      try
        Edit.Parent := MainWindow.Options;
        Edit.HandleNeeded;
        if Odd(I) then LazDark.SetVisualOptions(ClassicOptions)
        else LazDark.SetVisualOptions([]);
        CheckMode(dmLight);
        RecreateWnd(Edit);
        CheckMode(dmDark);
        Check((doTabAccent in GetVisualOptions) = Odd(I), 'Mode switch reset options');
        Check(Edit.HandleAllocated, 'Dynamic edit lost its handle');
      finally
        Edit.Free;
      end;
      Application.ProcessMessages;
      if I = 10 then
      begin
        Gdi := GetGuiResources(GetCurrentProcess, 0);
        User := GetGuiResources(GetCurrentProcess, 1);
      end;
    end;
    LazDark.SetVisualOptions(WindowsOptions);
    Check(MainWindow.TaskName.Handle = EditHandle, 'Edit was recreated');
    Check(Secondary.Handle = FormHandle, 'Secondary form was recreated');
    { Another foreground application can temporarily own keyboard focus.
      The form must retain its active edit even while inactive. }
    Check(MainWindow.ActiveControl = MainWindow.TaskName, 'Active edit changed');
    if GetForegroundWindow = MainWindow.Handle then
      Check(MainWindow.TaskName.Focused, 'Keyboard focus left the edit');
    Check(MainWindow.TaskName.Color = Color, 'Explicit color changed');
    Check((MainWindow.TaskName.SelStart = 2) and (MainWindow.TaskName.SelLength = 4),
      'Edit selection changed');
    { Allow a few transient handles, but catch a leak on every switch. }
    Check(GetGuiResources(GetCurrentProcess, 0) <= Gdi + 5, 'GDI count grew');
    Check(GetGuiResources(GetCurrentProcess, 1) <= User + 5, 'USER count grew');
  finally
    Secondary.Free;
  end;
end;

{ The closed combo and its ComboLBox popup paint independently. }
function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external 'user32';

procedure CheckProgressTracks;
var
  Bar: TProgressBar;
  Image: TBitmap;

  procedure CheckTrack(Control: TProgressBar; Dark: Boolean);
  var
    I, Extent, LightPixels: Integer;
    Vertical: Boolean;
    Color: COLORREF;
  begin
    Image.SetSize(Control.ClientWidth, Control.ClientHeight);
    PatBlt(Image.Canvas.Handle, 0, 0, Image.Width, Image.Height, WHITENESS);
    Check(PrintWindow(Control.Handle, Image.Canvas.Handle, 1), 'Cannot render progress control');
    Vertical := Control.Orientation in [pbVertical, pbTopDown];
    if Vertical then Extent := Image.Height else Extent := Image.Width;
    LightPixels := 0;
    for I := 2 to Extent - 3 do
    begin
      if Vertical then Color := GetPixel(Image.Canvas.Handle, Image.Width div 2, I)
      else Color := GetPixel(Image.Canvas.Handle, I, Image.Height div 2);
      Check(Color <> CLR_INVALID, 'Missing progress track pixel');
      if (GetRValue(Color) >= 160) and (GetGValue(Color) >= 160) and
        (GetBValue(Color) >= 160) then Inc(LightPixels);
    end;
    if Dark then Check(LightPixels < Extent div 4, 'Light progress track')
    else Check(LightPixels > Extent div 2, 'Light progress track was not restored');
  end;

  procedure CheckAccentParts;
  var
    Theme: HTHEME;
    Bounds, Clip: TRect;
    Color: COLORREF;
    X, Y, AccentPixels: Integer;
  begin
    Theme := UxTheme.OpenThemeData(0, 'Progress');
    Check(Theme <> 0, 'Cannot open progress theme');
    try
      Image.SetSize(128, 24);
      Bounds := Rect(4, 4, 124, 20);
      Clip := Rect(12, 4, 116, 20);
      PatBlt(Image.Canvas.Handle, 0, 0, Image.Width, Image.Height, BLACKNESS);
      Check(ProgressPartPainter(Theme, Image.Canvas.Handle, PP_FILL, PBFS_NORMAL,
        Bounds, @Clip, 0, False), 'Cannot render accent progress fill');
      AccentPixels := 0;
      for Y := Clip.Top to Clip.Bottom - 1 do
        for X := Clip.Left to Clip.Right - 1 do
        begin
          Color := GetPixel(Image.Canvas.Handle, X, Y);
          if Color = Accent then Inc(AccentPixels);
        end;
      Check(AccentPixels > 0, 'Progress fill did not use the theme accent');
      Check(GetPixel(Image.Canvas.Handle, 8, 12) = 0, 'Progress fill exceeded its clip');
      Check(not ProgressPartPainter(Theme, Image.Canvas.Handle, PP_FILL, PBFS_ERROR,
        Bounds, nil, 0, False), 'Progress error color was overridden');
      Check(not ProgressPartPainter(Theme, Image.Canvas.Handle, PP_FILL, PBFS_PAUSED,
        Bounds, nil, 0, False), 'Progress paused color was overridden');
    finally
      UxTheme.CloseThemeData(Theme);
    end;
  end;

  procedure CheckThemedTracks;
  var
    Details: TThemedElementDetails;
    Bounds, Clip: TRect;
    Color: COLORREF;
    Vertical: Boolean;
  begin
    Image.SetSize(64, 64);
    Bounds := Rect(4, 4, 60, 60);
    Clip := Rect(16, 16, 48, 48);
    for Vertical := False to True do
    begin
      if Vertical then Details := ThemeServices.GetElementDetails(tpBarVert)
      else Details := ThemeServices.GetElementDetails(tpBar);
      PatBlt(Image.Canvas.Handle, 0, 0, Image.Width, Image.Height, WHITENESS);
      ThemeServices.DrawElement(Image.Canvas.Handle, Details, Bounds, @Clip);
      Color := GetPixel(Image.Canvas.Handle, 32, 32);
      Check((Color <> CLR_INVALID) and (GetRValue(Color) < 128) and
        (GetGValue(Color) < 128) and (GetBValue(Color) < 128),
        'Light LCL progress track');
      Check(GetPixel(Image.Canvas.Handle, 8, 8) = $FFFFFF,
        'Progress track exceeded its clip');
    end;
  end;

begin
  Bar := TProgressBar.Create(nil);
  Image := TBitmap.Create;
  try
    MainWindow.Pages.ActivePage := MainWindow.Overview;
    Bar.Style := pbstMarquee;
    Bar.SetBounds(0, 0, 704, 14);
    Bar.Parent := MainWindow;
    Bar.HandleNeeded;
    CheckTrack(Bar, True);
    CheckTrack(MainWindow.Progress, True);
    CheckMode(dmLight);
    CheckTrack(Bar, False);
    CheckMode(dmDark);
    CheckTrack(Bar, True);
    RecreateWnd(Bar);
    CheckTrack(Bar, True);
    Bar.Style := pbstNormal;
    Bar.Position := 0;
    CheckTrack(Bar, True);
    Bar.Style := pbstMarquee;
    CheckTrack(Bar, True);
    Bar.Orientation := pbVertical;
    Bar.SetBounds(0, 0, 14, 240);
    CheckTrack(Bar, True);
    Bar.Style := pbstNormal;
    Bar.Position := 0;
    CheckTrack(Bar, True);
    CheckMode(dmLight);
    CheckTrack(Bar, False);
    CheckMode(dmDark);
    CheckTrack(Bar, True);
    CheckThemedTracks;
    CheckAccentParts;
  finally
    Image.Free;
    Bar.Free;
  end;
end;

procedure CheckDropDown(Combo: TComboBox; Dark: Boolean; Expected: TColor = clDefault);
var
  Info: TComboBoxInfo;
  R: TRect;
  I, X, Y, Selected: Integer;
  Image: TBitmap;
  DC: HDC;
  Back, Ink, Highlight, Normal: COLORREF;
  Readable: Boolean;
begin
  Selected := Combo.ItemIndex;
  Check(Selected >= 0, 'Combo has no selection');
  Image := TBitmap.Create;
  try
    Combo.DroppedDown := True;
    Application.ProcessMessages;
    Info := Default(TComboBoxInfo);
    Info.cbSize := SizeOf(Info);
    Check(GetComboBoxInfo(Combo.Handle, @Info) and IsWindowVisible(Info.hwndList),
      'Combo popup did not open');
    GetClientRect(Info.hwndList, R);
    Image.SetSize(R.Width, R.Height);
    DC := Image.Canvas.Handle;
    Check(PrintWindow(Info.hwndList, DC, 1), 'Cannot render popup');
    Highlight := CLR_INVALID;
    Normal := CLR_INVALID;
    for I := 0 to Combo.Items.Count - 1 do
    begin
      Check(SendMessage(Info.hwndList, LB_GETITEMRECT, I, LPARAM(@R)) <> LB_ERR,
        'Cannot locate combo row');
      Back := GetPixel(DC, R.Right - 4, R.CenterPoint.Y);
      if I = Selected then Highlight := Back
      else
      begin
        Normal := Back;
        Check((GetGValue(Back) < 128) = Dark, 'Unexpected popup background');
        if Expected <> clDefault then
          Check(Back = ColorToRGB(Expected), 'Popup ignored the application color');
      end;
      Readable := False;
      for Y := R.Top + 2 to R.Bottom - 3 do
        for X := R.Left + 2 to R.CenterPoint.X do
        begin
          Ink := GetPixel(DC, X, Y);
          if Abs(Integer(GetGValue(Ink)) - Integer(GetGValue(Back))) > 75 then
            Readable := True;
        end;
      Check(Readable, 'Unreadable popup row');
    end;
    Check(Highlight <> Normal, 'Missing combo selection highlight');
  finally
    Combo.DroppedDown := False;
    Image.Free;
  end;
  Check(Combo.ItemIndex = Selected, 'Opening the popup changed the selection');
end;

procedure CheckCombos;
var
  Styles: TWindowStyles;
  SavedColor: TColor;
begin
  Styles := NativeStyles;
  CheckDropDown(MainWindow.Appearance, True);
  CheckDropDown(MainWindow.Priority, True);
  SavedColor := MainWindow.Appearance.Color;
  try
    MainWindow.Appearance.Color := clWhite;
    CheckDropDown(MainWindow.Appearance, False, clWhite);
    MainWindow.Appearance.Color := clNavy;
    CheckDropDown(MainWindow.Appearance, True, clNavy);
  finally
    MainWindow.Appearance.Color := SavedColor;
  end;
  CheckMode(dmLight);
  Check(NativeStyles = [], 'Native dark rendering stayed active in light mode');
  CheckDropDown(MainWindow.Appearance, False);
  CheckMode(dmDark);
  Check(NativeStyles = Styles, 'Renderer preferences changed with the color mode');
  RecreateWnd(MainWindow.Appearance);
  CheckDropDown(MainWindow.Appearance, True);
  WriteLn('PASS  Editable and list-only dropdowns, selection and light mode');
end;

{ Exercise the actual USER32 menu, including its extra painting after
  WM_DRAWITEM. Never post keys to windows outside the test thread. }
var
  MenuStep: Integer;
  MenuFailure: string;
  MenuNative: Boolean;

function MenuBackground(Menu: HMENU): HBRUSH;
var
  Info: Windows.TMenuInfo;
begin
  Info := Default(Windows.TMenuInfo);
  Info.cbSize := SizeOf(Info);
  Info.fMask := MIM_BACKGROUND;
  Check(GetMenuInfo(Menu, @Info), 'Could not read popup background');
  Result := Info.hbrBack;
end;

function MenuItemType(Menu: HMENU; Index: Integer): UINT;
var
  Info: Windows.TMenuItemInfoW;
begin
  Info := Default(Windows.TMenuItemInfoW);
  Info.cbSize := SizeOf(Info);
  Info.fMask := MIIM_FTYPE;
  Check(GetMenuItemInfoW(Menu, Index, True, @Info), 'Cannot read menu item type');
  Result := Info.fType;
end;

function MenuWindow(Menu: HMENU; Index: Integer; out R: TRect): HWND;
var
  P: TPoint;
  I: Integer;
begin
  Check(GetMenuItemRect(0, Menu, Index, @R), 'Popup row not found');
  if MenuNative then
  begin
    Check(MenuBackground(Menu) = 0, 'Native popup uses a custom background');
    for I := 0 to GetMenuItemCount(Menu) - 1 do
      Check(MenuItemType(Menu, I) and MFT_OWNERDRAW = 0, 'Native popup still uses owner drawing');
  end
  else Check(MenuBackground(Menu) <> 0, 'Popup still uses the default background');
  P := R.CenterPoint;
  Result := WindowFromPoint(P);
  Check((GetWindowThreadProcessId(Result, nil) = GetCurrentThreadId) and
    (GetClassLongW(Result, GCW_ATOM) = 32768), 'Expected the test popup');
  MapWindowPoints(0, Result, R, 2);
end;

procedure CheckArrow(Wnd: HWND; const R: TRect; Hot: Boolean);
var
  X, Y, Size, Runs: Integer;
  DC: HDC;
  Lit, Previous: Boolean;
  Color: COLORREF;
begin
  DC := GetDC(Wnd);
  Check(DC <> 0, 'No popup drawing context');
  try
    Size := MulDiv(16, Win32Int.GetDpiForWindow(Wnd), 96);
    Y := (R.Top + R.Bottom) div 2;
    Color := GetPixel(DC, R.Left + 2, Y);
    Check((GetGValue(Color) > 50) = Hot, 'Incorrect menu highlight');
    Runs := 0;
    Previous := False;
    for X := R.Right - Size to R.Right - 1 do
    begin
      Color := GetPixel(DC, X, Y);
      Check(GetGValue(Color) >= 24, 'A black native arrow was left on the menu');
      Lit := GetGValue(Color) > 140;
      if Lit and not Previous then Inc(Runs);
      Previous := Lit;
    end;
    Check(Runs = 1, 'Expected one readable submenu arrow');
  finally
    ReleaseDC(Wnd, DC);
  end;
end;

procedure MenuTimer(Wnd: HWND; Msg: UINT; ID: UINT_PTR; Time: DWORD); stdcall;
var
  Popup: HWND;
  Row: TRect;
begin
  try
    Inc(MenuStep);
    if MenuStep <= 2 then
    begin
      Popup := MenuWindow(MainWindow.DialogMenu.Handle, 2, Row);
      if not MenuNative then CheckArrow(Popup, Row, MenuStep = 2);
      if MenuStep = 1 then PostMessage(Popup, WM_KEYDOWN, VK_UP, 1)
      else PostMessage(Popup, WM_KEYDOWN, VK_RIGHT, 1);
      Exit;
    end;
    MenuWindow(MainWindow.AppearanceItem.Handle, 0, Row);
  except
    on E: Exception do MenuFailure := E.Message;
  end;
  EndMenu;
end;

procedure CheckPopup;
var
  Timer: UINT_PTR;
  Mouse: TPoint;
  X: Integer;
  ParentType, ChildType: UINT;
begin
  MenuStep := 0;
  MenuFailure := '';
  MenuNative := NativePopupMenus and not (doCustomMainMenus in GetVisualOptions);
  ParentType := MenuItemType(MainWindow.DialogMenu.Handle, 2);
  ChildType := MenuItemType(MainWindow.AppearanceItem.Handle, 0);
  Timer := SetTimer(0, 0, 300, @MenuTimer);
  Check(Timer <> 0, 'Could not schedule popup check');
  try
    GetCursorPos(Mouse);
    if Mouse.X < Screen.Width div 2 then X := Screen.Width * 2 div 3
    else X := Screen.Width div 6;
    TrackPopupMenu(MainWindow.DialogMenu.Handle, 0, X, 150, 0, MainWindow.Handle, nil);
  finally
    KillTimer(0, Timer);
  end;
  Check(MenuFailure = '', MenuFailure);
  Check(MenuStep = 3, 'Popup closed before the child opened');
  Check((MenuBackground(MainWindow.DialogMenu.Handle) = 0) and
    (MenuBackground(MainWindow.AppearanceItem.Handle) = 0), 'Popup brush was not restored');
  Check(MenuItemType(MainWindow.DialogMenu.Handle, 2) = ParentType,
    'Main menu item type was not restored');
  Check(MenuItemType(MainWindow.AppearanceItem.Handle, 0) = ChildType,
    'Submenu item type was not restored');
  if MenuNative then WriteLn('PASS  Native main menu and submenu, keyboard navigation and restoration')
  else WriteLn('PASS  Submenu arrow, keyboard highlight and child popup');
end;

procedure ContextMenuTimer(Wnd: HWND; Msg: UINT; ID: UINT_PTR; Time: DWORD); stdcall;
var
  Row: TRect;
begin
  try
    Inc(MenuStep);
    MenuWindow(MainWindow.ContextMenu.Handle, 0, Row);
  except
    on E: Exception do MenuFailure := E.Message;
  end;
  EndMenu;
end;

procedure CheckContextPopup;
var
  Timer: UINT_PTR;
  Mouse: TPoint;
  X: Integer;
  OriginalType: UINT;
begin
  MenuStep := 0;
  MenuFailure := '';
  MenuNative := NativePopupMenus and not (doCustomContextMenus in GetVisualOptions);
  OriginalType := MenuItemType(MainWindow.ContextMenu.Handle, 0);
  Timer := SetTimer(0, 0, 300, @ContextMenuTimer);
  Check(Timer <> 0, 'Could not schedule context menu check');
  try
    GetCursorPos(Mouse);
    if Mouse.X < Screen.Width div 2 then X := Screen.Width * 2 div 3
    else X := Screen.Width div 6;
    MainWindow.ContextMenu.PopUp(X, 150);
  finally
    KillTimer(0, Timer);
  end;
  Check(MenuFailure = '', MenuFailure);
  Check(MenuStep = 1, 'Context menu closed before the check');
  Check(MenuBackground(MainWindow.ContextMenu.Handle) = 0, 'Context menu brush was not restored');
  Check(MenuItemType(MainWindow.ContextMenu.Handle, 0) = OriginalType,
    'Context menu item type was not restored');
  if MenuNative then WriteLn('PASS  Native context menu and restoration')
  else WriteLn('PASS  LazDark context menu and restoration');
end;

procedure CheckMenuPreferences;
var
  OriginalOptions, Options: TDarkOptions;
  I: Integer;
begin
  OriginalOptions := GetVisualOptions;
  try
    for I := 0 to 3 do
    begin
      Options := OriginalOptions - [doCustomMainMenus, doCustomContextMenus];
      if I and 1 <> 0 then Include(Options, doCustomMainMenus);
      if I and 2 <> 0 then Include(Options, doCustomContextMenus);
      LazDark.SetVisualOptions(Options);
      CheckPopup;
      CheckContextPopup;
    end;
  finally
    LazDark.SetVisualOptions(OriginalOptions);
  end;
end;

type
  TDialogCheck = class
    Failure: string;
    Ran: Boolean;
    procedure OnTimer(Sender: TObject; TickCount: Cardinal; var Reset: Boolean);
  end;

procedure CheckDialogPixels(Panel: HWND);
var
  Image: TBitmap;
  Bounds: TRect;
  DC: HDC;
  X, Y, Dpi, IconEnd, TextStart, TextEnd: Integer;
  Color: COLORREF;
  Icon, Heading, Body: Boolean;
begin
  GetClientRect(Panel, Bounds);
  Dpi := Win32Int.GetDpiForWindow(Panel);
  Image := TBitmap.Create;
  try
    Image.SetSize(Bounds.Width, Bounds.Height);
    DC := Image.Canvas.Handle;
    SendMessage(Panel, WM_PRINTCLIENT, WPARAM(DC), PRF_CLIENT or PRF_ERASEBKGND);
    Check(GetGValue(GetPixel(DC, 2, 2)) < 128, 'Expected a dark task panel');
    Icon := False;
    Heading := False;
    Body := False;
    IconEnd := MulDiv(44, Dpi, 96);
    TextStart := MulDiv(48, Dpi, 96);
    TextEnd := MulDiv(70, Dpi, 96);
    for Y := 0 to TextEnd - 1 do
      for X := 0 to Bounds.Width - 1 do
      begin
        Color := GetPixel(DC, X, Y);
        if (X < IconEnd) and (Y < IconEnd) then
        begin
          if (GetBValue(Color) > 160) and (GetRValue(Color) < 80) then Icon := True;
          { The white "i" belongs in the center. A white perimeter indicates
            that an icon composited on white was copied to a dark panel. }
          if Abs(X - MulDiv(26, Dpi, 96)) > MulDiv(10, Dpi, 96) then
            Check(GetRValue(Color) < 200, 'Light fringe on the information icon');
        end
        else if (X >= TextStart) and (GetGValue(Color) > 160) then
        begin
          if Y < IconEnd then Heading := True else Body := True;
        end;
      end;
    Check(Icon and Heading and Body, 'Task icon, heading or body was missing');
  finally
    Image.Free;
  end;
end;

procedure CheckTaskRepaint(Panel: HWND);
var
  Image: TBitmap;
  Bounds: TRect;
  I: Integer;
  Started: QWord;
  Gdi: DWORD;
begin
  Check(GetClientRect(Panel, Bounds), 'Cannot read task panel bounds');
  Image := TBitmap.Create;
  try
    Image.SetSize(Bounds.Width, Bounds.Height);
    SendMessage(Panel, WM_PRINTCLIENT, WPARAM(Image.Canvas.Handle), PRF_CLIENT or PRF_ERASEBKGND);
    Gdi := GetGuiResources(GetCurrentProcess, 0);
    Started := SysUtils.GetTickCount64;
    for I := 1 to 20 do
      SendMessage(Panel, WM_PRINTCLIENT, WPARAM(Image.Canvas.Handle), PRF_CLIENT or PRF_ERASEBKGND);
    WriteLn('Task panel: 20 repaints in ', SysUtils.GetTickCount64 - Started, ' ms');
    Check(GetGuiResources(GetCurrentProcess, 0) <= Gdi + 5, 'Task panel repaint leaked GDI objects');
  finally
    Image.Free;
  end;
end;

procedure CheckTaskRadios(Panel: HWND; Selected: Integer);
var
  Sink, Radio: HWND;
  Bitmap: TBitmap;
  R: TRect;
  Count, X, Y, Size: Integer;
  DC: HDC;
  Ink: Boolean;
begin
  Count := 0;
  Sink := 0;
  Bitmap := TBitmap.Create;
  try
    repeat
      Sink := FindWindowExW(Panel, Sink, 'CtrlNotifySink', nil);
      if Sink = 0 then Break;
      Radio := FindWindowExW(Sink, 0, 'Button', nil);
      if (Radio = 0) or not (GetWindowLong(Radio, GWL_STYLE) and $F in
        [BS_RADIOBUTTON, BS_AUTORADIOBUTTON]) then Continue;
      Check((SendMessage(Radio, BM_GETCHECK, 0, 0) = BST_CHECKED) = (Count = Selected),
        'Incorrect task radio selection');
      GetClientRect(Radio, R);
      Bitmap.SetSize(R.Width, R.Height);
      DC := Bitmap.Canvas.Handle;
      SendMessage(Radio, WM_PRINTCLIENT, WPARAM(DC), PRF_CLIENT or PRF_ERASEBKGND);
      Size := MulDiv(13, Win32Int.GetDpiForWindow(Radio), 96);
      if Count <> Selected then
        Check(GetGValue(GetPixel(DC, Size div 2, Size div 2)) < 128, 'Light task radio fill');
      Ink := False;
      for Y := 0 to R.Height - 1 do
        for X := 2 * Size to R.Width - 1 do
          if GetGValue(GetPixel(DC, X, Y)) > 160 then Ink := True;
      Check(Ink, 'Missing task radio caption');
      Inc(Count);
    until False;
    Check(Count = 2, 'Expected two task radio buttons');
  finally
    Bitmap.Free;
  end;
end;

procedure TDialogCheck.OnTimer(Sender: TObject; TickCount: Cardinal; var Reset: Boolean);
var
  Wnd, Panel: HWND;
begin
  if Ran then Exit;
  Ran := True;
  Wnd := TTaskDialog(Sender).Handle;
  try
    Panel := FindWindowExW(Wnd, 0, 'DirectUIHWND', nil);
    Check(Panel <> 0, 'No native task panel');
    CheckDialogPixels(Panel);
    CheckTaskRepaint(Panel);
    CheckTaskRadios(Panel, 0);
    SendMessage(Wnd, TDM_CLICK_RADIO_BUTTON, TaskDialogFirstRadioButtonIndex + 1, 0);
    CheckTaskRadios(Panel, 1);
    CheckMode(dmLight);
    CheckMode(dmDark);
    CheckDialogPixels(Panel);
    CheckTaskRadios(Panel, 1);
  except
    on E: Exception do Failure := E.Message;
  end;
  PostMessage(Wnd, WM_CLOSE, 0, 0);
end;

procedure CheckTaskDialog;
var
  Probe: TDialogCheck;
  Dialog: TTaskDialog;
begin
  Dialog := MainWindow.TaskDialog;
  Probe := TDialogCheck.Create;
  try
    Dialog.Flags := Dialog.Flags + [tfCallbackTimer];
    with Dialog.RadioButtons.Add do
    begin
      Caption := 'First choice';
      Default := True;
    end;
    Dialog.RadioButtons.Add.Caption := 'Second choice';
    Dialog.OnTimer := @Probe.OnTimer;
    Dialog.Execute;
    Check(Probe.Ran, 'No task dialog timer callback');
    Check(Probe.Failure = '', Probe.Failure);
    WriteLn('PASS  Task icon, text and radio selection across theme changes');
  finally
    Dialog.OnTimer := nil;
    Dialog.RadioButtons.Clear;
    Dialog.Flags := Dialog.Flags - [tfCallbackTimer];
    Probe.Free;
  end;
end;

procedure CheckStatusBar;
var
  Image: TBitmap;
  Bar: TStatusBar;
  DC: HDC;
  Body, Grip: COLORREF;
  Simple: Boolean;
begin
  Bar := MainWindow.Status;
  Image := TBitmap.Create;
  try
    for Simple := False to True do
    begin
      Bar.SimplePanel := Simple;
      Image.SetSize(Bar.ClientWidth, Bar.ClientHeight);
      DC := Image.Canvas.Handle;
      SendMessage(Bar.Handle, WM_PRINTCLIENT, WPARAM(DC), PRF_CLIENT or PRF_ERASEBKGND);
      Body := GetPixel(DC, Image.Width - 2 * Image.Height, Image.Height div 2);
      Grip := GetPixel(DC, Image.Width - 12, Image.Height - 8);
      Check((Body = $2C2C2C) and (Grip = Body), 'Status bar and resize grip backgrounds differ');
    end;
  finally
    Bar.SimplePanel := False;
    Image.Free;
  end;
end;

procedure Run;
var
  SystemDark: Boolean;
begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  if IsWindows10 then
  begin
    LazDark.Initialize(dmDark);
    if LazDark.IsSupported and not HighContrast then
      Check(LazDark.IsDark, 'Windows 10 compatibility disabled by default');
    LazDark.Initialize(dmDark, DefaultNativeControls, WindowsOptions, False);
    Check(not LazDark.IsDark, 'Windows 10 compatibility opt-out ignored');
    LazDark.SetMode(dmSystem);
    Check(not LazDark.IsDark, 'Windows 10 system mode bypassed opt-out');
  end;
  case ParamStr(2) of
    'native': LazDark.Initialize(dmSystem, PreferNative, WindowsOptions, True);
    'win32': LazDark.Initialize(dmSystem, PreferWin32, WindowsOptions, True);
    'mixed': LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs], WindowsOptions, True);
    else LazDark.Initialize(dmSystem, DefaultNativeControls, WindowsOptions, True);
  end;
  Application.Initialize;
  SystemDark := LazDark.IsDark;
  LazDark.SetMode(dmDark);
  if not LazDark.IsDark then
  begin
    WriteLn('SKIP  Dark mode unavailable or high contrast active');
    ExitCode := 77;
    Exit;
  end;
  Application.CreateForm(TMainWindow, MainWindow);
  MainWindow.Position := poDesigned;
  MainWindow.Left := Screen.DesktopLeft - MainWindow.Width - 100;
  MainWindow.Show;
  try
    CheckStatusBar;
    CheckProgressTracks;
    CheckDockDrawing;
    CheckDesignerToolbar;
    CheckDesignerRefresh;
    CheckDesignerArrow;
    CheckSystemPens;
    CheckVisualOptions;
    CheckViewDefaults;
    CheckList;
    CheckListBoxScrollBars;
    CheckCustomScrollBars;
    CheckSwitching;
    if ParamStr(1) = '--dialogs' then
    begin
      if ParamStr(2) = 'win32' then Check(NativeStyles = [], 'Win32 preference ignored');
      if ParamStr(2) = 'mixed' then
        Check(NativeStyles * [wsTab, wsEdit, wsCombo, wsListBox] = [], 'Per-control override ignored');
      CheckCombos;
      CheckMenuPreferences;
      CheckTaskDialog;
    end;
    LazDark.SetMode(dmSystem);
    Check(LazDark.IsDark = SystemDark, 'System mode was not restored');
    WriteLn('PASS  Runtime switching, dynamic controls and resource counts');
  finally
    MainWindow.Hide;
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do
    begin
      WriteLn(StdErr, E.ClassName, ' ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
