{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkNative;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows, CommCtrl, Graphics;

type
  TWindowStyle = (wsExplorer, wsEdit, wsCombo, wsHeader, wsTab, wsProgress,
    wsListBox, wsTooltip, wsButton, wsIndicator, wsStatus, wsScrollBar, wsUpDown,
    wsToolBar, wsTreeView, wsListView);
  TWindowStyles = set of TWindowStyle;
  TScrollPartPainter = function(DC: HDC; Part, State: Integer;
    const Bounds: TRect; Clip: PRect): Boolean;
  TProgressPartPainter = function(Theme: THandle; DC: HDC; Part, State: Integer;
    const Bounds: TRect; Clip: PRect; Flags: DWORD; Marquee: Boolean): Boolean;

var
  ScrollPartPainter: TScrollPartPainter;
  ProgressPartPainter: TProgressPartPainter;
  InstallSubclass: function(Wnd: HWND; Proc: SUBCLASSPROC; ID, Data: PtrUInt): BOOL; stdcall;
  QuerySubclass: function(Wnd: HWND; Proc: SUBCLASSPROC; ID: PtrUInt;
    out Data: PtrUInt): BOOL; stdcall;
  UninstallSubclass: function(Wnd: HWND; Proc: SUBCLASSPROC; ID: PtrUInt): BOOL; stdcall;
  NextSubclass: function(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM): LRESULT; stdcall;

threadvar
  LightDesignerContext: Boolean;
  PaintingProgressWindow: HWND;
  PaintingControlWindow: HWND;

function IsLightDesignerWindow(Wnd: HWND): Boolean;
procedure MarkLightDesignerWindow(Wnd: HWND; Light: Boolean);
function NativeAvailable: Boolean;
function IsWindows10: Boolean;
function VisualStylesActive: Boolean;
function SystemDark: Boolean;
function HighContrast: Boolean;
function NativeStyles: TWindowStyles;
function NativeSystemDark: Boolean;
function NativePopupMenus: Boolean;
function ScrollThemeName: PWideChar;
function ScrollBarsOwnedByTheme(Wnd: HWND): Boolean;
procedure SetScrollBarFallback(Wnd: HWND; Enable: Boolean);
function NativePolicyRevision: PtrUInt;
procedure SetAppAppearance(Dark, FollowSystem, InContrast: Boolean; Preferred: TWindowStyles);
procedure ConfigureFrame(Corners: DWORD; Border, Caption, Text: TColor);
procedure SetCaptionDark(Wnd: HWND; Dark: Boolean);
procedure SetPopupBorder(Wnd: HWND; Dark: Boolean; Color: COLORREF);
procedure StyleWindow(Wnd: HWND; Style: TWindowStyle; Dark: Boolean);
procedure StyleListBox(Wnd: HWND; Dark: Boolean);
procedure ResetWindowAppearance(Wnd: HWND; Dark: Boolean);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Classes, Win32Int, UxTheme, LCLProc, TmSchema;

type
  TVersionNumbers = procedure(out Major, Minor, Build: DWORD); stdcall;
  { UxTheme uses C++ bool, not Win32 BOOL. Ordinal 135 changed ABI in 1903. }
  TAllowApp = function(Allow: Boolean): Boolean; stdcall;
  TPreferApp = function(Mode: LongInt): LongInt; stdcall;
  TAllowWindow = function(Wnd: HWND; Allow: Boolean): Boolean; stdcall;
  TRefresh = procedure; stdcall;
  TDwmAttribute = function(Wnd: HWND; Attr: DWORD; Data: Pointer;
    Size: DWORD): HRESULT; stdcall;

var
  Loaded, Supported: Boolean;
  ActiveStyles: TWindowStyles;
  BuildNumber: DWORD;
  ThemeModule, DwmModule, ControlsModule: HMODULE;
  AllowApp: TAllowApp;
  PreferApp: TPreferApp;
  AllowWindow: TAllowWindow;
  RefreshPolicy, FlushMenus: TRefresh;
  SetAttribute: TDwmAttribute;
  FrameConfigured: Boolean;
  CornerPreference: DWORD;
  FrameColors: array[34..36] of TColor;
  SystemNativeDark, UseNativeMenus, HookActive, CustomHookActive: Boolean;
  ProgressHookActive: Boolean;
  NativeScrollClass: PWideChar;
  PolicyRevision: PtrUInt = 1;

type
  TThemeOpen = function(Wnd: HWND; Name: LPCWSTR): HTHEME; stdcall;
  TThemeOpenWithFlags = function(Wnd: HWND; Name: LPCWSTR; Flags: DWORD): HTHEME; stdcall;
  TThemeClose = function(Theme: HTHEME): HRESULT; stdcall;
  TThemeBackground = function(Theme: HTHEME; DC: HDC; Part, State: Integer;
    const Bounds: TRect; Clip: PRect): HRESULT; stdcall;
  TThemeBackgroundEx = function(Theme: HTHEME; DC: HDC; Part, State: Integer;
    const Bounds: TRect; Options: PDTBGOPTS): HRESULT; stdcall;
  TDelayDescriptor = packed record
    Attributes, NameRva, ModuleRva, IatRva, IntRva, BoundRva,
      UnloadRva, TimeStamp: DWORD;
  end;
  PDelayDescriptor = ^TDelayDescriptor;
  PThunkValue = ^PtrUInt;
  TImportHook = record
    Slot: PPointer;
    Original, Replacement: Pointer;
  end;
  TScrollHandle = record
    Theme: HTHEME;
    Wnd: HWND;
    Revision: PtrUInt;
    Native: Boolean;
  end;
  TProgressHandle = record
    Theme: HTHEME;
    Wnd: HWND;
    Indeterminate: Boolean;
  end;
  TListBoxThemeChoice = record
    Dpi: UINT;
    Name: PWideChar;
  end;

const
  ScrollProperty = 'LazDark.ThemeScrollBar';
  ScrollFallbackProperty = 'LazDark.ScrollFallback';
  LightDesignerProperty = 'LazDark.LightDesigner';

var
  OriginalOpen, OriginalOpenNC: TThemeOpen;
  OriginalOpenEx, OriginalOpenForDpi: TThemeOpenWithFlags;
  OriginalClose: TThemeClose;
  OriginalBackground: TThemeBackground;
  OriginalBackgroundEx: TThemeBackgroundEx;
  OpenHook, OpenNCHook, OpenExHook, OpenForDpiHook, CloseHook,
    BackgroundHook, BackgroundExHook: TImportHook;
  ScrollHandles: array of TScrollHandle;
  ProgressHandles: array of TProgressHandle;
  ListBoxThemes: array of TListBoxThemeChoice;
  ListBoxThemeRevision: PtrUInt;

function IsLightDesignerWindow(Wnd: HWND): Boolean;
begin
  Result := (Wnd <> 0) and (GetPropW(Wnd, LightDesignerProperty) <> 0);
end;

procedure MarkLightDesignerWindow(Wnd: HWND; Light: Boolean);
begin
  if Wnd = 0 then Exit;
  if Light then SetPropW(Wnd, LightDesignerProperty, 1)
  else RemovePropW(Wnd, LightDesignerProperty);
end;

function ReadNumber(Root: HKEY; Path, Name: PWideChar; Default: DWORD): DWORD;
var
  Key: HKEY;
  Value, Kind, Bytes: DWORD;
begin
  Result := Default;
  Key := 0;
  if RegOpenKeyExW(Root, Path, 0, KEY_QUERY_VALUE, Key) <> ERROR_SUCCESS then Exit;
  try
    Bytes := SizeOf(Value);
    if (RegQueryValueExW(Key, Name, nil, @Kind, @Value, @Bytes) = ERROR_SUCCESS)
      and (Kind = REG_DWORD) and (Bytes = SizeOf(Value)) then Result := Value;
  finally
    RegCloseKey(Key);
  end;
end;

function SystemDark: Boolean;
begin
  { ShouldAppsUseDarkMode also reflects our previous forced app preference. }
  Result := ReadNumber(HKEY_CURRENT_USER,
    'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
    'AppsUseLightTheme', 1) = 0;
end;

function HighContrast: Boolean;
var
  Info: THighContrast;
begin
  Info := Default(THighContrast);
  Info.cbSize := SizeOf(Info);
  Result := not SystemParametersInfoW(SPI_GETHIGHCONTRAST, Info.cbSize, @Info, 0)
    or (Info.dwFlags and HCF_HIGHCONTRASTON <> 0);
end;

procedure LoadSupport;
const
  System32Only = $800;
var
  Version: TVersionNumbers;
  Major, Minor: DWORD;
begin
  Loaded := True;
  Pointer(Version) := GetProcAddress(GetModuleHandleW('ntdll.dll'), 'RtlGetNtVersionNumbers');
  if not Assigned(Version) then Exit;
  Version(Major, Minor, BuildNumber);
  BuildNumber := BuildNumber and $0FFFFFFF;
  if (Major <> 10) or (Minor <> 0) then Exit;
  case BuildNumber of
    17763, 18362, 18363, 19041..19045, 22000, 22621..22631, 26100..29999: ;
    else Exit;
  end;

  { Without a common-controls v6 manifest the named subclass exports may
    not be available. Never put them into the executable's import table. }
  ControlsModule := LoadLibraryExW('comctl32.dll', 0, System32Only);
  if ControlsModule = 0 then Exit;
  Pointer(InstallSubclass) := GetProcAddress(ControlsModule, 'SetWindowSubclass');
  Pointer(QuerySubclass) := GetProcAddress(ControlsModule, 'GetWindowSubclass');
  Pointer(UninstallSubclass) := GetProcAddress(ControlsModule, 'RemoveWindowSubclass');
  Pointer(NextSubclass) := GetProcAddress(ControlsModule, 'DefSubclassProc');
  if not (Assigned(InstallSubclass) and Assigned(QuerySubclass) and
    Assigned(UninstallSubclass) and Assigned(NextSubclass)) then Exit;

  ThemeModule := LoadLibraryExW('uxtheme.dll', 0, System32Only);
  if ThemeModule = 0 then Exit;
  Pointer(AllowWindow) := GetProcAddress(ThemeModule, PAnsiChar(133));
  if BuildNumber = 17763 then
    Pointer(AllowApp) := GetProcAddress(ThemeModule, PAnsiChar(135))
  else
    Pointer(PreferApp) := GetProcAddress(ThemeModule, PAnsiChar(135));
  Pointer(RefreshPolicy) := GetProcAddress(ThemeModule, PAnsiChar(104));
  Pointer(FlushMenus) := GetProcAddress(ThemeModule, PAnsiChar(136));
  Supported := Assigned(AllowWindow) and (Assigned(AllowApp) or Assigned(PreferApp))
    and Assigned(SetWindowTheme) and Assigned(IsAppThemed);
  if not Supported then Exit;

  DwmModule := LoadLibraryExW('dwmapi.dll', 0, System32Only);
  if DwmModule <> 0 then
    Pointer(SetAttribute) := GetProcAddress(DwmModule, 'DwmSetWindowAttribute');
end;

function NativeAvailable: Boolean;
begin
  if not Loaded then LoadSupport;
  Result := Supported;
end;

function IsWindows10: Boolean;
begin
  Result := NativeAvailable and (BuildNumber < 22000);
end;

function VisualStylesActive: Boolean;
begin
  { IsAppThemed may change during the lifetime of the process. }
  Result := NativeAvailable and IsAppThemed();
end;

function NativeStyles: TWindowStyles;
begin
  Result := ActiveStyles;
end;

function NativeSystemDark: Boolean;
begin
  Result := SystemNativeDark;
end;

function NativePopupMenus: Boolean;
begin
  Result := UseNativeMenus;
end;

function ScrollThemeName: PWideChar;
begin
  Result := NativeScrollClass;
end;

function NativePolicyRevision: PtrUInt;
begin
  Result := PolicyRevision;
end;

function ScrollBarsOwnedByTheme(Wnd: HWND): Boolean;
begin
  if Wnd <> 0 then
    case GetPropW(Wnd, ScrollFallbackProperty) of
      1: Exit(False);
      2: Exit(True);
    end;
  Result := (wsScrollBar in ActiveStyles) or
    ((HookActive or (NativeScrollClass <> nil)) and (Wnd <> 0) and
      (GetPropW(Wnd, ScrollProperty) = PolicyRevision));
end;

procedure SetScrollBarFallback(Wnd: HWND; Enable: Boolean);
begin
  if Enable then SetPropW(Wnd, ScrollFallbackProperty, 1)
  else RemovePropW(Wnd, ScrollFallbackProperty);
end;

function FindDelaySlot(Module: HMODULE; Name: PAnsiChar; Ordinal: Word;
  out ImageSize: DWORD): PPointer;
const
  DelayDirectory = 13;
var
  Base, Header, Optional: PByte;
  Offset, DirectoryOffset, DirectoryRva, DirectorySize: DWORD;
  HeaderSize, Magic: Word;
  Descriptor: PDelayDescriptor;
  TableOffset, IatOffset, Entry: PtrUInt;
  OrdinalFlag: PtrUInt;

  function ValidRva(Rva, Bytes: PtrUInt): Boolean;
  begin
    Result := (Rva < ImageSize) and (Bytes <= ImageSize - Rva);
  end;

  function Matches(Rva: PtrUInt; Expected: PAnsiChar): Boolean;
  var
    Len: Integer;
  begin
    Len := lstrlenA(Expected);
    Result := ValidRva(Rva, Len + 1) and
      (PByte(Base + Rva + Len)^ = 0) and
      (lstrcmpiA(PAnsiChar(Base + Rva), Expected) = 0);
  end;

begin
  Result := nil;
  ImageSize := 0;
  if Module = 0 then Exit;
  Base := PByte(Module);
  if PWord(Base)^ <> $5A4D then Exit;
  Offset := PDWORD(Base + $3C)^;
  if (Offset < $40) or (Offset > $F00) then Exit;
  Header := Base + Offset;
  if PDWORD(Header)^ <> $00004550 then Exit;
  HeaderSize := PWord(Header + 20)^;
  Optional := Header + 24;
  Magic := PWord(Optional)^;
  if Magic = $10B then DirectoryOffset := 96
  else if Magic = $20B then DirectoryOffset := 112
  else Exit;
  if HeaderSize < DirectoryOffset + (DelayDirectory + 1) * 8 then Exit;
  if PDWORD(Optional + DirectoryOffset - 4)^ <= DelayDirectory then Exit;
  ImageSize := PDWORD(Optional + 56)^;
  if not ValidRva(Offset, 24 + HeaderSize) then Exit;
  DirectoryRva := PDWORD(Optional + DirectoryOffset + DelayDirectory * 8)^;
  DirectorySize := PDWORD(Optional + DirectoryOffset + DelayDirectory * 8 + 4)^;
  if (DirectoryRva = 0) or (DirectorySize < SizeOf(TDelayDescriptor)) or
    not ValidRva(DirectoryRva, DirectorySize) then Exit;
  OrdinalFlag := PtrUInt(1) shl (SizeOf(PtrUInt) * 8 - 1);
  Offset := 0;
  while Offset <= DirectorySize - SizeOf(TDelayDescriptor) do
  begin
    Descriptor := PDelayDescriptor(Base + DirectoryRva + Offset);
    if Descriptor^.NameRva = 0 then Exit;
    if (Descriptor^.Attributes = 1) and
      Matches(Descriptor^.NameRva, 'uxtheme.dll') then
    begin
      TableOffset := Descriptor^.IntRva;
      IatOffset := Descriptor^.IatRva;
      if (TableOffset = 0) or (IatOffset = 0) then Exit;
      while ValidRva(TableOffset, SizeOf(PtrUInt)) and
        ValidRva(IatOffset, SizeOf(PtrUInt)) do
      begin
        Entry := PThunkValue(Base + TableOffset)^;
        if Entry = 0 then Exit;
        if ((Name = nil) and (Entry and OrdinalFlag <> 0) and
          (Word(Entry and $FFFF) = Ordinal)) or
          ((Name <> nil) and (Entry and OrdinalFlag = 0) and
          ValidRva(Entry, 2) and Matches(Entry + 2, Name)) then
          Exit(PPointer(Base + IatOffset));
        Inc(TableOffset, SizeOf(PtrUInt));
        Inc(IatOffset, SizeOf(PtrUInt));
      end;
      Exit;
    end;
    Inc(Offset, SizeOf(TDelayDescriptor));
  end;
end;

function ExchangeImport(Slot: PPointer; Expected, Replacement: Pointer): Boolean;
var
  Protection, Ignored: DWORD;
begin
  Result := False;
  if (Slot = nil) or not VirtualProtect(Slot, SizeOf(Pointer),
    PAGE_READWRITE, @Protection) then Exit;
  try
    Result := System.InterlockedCompareExchangePointer(Slot^, Replacement, Expected) = Expected;
  finally
    VirtualProtect(Slot, SizeOf(Pointer), Protection, @Ignored);
  end;
end;

function InstallThemeHook(var Hook: TImportHook; Name: PAnsiChar; Ordinal: Word;
  Original, Replacement: Pointer): Boolean;
var
  Slot: PPointer;
  ImageSize: DWORD;
  Current: Pointer;
begin
  Result := False;
  if (Original = nil) or (Replacement = nil) then Exit;
  if Hook.Slot <> nil then Exit(Hook.Slot^ = Hook.Replacement);
  Slot := FindDelaySlot(ControlsModule, Name, Ordinal, ImageSize);
  if Slot = nil then Exit;
  Current := Slot^;
  if (Current = nil) or ((Current <> Original) and
    ((PtrUInt(Current) < PtrUInt(ControlsModule)) or
     (PtrUInt(Current) - PtrUInt(ControlsModule) >= ImageSize))) then Exit;
  if not ExchangeImport(Slot, Current, Replacement) then Exit;
  Hook.Slot := Slot;
  Hook.Original := Current;
  Hook.Replacement := Replacement;
  Result := True;
end;

procedure RestoreThemeHook(var Hook: TImportHook);
begin
  if Hook.Slot = nil then Exit;
  { A different owner may have replaced our slot; never overwrite it.
    Keep our record when the exchange fails and our callback remains. }
  if (Hook.Slot^ = Hook.Replacement) and
    not ExchangeImport(Hook.Slot, Hook.Replacement, Hook.Original) and
    (Hook.Slot^ = Hook.Replacement) then Exit;
  Hook := Default(TImportHook);
end;

function IsScrollClass(Name: LPCWSTR): Boolean;
begin
  Result := (Name <> nil) and
    ((lstrcmpiW(Name, 'ScrollBar') = 0) or
     (lstrcmpiW(Name, 'Explorer::ScrollBar') = 0) or
     (lstrcmpiW(Name, 'DarkMode_Explorer::ScrollBar') = 0) or
     (lstrcmpiW(Name, 'DarkMode_DarkTheme::ScrollBar') = 0));
end;

function ScrollHandleIndex(Theme: HTHEME): Integer;
var
  I: Integer;
begin
  for I := High(ScrollHandles) downto 0 do
    if ScrollHandles[I].Theme = Theme then Exit(I);
  Result := -1;
end;

procedure MarkScrollWindow(Wnd: HWND);
begin
  if (Wnd <> 0) and (GetWindowThreadProcessId(Wnd, nil) = MainThreadID) then
    SetPropW(Wnd, ScrollProperty, PolicyRevision);
end;

procedure RememberScrollTheme(Theme: HTHEME; Wnd: HWND; IsNative: Boolean);
var
  Index: Integer;
begin
  if (Theme = 0) or not CustomHookActive then Exit;
  Index := ScrollHandleIndex(Theme);
  if Index < 0 then
  begin
    Index := Length(ScrollHandles);
    SetLength(ScrollHandles, Index + 1);
  end;
  ScrollHandles[Index].Theme := Theme;
  ScrollHandles[Index].Wnd := Wnd;
  ScrollHandles[Index].Revision := PolicyRevision;
  ScrollHandles[Index].Native := IsNative;
end;

function OpenScrollTheme(Original: TThemeOpen; Wnd: HWND; Name: LPCWSTR): HTHEME;
begin
  if not HookActive or (GetCurrentThreadId <> MainThreadID) or LightDesignerContext or
    not IsScrollClass(Name) or IsLightDesignerWindow(Wnd) then Exit(Original(Wnd, Name));
  if (Wnd <> 0) and (GetWindowThreadProcessId(Wnd, nil) = MainThreadID) then
    RemovePropW(Wnd, ScrollProperty);
  if NativeScrollClass <> nil then
  begin
    Result := Original(0, NativeScrollClass);
    if Result <> 0 then
    begin
      RememberScrollTheme(Result, Wnd, True);
      MarkScrollWindow(Wnd);
      Exit;
    end;
  end;
  Result := Original(Wnd, Name);
  RememberScrollTheme(Result, Wnd, False);
end;

function IsProgressClass(Name: LPCWSTR; out Indeterminate: Boolean): Boolean;
var
  ClassList, Entry: UnicodeString;
  Sep: Integer;
begin
  Result := False;
  Indeterminate := False;
  if Name = nil then Exit;
  ClassList := Name;
  while ClassList <> '' do
  begin
    Sep := Pos(';', ClassList);
    if Sep = 0 then
    begin
      Entry := ClassList;
      ClassList := '';
    end
    else
    begin
      Entry := Copy(ClassList, 1, Sep - 1);
      Delete(ClassList, 1, Sep);
    end;
    Sep := Pos('::', Entry);
    while Sep <> 0 do
    begin
      if (Sep > 1) and
        (lstrcmpiW(PWideChar(Copy(Entry, 1, Sep - 1)), 'Indeterminate') = 0) then
        Indeterminate := True;
      Delete(Entry, 1, Sep + 1);
      Sep := Pos('::', Entry);
    end;
    if (Entry = '') or (lstrcmpiW(PWideChar(Entry), 'Progress') <> 0) then Exit(False);
    Result := True;
  end;
end;

function ProgressHandleIndex(Theme: HTHEME): Integer;
var
  I: Integer;
begin
  for I := High(ProgressHandles) downto 0 do
    if ProgressHandles[I].Theme = Theme then Exit(I);
  Result := -1;
end;

procedure RememberProgressTheme(Theme: HTHEME; Wnd: HWND; Name: LPCWSTR);
var
  Index: Integer;
  Indeterminate: Boolean;
begin
  if not ProgressHookActive or (Theme = 0) or (GetCurrentThreadId <> MainThreadID) or
    (CloseHook.Slot = nil) or
    ((BackgroundHook.Slot = nil) and (BackgroundExHook.Slot = nil)) or
    not IsProgressClass(Name, Indeterminate) then Exit;
  Index := ProgressHandleIndex(Theme);
  if Index < 0 then
  begin
    Index := Length(ProgressHandles);
    SetLength(ProgressHandles, Index + 1);
  end;
  ProgressHandles[Index].Theme := Theme;
  ProgressHandles[Index].Wnd := Wnd;
  ProgressHandles[Index].Indeterminate := Indeterminate;
end;

function OpenTrackedTheme(Original: TThemeOpen; Wnd: HWND; Name: LPCWSTR): HTHEME;
begin
  Result := OpenScrollTheme(Original, Wnd, Name);
  RememberProgressTheme(Result, Wnd, Name);
end;

function HookOpenEx(Wnd: HWND; Name: LPCWSTR; Flags: DWORD): HTHEME; stdcall;
begin
  Result := OriginalOpenEx(Wnd, Name, Flags);
  RememberProgressTheme(Result, Wnd, Name);
end;

function HookOpenForDpi(Wnd: HWND; Name: LPCWSTR; Dpi: DWORD): HTHEME; stdcall;
begin
  Result := OriginalOpenForDpi(Wnd, Name, Dpi);
  RememberProgressTheme(Result, Wnd, Name);
end;

function HookOpen(Wnd: HWND; Name: LPCWSTR): HTHEME; stdcall;
begin
  Result := OpenTrackedTheme(OriginalOpen, Wnd, Name);
end;

function HookOpenNC(Wnd: HWND; Name: LPCWSTR): HTHEME; stdcall;
begin
  Result := OpenTrackedTheme(OriginalOpenNC, Wnd, Name);
end;

function HookClose(Theme: HTHEME): HRESULT; stdcall;
var
  Index: Integer;
begin
  Result := OriginalClose(Theme);
  if (Result = S_OK) and (GetCurrentThreadId = MainThreadID) then
  begin
    Index := ScrollHandleIndex(Theme);
    if Index >= 0 then
    begin
      ScrollHandles[Index] := ScrollHandles[High(ScrollHandles)];
      SetLength(ScrollHandles, Length(ScrollHandles) - 1);
    end;
    Index := ProgressHandleIndex(Theme);
    if Index >= 0 then
    begin
      ProgressHandles[Index] := ProgressHandles[High(ProgressHandles)];
      SetLength(ProgressHandles, Length(ProgressHandles) - 1);
    end;
  end;
end;

function IsProgressWindow(Wnd: HWND): Boolean;
var
  Name: array[0..31] of WideChar;
begin
  Result := (Wnd <> 0) and
    (GetWindowThreadProcessId(Wnd, nil) = MainThreadID) and
    (GetClassNameW(Wnd, @Name[0], Length(Name)) <> 0) and
    (lstrcmpiW(@Name[0], 'msctls_progress32') = 0);
end;

function PaintTrackedProgress(Theme: HTHEME; DC: HDC; Part, State: Integer;
  const Bounds: TRect; Clip: PRect; Flags: DWORD): Boolean;
var
  Index: Integer;
  Wnd, PaintWnd, Owner: HWND;
  ProgressState: LRESULT;
  Marquee: Boolean;
begin
  Result := False;
  if not ProgressHookActive or (Theme = 0) or (GetCurrentThreadId <> MainThreadID) or
    LightDesignerContext or not (Part in [PP_BAR..PP_TRANSPARENTBARVERT]) or
    not Assigned(ProgressPartPainter) then Exit;
  PaintWnd := WindowFromDC(DC);
  Owner := PaintingProgressWindow;
  if not IsProgressWindow(Owner) then
    if IsProgressWindow(PaintWnd) then Owner := PaintWnd else Owner := 0;
  if IsLightDesignerWindow(Owner) or IsLightDesignerWindow(PaintWnd) then Exit;
  Index := ProgressHandleIndex(Theme);
  Marquee := False;
  Wnd := 0;
  if Index >= 0 then
  begin
    Wnd := ProgressHandles[Index].Wnd;
    Marquee := ProgressHandles[Index].Indeterminate;
    if IsLightDesignerWindow(Wnd) then Exit;
  end
  else if (Owner = 0) or not Assigned(GetWindowTheme) or
    (GetWindowTheme(Owner) <> Theme) then Exit;
  if Owner <> 0 then Wnd := Owner;
  if IsProgressWindow(Wnd) then
  begin
    Marquee := (GetWindowLong(Wnd, GWL_STYLE) and PBS_MARQUEE <> 0) or Marquee;
    if Part in [PP_CHUNK, PP_CHUNKVERT, PP_PULSEOVERLAY, PP_MOVEOVERLAY,
      PP_PULSEOVERLAYVERT, PP_MOVEOVERLAYVERT] then
    begin
      ProgressState := SendMessageW(Wnd, PBM_GETSTATE, 0, 0);
      if (ProgressState = PBST_ERROR) or (ProgressState = PBST_PAUSED) then Exit;
    end;
  end;
  Result := ProgressPartPainter(Theme, DC, Part, State, Bounds, Clip, Flags, Marquee);
end;

function HookBackgroundEx(Theme: HTHEME; DC: HDC; Part, State: Integer;
  const Bounds: TRect; Options: PDTBGOPTS): HRESULT; stdcall;
var
  Flags: DWORD;
  Clip: PRect;
begin
  Flags := 0;
  Clip := nil;
  if Options <> nil then
  begin
    if (Options^.dwSize <> SizeOf(DTBGOPTS)) or
      (Options^.dwFlags and not DWORD(DTBG_VALIDBITS) <> 0) or
      (Options^.dwFlags and DTBG_COMPUTINGREGION <> 0) then
      Exit(OriginalBackgroundEx(Theme, DC, Part, State, Bounds, Options));
    Flags := Options^.dwFlags;
    if Flags and DTBG_CLIPRECT <> 0 then Clip := @Options^.rcClip;
  end;
  if PaintTrackedProgress(Theme, DC, Part, State, Bounds, Clip, Flags) then Exit(S_OK);
  Result := OriginalBackgroundEx(Theme, DC, Part, State, Bounds, Options);
end;

function HookBackground(Theme: HTHEME; DC: HDC; Part, State: Integer;
  const Bounds: TRect; Clip: PRect): HRESULT; stdcall;
var
  Index: Integer;
  Wnd: HWND;
begin
  if PaintTrackedProgress(Theme, DC, Part, State, Bounds, Clip, 0) then Exit(S_OK);
  if HookActive and CustomHookActive and (GetCurrentThreadId = MainThreadID) and
    not LightDesignerContext then
  begin
    Index := ScrollHandleIndex(Theme);
    if (Index >= 0) and (ScrollHandles[Index].Revision = PolicyRevision) then
    begin
      Wnd := ScrollHandles[Index].Wnd;
      if Wnd = 0 then Wnd := WindowFromDC(DC);
      if IsLightDesignerWindow(Wnd) or IsLightDesignerWindow(WindowFromDC(DC)) then
        Exit(OriginalBackground(Theme, DC, Part, State, Bounds, Clip));
      if ScrollHandles[Index].Native then
      begin
        Result := OriginalBackground(Theme, DC, Part, State, Bounds, Clip);
        if Result = S_OK then
        begin
          MarkScrollWindow(Wnd);
          Exit;
        end;
        if Assigned(ScrollPartPainter) and
          ScrollPartPainter(DC, Part, State, Bounds, Clip) then
        begin
          MarkScrollWindow(Wnd);
          Exit(S_OK);
        end;
        Exit;
      end;
      if Assigned(ScrollPartPainter) and
        ScrollPartPainter(DC, Part, State, Bounds, Clip) then
      begin
        MarkScrollWindow(Wnd);
        Exit(S_OK);
      end;
    end;
  end;
  Result := OriginalBackground(Theme, DC, Part, State, Bounds, Clip);
end;

procedure EnableThemeHooks(ScrollFallback: Boolean);
var
  Opened, OpenedNC, Closed, Drawn, DrawnEx: Boolean;
begin
  Pointer(OriginalOpen) := GetProcAddress(ThemeModule, 'OpenThemeData');
  Pointer(OriginalOpenNC) := GetProcAddress(ThemeModule, PAnsiChar(49));
  Pointer(OriginalOpenEx) := GetProcAddress(ThemeModule, 'OpenThemeDataEx');
  Pointer(OriginalOpenForDpi) := GetProcAddress(ThemeModule, 'OpenThemeDataForDpi');
  Pointer(OriginalClose) := GetProcAddress(ThemeModule, 'CloseThemeData');
  Pointer(OriginalBackground) := GetProcAddress(ThemeModule, 'DrawThemeBackground');
  Pointer(OriginalBackgroundEx) := GetProcAddress(ThemeModule, 'DrawThemeBackgroundEx');
  Closed := InstallThemeHook(CloseHook, 'CloseThemeData', 0,
    Pointer(OriginalClose), @HookClose);
  Drawn := InstallThemeHook(BackgroundHook, 'DrawThemeBackground', 0,
    Pointer(OriginalBackground), @HookBackground);
  DrawnEx := InstallThemeHook(BackgroundExHook, 'DrawThemeBackgroundEx', 0,
    Pointer(OriginalBackgroundEx), @HookBackgroundEx);
  CustomHookActive := ScrollFallback and Closed and Drawn and Assigned(ScrollPartPainter);
  Opened := InstallThemeHook(OpenHook, 'OpenThemeData', 0,
    Pointer(OriginalOpen), @HookOpen);
  OpenedNC := InstallThemeHook(OpenNCHook, nil, 49,
    Pointer(OriginalOpenNC), @HookOpenNC);
  HookActive := ScrollFallback and (Opened or OpenedNC);
  ProgressHookActive := (Drawn or DrawnEx) and Assigned(ProgressPartPainter) and
    (Closed or Assigned(GetWindowTheme));
  if ProgressHookActive and Closed then
  begin
    InstallThemeHook(OpenExHook, 'OpenThemeDataEx', 0,
      Pointer(OriginalOpenEx), @HookOpenEx);
    InstallThemeHook(OpenForDpiHook, 'OpenThemeDataForDpi', 0,
      Pointer(OriginalOpenForDpi), @HookOpenForDpi);
  end;
end;

procedure DisableThemeHooks;
begin
  HookActive := False;
  CustomHookActive := False;
  ProgressHookActive := False;
  RestoreThemeHook(OpenForDpiHook);
  RestoreThemeHook(OpenExHook);
  RestoreThemeHook(OpenNCHook);
  RestoreThemeHook(OpenHook);
  RestoreThemeHook(BackgroundExHook);
  RestoreThemeHook(BackgroundHook);
  RestoreThemeHook(CloseHook);
  ScrollHandles := nil;
  ProgressHandles := nil;
end;

function HasLightText(Name: PWideChar; Part: Integer; State: Integer = 1): Boolean;
const
  TMT_TEXTCOLOR = 3803;
var
  Theme: HTHEME;
  Color: COLORREF;
begin
  Result := False;
  if not (Assigned(OpenThemeData) and Assigned(CloseThemeData) and
    Assigned(GetThemeColor)) then Exit;
  Theme := OpenThemeData(0, Name);
  if Theme = 0 then Exit;
  try
    Color := 0;
    Result := (GetThemeColor(Theme, Part, State, TMT_TEXTCOLOR, Color) = S_OK)
      and (GetRValue(Color) >= 160) and (GetGValue(Color) >= 160) and (GetBValue(Color) >= 160);
  finally
    CloseThemeData(Theme);
  end;
end;

function ThemeBackgroundIsDark(Theme: HTHEME; Part, State: Integer): Boolean;
var
  ScreenDC, DC: HDC;
  Bitmap: HBITMAP;
  Previous: HGDIOBJ;
  Color: COLORREF;
  R: TRect;
begin
  Result := False;
  if (Theme = 0) or not Assigned(DrawThemeBackground) then Exit;
  ScreenDC := GetDC(0);
  if ScreenDC = 0 then Exit;
  try
    DC := CreateCompatibleDC(ScreenDC);
    if DC = 0 then Exit;
    try
      Bitmap := CreateCompatibleBitmap(ScreenDC, 48, 48);
      if Bitmap = 0 then Exit;
      try
        Previous := Windows.SelectObject(DC, Bitmap);
        if Previous = 0 then Exit;
        try
          R.Left := 0;
          R.Top := 0;
          R.Right := 48;
          R.Bottom := 48;
          PatBlt(DC, 0, 0, 48, 48, WHITENESS);
          if DrawThemeBackground(Theme, DC, Part, State, R, nil) <> S_OK then Exit;
          Color := GetPixel(DC, 24, 24);
          Result := (Color <> DWORD($FFFFFFFF)) and (GetRValue(Color) < 128) and
            (GetGValue(Color) < 128) and (GetBValue(Color) < 128);
        finally
          Windows.SelectObject(DC, Previous);
        end;
      finally
        Windows.DeleteObject(Bitmap);
      end;
    finally
      DeleteDC(DC);
    end;
  finally
    ReleaseDC(0, ScreenDC);
  end;
end;

function HasDarkBackground(Name: PWideChar; Part, State: Integer): Boolean;
var
  Theme: HTHEME;
begin
  Result := False;
  if not (Assigned(OpenThemeData) and Assigned(CloseThemeData)) then Exit;
  Theme := OpenThemeData(0, Name);
  if Theme = 0 then Exit;
  try
    Result := ThemeBackgroundIsDark(Theme, Part, State);
  finally
    CloseThemeData(Theme);
  end;
end;

procedure SetAppAppearance(Dark, FollowSystem, InContrast: Boolean; Preferred: TWindowStyles);
const
  AllowDark = 1;
  ForceDark = 2;
  ForceLight = 3;
  ModernScroll: PWideChar = 'DarkMode_DarkTheme::ScrollBar';
  LegacyScroll: PWideChar = 'DarkMode_Explorer::ScrollBar';
  ExplorerScroll: PWideChar = 'Explorer::ScrollBar';
var
  PreviousMenus, PreviousHook, PreviousCustom, PreviousSystem, SystemIsDark: Boolean;
  PreviousProgress: Boolean;
  PreviousScroll: PWideChar;
begin
  if not NativeAvailable then Exit;
  Dark := Dark and not InContrast;
  ListBoxThemes := nil;
  Inc(ListBoxThemeRevision);
  PreviousMenus := UseNativeMenus;
  PreviousSystem := SystemNativeDark;
  PreviousHook := HookActive;
  PreviousCustom := CustomHookActive;
  PreviousProgress := ProgressHookActive;
  PreviousScroll := NativeScrollClass;
  SystemIsDark := SystemDark;
  SystemNativeDark := Dark and SystemIsDark and (BuildNumber >= 22000);
  if Assigned(PreferApp) then
  begin
    if InContrast then PreferApp(0)
    else if FollowSystem or (Dark and SystemIsDark) then PreferApp(AllowDark)
    else if Dark then PreferApp(ForceDark)
    else PreferApp(ForceLight);
  end
  else AllowApp(Dark and not InContrast);
  if Assigned(RefreshPolicy) then RefreshPolicy();
  if Assigned(FlushMenus) then FlushMenus();

  ActiveStyles := [];
  NativeScrollClass := nil;
  UseNativeMenus := False;
  HookActive := False;
  CustomHookActive := False;
  ProgressHookActive := False;
  if Dark then
  begin
    if BuildNumber >= 22000 then
    begin
      UseNativeMenus := SystemNativeDark and
        (HasDarkBackground('DarkMode::Menu', MENU_POPUPBACKGROUND, 0) or
         HasDarkBackground('DarkMode::Menu', MENU_POPUPBACKGROUND, 1));
      if HasLightText('DarkMode_DarkTheme::Button', BP_PUSHBUTTON) then
        ActiveStyles := ActiveStyles + (Preferred * [wsButton, wsIndicator]);
      if (wsEdit in Preferred) and HasLightText('DarkMode_DarkTheme::Edit', EP_EDITTEXT) then
        Include(ActiveStyles, wsEdit);
      if (wsCombo in Preferred) and HasDarkBackground('DarkMode_DarkTheme::ComboBox', CP_READONLY, 1) then
        Include(ActiveStyles, wsCombo);
      if (wsListBox in Preferred) and HasDarkBackground('DarkMode_DarkTheme::ListBox', LBCP_ITEM, 1) then
        Include(ActiveStyles, wsListBox);
      if (wsHeader in Preferred) and HasLightText('DarkMode_DarkTheme::Header', HP_HEADERITEM) then
        Include(ActiveStyles, wsHeader);
      if (wsTreeView in Preferred) and HasLightText('DarkMode_DarkTheme::TreeView', TVP_TREEITEM) then
        Include(ActiveStyles, wsTreeView);
      if (wsListView in Preferred) and HasLightText('DarkMode_DarkTheme::ListView', LVP_LISTITEM) then
        Include(ActiveStyles, wsListView);
      if (wsUpDown in Preferred) and
        (HasLightText('DarkMode_DarkTheme::Spin', SPNP_UP) or
         HasDarkBackground('DarkMode_DarkTheme::Spin', SPNP_UP, 1)) then
        Include(ActiveStyles, wsUpDown);
      if (wsToolBar in Preferred) and HasLightText('DarkMode_DarkTheme::Toolbar', TP_BUTTON) then
        Include(ActiveStyles, wsToolBar);
      if (wsTab in Preferred) and HasLightText('DarkMode_DarkTheme::Tab', TABP_TABITEM) then
        Include(ActiveStyles, wsTab);
      if (wsStatus in Preferred) and
        (HasLightText('DarkMode_DarkTheme::Status', SP_PANE) or
         HasDarkBackground('DarkMode_DarkTheme::Status', SP_PANE, 1)) then
        Include(ActiveStyles, wsStatus);
    end;
    if wsScrollBar in Preferred then
    begin
      if (BuildNumber >= 22000) and HasDarkBackground(ModernScroll, SBP_LOWERTRACKVERT, 1) then
      begin
        NativeScrollClass := ModernScroll;
        Include(ActiveStyles, wsScrollBar);
      end
      else if HasDarkBackground(LegacyScroll, SBP_LOWERTRACKVERT, 1) then
        NativeScrollClass := LegacyScroll
      else if HasDarkBackground(ExplorerScroll, SBP_LOWERTRACKVERT, 1) then
        NativeScrollClass := ExplorerScroll;
    end;
    EnableThemeHooks(not (wsScrollBar in ActiveStyles));
  end
  else DisableThemeHooks;
  if (PreviousMenus <> UseNativeMenus) or (PreviousSystem <> SystemNativeDark) or
    (PreviousHook <> HookActive) or
    (PreviousCustom <> CustomHookActive) or (PreviousProgress <> ProgressHookActive) or
    (PreviousScroll <> NativeScrollClass) then
  begin
    Inc(PolicyRevision);
    if PolicyRevision = 0 then Inc(PolicyRevision);
    ScrollHandles := nil;
  end;
end;

procedure ConfigureFrame(Corners: DWORD; Border, Caption, Text: TColor);
begin
  if BuildNumber < 22000 then Exit;
  FrameConfigured := True;
  CornerPreference := Corners;
  FrameColors[34] := Border;
  FrameColors[35] := Caption;
  FrameColors[36] := Text;
end;

procedure SetPopupBorder(Wnd: HWND; Dark: Boolean; Color: COLORREF);
const
  DWMWA_BORDER_COLOR = 34;
begin
  if (BuildNumber < 22000) or not Assigned(SetAttribute) then Exit;
  if not Dark then Color := DWORD($FFFFFFFF);
  SetAttribute(Wnd, DWMWA_BORDER_COLOR, @Color, SizeOf(Color));
end;

procedure SetCaptionDark(Wnd: HWND; Dark: Boolean);
const
  DWMWA_WINDOW_CORNER_PREFERENCE = 33;
  DWMWA_COLOR_DEFAULT = DWORD($FFFFFFFF);
var
  Value: BOOL;
  Attr, Setting: DWORD;
begin
  if not Supported then Exit;
  AllowWindow(Wnd, Dark);
  if not Assigned(SetAttribute) then Exit;
  Value := Dark;
  { Prefer the documented attribute; older Win10 builds may require 19. }
  if (SetAttribute(Wnd, 20, @Value, SizeOf(Value)) <> S_OK) and
    (BuildNumber < 22000) then SetAttribute(Wnd, 19, @Value, SizeOf(Value));
  if not FrameConfigured then Exit;
  if Dark then Setting := CornerPreference else Setting := 0;
  SetAttribute(Wnd, DWMWA_WINDOW_CORNER_PREFERENCE, @Setting, SizeOf(Setting));
  for Attr := Low(FrameColors) to High(FrameColors) do
  begin
    Setting := DWMWA_COLOR_DEFAULT;
    if Dark and (FrameColors[Attr] <> clDefault) then
      Setting := ColorToRGB(FrameColors[Attr]);
    SetAttribute(Wnd, Attr, @Setting, SizeOf(Setting));
  end;
end;

procedure ResetWindowAppearance(Wnd: HWND; Dark: Boolean);
begin
  if not Supported or (Wnd = 0) or
    (GetWindowThreadProcessId(Wnd, nil) <> GetCurrentThreadId) then Exit;
  MarkLightDesignerWindow(Wnd, LightDesignerContext and not Dark);
  RemovePropW(Wnd, ScrollProperty);
  AllowWindow(Wnd, Dark);
  SetWindowTheme(Wnd, nil, nil);
end;

procedure StyleWindow(Wnd: HWND; Style: TWindowStyle; Dark: Boolean);
var
  Name: PWideChar;
  Theme: HTHEME;
begin
  if not Supported or (Wnd = 0) or
    (GetWindowThreadProcessId(Wnd, nil) <> GetCurrentThreadId) then Exit;
  MarkLightDesignerWindow(Wnd, LightDesignerContext and not Dark);
  RemovePropW(Wnd, ScrollProperty);
  AllowWindow(Wnd, Dark);
  Name := nil;
  if Dark then
  begin
    if (Style in ActiveStyles) and
      (SetWindowTheme(Wnd, 'DarkMode_DarkTheme', nil) = S_OK) then Exit;
    case Style of
      wsIndicator, wsListBox:
        begin
          { Classic buttons honor the parent's text color. List boxes use
            the system highlight pair instead of Explorer's white selection. }
          SetWindowTheme(Wnd, '', '');
          Exit;
        end;
      wsEdit, wsCombo: Name := 'DarkMode_CFD';
      wsHeader: Name := 'DarkMode_ItemsView';
      wsProgress:
        if ProgressHookActive then
        begin
          if GetWindowLong(Wnd, GWL_STYLE) and PBS_MARQUEE = 0 then
            Name := 'DarkMode_Explorer';
        end
        else Name := 'DarkMode_CopyEngine';
      wsScrollBar:
        if (NativeScrollClass <> nil) and
          (lstrcmpiW(NativeScrollClass, 'Explorer::ScrollBar') = 0) then Name := 'Explorer'
        else Name := 'DarkMode_Explorer';
      wsTab: Name := nil;
      else Name := 'DarkMode_Explorer';
    end;
  end;
  if (SetWindowTheme(Wnd, Name, nil) = S_OK) and Dark and
    (Style = wsScrollBar) and (NativeScrollClass <> nil) and
    Assigned(OpenThemeData) and Assigned(CloseThemeData) then
  begin
    Theme := OpenThemeData(Wnd, 'ScrollBar');
    if Theme <> 0 then
    try
      if ThemeBackgroundIsDark(Theme, SBP_LOWERTRACKVERT, 1) then
        MarkScrollWindow(Wnd);
    finally
      CloseThemeData(Theme);
    end;
  end;
end;

procedure StyleListBox(Wnd: HWND; Dark: Boolean);
const
  ModernTheme: PWideChar = 'DarkMode_DarkTheme';
  LegacyTheme: PWideChar = 'DarkMode_Explorer';
  ExplorerTheme: PWideChar = 'Explorer';
var
  Dpi: UINT;
  Index: Integer;
  Revision: PtrUInt;
  CachedName: PWideChar;

  function FindChoice: Integer;
  var
    I: Integer;
  begin
    if Dpi <> 0 then
      for I := 0 to High(ListBoxThemes) do
        if ListBoxThemes[I].Dpi = Dpi then Exit(I);
    Result := -1;
  end;

  function TryTheme(Name: PWideChar): Boolean;
  var
    Theme: HTHEME;
  begin
    Result := False;
    if not Assigned(CloseThemeData) or
      (SetWindowTheme(Wnd, Name, nil) <> S_OK) then Exit;
    if Assigned(OriginalOpenNC) then Theme := OriginalOpenNC(Wnd, 'ScrollBar')
    else if Assigned(OpenThemeData) then Theme := OpenThemeData(Wnd, 'ScrollBar')
    else Exit;
    if Theme = 0 then Exit;
    try
      if ThemeBackgroundIsDark(Theme, SBP_LOWERTRACKVERT, 1) and
        ThemeBackgroundIsDark(Theme, SBP_UPPERTRACKVERT, 1) then
        Result := SetPropW(Wnd, ScrollFallbackProperty, 2);
    finally
      CloseThemeData(Theme);
    end;
    if Result and (Dpi <> 0) and (Revision = ListBoxThemeRevision) then
    begin
      Index := FindChoice;
      if Index < 0 then
      begin
        Index := Length(ListBoxThemes);
        SetLength(ListBoxThemes, Index + 1);
      end;
      ListBoxThemes[Index].Dpi := Dpi;
      ListBoxThemes[Index].Name := Name;
    end;
  end;

begin
  if not Supported or (Wnd = 0) or
    (GetWindowThreadProcessId(Wnd, nil) <> GetCurrentThreadId) then Exit;
  SetScrollBarFallback(Wnd, Dark);
  if Dark then
  begin
    MarkLightDesignerWindow(Wnd, False);
    RemovePropW(Wnd, ScrollProperty);
    AllowWindow(Wnd, True);
    Dpi := Win32Int.GetDpiForWindow(Wnd);
    Revision := ListBoxThemeRevision;
    Index := FindChoice;
    if Index >= 0 then
    begin
      CachedName := ListBoxThemes[Index].Name;
      if CachedName <> nil then
      begin
        if SetPropW(Wnd, ScrollFallbackProperty, 2) and
          (SetWindowTheme(Wnd, CachedName, nil) = S_OK) then Exit;
        if Revision = ListBoxThemeRevision then
        begin
          Index := FindChoice;
          if (Index >= 0) and (ListBoxThemes[Index].Name = CachedName) then
            ListBoxThemes[Index].Name := nil;
        end;
        SetScrollBarFallback(Wnd, True);
      end;
    end;
    if ((BuildNumber >= 22000) or
      (HasDarkBackground('DarkMode_DarkTheme::ListBox', LBCP_ITEM, LBPSI_SELECTED) and
       HasLightText('DarkMode_DarkTheme::ListBox', LBCP_ITEM, LBPSI_SELECTED))) and
      TryTheme(ModernTheme) then Exit;
    if TryTheme(LegacyTheme) then Exit;
    if (NativeScrollClass <> nil) and
      (lstrcmpiW(NativeScrollClass, 'Explorer::ScrollBar') = 0) and
      TryTheme(ExplorerTheme) then Exit;
  end;
  if IsWindows10 then StyleWindow(Wnd, wsExplorer, Dark)
  else StyleWindow(Wnd, wsListBox, Dark);
end;

procedure ReleaseSupport;
begin
  DisableThemeHooks;
  UseNativeMenus := False;
  SystemNativeDark := False;
  ListBoxThemes := nil;
  { Keep the libraries available if a slot could not be restored. }
  if (OpenHook.Slot <> nil) or (OpenNCHook.Slot <> nil) or
    (OpenExHook.Slot <> nil) or (OpenForDpiHook.Slot <> nil) or
    (BackgroundHook.Slot <> nil) or (BackgroundExHook.Slot <> nil) or
    (CloseHook.Slot <> nil) then Exit;
  if DwmModule <> 0 then FreeLibrary(DwmModule);
  if ThemeModule <> 0 then FreeLibrary(ThemeModule);
  if ControlsModule <> 0 then FreeLibrary(ControlsModule);
end;

initialization
  { With Interfaces first the application can outlive this unit's finalization. }
  RegisterInterfaceFinalizationHandler(@ReleaseSupport);
{$ENDIF}

end.
