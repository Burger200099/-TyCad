// SPDX-License-Identifier: LGPL-2.1-or-later
{ A symbol drawn into a paint box: the preview of the Parts tab (the default symbol of the chosen part) and the glyph of the Part ribbon (the symbol that shows the chosen object).
  The symbol is made from its TinyCAD XML in a design of its own; nothing outside is touched. Painted as the library panel's preview is: scaled to fit, never above twice its size.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UPartPreview;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, Graphics, Types, UDPoint, UDrawTypes, UGeometry, UDrawingObjects, USymbols, UDesign, UPainter;

type
  TSymbolPreview = class
  private
    FDesign: TDesignFile;
    FMethod: TDrawMethod;
    FMaxZoom: Double;
    FZoom, FOrgX, FOrgY: Double;   // how the last Paint mapped the drawing: pixel = (design - origin) * zoom (0 zoom: not painted)
  public
    constructor Create;
    destructor Destroy; override;
    { throws the picture away }
    procedure Clear;
    { makes the picture from a symbol's XML (the text of a part's symbol); False, and no picture, when the text is not a symbol }
    function SetXml(const Xml, AName: String): Boolean;
    { true when there is something to paint }
    function HasSymbol: Boolean;
    { paints the symbol in the rectangle, on a white ground with a silver edge }
    procedure Paint(C: TCanvas; const R: TRect);
    { works out how the symbol fits the rectangle (as Paint does) without painting; False without a symbol or room }
    function Fit(const R: TRect): Boolean;
    { where a point of the drawing (millimetres from its top left, 5 drawing units per mm) was painted; False before a Paint }
    function MmToPixel(Xmm, Ymm: Double; out P: TPoint): Boolean;
    { the point of the drawing (millimetres from its top left) under a pixel of the last Paint; False before a Paint }
    function PixelToMm(X, Y: Integer; out Xmm, Ymm: Double): Boolean;
    { the largest zoom (2, as the library panel; a footprint is drawn larger) }
    property MaxZoom: Double read FMaxZoom write FMaxZoom;
    { the zoom of the last Paint (pixels per drawing unit), 0 before one }
    property Zoom: Double read FZoom;
  end;

implementation

{ ===========================================================================
  TSymbolPreview.Create  (constructor)
  Notes:
    Not painted yet; never above twice the size.
  =========================================================================== }
constructor TSymbolPreview.Create;
begin
  inherited Create;
  FMaxZoom := 2.0;
end;

{ ===========================================================================
  TSymbolPreview.MmToPixel / PixelToMm  (functions)
  Parameters:
    Xmm, Ymm: Double - millimetres from the drawing's top left; out P: TPoint - the pixel
    X, Y: Integer - a pixel of the paint box; out Xmm, Ymm: Double - the millimetres
  Returns:
    Boolean - False when nothing was painted yet (the outputs are 0)
  Notes:
    The drawing's top left is the smaller corner of the method (the symbol is made with its top left at 0, 0).
  =========================================================================== }
function TSymbolPreview.MmToPixel(Xmm, Ymm: Double; out P: TPoint): Boolean;
begin
  P := Point(0, 0);
  Result := (FMethod <> nil) and (FZoom > 0);
  if Result then
    P := Point(System.Round((Min(FMethod.PointA.x, FMethod.PointB.x) + Xmm * 5 - FOrgX) * FZoom),
      System.Round((Min(FMethod.PointA.y, FMethod.PointB.y) + Ymm * 5 - FOrgY) * FZoom));
end;

function TSymbolPreview.PixelToMm(X, Y: Integer; out Xmm, Ymm: Double): Boolean;
begin
  Xmm := 0;
  Ymm := 0;
  Result := (FMethod <> nil) and (FZoom > 0);
  if Result then
  begin
    Xmm := (X / FZoom + FOrgX - Min(FMethod.PointA.x, FMethod.PointB.x)) / 5;
    Ymm := (Y / FZoom + FOrgY - Min(FMethod.PointA.y, FMethod.PointB.y)) / 5;
  end;
end;

