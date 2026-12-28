{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDark;

{$mode objfpc}{$H+}
{$IFDEF LCLWin32}
{$if FPC_FULLVERSION < 30202}
  {$fatal LazDark requires Free Pascal 3.2.2 or newer}
{$endif}
{$ENDIF}

interface

uses
  {$IFDEF LCLWin32}
  LazUTF8, InterfaceBase,
  {$ENDIF}
  Graphics;

type
  TDarkMode = (dmSystem, dmLight, dmDark);
  TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

  { Select native rendering by control family independently of light/dark mode. }
  TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs, ncStatusBar,
    ncScrollBars, ncSpinButtons);
  TNativeControls = set of TNativeControl;

  TDarkOption = (doTabAccent, doEditAccent, doRoundedTools, doFlatBevels, doOriginalColors,
    doHideMenuDivider, doMatchMenuBar, doNoStatusBarFill, doBoldCheckBoxMark,
    doCustomMainMenus, doCustomContextMenus, doLightGrayTabs);
  TDarkOptions = set of TDarkOption;

const
  PreferWin32 = [];
  PreferNative = [Low(TNativeControl)..High(TNativeControl)];
  DefaultNativeControls = [ncButtons, ncInputs, ncHeaders, ncTabs, ncStatusBar, ncScrollBars];
  WindowsOptions = [doTabAccent, doHideMenuDivider,
    doCustomMainMenus, doCustomContextMenus];
  ClassicOptions: TDarkOptions = [doTabAccent, doEditAccent, doRoundedTools,
    doFlatBevels, doOriginalColors, doCustomMainMenus, doCustomContextMenus];

procedure Initialize(Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions; Windows10Compatibility: Boolean = True);
procedure SetMode(Mode: TDarkMode);
procedure SetVisualOptions(Options: TDarkOptions);
procedure SetTealInspectorText(Value: Boolean);
function GetVisualOptions: TDarkOptions;
function GetMode: TDarkMode;
function IsDark: Boolean;
function IsSupported: Boolean;
procedure SetDarkFrame(Corners: TDarkCorners; Border: TColor = clDefault;
  Caption: TColor = clDefault; Text: TColor = clDefault);

implementation

{$IFDEF LCLWin32}

uses Windows, SysUtils, Classes, LCLType, Themes, Forms, Controls, ComCtrls, Win32Int, Win32Def,
  LazVersion, LCLResCache, AVL_Tree, LazDarkNative, LazDarkTheme, LazDarkControls, LazDarkEdges;

{$if laz_major < 4}
  {$fatal LazDark requires Lazarus 4.0 or newer}
{$endif}

type
  TPenCacheAccess = class(TPenHandleCache)
    procedure RefreshColors;
  end;

  TSystemPen = record
    Original, Replacement: HPEN;
    Color: COLORREF;
    Active: Boolean;
  end;

  TDesignerPaintScope = record
    Wnd: HWND;
    DC: HDC;
    PreviousContext: Boolean;
  end;

  TDarkWidgetSet = class(TWin32WidgetSet)
  private
    FDesignerPaintScopes: array of TDesignerPaintScope;
  protected
    function CreateThemeServices: TThemeServices; override;
  public
    procedure AppInit(var ScreenInfo: TScreenInfo); override;
    function GetSysColor(NIndex: Integer): DWORD; override;
    function GetSysColorBrush(NIndex: Integer): HBRUSH; override;
    function GetDesignerDC(WindowHandle: HWND): HDC; override;
    function ReleaseDesignerDC(hWnd: HWND; DC: HDC): Integer; override;
    function CreatePenIndirect(const LogPen: LCLType.TLogPen): HPEN; override;
    function ExtCreatePen(dwPenStyle, dwWidth: DWORD; const lplb: LCLType.TLogBrush;
      dwStyleCount: DWORD; lpStyle: PDWORD): HPEN; override;
    function CreateBrushIndirect(const LogBrush: LCLType.TLogBrush): HBRUSH; override;
    function FillRect(DC: HDC; const Rect: TRect; Brush: HBRUSH): Boolean; override;
    function FillRgn(DC: HDC; RegionHnd: HRGN; hbr: HBRUSH): BOOL; override;
    function SetTextColor(DC: HDC; Color: TColorRef): TColorRef; override;
    function SelectObject(DC: HDC; GDIObj: HGDIOBJ): HGDIOBJ; override;
    function DeleteObject(GDIObject: HGDIOBJ): Boolean; override;
    function Polygon(DC: HDC; Points: PPoint; NumPts: Integer; Winding: Boolean): Boolean; override;
    function FrameRect(DC: HDC; const ARect: TRect; hBr: HBRUSH): Integer; override;
    procedure DrawGrid(DC: HDC; const R: TRect; DX, DY: Integer); override;
    function DrawEdge(DC: HDC; var Rect: TRect; Edge, GrfFlags: Cardinal): Boolean; override;
    function SetProp(Handle: HWND; Str: PChar; Data: Pointer): Boolean; override;
    function RemoveProp(Handle: HWND; Str: PChar): THandle; override;
  end;

