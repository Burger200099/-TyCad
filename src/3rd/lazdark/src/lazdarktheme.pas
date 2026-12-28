{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkTheme;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows, Graphics, Themes, Win32Themes, LazVersion;

const
  Surface = $202020;
  StatusBarColor = $2C2C2C;
  HotEdge = $9B9B9B;
  DisabledEdge = $484848;
  Accent = $FFCD60;
  ViewBackground = $2A2A2A;
  ViewText = $F5F5F5;

var
  FieldColor, HotColor, EdgeColor, Foreground, ItemText, DisabledText: COLORREF;

type
  TArrowDirection = (adUp, adDown, adRight, adLeft);

  TThemeDpiEntry = record
    Dpi: UINT;
    Handles: array[TThemedElement] of THandle;
    TreeGlyph: THandle;
  end;

  TDarkThemeServices = class(TWin32ThemeServices)
  private
    FDpiEntries: array[0..3] of TThemeDpiEntry;
    FNextDpiEntry: Integer;
    procedure ReleaseEntry(var Entry: TThemeDpiEntry);
    procedure ClearHandles;
    function EntryForDpi(Dpi: UINT): Integer;
    function ElementTheme(DC: HDC; Element: TThemedElement): THandle;
    function TreeGlyphTheme(DC: HDC): THandle;
  protected
    procedure UnloadThemeData; override;
    function InternalColorToRGB(Details: TThemedElementDetails;
      Color: TColor): Windows.COLORREF; override;
  public
    {$if laz_major >= 5}
    function IsDarkTheme: Boolean; override;
    {$endif}
    procedure DrawElement(DC: HDC; Details: TThemedElementDetails;
      const R: TRect; ClipRect: PRect = nil); override;
    procedure DrawText(DC: HDC; Details: TThemedElementDetails;
      const S: String; R: TRect; Flags, Flags2: Cardinal); override;
  end;

var
  DarkActive: Boolean;

procedure SelectColors(Original: Boolean);
function DarkColor(Index: Integer; out Color: DWORD): Boolean;
function DarkBrush(Index: Integer): HBRUSH;
function OwnsBrush(Handle: HGDIOBJ): Boolean;
function LightColorBrush(Index: Integer): HBRUSH;
function LightSystemBrush(Handle: HBRUSH): HBRUSH;
function DarkSystemBrush(Handle: HBRUSH): HBRUSH;

procedure DrawChevron(DC: HDC; const R: TRect; Direction: TArrowDirection;
  Color: Windows.COLORREF; Size: Integer);
function DrawTreeExpandGlyph(DC: HDC; Part, State: Integer; const R: TRect;
  ClipRect: PRect): Boolean;
function DrawScrollBarElement(DC: HDC; const Details: TThemedElementDetails;
  const R: TRect; ClipRect: PRect; Dpi: Integer): Boolean;

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Types, LCLType, LCLProc, LCLResCache, Win32Int, LazUTF8, UxTheme, LazDarkNative, LazDark, Math, TmSchema;

type
  TIndicatorImage = record
    DC: HDC;
    Bitmap: HBITMAP;
    Previous: HGDIOBJ;
    Side: Integer;
    Border, Fill, Ink: COLORREF;
    Bold: Boolean;
  end;

  TIndicatorBlend = packed record
    Operation, Flags, Alpha, Format: Byte;
  end;

function BlendIndicator(DC: HDC; X, Y, Width, Height: Integer;
  Source: HDC; SourceX, SourceY, SourceWidth, SourceHeight: Integer;
  Blend: TIndicatorBlend): BOOL; stdcall; external 'msimg32.dll' name 'AlphaBlend';

var
  IndicatorImages: array[Boolean, 1..12] of TIndicatorImage;
  OriginalColors: Boolean;
  { A brush already borrowed by the LCL stays valid across palette changes. }
  Brushes: array[Boolean, 0..COLOR_FORM] of HBRUSH;
  LightBrushes: array[0..COLOR_FORM] of HBRUSH;
  LightHatches: array of record
    Color: COLORREF;
    Hatch: Integer;
    Brush: HBRUSH;
  end;

procedure SelectColors(Original: Boolean);
begin
  OriginalColors := Original;
  if Original then
  begin
    FieldColor := $383838;
    HotColor := $454545;
    EdgeColor := $646464;
    Foreground := $E0E0E0;
    ItemText := $C0C0C0;
    DisabledText := $808080;
  end
  else
  begin
    FieldColor := $2D2D2D;
    HotColor := $434343;
    EdgeColor := $525252;
    Foreground := $FFFFFF;
    ItemText := $E0E0E0;
    DisabledText := $999999;
  end;
end;

function DarkColor(Index: Integer; out Color: DWORD): Boolean;
begin
  Result := True;
  case Index of
    COLOR_MENUBAR:
      if doMatchMenuBar in GetVisualOptions then Color := StatusBarColor
      else Color := Surface;
    COLOR_FORM, COLOR_BTNFACE, COLOR_MENU, COLOR_3DLIGHT,
    COLOR_APPWORKSPACE, COLOR_SCROLLBAR: Color := Surface;
    COLOR_WINDOW, COLOR_INFOBK: Color := FieldColor;
    COLOR_WINDOWTEXT, COLOR_BTNTEXT, COLOR_INFOTEXT, COLOR_MENUTEXT,
    COLOR_CAPTIONTEXT: Color := Foreground;
    COLOR_GRAYTEXT, COLOR_INACTIVECAPTIONTEXT: Color := DisabledText;
    COLOR_WINDOWFRAME, COLOR_3DSHADOW, COLOR_ACTIVEBORDER,
    COLOR_INACTIVEBORDER: Color := EdgeColor;
    COLOR_3DHIGHLIGHT: Color := $737373;
    COLOR_3DDKSHADOW: Color := $141414;
    COLOR_HOTLIGHT: Color := Accent;
    COLOR_MENUHILIGHT: Color := HotColor;
    else Result := False; // Keep the system selection and highlight text pair.
  end;
end;

function DarkBrush(Index: Integer): HBRUSH;
var
  Color: DWORD;
  VariantIndex: Boolean;
begin
  Result := 0;
  if not DarkColor(Index, Color) then Exit;
  { The menu bar has two colors independent of the selected palette. }
  if Index = COLOR_MENUBAR then VariantIndex := Color = StatusBarColor
  else VariantIndex := OriginalColors;
  if Brushes[VariantIndex, Index] = 0 then
    Brushes[VariantIndex, Index] := CreateSolidBrush(Color);
  Result := Brushes[VariantIndex, Index];
end;

function LightColorBrush(Index: Integer): HBRUSH;
var
  NativeIndex: Integer;
begin
  NativeIndex := Index;
  if NativeIndex = COLOR_FORM then NativeIndex := COLOR_BTNFACE;
  Result := Windows.GetSysColorBrush(NativeIndex);
  if (Index >= 0) and (Index <= COLOR_FORM) then LightBrushes[Index] := Result;
end;

function DarkSystemBrush(Handle: HBRUSH): HBRUSH;
var
  Index: Integer;
  Brush: HBRUSH;
begin
  Result := Handle;
  if Handle = 0 then Exit;
  for Index := 0 to COLOR_FORM do
    if LightBrushes[Index] = Handle then
    begin
      Brush := DarkBrush(Index);
      if Brush <> 0 then Exit(Brush);
    end;
end;

function LightSystemBrush(Handle: HBRUSH): HBRUSH;
var
  VariantIndex: Boolean;
  Index, ColorIndex, Hatch: Integer;
  Item: TResourceCacheItem;
  Desc: TBlockResourceCacheDescriptor;
  LogBrush: ^LCLType.TLogBrush;
  Color: COLORREF;
begin
  Result := Handle;
  if Handle = 0 then Exit;
  for VariantIndex := False to True do
    for Index := 0 to COLOR_FORM do
      if Brushes[VariantIndex, Index] = Handle then
        Exit(LightColorBrush(Index));
  if Windows.GetObjectType(Handle) <> OBJ_BRUSH then Exit;
  BrushResourceCache.Lock;
  try
    Item := BrushResourceCache.FindItem(Handle);
    if (Item = nil) or (Item.FirstDescriptor = nil) then Exit;
    Desc := TBlockResourceCacheDescriptor(Item.FirstDescriptor);
    LogBrush := Desc.Data;
    if (LogBrush = nil) or (LogBrush^.lbStyle <> BS_HATCHED) then Exit;
    ColorIndex := SysColorToSysColorIndex(TColor(LogBrush^.lbColor));
    if ColorIndex < 0 then Exit;
    if ColorIndex = COLOR_FORM then ColorIndex := COLOR_BTNFACE;
    Hatch := Integer(LogBrush^.lbHatch);
    Color := Windows.GetSysColor(ColorIndex);
    for Index := 0 to High(LightHatches) do
      if (LightHatches[Index].Color = Color) and (LightHatches[Index].Hatch = Hatch) then
        Exit(LightHatches[Index].Brush);
    Result := Windows.CreateHatchBrush(Hatch, Color);
    if Result = 0 then Exit(Handle);
    Index := Length(LightHatches);
    SetLength(LightHatches, Index + 1);
    LightHatches[Index].Color := Color;
    LightHatches[Index].Hatch := Hatch;
    LightHatches[Index].Brush := Result;
  finally
    BrushResourceCache.Unlock;
  end;
end;

function OwnsBrush(Handle: HGDIOBJ): Boolean;
var
  Index: Integer;
begin
  if Handle <> 0 then
    for Index := 0 to COLOR_FORM do
      if (Handle = Brushes[False, Index]) or (Handle = Brushes[True, Index]) then Exit(True);
  Result := False;
end;

procedure ReleaseIndicatorImage(var Image: TIndicatorImage);
begin
  if Image.DC <> 0 then
  begin
    if Image.Previous <> 0 then Windows.SelectObject(Image.DC, Image.Previous);
    DeleteDC(Image.DC);
  end;
  if Image.Bitmap <> 0 then Windows.DeleteObject(Image.Bitmap);
  Image := Default(TIndicatorImage);
end;

procedure ReleaseBrushes;
var
  Index: Integer;
  Original: Boolean;
begin
  for Original := False to True do
    for Index := 1 to 12 do ReleaseIndicatorImage(IndicatorImages[Original, Index]);
  for Original := False to True do
    for Index := 0 to COLOR_FORM do
      if Brushes[Original, Index] <> 0 then Windows.DeleteObject(Brushes[Original, Index]);
  for Index := 0 to High(LightHatches) do Windows.DeleteObject(LightHatches[Index].Brush);
  LightHatches := nil;
end;

{$if laz_major >= 5}
function TDarkThemeServices.IsDarkTheme: Boolean;
begin
  Result := DarkActive and not LightDesignerContext;
end;
{$endif}

function TDarkThemeServices.InternalColorToRGB(Details: TThemedElementDetails;
  Color: TColor): Windows.COLORREF;
begin
  if DarkActive then Result := Graphics.ColorToRGB(Color)
  else Result := inherited;
end;

procedure TDarkThemeServices.ReleaseEntry(var Entry: TThemeDpiEntry);
var
  Element: TThemedElement;
begin
  if Entry.TreeGlyph <> 0 then CloseThemeData(Entry.TreeGlyph);
  for Element in TThemedElement do
    if Entry.Handles[Element] <> 0 then CloseThemeData(Entry.Handles[Element]);
  Entry := Default(TThemeDpiEntry);
end;

procedure TDarkThemeServices.ClearHandles;
var
  I: Integer;
begin
  for I := Low(FDpiEntries) to High(FDpiEntries) do ReleaseEntry(FDpiEntries[I]);
  FNextDpiEntry := Low(FDpiEntries);
end;

function TDarkThemeServices.EntryForDpi(Dpi: UINT): Integer;
var
  I: Integer;
begin
  for I := Low(FDpiEntries) to High(FDpiEntries) do
    if FDpiEntries[I].Dpi = Dpi then Exit(I);
  Result := FNextDpiEntry;
  Inc(FNextDpiEntry);
  if FNextDpiEntry > High(FDpiEntries) then FNextDpiEntry := Low(FDpiEntries);
  ReleaseEntry(FDpiEntries[Result]);
  FDpiEntries[Result].Dpi := Dpi;
end;

procedure TDarkThemeServices.UnloadThemeData;
begin
  ClearHandles;
  inherited;
end;

function PaintDpi(DC: HDC): UINT;
var
  Wnd: HWND;
begin
  Result := 0;
  if GetDeviceCaps(DC, TECHNOLOGY) = DT_RASDISPLAY then
  begin
    Wnd := WindowFromDC(DC);
    if Wnd = 0 then Wnd := PaintingControlWindow;
    if Wnd <> 0 then Result := Win32Int.GetDpiForWindow(Wnd);
  end;
  if Result = 0 then Result := GetDeviceCaps(DC, LOGPIXELSX);
  if Result = 0 then Result := 96;
end;

function TDarkThemeServices.ElementTheme(DC: HDC; Element: TThemedElement): THandle;
var
  Name: PWideChar;
  Dpi: UINT;
  Index: Integer;
begin
  case Element of
    teEdit:
      if wsEdit in NativeStyles then Name := 'DarkMode_DarkTheme::Edit'
      else Name := 'DarkMode_CFD::Edit';
    teButton:
      if wsButton in NativeStyles then Name := 'DarkMode_DarkTheme::Button'
      else Name := 'DarkMode_Explorer::Button';
    teTreeview: Name := 'DarkMode_Explorer::TreeView';
    teListView:
      if wsListView in NativeStyles then Name := 'DarkMode_DarkTheme::ListView'
      else Exit(0);
    teHeader:
      if wsHeader in NativeStyles then Name := 'DarkMode_DarkTheme::Header'
      else Exit(0);
    teTab:
      if wsTab in NativeStyles then Name := 'DarkMode_DarkTheme::Tab'
      else Exit(0);
    teSpin:
      if wsUpDown in NativeStyles then Name := 'DarkMode_DarkTheme::Spin'
      else Exit(0);
    teToolBar:
      if wsToolBar in NativeStyles then Name := 'DarkMode_DarkTheme::Toolbar'
      else Exit(0);
    teScrollBar:
      begin
        Name := ScrollThemeName;
        if Name = nil then Exit(0);
      end;
    teStatus:
      if wsStatus in NativeStyles then Name := 'DarkMode_DarkTheme::Status'
      else Exit(0);
    teProgress: Name := 'Progress';
    teComboBox:
      if wsCombo in NativeStyles then Name := 'DarkMode_DarkTheme::ComboBox'
      else Name := 'DarkMode_CFD::ComboBox';
    else Exit(0);
  end;
  Dpi := PaintDpi(DC);
  Index := EntryForDpi(Dpi);
  with FDpiEntries[Index] do
  begin
    if Handles[Element] = 0 then
      Handles[Element] := Win32Int.OpenThemeDataForDpi(0, Name, Dpi);
    Result := Handles[Element];
  end;
end;

function TDarkThemeServices.TreeGlyphTheme(DC: HDC): THandle;
var
  Dpi: UINT;
  Index: Integer;
begin
  Dpi := PaintDpi(DC);
  Index := EntryForDpi(Dpi);
  with FDpiEntries[Index] do
  begin
    if TreeGlyph = 0 then
      TreeGlyph := Win32Int.OpenThemeDataForDpi(0, 'DarkMode_Explorer::TreeView', Dpi);
    Result := TreeGlyph;
  end;
end;

procedure DrawChevron(DC: HDC; const R: TRect; Direction: TArrowDirection;
  Color: Windows.COLORREF; Size: Integer);
var
  I, X, Y, Delta, Weight: Integer;
  Line: TRect;
  Old: COLORREF;
begin
  if Size < 1 then Exit;
  if Direction in [adLeft, adRight] then
  begin
    if (R.Height < 2 * Size + 1) or (R.Width < Size + 2) then Exit;
  end
  else if (R.Width < 2 * Size + 1) or (R.Height < Size + 2) then Exit;
  X := (R.Left + R.Right) div 2;
  Y := (R.Top + R.Bottom) div 2;
  Weight := (Size + 1) div 2;
  Old := SetDCBrushColor(DC, Color);
  for I := -Size to Size do
  begin
    Delta := Abs(I) - Size div 2;
    if Direction in [adDown, adRight] then Delta := -Delta;
    Dec(Delta, Weight div 2);
    if Direction in [adLeft, adRight] then
      Line := Types.Rect(X + Delta, Y + I, X + Delta + Weight, Y + I + 1)
    else Line := Types.Rect(X + I, Y + Delta, X + I + 1, Y + Delta + Weight);
    Windows.FillRect(DC, Line, GetStockObject(18)); // DC_BRUSH
  end;
  SetDCBrushColor(DC, Old);
end;

function DrawTreeExpandGlyph(DC: HDC; Part, State: Integer; const R: TRect;
  ClipRect: PRect): Boolean;
var
  Saved, Size: Integer;
  Direction: TArrowDirection;
  Ink: COLORREF;
begin
  Result := False;
  if not (Part in [TVP_GLYPH, TVP_HOTGLYPH]) or
    not (State in [GLPS_CLOSED, GLPS_OPENED]) then Exit;
  if IsRectEmpty(R) then Exit(True);
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
    if ClipRect <> nil then
      IntersectClipRect(DC, ClipRect^.Left, ClipRect^.Top,
        ClipRect^.Right, ClipRect^.Bottom);
    if State = GLPS_OPENED then Direction := adDown
    else Direction := adRight;
    if Part = TVP_HOTGLYPH then Ink := Foreground
    else Ink := ItemText;
    Size := Min(Max(1, MulDiv(3, PaintDpi(DC), 96)),
      (Min(R.Width, R.Height) - 1) div 2);
    DrawChevron(DC, R, Direction, Ink, Size);
    Result := True;
  finally
    RestoreDC(DC, Saved);
  end;
end;

function DrawScrollBarElement(DC: HDC; const Details: TThemedElementDetails;
  const R: TRect; ClipRect: PRect; Dpi: Integer): Boolean;
var
  Saved, State, Inset, Size: Integer;
  Bounds: TRect;
  Fill, Ink: COLORREF;
  Direction: TArrowDirection;

  procedure FillBounds(const B: TRect; Color: COLORREF);
  begin
    SetDCBrushColor(DC, Color);
    Windows.FillRect(DC, B, GetStockObject(18));
  end;

begin
  Result := False;
  if (Details.Element <> teScrollBar) or
    (Details.Part < 0) or (Details.Part > SBP_SIZEBOX) then Exit;
  if (Details.Part = SBP_ARROWBTN) and
    ((Details.State < 1) or (Details.State > 20)) then Exit;
  if IsRectEmpty(R) then Exit(True);
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
    if ClipRect <> nil then
      IntersectClipRect(DC, ClipRect^.Left, ClipRect^.Top,
        ClipRect^.Right, ClipRect^.Bottom);
    if Dpi <= 0 then Dpi := 96;
    State := Details.State;
    case Details.Part of
      SBP_ARROWBTN:
        begin
          if State > 16 then
          begin
            Size := State - 17;
            State := 2;
          end
          else
          begin
            Size := (State - 1) div 4;
            State := (State - 1) mod 4 + 1;
          end;
          case Size of
            0: Direction := adUp;
            1: Direction := adDown;
            2: Direction := adLeft;
            else Direction := adRight;
          end;
          Fill := Surface;
          Ink := ItemText;
          case State of
            2: Fill := HotColor;
            3: Fill := EdgeColor;
            4: Ink := DisabledText;
          end;
          FillBounds(R, Fill);
          Size := Min(Max(1, MulDiv(3, Dpi, 96)),
            (Min(R.Width, R.Height) - 2) div 2);
          DrawChevron(DC, R, Direction, Ink, Size);
        end;
      SBP_THUMBBTNHORZ, SBP_THUMBBTNVERT:
        begin
          FillBounds(R, Surface);
          Bounds := R;
          if Details.Part = SBP_THUMBBTNHORZ then
          begin
            Inset := Min(Max(1, MulDiv(2, Dpi, 96)), (R.Height - 1) div 2);
            InflateRect(Bounds, 0, -Inset);
          end
          else
          begin
            Inset := Min(Max(1, MulDiv(2, Dpi, 96)), (R.Width - 1) div 2);
            InflateRect(Bounds, -Inset, 0);
          end;
          case State of
            2: Fill := $898989;
            3: Fill := $A0A0A0;
            4: Fill := DisabledEdge;
            else Fill := $6B6B6B;
          end;
          FillBounds(Bounds, Fill);
        end;
      SBP_LOWERTRACKHORZ, SBP_UPPERTRACKHORZ,
      SBP_LOWERTRACKVERT, SBP_UPPERTRACKVERT:
        if State = 3 then FillBounds(R, HotColor)
        else FillBounds(R, Surface);
      SBP_GRIPPERHORZ, SBP_GRIPPERVERT: ;
      else FillBounds(R, Surface);
    end;
    Result := True;
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure DrawSpin(DC: HDC; const Details: TThemedElementDetails; const R: TRect);
var
  Fill: Integer;
  Ink, Edge: COLORREF;
begin
  Fill := COLOR_WINDOW;
  Ink := ItemText;
  Edge := EdgeColor;
  case Details.State of
    UPS_DISABLED:
      begin
        Fill := COLOR_BTNFACE;
        Ink := DisabledText;
        Edge := DisabledEdge;
      end;
    UPS_HOT, UPS_PRESSED:
      begin
        if Details.State = UPS_HOT then Fill := COLOR_MENUHILIGHT;
        Ink := Foreground;
        Edge := HotEdge;
      end;
  end;
  Windows.FillRect(DC, R, DarkBrush(Fill));
  SetDCBrushColor(DC, Edge);
  Windows.FrameRect(DC, R, GetStockObject(18));
  DrawChevron(DC, R, TArrowDirection(Details.Part - SPNP_UP), Ink, MulDiv(3, PaintDpi(DC), 96));
end;

{ Explorer can return a light toolbar highlight even for a dark theme
  handle. Let the LCL position the caption and icon over our state fill. }
procedure DrawToolButton(DC: HDC; const Details: TThemedElementDetails;
  const R: TRect; ClipRect: PRect);
var
  Saved, Dpi, Corner, X, Y, I, Half: Integer;
  Fill, Glyph: HBRUSH;
  Line: TRect;
  Checked: Boolean;
begin
  Checked := Details.State in [TS_CHECKED, TS_HOTCHECKED];
  case Details.State of
    TS_HOT: Fill := DarkBrush(COLOR_MENUHILIGHT);
    TS_CHECKED, TS_HOTCHECKED: Fill := GetStockObject(18); // DC_BRUSH
    TS_PRESSED: Fill := DarkBrush(COLOR_WINDOW);
    else Fill := 0;
  end;
  if (Fill = 0) and (Details.Part <> TP_SPLITBUTTONDROPDOWN) then Exit;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
    if ClipRect <> nil then
      IntersectClipRect(DC, ClipRect^.Left, ClipRect^.Top, ClipRect^.Right, ClipRect^.Bottom);
    Dpi := PaintDpi(DC);
    if Fill <> 0 then
    begin
      if Checked then
      begin
        SelectObject(DC, GetStockObject(19)); // DC_PEN
        SetDCPenColor(DC, Accent);
        SetDCBrushColor(DC, $626262);
      end
      else SelectObject(DC, GetStockObject(NULL_PEN));
      SelectObject(DC, Fill);
      if doRoundedTools in GetVisualOptions then Corner := MulDiv(6, Dpi, 96)
      else if Checked then Corner := MulDiv(4, Dpi, 96)
      else Corner := 0;
      if Corner > 0 then
        Windows.RoundRect(DC, R.Left, R.Top, R.Right, R.Bottom, Corner, Corner)
      else Windows.FillRect(DC, R, Fill);
    end;
    if Details.Part = TP_SPLITBUTTONDROPDOWN then
    begin
      if Details.State = TS_DISABLED then Glyph := DarkBrush(COLOR_GRAYTEXT)
      else Glyph := DarkBrush(COLOR_BTNTEXT);
      if (R.Width < 3) or (R.Height < 2) then Exit;
      Half := MulDiv(3, Dpi, 96);
      if Half > (R.Width - 1) div 2 then Half := (R.Width - 1) div 2;
      if Half >= R.Height then Half := R.Height - 1;
      X := R.Left + (R.Width - 1) div 2;
      Y := R.Top + (R.Height - Half - 1) div 2;
      for I := 0 to Half do
      begin
        Line := Types.Rect(X - Half + I, Y + I, X + Half - I + 1, Y + I + 1);
        Windows.FillRect(DC, Line, Glyph);
      end;
    end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

{ AnchorDocking uses window parts for its speed buttons. Size the glyph to
  the actual button bounds, including on narrow vertical dock headers. }
procedure DrawCaptionPart(DC: HDC; const Details: TThemedElementDetails;
  const R: TRect; Clip: PRect);
var
  Saved, X, Y, Half, Weight, I: Integer;
  Ink, Back: HBRUSH;
  Box: TRect;
begin
  if IsRectEmpty(R) then Exit;
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
    if Clip <> nil then IntersectClipRect(DC, Clip^.Left, Clip^.Top, Clip^.Right, Clip^.Bottom);
    Back := DarkBrush(COLOR_BTNFACE);
    if Details.Part in [WP_SMALLCAPTION, WP_SMALLFRAMEBOTTOM] then
    begin
      if Details.Part = WP_SMALLFRAMEBOTTOM then Back := DarkBrush(COLOR_WINDOW)
      else if Details.State = CS_ACTIVE then Back := DarkBrush(COLOR_MENUHILIGHT);
      Windows.FillRect(DC, R, Back);
      Exit;
    end;
    if Details.State >= CBS_DISABLED then Ink := DarkBrush(COLOR_GRAYTEXT)
    else Ink := DarkBrush(COLOR_BTNTEXT);
    case Details.State of
      CBS_HOT: Back := DarkBrush(COLOR_MENUHILIGHT);
      CBS_PUSHED: Back := DarkBrush(COLOR_WINDOW);
    end;
    Windows.FillRect(DC, R, Back);
    Half := R.Width;
    if R.Height < Half then Half := R.Height;
    Half := Half div 4;
    if Half < 1 then Exit;
    Weight := 1 + Half div 6;
    X := (R.Left + R.Right - Weight) div 2;
    Y := (R.Top + R.Bottom - Weight) div 2;
    Box := Types.Rect(X-Half, Y-Half, X+Half+Weight, Y+Half+Weight);
    case Details.Part of
      WP_CLOSEBUTTON, WP_SMALLCLOSEBUTTON, WP_MDICLOSEBUTTON:
        for I := -Half to Half do
        begin
          Windows.FillRect(DC, Types.Rect(X+I, Y+I, X+I+Weight, Y+I+Weight), Ink);
          Windows.FillRect(DC, Types.Rect(X+I, Y-I, X+I+Weight, Y-I+Weight), Ink);
        end;
      WP_MINBUTTON, WP_MDIMINBUTTON:
        Windows.FillRect(DC, Types.Rect(Box.Left, Y+Weight, Box.Right, Y+2*Weight), Ink);
      WP_RESTOREBUTTON, WP_MDIRESTOREBUTTON:
        begin
          Inc(Box.Left, 2*Weight);
          Dec(Box.Bottom, 2*Weight);
          Windows.FrameRect(DC, Box, Ink);
          OffsetRect(Box, -2*Weight, 2*Weight);
          Windows.FillRect(DC, Box, Back);
          Windows.FrameRect(DC, Box, Ink);
        end;
      WP_MAXBUTTON: Windows.FrameRect(DC, Box, Ink);
    end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure DrawNativeCheckBoxMark(Theme: HTHEME; DC: HDC; State: Integer;
  const Bounds: TRect; ClipRect: PRect);
var
  Image: Graphics.TBitmap;
  ImageDC: HDC;
  ImageBounds, Interior, PaintBounds: TRect;
  Size, MarkLeft, MarkTop, Radius, Coverage: Double;
  Width, Height, Inset, X, Y, SavedDC: Integer;
  Fill, Ink, Pixel: COLORREF;

  function Contrast(Color: COLORREF): Integer;
  begin
    Result := Abs(Integer(GetRValue(Color)) - GetRValue(Fill)) +
             Abs(Integer(GetGValue(Color)) - GetGValue(Fill)) +
             Abs(Integer(GetBValue(Color)) - GetBValue(Fill));
  end;

  function SegmentDistanceSquared(PX, PY, AX, AY, BX, BY: Double): Double;
  var
    DX, DY, Position: Double;
  begin
    DX := BX - AX;
    DY := BY - AY;
    Position := EnsureRange(((PX - AX) * DX + (PY - AY) * DY) / (Sqr(DX) + Sqr(DY)), 0.0, 1.0);
    Result := Sqr(PX - AX - Position * DX) + Sqr(PY - AY - Position * DY);
  end;

  function MarkCoverage(PX, PY: Double): Double;
  var
    Distance: Double;
  begin
    PX := (PX - MarkLeft) / Size;
    PY := (PY - MarkTop) / Size;
    Distance := Sqrt(Min(SegmentDistanceSquared(PX, PY, 0.27, 0.55, 0.39, 0.68),
                        SegmentDistanceSquared(PX, PY, 0.39, 0.68, 0.74, 0.33))) * Size;
    Result := EnsureRange(Radius + 0.5 - Distance, 0.0, 1.0);
  end;

begin
  Width := Bounds.Right - Bounds.Left;
  Height := Bounds.Bottom - Bounds.Top;
  if Min(Width, Height) < 9 then Exit;
  Inset := Max(2, Min(Width, Height) div 5);
  ImageBounds := Types.Rect(0, 0, Width, Height);
  Interior := Types.Rect(Inset, Inset, Width - Inset, Height - Inset);
  PaintBounds := Bounds;
  if (ClipRect <> nil) and not Windows.IntersectRect(PaintBounds, PaintBounds, ClipRect^) then Exit;

  Image := Graphics.TBitmap.Create;
  try
    Image.PixelFormat := pf32bit;
    Image.SetSize(Width, Height);
    ImageDC := Image.Canvas.Handle;
    if DrawThemeBackground(Theme, ImageDC, BP_CHECKBOX, State, ImageBounds, nil) <> S_OK then Exit;
    Fill := GetPixel(ImageDC, Width div 2, Interior.Top);
    if (Fill = CLR_INVALID) or (Fill <> GetPixel(ImageDC, Width div 2, Interior.Bottom - 1)) or
       (Fill <> GetPixel(ImageDC, Interior.Left, Height div 2)) or
       (Fill <> GetPixel(ImageDC, Interior.Right - 1, Height div 2)) then Exit;

    Ink := Fill;
    for Y := Interior.Top to Interior.Bottom - 1 do
      for X := Interior.Left to Interior.Right - 1 do
      begin
        Pixel := GetPixel(ImageDC, X, Y);
        if (Pixel <> CLR_INVALID) and (Contrast(Pixel) > Contrast(Ink)) then
          Ink := Pixel;
      end;
    if Ink = Fill then Exit;

    SavedDC := SaveDC(DC);
    if SavedDC = 0 then Exit;
    try
      IntersectClipRect(DC, PaintBounds.Left, PaintBounds.Top, PaintBounds.Right, PaintBounds.Bottom);
      Size := Min(Width, Height);
      MarkLeft := (Width - Size) / 2;
      MarkTop := (Height - Size) / 2;
      Radius := Size * 0.075;
      for Y := Interior.Top to Interior.Bottom - 1 do
        for X := Interior.Left to Interior.Right - 1 do
        begin
          Coverage := MarkCoverage(X + 0.5, Y + 0.5);
          Pixel := RGB(Round(GetRValue(Fill) + (Integer(GetRValue(Ink)) - GetRValue(Fill)) * Coverage),
                      Round(GetGValue(Fill) + (Integer(GetGValue(Ink)) - GetGValue(Fill)) * Coverage),
                      Round(GetBValue(Fill) + (Integer(GetBValue(Ink)) - GetBValue(Fill)) * Coverage));
          SetPixelV(DC, Bounds.Left + X, Bounds.Top + Y, Pixel);
        end;
    finally
      RestoreDC(DC, SavedDC);
    end;
  finally
    Image.Free;
  end;
end;

function DrawLegacyIndicator(DC: HDC; const Details: TThemedElementDetails;
  const R: TRect; ClipRect: PRect): Boolean;
const
  Samples = 4;
  SampleCount = Samples * Samples;
var
  Bounds, Visible: TRect;
  Side, X, Y, SX, SY, Red, Green, Blue, Outside, Saved, State: Integer;
  PX, PY, Stroke, MarkRadius: Double;
  Radio, Checked, Mixed, Disabled, Bold: Boolean;
  Border, Fill, Ink, Pixel: COLORREF;
  Image: ^TIndicatorImage;
  Info: Windows.TBitmapInfo;
  Bits: Pointer;
  Dest: PDWORD;
  Blend: TIndicatorBlend;

  function InsideShape(AX, AY, Inset: Double): Boolean;
  var
    DX, DY, Radius: Double;
  begin
    if Radio then
      Exit(Sqr(AX - 0.5) + Sqr(AY - 0.5) <= Sqr(0.5 - Inset));
    Radius := Max(0.0, 0.17 - Inset);
    DX := Max(Abs(AX - 0.5) - (0.5 - Inset - Radius), 0.0);
    DY := Max(Abs(AY - 0.5) - (0.5 - Inset - Radius), 0.0);
    Result := Sqr(DX) + Sqr(DY) <= Sqr(Radius);
  end;

  function SegmentDistanceSquared(AX, AY, X1, Y1, X2, Y2: Double): Double;
  var
    DX, DY, T: Double;
  begin
    DX := X2 - X1;
    DY := Y2 - Y1;
    T := EnsureRange(((AX - X1) * DX + (AY - Y1) * DY) /
      (Sqr(DX) + Sqr(DY)), 0.0, 1.0);
    Result := Sqr(AX - X1 - T * DX) + Sqr(AY - Y1 - T * DY);
  end;

  function SampleColor(AX, AY: Double): COLORREF;
  begin
    if not InsideShape(AX, AY, 0) then Exit(CLR_INVALID);
    if not InsideShape(AX, AY, Stroke) then Exit(Border);
    Result := Fill;
    if Radio then
    begin
      if Checked and (Sqr(AX - 0.5) + Sqr(AY - 0.5) <= Sqr(0.23)) then
        Result := Ink;
    end
    else if Mixed then
    begin
      if SegmentDistanceSquared(AX, AY, 0.28, 0.5, 0.72, 0.5) <= Sqr(MarkRadius) then
        Result := Ink;
    end
    else if Checked then
      if Min(SegmentDistanceSquared(AX, AY, 0.25, 0.51, 0.43, 0.69),
        SegmentDistanceSquared(AX, AY, 0.43, 0.69, 0.76, 0.32)) <= Sqr(MarkRadius) then
        Result := Ink;
  end;

begin
  Result := False;
  if (Details.Element <> teButton) or
    not (Details.Part in [BP_CHECKBOX, BP_RADIOBUTTON]) then Exit;
  Radio := Details.Part = BP_RADIOBUTTON;
  if (Details.State < 1) or (Details.State > CBS_MIXEDDISABLED) or
    (Radio and (Details.State > RBS_CHECKEDDISABLED)) then Exit;
  if IsRectEmpty(R) then Exit(True);
  State := (Details.State - 1) mod 4;
  Checked := (Details.State >= CBS_CHECKEDNORMAL) and
    (Details.State <= CBS_CHECKEDDISABLED);
  Mixed := not Radio and (Details.State >= CBS_MIXEDNORMAL);
  Disabled := State = 3;

  Side := Min(Min(R.Width, R.Height), 256);
  Bounds := Types.Rect(R.Left + (R.Width - Side) div 2,
    R.Top + (R.Height - Side) div 2, 0, 0);
  Bounds.Right := Bounds.Left + Side;
  Bounds.Bottom := Bounds.Top + Side;
  Visible := Bounds;
  if (ClipRect <> nil) and not Windows.IntersectRect(Visible, Bounds, ClipRect^) then
    Exit(True);

  Stroke := Min(0.25, Max(1.0 / Side, 1.0 / 13.0));
  MarkRadius := Max(0.5 / Side, 0.055);
  Bold := doBoldCheckBoxMark in GetVisualOptions;
  if Bold then MarkRadius := Max(MarkRadius, 0.075);
  Border := HotEdge;
  Fill := FieldColor;
  Ink := Accent;
  case State of
    1: begin Border := ItemText; Fill := HotColor; end;
    2: begin Border := DisabledText; Fill := Surface; end;
    3: begin Border := EdgeColor; Fill := Surface; Ink := DisabledText; end;
  end;
  if Checked or Mixed then
  begin
    if not Disabled then
    begin
      Border := Accent;
      case State of
        1: Border := RGB(132, 218, 255);
        2: Border := RGB(75, 171, 224);
      end;
    end;
    if Radio then
    begin
      if not Disabled then Ink := Border;
      Stroke := Min(0.25, Max(1.0 / Side, 0.13));
    end
    else
    begin
      if Disabled then Fill := DisabledEdge else Fill := Border;
      Ink := Surface;
      if Disabled then Ink := DisabledText;
    end;
  end;

  Image := @IndicatorImages[Radio, Details.State];
  if (Image^.DC = 0) or (Image^.Side <> Side) or
    (Image^.Border <> Border) or (Image^.Fill <> Fill) or
    (Image^.Ink <> Ink) or (Image^.Bold <> Bold) then
  begin
    ReleaseIndicatorImage(Image^);
    Image^.DC := CreateCompatibleDC(DC);
    if Image^.DC = 0 then Exit;
    Info := Default(Windows.TBitmapInfo);
    Info.bmiHeader.biSize := SizeOf(Info.bmiHeader);
    Info.bmiHeader.biWidth := Side;
    Info.bmiHeader.biHeight := -Side;
    Info.bmiHeader.biPlanes := 1;
    Info.bmiHeader.biBitCount := 32;
    Info.bmiHeader.biCompression := BI_RGB;
    Bits := nil;
    Image^.Bitmap := CreateDIBSection(DC, Info, DIB_RGB_COLORS, Bits, 0, 0);
    if (Image^.Bitmap = 0) or (Bits = nil) then
    begin
      ReleaseIndicatorImage(Image^);
      Exit;
    end;
    Image^.Previous := Windows.SelectObject(Image^.DC, Image^.Bitmap);
    if Image^.Previous = 0 then
    begin
      ReleaseIndicatorImage(Image^);
      Exit;
    end;
    Dest := PDWORD(Bits);
    for Y := 0 to Side - 1 do
      for X := 0 to Side - 1 do
      begin
        Red := 0;
        Green := 0;
        Blue := 0;
        Outside := 0;
        for SY := 0 to Samples - 1 do
          for SX := 0 to Samples - 1 do
          begin
            PX := (X + (SX + 0.5) / Samples) / Side;
            PY := (Y + (SY + 0.5) / Samples) / Side;
            Pixel := SampleColor(PX, PY);
            if Pixel = CLR_INVALID then Inc(Outside)
            else
            begin
              Inc(Red, GetRValue(Pixel));
              Inc(Green, GetGValue(Pixel));
              Inc(Blue, GetBValue(Pixel));
            end;
          end;
        Dest^ := (DWORD(((SampleCount - Outside) * 255 + SampleCount div 2) div SampleCount) shl 24) or
          (DWORD((Red + SampleCount div 2) div SampleCount) shl 16) or
          (DWORD((Green + SampleCount div 2) div SampleCount) shl 8) or
          DWORD((Blue + SampleCount div 2) div SampleCount);
        Inc(Dest);
      end;
    Image^.Side := Side;
    Image^.Border := Border;
    Image^.Fill := Fill;
    Image^.Ink := Ink;
    Image^.Bold := Bold;
  end;

  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, Visible.Left, Visible.Top, Visible.Right, Visible.Bottom);
    Blend.Operation := 0;
    Blend.Flags := 0;
    Blend.Alpha := 255;
    Blend.Format := 1;
    Result := BlendIndicator(DC, Bounds.Left, Bounds.Top, Side, Side,
      Image^.DC, 0, 0, Side, Side, Blend);
  finally
    RestoreDC(DC, Saved);
  end;