{ ===========================================================================
  TSymbolPreview.Destroy  (destructor)
  Notes:
    Frees the design the picture is made in.
  =========================================================================== }
destructor TSymbolPreview.Destroy;
begin
  Clear;
  inherited Destroy;
end;

{ ===========================================================================
  TSymbolPreview.Clear  (procedure)
  Notes:
    No picture.
  =========================================================================== }
procedure TSymbolPreview.Clear;
begin
  FMethod := nil;
  FZoom := 0;
  FreeAndNil(FDesign);
end;

{ ===========================================================================
  TSymbolPreview.SetXml  (function)
  Parameters:
    const Xml, AName: String - the symbol's XML and the name it is given
  Returns:
    Boolean - True when the symbol could be read
  =========================================================================== }
function TSymbolPreview.SetXml(const Xml, AName: String): Boolean;
var
  Sheet: TDesignSheet;
  Sym: TDesignFileSymbol;
  Id: Integer;
begin
  Clear;
  Result := False;
  if Xml = '' then
    Exit;
  FDesign := TDesignFile.Create;
  Sheet := FDesign.AddSheet;
  Sym := TDesignFileSymbol.Create(Sheet.Options);
  Sym.Name := AName;
  Sym.Ppp := 1;
  if not LoadLibrarySymbolBlob(Sheet, Sym, Xml) then
  begin
    Sym.Free;
    Clear;
    Exit;
  end;
  Id := Sheet.Options.AddSymbol(Sym);
  FMethod := TDrawMethod.CreateFromSymbol(Sheet.Options, Id, 0);
  Sheet.Drawing.Add(FMethod);
  Sheet.UpdateLayout;
  Result := True;
end;

function TSymbolPreview.HasSymbol: Boolean;
begin
  Result := FMethod <> nil;
end;

{ ===========================================================================
  TSymbolPreview.Paint  (procedure)
  Parameters:
    C: TCanvas - where to paint
    const R: TRect - the rectangle (the paint box's client area)
  =========================================================================== }
procedure TSymbolPreview.Paint(C: TCanvas; const R: TRect);
var
  T: TTransform;
  P: TSchematicPainter;
begin
  C.Brush.Color := clWhite;
  C.Pen.Color := clSilver;
  C.Rectangle(R);
  if Fit(R) then
  begin
    T := TTransform.Create;
    try
      T.SetZoomFactor(FZoom);
      T.SetOrigin(DPoint(FOrgX, FOrgY));
      P := TSchematicPainter.Create(C, T);
      try
        P.PaintObject(FMethod, False);
      finally
        P.Free;
      end;
    finally
      T.Free;
    end;
  end;
end;

{ ===========================================================================
  TSymbolPreview.Fit  (function)
  Parameters:
    const R: TRect - the rectangle the symbol is painted in
  Returns:
    Boolean - True when there is a symbol and room for it: Zoom and the origin are set (what Paint, MmToPixel and PixelToMm use)
  Notes:
    Scaled to fit with a margin of 20 drawing units, never above MaxZoom, centred.
  =========================================================================== }
function TSymbolPreview.Fit(const R: TRect): Boolean;
var
  L, Tp, Rt, B, W, H, Z: Double;
  PW, PH: Integer;
begin
  Result := False;
  FZoom := 0;
  if FMethod <> nil then
  begin
    PW := R.Right - R.Left;
    PH := R.Bottom - R.Top;
    L := Min(FMethod.PointA.x, FMethod.PointB.x);
    Rt := Max(FMethod.PointA.x, FMethod.PointB.x);
    Tp := Min(FMethod.PointA.y, FMethod.PointB.y);
    B := Max(FMethod.PointA.y, FMethod.PointB.y);
    W := Max(20, Rt - L + 40);
    H := Max(20, B - Tp + 40);
    Z := Min((PW - 10) / W, (PH - 10) / H);
    Z := Min(Z, FMaxZoom);
    if Z > 0 then
    begin
      FZoom := Z;
      FOrgX := L - 20 - ((PW - 10) / Z - W) / 2;
      FOrgY := Tp - 20 - ((PH - 10) / Z - H) / 2;
      Result := True;
    end;
  end;
end;

end.