var
  Requested: TDarkMode;
  Preferences: TNativeControls = DefaultNativeControls;
  LegacyEnabled: Boolean = True;
  RequestedOptions: TDarkOptions = WindowsOptions;
  ActiveOptions: TDarkOptions = WindowsOptions;
  Started, Updating, Pending, OwnsInterface: Boolean;
  SystemPens: array of TSystemPen;
  { Low-byte filters keep unrelated GDI selections out of the cache lock.
    Always compare the full handle before substituting a pen. }
  OriginalKeys, ReplacementKeys: set of Byte;

function GetMode: TDarkMode;
begin
  Result := Requested;
end;

function IsDark: Boolean;
begin
  Result := DarkActive;
end;

function IsSupported: Boolean;
begin
  Result := (WidgetSet is TDarkWidgetSet) and VisualStylesActive;
end;

function GetVisualOptions: TDarkOptions;
begin
  Result := ActiveOptions;
end;

function PreferredStyles: TWindowStyles;
const
  Styles: array[TNativeControl] of TWindowStyles = (
    [wsButton, wsIndicator, wsToolBar], [wsEdit, wsCombo, wsListBox], [wsHeader],
    [wsTab], [wsStatus], [wsScrollBar], [wsUpDown]);
var
  Group: TNativeControl;
begin
  Result := [];
  for Group in Preferences do Result := Result + Styles[Group];
  if ActiveOptions * [doTabAccent, doLightGrayTabs] <> [] then Exclude(Result, wsTab);
  if doEditAccent in ActiveOptions then Exclude(Result, wsEdit);
  if doRoundedTools in ActiveOptions then Exclude(Result, wsToolBar);
end;

procedure ReleaseSystemPens;
var
  I: Integer;
begin
  OriginalKeys := [];
  ReplacementKeys := [];
  for I := 0 to High(SystemPens) do Windows.DeleteObject(SystemPens[I].Replacement);
  SystemPens := nil;
end;

function RecolorPen(Desc: TPenHandleCacheDescriptor; Color: COLORREF): HPEN;
var
  Brush: Windows.TLogBrush;
  Pattern: PDWORD;
begin
  with Desc.ExtPen do
  begin
    if (elpPenStyle and PS_STYLE_MASK = elpPenStyle) and (elpPenStyle <> PS_USERSTYLE) then
      Exit(Windows.CreatePen(elpPenStyle, elpWidth, Color));
    Brush.lbColor := Color;
    Brush.lbStyle := elpBrushStyle;
    Brush.lbHatch := elpHatch;
    Pattern := nil;
    if Length(Desc.Pattern) > 0 then Pattern := @Desc.Pattern[0];
    Result := Windows.ExtCreatePen(elpPenStyle, elpWidth, Brush, Length(Desc.Pattern), Pattern);
  end;
end;

procedure TPenCacheAccess.RefreshColors;
var
  Node: TAVLTreeNode;
  Desc: TPenHandleCacheDescriptor;
  Info: Windows.TLogPen;
  Color: COLORREF;
  Pen: HPEN;
  I, N, Index: Integer;