end;


function PaintProgressPart(Theme: THandle; DC: HDC; Part, State: Integer;
  const Bounds: TRect; Clip: PRect; Flags: DWORD; Marquee: Boolean): Boolean; forward;

procedure TDarkThemeServices.DrawElement(DC: HDC; Details: TThemedElementDetails;
  const R: TRect; ClipRect: PRect);
var
  ThemeHandle: THandle;
  Bounds: TRect;
  Fill, Saved: Integer;
  Direction: TArrowDirection;
begin
  if DarkActive and not LightDesignerContext and IsWindows10 and
    DrawLegacyIndicator(DC, Details, R, ClipRect) then Exit;
  if DarkActive and not LightDesignerContext and ThemesEnabled then
  begin
    if (Details.Element = teProgress) and
      PaintProgressPart(ElementTheme(DC, teProgress), DC, Details.Part,
        Details.State, R, ClipRect, 0, False) then Exit;
    if (Details.Element = teTreeview) and
      (Details.Part in [TVP_GLYPH, TVP_HOTGLYPH]) and
      (Details.State in [GLPS_CLOSED, GLPS_OPENED]) then
    begin
      if not IsWindows10 then
      begin
        ThemeHandle := TreeGlyphTheme(DC);
        if (ThemeHandle <> 0) and (DrawThemeBackground(ThemeHandle, DC,
          Details.Part, Details.State, R, ClipRect) = S_OK) then Exit;
      end;
      if DrawTreeExpandGlyph(DC, Details.Part, Details.State, R, ClipRect) then Exit;
    end;
    if (Details.Element = teScrollBar) and (ScrollThemeName = nil) and
      DrawScrollBarElement(DC, Details, R, ClipRect, PaintDpi(DC)) then Exit;
    { The Lazarus menu designer draws its bar through theme services. }
    if (Details.Element = teMenu) and (Details.Part in [MENU_BARBACKGROUND, MENU_BARITEM]) then
    begin
      Bounds := R;
      if Assigned(ClipRect) and not IntersectRect(Bounds, R, ClipRect^) then Exit;
      Fill := COLOR_MENUBAR;
      if Details.Part = MENU_BARITEM then
        case Details.State of
          MBI_HOT: Fill := COLOR_MENUHILIGHT;
          MBI_PUSHED:
            if doMatchMenuBar in GetVisualOptions then Fill := COLOR_MENUHILIGHT
            else Fill := COLOR_WINDOW;
        end;
      Windows.FillRect(DC, Bounds, DarkBrush(Fill));
      Exit;
    end;
    if (Details.Element = teWindow) and (Details.Part in
      [WP_CLOSEBUTTON, WP_SMALLCLOSEBUTTON, WP_MDICLOSEBUTTON, WP_MINBUTTON,
       WP_MDIMINBUTTON, WP_MAXBUTTON, WP_RESTOREBUTTON, WP_MDIRESTOREBUTTON,
       WP_SMALLCAPTION, WP_SMALLFRAMEBOTTOM]) then
    begin
      DrawCaptionPart(DC, Details, R, ClipRect);
      Exit;
    end;
    if ((Details.Element = teSpin) and (Details.Part in [SPNP_UP..SPNP_DOWNHORZ])) or
      ((Details.Element = teHeader) and (Details.Part = HP_HEADERSORTARROW)) then
    begin
      ThemeHandle := ElementTheme(DC, Details.Element);
      if (ThemeHandle <> 0) and (DrawThemeBackground(ThemeHandle, DC, Details.Part,
        Details.State, R, ClipRect) = S_OK) then Exit;
      Saved := SaveDC(DC);
      if Saved = 0 then Exit;
      try
        if ClipRect <> nil then
          IntersectClipRect(DC, ClipRect^.Left, ClipRect^.Top, ClipRect^.Right, ClipRect^.Bottom);
        if Details.Element = teSpin then DrawSpin(DC, Details, R)
        else
        begin
          if Details.State = HSAS_SORTEDUP then Direction := adUp else Direction := adDown;
          DrawChevron(DC, R, Direction, ItemText, MulDiv(3, PaintDpi(DC), 96));
        end;
      finally
        RestoreDC(DC, Saved);
      end;
      Exit;
    end;
    if (Details.Element = teToolBar) and (Details.Part in [TP_SEPARATOR, TP_SEPARATORVERT]) then
    begin
      { LCL passes the whole gap for tbsSeparator, even on vertical toolbars. }
      if IsRectEmpty(R) then Exit;
      if (Details.Part = TP_SEPARATORVERT) or (R.Width > R.Height) then
      begin
        Bounds := Types.Rect(R.Left, R.Top + R.Height div 2, R.Right, R.Top + R.Height div 2 + 1);
        if R.Width > 2 then InflateRect(Bounds, -1, 0);
      end
      else
      begin
        Bounds := Types.Rect(R.Left + R.Width div 2, R.Top, R.Left + R.Width div 2 + 1, R.Bottom);
        if R.Height > 2 then InflateRect(Bounds, 0, -1);
      end;
      if Assigned(ClipRect) and not IntersectRect(Bounds, Bounds, ClipRect^) then Exit;
      Windows.FillRect(DC, Bounds, DarkBrush(COLOR_BTNSHADOW));
      Exit;
    end;
    { Lazarus paints the arrow separately for both dropdown styles. The
      native dark split part can return success with only a solid strip. }
    if (Details.Element = teToolBar) and
      (Details.Part in [TP_SPLITBUTTON, TP_SPLITBUTTONDROPDOWN]) then
    begin
      DrawToolButton(DC, Details, R, ClipRect);
      Exit;
    end;
    if (Details.Element = teToolBar) and (Details.Part in [TP_BUTTON, TP_DROPDOWNBUTTON]) then
    begin
      { Flat speed buttons, including the IDE palette, use toolbar check states. }
      if Details.State in [TS_CHECKED, TS_HOTCHECKED] then
      begin
        DrawToolButton(DC, Details, R, ClipRect);
        Exit;
      end;
      ThemeHandle := ElementTheme(DC, teToolBar);
      if (ThemeHandle <> 0) and (DrawThemeBackground(ThemeHandle, DC, Details.Part,
        Details.State, R, ClipRect) = S_OK) then Exit;
      DrawToolButton(DC, Details, R, ClipRect);
      Exit;
    end;
    if (Details.Element in [teHeader, teToolTip, teRebar]) or
      ((Details.Element = teTab) and (Details.Part in [TABP_PANE, TABP_BODY])) or
      ((Details.Element = teStatus) and (Details.Part = 0)) then
    begin
      ThemeHandle := ElementTheme(DC, Details.Element);
      if (ThemeHandle <> 0) and (DrawThemeBackground(ThemeHandle, DC, Details.Part,
        Details.State, R, ClipRect) = S_OK) then Exit;
      Bounds := R;
      if Assigned(ClipRect) then IntersectRect(Bounds, R, ClipRect^);
      Fill := COLOR_BTNFACE;
      if Details.Element = teToolTip then Fill := COLOR_INFOBK
      else if Details.Element = teHeader then
      begin
        if IsHot(Details) or IsPushed(Details) then Fill := COLOR_MENUHILIGHT
        else Fill := COLOR_BTNFACE;
      end;
      Windows.FillRect(DC, Bounds, DarkBrush(Fill));
      if (Details.Element in [teHeader, teTab]) and (ClipRect = nil) then
        Windows.FrameRect(DC, Bounds, DarkBrush(COLOR_BTNSHADOW));
      Exit;
    end;
    ThemeHandle := ElementTheme(DC, Details.Element);
    if (ThemeHandle <> 0) and (DrawThemeBackground(ThemeHandle, DC, Details.Part,
      Details.State, R, ClipRect) = S_OK) then
    begin
      if (doBoldCheckBoxMark in GetVisualOptions) and (Details.Element = teButton) and
        (Details.Part = BP_CHECKBOX) and
        (Details.State in [CBS_CHECKEDNORMAL, CBS_CHECKEDHOT, CBS_CHECKEDPRESSED, CBS_CHECKEDDISABLED]) then
        DrawNativeCheckBoxMark(ThemeHandle, DC, Details.State, R, ClipRect);
      Exit;
    end;
    if (Details.Element = teScrollBar) and
      DrawScrollBarElement(DC, Details, R, ClipRect, PaintDpi(DC)) then Exit;
  end;
  inherited;
