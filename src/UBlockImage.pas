// SPDX-License-Identifier: LGPL-2.1-or-later
{ Pictures of the details block layout: a picture item (and a graphic custom field) keeps its file as bytes; this unit makes a picture of them and, for an item that is turned, turns it
  counter-clockwise.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UBlockImage;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Graphics, IntfGraphics, FPImage, UBlockLayout;

{ the picture of an item, a new object (nil when it has none or it cannot be read) }
function NodePicture(N: TBlockNode): TPicture;
{ a copy of the graphic turned Turn quarter turns counter-clockwise, a new bitmap (nil when it cannot be done) }
function RotatedBy(G: TGraphic; Turn: Integer): TBitmap;
{ the bitmap of a picture file (its bytes and file extension), turned Turn quarter turns counter-clockwise; a new object, nil when it cannot be read }
function BitmapOfData(const AType: String; const AData: TBytes; Turn: Integer): TBitmap;
{ the bitmap an item's own picture is drawn with: the picture, turned as the item is; a new object, nil when there is no picture }
function NodeBitmap(N: TBlockNode): TBitmap;

implementation

function PictureOfData(const AType: String; const AData: TBytes): TPicture;
var
  Ms: TMemoryStream;
begin
  Result := nil;
  if Length(AData) = 0 then
    Exit;
  Ms := TMemoryStream.Create;
  try
    Ms.WriteBuffer(AData[0], Length(AData));
    Ms.Position := 0;
    Result := TPicture.Create;
    try
      Result.LoadFromStreamWithFileExt(Ms, '.' + AType);
    except
      FreeAndNil(Result);
    end;
  finally
    Ms.Free;
  end;
end;

function NodePicture(N: TBlockNode): TPicture;
begin
  if N = nil then
    Result := nil
  else
    Result := PictureOfData(N.ImageType, N.ImageData);
end;

function RotatedBy(G: TGraphic; Turn: Integer): TBitmap;
var
  Src: TBitmap;
  SI, DI: TLazIntfImage;
  x, y, W, H: Integer;
begin
  Result := nil;
  if (G = nil) or G.Empty then
    Exit;
  Src := TBitmap.Create;
  SI := nil;
  DI := nil;
  try
    try
      Src.Assign(G);
      SI := Src.CreateIntfImage;
      W := SI.Width;
      H := SI.Height;
      DI := TLazIntfImage.Create(0, 0);
      DI.DataDescription := SI.DataDescription;
      Turn := ((Turn mod 4) + 4) mod 4;
      if Turn = 2 then DI.SetSize(W, H) else DI.SetSize(H, W);
      for y := 0 to H - 1 do
        for x := 0 to W - 1 do
          case Turn of
            1: DI.Colors[y, W - 1 - x] := SI.Colors[x, y];
            2: DI.Colors[W - 1 - x, H - 1 - y] := SI.Colors[x, y];
            3: DI.Colors[H - 1 - y, x] := SI.Colors[x, y];
            else DI.Colors[x, y] := SI.Colors[x, y];
          end;
      Result := TBitmap.Create;
      Result.LoadFromIntfImage(DI);
    except
      FreeAndNil(Result);
    end;
  finally
    DI.Free;
    SI.Free;
    Src.Free;
  end;
end;

function BitmapOfData(const AType: String; const AData: TBytes; Turn: Integer): TBitmap;
var
  Pic: TPicture;
begin
  Result := nil;
  Pic := PictureOfData(AType, AData);
  if Pic = nil then
    Exit;
  try
    if Turn <> 0 then
      Result := RotatedBy(Pic.Graphic, Turn)
    else
    begin
      Result := TBitmap.Create;
      try
        Result.Assign(Pic.Graphic);
      except
        FreeAndNil(Result);
      end;
    end;
  finally
    Pic.Free;
  end;
end;

function NodeBitmap(N: TBlockNode): TBitmap;
begin
  Result := BitmapOfData(N.ImageType, N.ImageData, N.Turn);
end;

end.