begin
  { LCL caches TColor, but Win32 fixes the RGB at pen creation. Substitute
    stale pens on selection because TPen may still reference the cache entry. }
  Lock;
  try
    { A saved DC can still contain an earlier replacement. Keep its reverse
      mapping until LCL releases the original and reuse it on the next switch. }
    OriginalKeys := [];
    ReplacementKeys := [];
    for I := 0 to High(SystemPens) do
    begin
      SystemPens[I].Active := False;
      Include(OriginalKeys, Byte(SystemPens[I].Original));
      Include(ReplacementKeys, Byte(SystemPens[I].Replacement));
    end;
    Node := FDescriptors.FindLowest;
    while Node <> nil do
    begin
      Desc := TPenHandleCacheDescriptor(Node.Data);
      Node := FDescriptors.FindSuccessor(Node);
      if Desc.ExtPen.elpPenStyle and PS_STYLE_MASK = PS_NULL then Continue;
      Index := SysColorToSysColorIndex(TColor(Desc.ExtPen.elpColor));
      if (Index < 0) or not DarkColor(Index, Color) then Continue;
      if not DarkActive then Color := ColorToRGB(TColor(Desc.ExtPen.elpColor));
      if (Windows.GetObject(Desc.Item.Handle, SizeOf(Info), @Info) = SizeOf(Info)) and
        (Info.lopnColor = Color) then Continue;
      N := Length(SystemPens);
      for I := 0 to High(SystemPens) do
        if (SystemPens[I].Original = Desc.Item.Handle) and (SystemPens[I].Color = Color) then
        begin
          N := I;
          Break;
        end;
      if N < Length(SystemPens) then
      begin
        SystemPens[N].Active := True;
        Continue;
      end;
      Pen := RecolorPen(Desc, Color);
      if Pen = 0 then Continue;
      SetLength(SystemPens, N + 1);
      SystemPens[N].Original := Desc.Item.Handle;
      SystemPens[N].Replacement := Pen;
      SystemPens[N].Color := Color;
      SystemPens[N].Active := True;
      Include(OriginalKeys, Byte(Desc.Item.Handle));
      Include(ReplacementKeys, Byte(Pen));
    end;
  finally
    Unlock;
  end;
end;

procedure RefreshSystemBrushes;
var
  Key: LCLType.TLogBrush;
  Entry: TBlockResourceCacheDescriptor;
  Index: Integer;
  Color: DWORD;