end;

procedure TDarkThemeServices.DrawText(DC: HDC; Details: TThemedElementDetails;
  const S: String; R: TRect; Flags, Flags2: Cardinal);
var
  Saved: Integer;
  Caption: UnicodeString;
begin
  if not DarkActive then
  begin
    inherited;
    Exit;
  end;
  Caption := UTF8ToUTF16(S);
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    SetBkMode(DC, TRANSPARENT);
    if LightDesignerContext then
    begin
      if IsDisabled(Details) or ((Details.Element = teMenu) and
        (Details.Part = MENU_BARITEM) and (Details.State in [MBI_DISABLED..MBI_DISABLEDPUSHED])) then
        SetTextColor(DC, Windows.GetSysColor(COLOR_GRAYTEXT))
      else SetTextColor(DC, Windows.GetSysColor(COLOR_WINDOWTEXT));
    end
    else if IsDisabled(Details) or ((Details.Element = teMenu) and
      (Details.Part = MENU_BARITEM) and (Details.State in [MBI_DISABLED..MBI_DISABLEDPUSHED])) then
      SetTextColor(DC, DisabledText)
    else if (Details.Element = teHeader) or
      ((Details.Element = teToolBar) and (Details.State = TS_NORMAL)) then SetTextColor(DC, ItemText)
    else SetTextColor(DC, Foreground);
    { The theme API takes an immutable string. DrawTextW must not append
      an ellipsis to the caller's buffer. }
    DrawTextW(DC, PWideChar(Caption), Length(Caption), R, Flags and not UINT(DT_MODIFYSTRING));
  finally
    RestoreDC(DC, Saved);
  end;
end;

function PaintInterceptedScrollPart(DC: HDC; Part, State: Integer;
  const Bounds: TRect; Clip: PRect): Boolean;
var
  Details: TThemedElementDetails;
begin
  Details := Default(TThemedElementDetails);
  Details.Element := teScrollBar;
  Details.Part := Part;
  Details.State := State;
  Result := DarkActive and not LightDesignerContext and DrawScrollBarElement(DC, Details, Bounds, Clip, PaintDpi(DC));
end;

function PaintProgressTrack(DC: HDC; Part: Integer;
  const Bounds: TRect; Clip: PRect; Flags: DWORD): Boolean;
var
  Saved: Integer;
  Interior: TRect;
begin
  Result := False;
  if not DarkActive or LightDesignerContext or (DC = 0) or
    not (Part in [PP_BAR, PP_BARVERT, PP_TRANSPARENTBAR, PP_TRANSPARENTBARVERT]) then Exit;
  if IsRectEmpty(Bounds) then Exit(True);
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    if (Clip <> nil) and
      (IntersectClipRect(DC, Clip^.Left, Clip^.Top, Clip^.Right, Clip^.Bottom) = 0) then Exit;
    if Flags and DTBG_OMITCONTENT = 0 then
    begin
      Interior := Bounds;
      InflateRect(Interior, -1, -1);
      if not IsRectEmpty(Interior) and
        (Windows.FillRect(DC, Interior, DarkBrush(COLOR_BTNFACE)) = 0) then Exit;
    end;
    if (Flags and DTBG_OMITBORDER = 0) and
      (Windows.FrameRect(DC, Bounds, DarkBrush(COLOR_BTNSHADOW)) = 0) then Exit;
    Result := True;
  finally
    RestoreDC(DC, Saved);
  end;
end;

function TintProgressPart(Theme: HTHEME; DC: HDC; Part, State: Integer;
  const Bounds: TRect; Clip: PRect; Flags: DWORD): Boolean;
var
  Visible, ClipBox: TRect;
  Info: Windows.TBitmapInfo;
  Options: DTBGOPTS;
  Buffer: HDC;
  Bitmap: HBITMAP;
  Previous: HGDIOBJ;
  Bits: Pointer;
  DarkPixel, LightPixel: PDWORD;
  Blend: TIndicatorBlend;
  Color: COLORREF;
  Width, Height, Count, Pass, Saved, I, Alpha, R, G, B: Integer;
  D, L: DWORD;

  function DrawMask(Pass: Integer): Boolean;
  begin
    Result := False;
    Saved := SaveDC(Buffer);
    if Saved = 0 then Exit;
    try
      if not SetViewportOrgEx(Buffer, -Visible.Left, Pass * Height - Visible.Top, nil) or
        (IntersectClipRect(Buffer, Visible.Left, Visible.Top,
          Visible.Right, Visible.Bottom) = 0) then Exit;
      if Flags <> 0 then
      begin
        if not Assigned(DrawThemeBackgroundEx) then Exit;
        Options := Default(DTBGOPTS);
        Options.dwSize := SizeOf(Options);
        Options.dwFlags := Flags or DTBG_CLIPRECT;
        Options.rcClip := Visible;
        Result := DrawThemeBackgroundEx(Theme, Buffer, Part, State, Bounds, @Options) = S_OK;
      end
      else Result := DrawThemeBackground(Theme, Buffer, Part, State, Bounds, @Visible) = S_OK;
    finally
      RestoreDC(Buffer, Saved);
    end;
  end;

begin
  Result := False;
  if (Theme = 0) or not Assigned(DrawThemeBackground) or
    (GetMapMode(DC) <> MM_TEXT) or (Flags and DTBG_MIRRORDC <> 0) then Exit;
  if (Part in [PP_FILL, PP_FILLVERT]) and not (State in [0, PBFS_NORMAL, PBFS_PARTIAL]) then Exit;
  if (Part in [PP_CHUNK, PP_CHUNKVERT]) and not (State in [0, 1]) then Exit;
  Visible := Bounds;
  if IsRectEmpty(Visible) then Exit(True);
  if (Clip <> nil) and not Windows.IntersectRect(Visible, Visible, Clip^) then Exit(True);
  case GetClipBox(DC, @ClipBox) of
    0: Exit;
    NULLREGION: Exit(True);
  end;
  if not Windows.IntersectRect(Visible, Visible, ClipBox) then Exit(True);
  Width := Visible.Right - Visible.Left;
  Height := Visible.Bottom - Visible.Top;
  if Int64(Width) * Height > 1048576 then Exit;
  Count := Width * Height;
  Buffer := CreateCompatibleDC(DC);
  if Buffer = 0 then Exit;
  try
    Info := Default(Windows.TBitmapInfo);
    Info.bmiHeader.biSize := SizeOf(Info.bmiHeader);
    Info.bmiHeader.biWidth := Width;
    Info.bmiHeader.biHeight := -2 * Height;
    Info.bmiHeader.biPlanes := 1;
    Info.bmiHeader.biBitCount := 32;
    Info.bmiHeader.biCompression := BI_RGB;
    Bits := nil;
    Bitmap := CreateDIBSection(Buffer, Info, DIB_RGB_COLORS, Bits, 0, 0);
    if Bitmap = 0 then Exit;
    try
      if Bits = nil then Exit;
      Previous := Windows.SelectObject(Buffer, Bitmap);
      if (Previous = 0) or (Previous = HGDIOBJ(High(PtrUInt))) then Exit;
      try
        if not PatBlt(Buffer, 0, 0, Width, Height, BLACKNESS) or
          not PatBlt(Buffer, 0, Height, Width, Height, WHITENESS) then Exit;
        for Pass := 0 to 1 do
          if not DrawMask(Pass) then Exit;
        GdiFlush;
        Color := Accent;
        DarkPixel := PDWORD(Bits);
        LightPixel := DarkPixel;
        Inc(LightPixel, Count);
        for I := 1 to Count do
        begin
          D := DarkPixel^;
          L := LightPixel^;
          R := Integer((L shr 16) and $FF) - Integer((D shr 16) and $FF);
          G := Integer((L shr 8) and $FF) - Integer((D shr 8) and $FF);
          B := Integer(L and $FF) - Integer(D and $FF);
          Alpha := 255 - EnsureRange((R + G + B + 1) div 3, 0, 255);
          DarkPixel^ := (DWORD(Alpha) shl 24) or
            (DWORD((GetRValue(Color) * Alpha + 127) div 255) shl 16) or
            (DWORD((GetGValue(Color) * Alpha + 127) div 255) shl 8) or
            DWORD((GetBValue(Color) * Alpha + 127) div 255);
          Inc(DarkPixel);
          Inc(LightPixel);
        end;
        Blend.Operation := 0;
        Blend.Flags := 0;
        Blend.Alpha := 255;
        Blend.Format := 1;
        Result := BlendIndicator(DC, Visible.Left, Visible.Top, Width, Height,
          Buffer, 0, 0, Width, Height, Blend);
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

function PaintProgressPart(Theme: THandle; DC: HDC; Part, State: Integer;
  const Bounds: TRect; Clip: PRect; Flags: DWORD; Marquee: Boolean): Boolean;
begin
  Result := False;
  if not DarkActive or LightDesignerContext or (DC = 0) then Exit;
  if Part in [PP_BAR, PP_BARVERT, PP_TRANSPARENTBAR, PP_TRANSPARENTBARVERT] then
    Exit(PaintProgressTrack(DC, Part, Bounds, Clip, Flags));
  if Part in [PP_PULSEOVERLAY, PP_PULSEOVERLAYVERT] then Exit(True);
  if not Marquee and (Part in [PP_MOVEOVERLAY, PP_MOVEOVERLAYVERT]) then Exit(True);
  if Part in [PP_CHUNK..PP_MOVEOVERLAYVERT] then
    Result := TintProgressPart(Theme, DC, Part, State, Bounds, Clip, Flags);
end;

initialization
  ScrollPartPainter := @PaintInterceptedScrollPart;
  ProgressPartPainter := @PaintProgressPart;
  SelectColors(False);
  RegisterInterfaceFinalizationHandler(@ReleaseBrushes);
{$ENDIF}

end.
