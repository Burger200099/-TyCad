{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkComponent;

{$mode objfpc}{$H+}

interface

uses Classes, Graphics, LazDark;

type
  TDarkRenderer = (drDefault, drNative, drWin32, drCustom);

  { One configuration per application. Settings apply on load or explicit change. }
  TLazDark = class(TComponent)
  private
    FMode: TDarkMode;
    FRenderer: TDarkRenderer;
    FNativeControls: TNativeControls;
    FVisualOptions: TDarkOptions;
    FTealInspectorText, FWindows10Compatibility: Boolean;
    FCorners: TDarkCorners;
    FColors: array[0..2] of TColor;
    FFrameApplied: Boolean;
    function CanApply: Boolean;
    procedure ApplyAppearance;
    procedure ApplyFrame;
    procedure SetMode(Value: TDarkMode);
    procedure SetRenderer(Value: TDarkRenderer);
    procedure SetNativeControls(Value: TNativeControls);
    procedure SetVisualOptions(Value: TDarkOptions);
    procedure SetTealInspectorText(Value: Boolean);
    procedure SetWindows10Compatibility(Value: Boolean);
    procedure SetCorners(Value: TDarkCorners);
    function GetColor(Index: Integer): TColor;
    procedure SetColor(Index: Integer; Value: TColor);
  protected
    procedure Loaded; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Apply;
  published
    property Mode: TDarkMode read FMode write SetMode default dmSystem;
    property Renderer: TDarkRenderer read FRenderer write SetRenderer default drDefault;
    property NativeControls: TNativeControls read FNativeControls write SetNativeControls
      default DefaultNativeControls;
    property VisualOptions: TDarkOptions read FVisualOptions write SetVisualOptions default WindowsOptions;
    property TealInspectorText: Boolean read FTealInspectorText write SetTealInspectorText default True;
    property Windows10Compatibility: Boolean read FWindows10Compatibility
      write SetWindows10Compatibility default True;
    property Corners: TDarkCorners read FCorners write SetCorners default dcSystem;
    property BorderColor: TColor index 0 read GetColor write SetColor default clDefault;
    property CaptionColor: TColor index 1 read GetColor write SetColor default clDefault;
    property TitleTextColor: TColor index 2 read GetColor write SetColor default clDefault;
  end;

function RendererControls(Renderer: TDarkRenderer; Custom: TNativeControls): TNativeControls;

implementation

function RendererControls(Renderer: TDarkRenderer; Custom: TNativeControls): TNativeControls;
begin
  case Renderer of
    drNative: Result := PreferNative;
    drWin32: Result := PreferWin32;
    drCustom: Result := Custom;
    else Result := DefaultNativeControls;
  end;
end;

constructor TLazDark.Create(AOwner: TComponent);
var
  I: Integer;
begin
  inherited Create(AOwner);
  FNativeControls := DefaultNativeControls;
  FVisualOptions := WindowsOptions;
  FTealInspectorText := True;
  FWindows10Compatibility := True;
  for I := Low(FColors) to High(FColors) do FColors[I] := clDefault;
end;

function TLazDark.CanApply: Boolean;
begin
  Result := ComponentState * [csDesigning, csLoading, csReading, csDestroying] = [];
end;

procedure TLazDark.Loaded;
begin
  inherited Loaded;
  Apply;
end;

procedure TLazDark.Apply;
begin
  ApplyAppearance;
  ApplyFrame;
end;

procedure TLazDark.ApplyAppearance;
begin
  if CanApply then
  begin
    LazDark.SetTealInspectorText(FTealInspectorText);
    LazDark.Initialize(FMode, RendererControls(FRenderer, FNativeControls), FVisualOptions,
      FWindows10Compatibility);
  end;
end;

procedure TLazDark.ApplyFrame;
begin
  if not CanApply then Exit;
  if not FFrameApplied and (FCorners = dcSystem) and (FColors[0] = clDefault)
    and (FColors[1] = clDefault) and (FColors[2] = clDefault) then Exit;
  LazDark.SetDarkFrame(FCorners, FColors[0], FColors[1], FColors[2]);
  FFrameApplied := True;
end;

procedure TLazDark.SetMode(Value: TDarkMode);
begin
  if FMode = Value then Exit;
  FMode := Value;
  ApplyAppearance;
end;

procedure TLazDark.SetRenderer(Value: TDarkRenderer);
begin
  if FRenderer = Value then Exit;
  FRenderer := Value;
  ApplyAppearance;
end;

procedure TLazDark.SetNativeControls(Value: TNativeControls);
begin
  if FNativeControls = Value then Exit;
  FNativeControls := Value;
  if FRenderer = drCustom then ApplyAppearance;
end;

procedure TLazDark.SetVisualOptions(Value: TDarkOptions);
begin
  if FVisualOptions = Value then Exit;
  FVisualOptions := Value;
  ApplyAppearance;
end;

procedure TLazDark.SetTealInspectorText(Value: Boolean);
begin
  if FTealInspectorText = Value then Exit;
  FTealInspectorText := Value;
  ApplyAppearance;
end;

procedure TLazDark.SetWindows10Compatibility(Value: Boolean);
begin
  if FWindows10Compatibility = Value then Exit;
  FWindows10Compatibility := Value;
  ApplyAppearance;
end;

procedure TLazDark.SetCorners(Value: TDarkCorners);
begin
  if FCorners = Value then Exit;
  FCorners := Value;
  ApplyFrame;
end;

function TLazDark.GetColor(Index: Integer): TColor;
begin
  Result := FColors[Index];
end;

procedure TLazDark.SetColor(Index: Integer; Value: TColor);
begin
  if FColors[Index] = Value then Exit;
  FColors[Index] := Value;
  ApplyFrame;
end;

end.