begin
  { LCL caches unresolved TColor values. A bulk clear can rebalance the
    tree during traversal, so evict only stale system brushes. }
  FillChar(Key, SizeOf(Key), 0);
  Key.lbStyle := BS_SOLID;
  BrushResourceCache.Lock;
  try
    for Index := 0 to COLOR_FORM do
      if DarkColor(Index, Color) then
      begin
        Key.lbColor := SYS_COLOR_BASE or DWORD(Index);
        Entry := BrushResourceCache.FindDescriptor(@Key);
        if Entry = nil then Continue;
        { Detach an idle item from the cache's unused list before eviction. }
        if Entry.Item.ReferenceCount = 0 then Entry.Item.IncreaseRefCount;
        Entry.Item.Free;
      end;
  finally
    BrushResourceCache.Unlock;
  end;
  {$if laz_major >= 5}
  Graphics.UpdateHandleObjects(False);
  {$else}
  Graphics.UpdateHandleObjects;
  {$endif}
end;

procedure UpdateAppearance;
var
  Accessible, Dark, PaletteChanged, LegacyDisabled: Boolean;
  Previous: TWindowStyles;
  PreviousPolicy: PtrUInt;
  PreviousOptions: TDarkOptions;
  Mode: TDarkMode;
begin
  if not Started or not NativeAvailable then Exit;
  if Updating then
  begin
    Pending := True;
    Exit;
  end;
  Updating := True;
  try
    repeat
      Pending := False;
      Mode := Requested;
      Accessible := HighContrast or not VisualStylesActive;
      LegacyDisabled := IsWindows10 and not LegacyEnabled;
      Dark := not Accessible and not LegacyDisabled and ((Mode = dmDark) or
        ((Mode = dmSystem) and SystemDark));
      Previous := NativeStyles;
      PreviousPolicy := NativePolicyRevision;
      PreviousOptions := ActiveOptions;
      ActiveOptions := RequestedOptions;
      SelectColors(doOriginalColors in ActiveOptions);
      SetAppAppearance(Dark, (Mode = dmSystem) and not LegacyDisabled, Accessible, PreferredStyles);
      if (Dark = DarkActive) and (Previous = NativeStyles) and
        (PreviousPolicy = NativePolicyRevision) and
        (not Dark or (PreviousOptions = ActiveOptions)) then Continue;
      PaletteChanged := (Dark <> DarkActive) or
        ((doMatchMenuBar in PreviousOptions) <> (doMatchMenuBar in ActiveOptions)) or
        ((doOriginalColors in PreviousOptions) <> (doOriginalColors in ActiveOptions));
      DarkActive := Dark;
      ThemeServices.UpdateThemes;
      if PaletteChanged then TPenCacheAccess(PenResourceCache).RefreshColors;
      RefreshSystemBrushes;
      RefreshWindows;
      ThemeServices.IntfDoOnThemeChange;
    until not Pending;
  finally
    Updating := False;
  end;
end;

procedure CheckThread;
begin
  if GetCurrentThreadId <> MainThreadID then
    raise EInvalidOperation.Create('LazDark must run on the LCL main thread');
  if not (WidgetSet is TDarkWidgetSet) then
    raise EInvalidOperation.Create('LazDark requires the standard Win32 widgetset before Application.Initialize');
end;

procedure SetDarkFrame(Corners: TDarkCorners; Border, Caption, Text: TColor);
var
  I: Integer;
  Form: TCustomForm;
begin
  CheckThread;
  if not NativeAvailable then Exit;
  ConfigureFrame(Ord(Corners), Border, Caption, Text);
  if not DarkActive then Exit;
  for I := 0 to Screen.CustomFormCount - 1 do
  begin
    Form := Screen.CustomForms[I];
    if Form.HandleAllocated then SetCaptionDark(Form.Handle, True);
  end;
end;

procedure Initialize(Mode: TDarkMode; NativeControls: TNativeControls;
  Options: TDarkOptions; Windows10Compatibility: Boolean);
begin
  CheckThread;
  Preferences := NativeControls;
  LegacyEnabled := Windows10Compatibility;
  RequestedOptions := Options;
  Requested := Mode;
  Started := True;
  UpdateAppearance;
end;

procedure SetMode(Mode: TDarkMode);
begin
  Initialize(Mode, Preferences, RequestedOptions, LegacyEnabled);
end;

procedure SetVisualOptions(Options: TDarkOptions);
begin
  Initialize(Requested, Preferences, Options, LegacyEnabled);
end;

procedure SetTealInspectorText(Value: Boolean);
begin
  CheckThread;
  if TealInspectorText = Value then Exit;
  TealInspectorText := Value;
  if DarkActive then RefreshWindows;
end;

function TDarkWidgetSet.CreateThemeServices: TThemeServices;
begin
  Result := TDarkThemeServices.Create;
end;

procedure TDarkWidgetSet.AppInit(var ScreenInfo: TScreenInfo);
begin
  inherited;
  if NativeAvailable then ObserveApplication(GetAppHandle, @UpdateAppearance);
end;

function TDarkWidgetSet.GetDesignerDC(WindowHandle: HWND): HDC;
var
  N: Integer;
begin
  Result := inherited GetDesignerDC(WindowHandle);
  if (Result = 0) or (GetCurrentThreadId <> MainThreadID) then Exit;
  if not (StyleDesigner and LightFormEditor and DarkActive) and
    (Length(FDesignerPaintScopes) = 0) then Exit;
  N := Length(FDesignerPaintScopes);
  SetLength(FDesignerPaintScopes, N + 1);
  FDesignerPaintScopes[N].Wnd := WindowHandle;
  FDesignerPaintScopes[N].DC := Result;
  FDesignerPaintScopes[N].PreviousContext := LightDesignerContext;
  LightDesignerContext := LightDesignControl(FindControl(WindowHandle));
end;

function TDarkWidgetSet.ReleaseDesignerDC(hWnd: HWND; DC: HDC): Integer;
var
  I, J: Integer;
begin
  try
    Result := inherited ReleaseDesignerDC(hWnd, DC);
  finally
    if (GetCurrentThreadId = MainThreadID) and (Length(FDesignerPaintScopes) <> 0) then
      for I := High(FDesignerPaintScopes) downto 0 do
        if (FDesignerPaintScopes[I].Wnd = hWnd) and (FDesignerPaintScopes[I].DC = DC) then
        begin
          if I = High(FDesignerPaintScopes) then
            LightDesignerContext := FDesignerPaintScopes[I].PreviousContext
          else FDesignerPaintScopes[I + 1].PreviousContext := FDesignerPaintScopes[I].PreviousContext;
          for J := I to High(FDesignerPaintScopes) - 1 do
            FDesignerPaintScopes[J] := FDesignerPaintScopes[J + 1];
          SetLength(FDesignerPaintScopes, Length(FDesignerPaintScopes) - 1);
          Break;
        end;
  end;
end;

function TDarkWidgetSet.GetSysColor(NIndex: Integer): DWORD;
begin
  if DarkActive and not LightDesignerContext and DarkColor(NIndex, Result) then Exit;
  Result := inherited;
end;

function TDarkWidgetSet.GetSysColorBrush(NIndex: Integer): HBRUSH;
begin
  if DarkActive then
  begin
    if LightDesignerContext then Exit(LightColorBrush(NIndex));
    Result := DarkBrush(NIndex);
    if Result <> 0 then Exit;
  end;
  Result := inherited;
end;

function TDarkWidgetSet.CreatePenIndirect(const LogPen: LCLType.TLogPen): HPEN;
var
  Pen: LCLType.TLogPen;
  Color: DWORD;
begin
  Pen := LogPen;
  if LightDesignerContext and DarkActive and
    DarkColor(SysColorToSysColorIndex(TColor(Pen.lopnColor)), Color) then Pen.lopnColor := Color;
  Result := inherited CreatePenIndirect(Pen);
end;

function TDarkWidgetSet.ExtCreatePen(dwPenStyle, dwWidth: DWORD; const lplb: LCLType.TLogBrush;
  dwStyleCount: DWORD; lpStyle: PDWORD): HPEN;
var
  Brush: LCLType.TLogBrush;
  Color: DWORD;
begin
  Brush := lplb;
  if LightDesignerContext and DarkActive and
    DarkColor(SysColorToSysColorIndex(TColor(Brush.lbColor)), Color) then Brush.lbColor := Color;
  Result := inherited ExtCreatePen(dwPenStyle, dwWidth, Brush, dwStyleCount, lpStyle);
end;

function TDarkWidgetSet.CreateBrushIndirect(const LogBrush: LCLType.TLogBrush): HBRUSH;
var
  Brush: LCLType.TLogBrush;
  Color: DWORD;
begin
  Brush := LogBrush;
  if LightDesignerContext and DarkActive and
    DarkColor(SysColorToSysColorIndex(TColor(Brush.lbColor)), Color) then Brush.lbColor := Color;
  Result := inherited CreateBrushIndirect(Brush);
end;

function TDarkWidgetSet.FillRect(DC: HDC; const Rect: TRect; Brush: HBRUSH): Boolean;
begin
  if LightDesignerContext then
  begin
    if (DesignerBackgroundBrush <> 0) and (Brush = DesignerBackgroundBrush) then
      Brush := GetStockObject(WHITE_BRUSH)
    else Brush := LightSystemBrush(Brush);
  end
  else if DarkActive and StyleDesigner then Brush := DarkSystemBrush(Brush);
  Result := inherited FillRect(DC, Rect, Brush);
end;

function TDarkWidgetSet.FillRgn(DC: HDC; RegionHnd: HRGN; hbr: HBRUSH): BOOL;
begin
  if LightDesignerContext then hbr := LightSystemBrush(hbr)
  else if DarkActive and StyleDesigner then hbr := DarkSystemBrush(hbr);
  Result := inherited FillRgn(DC, RegionHnd, hbr);
end;

function TDarkWidgetSet.SetTextColor(DC: HDC; Color: TColorRef): TColorRef;
var
  GridCanvas: TCanvas;
begin
  if DarkActive and not LightDesignerContext and TealInspectorText and
    (Color = clMaroon) and (PaintingInspector <> nil) then
  begin
    GridCanvas := PaintingInspector.Canvas;
    if GridCanvas.HandleAllocated and (GridCanvas.Handle = DC) then
      Color := InspectorTextColor(Color, ColorToRGB(GridCanvas.Brush.Color));
  end;
  Result := inherited SetTextColor(DC, Color);
end;

function DesignerCanvas(DC: HDC): TCanvas;
begin
  Result := nil;
  if not DarkActive or LightDesignerContext or (PaintingDesignerControl = nil) then Exit;
  Result := PaintingDesignerControl.Canvas;
  if not Result.HandleAllocated or (Result.Handle <> DC) then Result := nil;
end;

procedure TDarkWidgetSet.DrawGrid(DC: HDC; const R: TRect; DX, DY: Integer);
var
  Info: Windows.TLogPen;
  GridPen, OldPen: HPEN;
begin
  { The IDE defaults to black dots. Respect other designer grid colors. }
  if LightDesignerContext or not LightDesignerGrid or not DarkActive or
    (Windows.GetObject(GetCurrentObject(DC, OBJ_PEN), SizeOf(Info), @Info) <> SizeOf(Info)) or
    (Info.lopnColor <> 0) then
  begin
    inherited;
    Exit;
  end;
  GridPen := Windows.CreatePen(PS_SOLID, 1, $585858);
  if GridPen = 0 then
  begin
    inherited;
    Exit;
  end;
  OldPen := Windows.SelectObject(DC, GridPen);
  try
    inherited;
  finally
    if OldPen <> 0 then Windows.SelectObject(DC, OldPen);
    Windows.DeleteObject(GridPen);
  end;
end;

function TDarkWidgetSet.FrameRect(DC: HDC; const ARect: TRect; hBr: HBRUSH): Integer;
var
  Canvas: TCanvas;
begin
  { TToolBar.Paint sets a red pen in the designer, but FrameRect actually
    uses the default white brush. Replace only the full design outline. }
  if PaintingDesignerControl is TToolBar then
  begin
    Canvas := DesignerCanvas(DC);
    if Assigned(Canvas) and (Canvas.Pen.Color = clRed) and
      EqualRect(ARect, PaintingDesignerControl.ClientRect) then
      hBr := DarkBrush(COLOR_BTNSHADOW);
  end;
  if LightDesignerContext then hBr := LightSystemBrush(hBr)
  else if DarkActive and StyleDesigner then hBr := DarkSystemBrush(hBr);
  Result := inherited FrameRect(DC, ARect, hBr);
end;

function TDarkWidgetSet.Polygon(DC: HDC; Points: PPoint; NumPts: Integer; Winding: Boolean): Boolean;
var
  Saved: Integer;
  Canvas: TCanvas;
begin
  { MenuEditor.DrawChevron hardcodes a closed black triangle for unselected
    submenus. Keep its DPI-scaled path and the selected item's own colors. }
  if (PaintingDesignerControl = nil) or (PaintingDesignerControl is TToolBar) then Exit(inherited);
  Canvas := DesignerCanvas(DC);
  if Assigned(Canvas) and (NumPts = 4) and (Points <> nil) and
    (Points[0].X = Points[2].X) and (Points[1].X > Points[0].X) and
    (Points[0].Y < Points[1].Y) and (Points[1].Y < Points[2].Y) and
    (Points[3].X = Points[0].X) and (Points[3].Y = Points[0].Y) and
    (Canvas.Pen.Color = clBlack) and (Canvas.Brush.Color = clBlack) then
  begin
    Saved := SaveDC(DC);
    if Saved <> 0 then
    try
      SelectObject(DC, GetStockObject(19)); // DC_PEN
      SelectObject(DC, GetStockObject(18)); // DC_BRUSH
      SetDCPenColor(DC, ItemText);
      SetDCBrushColor(DC, ItemText);
      Exit(inherited Polygon(DC, Points, NumPts, Winding));
    finally
      RestoreDC(DC, Saved);
    end;
  end;
  Result := inherited Polygon(DC, Points, NumPts, Winding);
end;

function MapPen(Handle: HPEN; Reverse: Boolean): HPEN;
var
  I: Integer;
begin
  Result := Handle;
  PenResourceCache.Lock;
  try
    for I := 0 to High(SystemPens) do
      if Reverse then
      begin
        if SystemPens[I].Replacement = Handle then Exit(SystemPens[I].Original);
      end
      else if SystemPens[I].Active and (SystemPens[I].Original = Handle) then
        Exit(SystemPens[I].Replacement);
  finally
    PenResourceCache.Unlock;
  end;
end;

function LightSystemPen(Handle: HPEN): HPEN;
var
  Item: TResourceCacheItem;
  Desc: TPenHandleCacheDescriptor;
  Index, I, N: Integer;
  Color, DarkRGB: DWORD;
  Info: Windows.TLogPen;
  Pen: HPEN;
begin
  Result := Handle;
  PenResourceCache.Lock;
  try
    Item := PenResourceCache.FindPen(Handle);
    if (Item = nil) or (Item.FirstDescriptor = nil) then Exit;
    Desc := TPenHandleCacheDescriptor(Item.FirstDescriptor);
    Index := SysColorToSysColorIndex(TColor(Desc.ExtPen.elpColor));
    if (Index < 0) or not DarkColor(Index, DarkRGB) or
      (Desc.ExtPen.elpPenStyle and PS_STYLE_MASK = PS_NULL) then Exit;
    if Index = COLOR_FORM then Index := COLOR_BTNFACE;
    Color := Windows.GetSysColor(Index);
    if (Windows.GetObject(Handle, SizeOf(Info), @Info) = SizeOf(Info)) and
      (Info.lopnColor = Color) then Exit;
    for I := 0 to High(SystemPens) do
      if (SystemPens[I].Original = Handle) and (SystemPens[I].Color = Color) then
        Exit(SystemPens[I].Replacement);
    Pen := RecolorPen(Desc, Color);
    if Pen = 0 then Exit;
    N := Length(SystemPens);
    SetLength(SystemPens, N + 1);
    SystemPens[N].Original := Handle;
    SystemPens[N].Replacement := Pen;
    SystemPens[N].Color := Color;
    SystemPens[N].Active := False;
    Include(OriginalKeys, Byte(Handle));
    Include(ReplacementKeys, Byte(Pen));
    Result := Pen;
  finally
    PenResourceCache.Unlock;
  end;
end;

function TDarkWidgetSet.SelectObject(DC: HDC; GDIObj: HGDIOBJ): HGDIOBJ;
begin
  if LightDesignerContext then
    case Windows.GetObjectType(GDIObj) of
      OBJ_PEN, OBJ_EXTPEN: GDIObj := LightSystemPen(GDIObj);
      OBJ_BRUSH: GDIObj := LightSystemBrush(GDIObj);
    end
  else
  begin
    if Byte(GDIObj) in OriginalKeys then GDIObj := MapPen(GDIObj, False);
    if DarkActive and StyleDesigner then GDIObj := DarkSystemBrush(GDIObj);
  end;
  Result := inherited SelectObject(DC, GDIObj);
  { Callers save and restore the original LCL handle. }
  if Byte(Result) in ReplacementKeys then Result := MapPen(Result, True);
end;

function TDarkWidgetSet.DeleteObject(GDIObject: HGDIOBJ): Boolean;
var
  I: Integer;
begin
  if Byte(GDIObject) in OriginalKeys then
  begin
    PenResourceCache.Lock;
    try
      for I := High(SystemPens) downto 0 do
        if SystemPens[I].Original = GDIObject then
        begin
          Windows.DeleteObject(SystemPens[I].Replacement);
          SystemPens[I] := SystemPens[High(SystemPens)];
          SetLength(SystemPens, High(SystemPens));
        end;
    finally
      PenResourceCache.Unlock;
    end;
  end;
  { TBrushHandleCache attempts to delete borrowed system brushes on eviction. }
  Result := OwnsBrush(GDIObject) or inherited;
end;

function TDarkWidgetSet.DrawEdge(DC: HDC; var Rect: TRect; Edge, GrfFlags: Cardinal): Boolean;
begin
  { TCanvas.Frame3D requests BF_ADJUST on every pass of a bevel. }
  if not DarkActive or LightDesignerContext or (GrfFlags and not Cardinal(BF_RECT or BF_ADJUST or BF_MIDDLE) <> 0)
    then Exit(inherited);
  PaintBevel(DC, Rect, Edge, GrfFlags);
  Result := True;
end;

function TDarkWidgetSet.SetProp(Handle: HWND; Str: PChar; Data: Pointer): Boolean;
begin
  Result := inherited;
  { TWinControl.InitializeWnd publishes this property after assigning Handle.
    This also covers controls created after startup and RecreateWnd. }
  if Result and (PtrUInt(Str) > $FFFF) and (StrComp(Str, 'WinControl') = 0)
    and (Data <> nil) and NativeAvailable then AttachControl(Handle, TWinControl(Data));
end;

function TDarkWidgetSet.RemoveProp(Handle: HWND; Str: PChar): THandle;
begin
  if (PtrUInt(Str) > $FFFF) and (StrComp(Str, 'WinControl') = 0) then
    DetachControl(Handle);
  Result := inherited;
end;

procedure InstallWidgetSet;
begin
  if WidgetSet = nil then
  begin
    CreateWidgetset(TDarkWidgetSet);
    OwnsInterface := True;
    Exit;
  end;

  { Stock Lazarus projects and the IDE load Interfaces first. Its LCL
    initialization handlers have already run. Replace only the pristine
    Win32 object before AppInit, leaving application lifetime to Interfaces.
    Never displace another package's widgetset or an initialized instance. }
  {$push}{$warn 5044 off} // AppHandle is deliberately Win32-specific.
  if (WidgetSet.ClassType <> TWin32WidgetSet) or ScreenInfo.Initialized or
    (WidgetSet.AppHandle <> 0) or (FTimerData.Count <> 0) then Exit;
  {$pop}
  { Win32 stores its timer list globally. The old instance must release it
    before the new constructor creates a list. }
  FreeAndNil(WidgetSet);
  WidgetSet := TDarkWidgetSet.Create;
end;

initialization
  InstallWidgetSet;

finalization
  if WidgetSet is TDarkWidgetSet then
  begin
    Started := False;
    StopObserving;
    ReleaseSystemPens;
    if OwnsInterface then FreeWidgetSet;
  end;

{$ELSE}

var
  Requested: TDarkMode;
  RequestedOptions: TDarkOptions = WindowsOptions;

procedure Initialize(Mode: TDarkMode; NativeControls: TNativeControls;
  Options: TDarkOptions; Windows10Compatibility: Boolean);
begin
  Requested := Mode;
  RequestedOptions := Options;
end;

procedure SetMode(Mode: TDarkMode);
begin
  Requested := Mode;
end;

procedure SetVisualOptions(Options: TDarkOptions);
begin
  RequestedOptions := Options;
end;

procedure SetTealInspectorText(Value: Boolean);
begin
end;

function GetVisualOptions: TDarkOptions;
begin
  Result := RequestedOptions;
end;

function GetMode: TDarkMode;
begin
  Result := Requested;
end;

function IsDark: Boolean;
begin
  Result := False;
end;

function IsSupported: Boolean;
begin
  Result := False;
end;

procedure SetDarkFrame(Corners: TDarkCorners; Border, Caption, Text: TColor);
begin
end;

{$ENDIF}

end.
