// SPDX-License-Identifier: LGPL-2.1-or-later
{ The thread that makes the little pictures (glyphs) of the parts list.

  It is given the list of symbols (the parts: a slot number and the PartID of each, in the order they should be done) and the image list the pictures go into. Reading and decoding
  happen in the thread, on a connection to the parts file of its own (TGlyphReader) and with the FCL PNG reader, so nothing of the LCL is touched there. The pictures are put into the
  image list in groups, in the main thread (Synchronize): a window's controls and an image list belong to the thread that runs the window. After each group the owner is told which slots
  got which image, so it can put them on the rows.

  The owner may move parts to the front (Prioritise: the rows now in view) and tells the thread about a slot it did itself (MarkDone).  Stop ends the thread and waits for it; nothing is
  delivered after Stop returns.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit zGlyphThread;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Math, SyncObjs, Controls, Graphics, GraphType, IntfGraphics, FPImage, FPReadPNG, UPartsDb;

type
  TGlyphJob = record
    Slot: Integer;                 // the owner's number of the symbol
    PartID: Int64;
  end;
  TGlyphJobs = array of TGlyphJob;

  TGlyphResult = record
    Slot: Integer;
    ImageIndex: Integer;           // place in the image list, -1 when the part has no usable picture, -2 when the owner made it itself meanwhile (ignore), -3 when the thread could not do it (no connection, a read or decode error): the owner reads it itself
    StoredSize: Integer;           // the size of the stored picture it was made from (0 none)
  end;
  TGlyphResults = array of TGlyphResult;
  { runs in the main thread, once for each group put into the image list }
  TGlyphBatchEvent = procedure(const Results: TGlyphResults) of object;

  { TzGlyphThread }

  TzGlyphThread = class(TThread)
  private
    FFile: String;
    FJobs: TGlyphJobs;
    FSlotJob: array of Integer;    // job number of a slot (-1 none)
    FDone: array of Boolean;       // by job: taken by the thread or made by the owner
    FByOwner: array of Boolean;    // by job: the owner made it (a picture the thread made of it is dropped)
    FList: TImageList;
    FPixels: Integer;
    FOnBatch: TGlyphBatchEvent;
    FLock: TCriticalSection;
    FFront: array of Integer;      // slots to do next, first to last
    FCursor: Integer;
    FMade: array of record Res: TGlyphResult; Img: TLazIntfImage; end;   // decoded in the thread, waiting for the main thread
    FDelivered: Integer;
    function NextJob: Integer;
    procedure Deliver;
    function Decode(const Png: String): TLazIntfImage;
    procedure FlushBatch;
  protected
    procedure Execute; override;
  public
    constructor Create(const AFileName: String; const AJobs: TGlyphJobs; AList: TImageList; APixels: Integer; AOnBatch: TGlyphBatchEvent);
    destructor Destroy; override;
    procedure Prioritise(const ASlots: array of Integer);
    procedure MarkDone(ASlot: Integer);
    procedure Stop;
    property Delivered: Integer read FDelivered;
  end;

implementation

const
  BATCH_COUNT = 24;                // pictures in a group
  BATCH_MS = 40;                   // or this long, whichever first

{ ===========================================================================
  TzGlyphThread.Create  (constructor)
  Parameters:
    const AFileName: String - the parts file (opened again, read only, by the thread)
    const AJobs: TGlyphJobs - the symbols, in the order to do them (copied)
    AList: TImageList - where the pictures go (touched only in the main thread); its Width / Height are the picture size
    APixels: Integer - the picture size in pixels (the stored size nearest to it is used and scaled to it)
    AOnBatch: TGlyphBatchEvent - told after each group
  Notes:
    The thread starts at once.
  =========================================================================== }
constructor TzGlyphThread.Create(const AFileName: String; const AJobs: TGlyphJobs; AList: TImageList; APixels: Integer; AOnBatch: TGlyphBatchEvent);
var
  i, MaxSlot: Integer;
begin
  FFile := AFileName;
  FJobs := Copy(AJobs, 0, Length(AJobs));
  FList := AList;
  FPixels := APixels;
  FOnBatch := AOnBatch;
  FLock := TCriticalSection.Create;
  MaxSlot := -1;
  for i := 0 to High(FJobs) do
    MaxSlot := Max(MaxSlot, FJobs[i].Slot);
  SetLength(FSlotJob, MaxSlot + 1);
  for i := 0 to High(FSlotJob) do
    FSlotJob[i] := -1;
  for i := 0 to High(FJobs) do
    FSlotJob[FJobs[i].Slot] := i;
  SetLength(FDone, Length(FJobs));
  SetLength(FByOwner, Length(FJobs));
  inherited Create(False);
end;

destructor TzGlyphThread.Destroy;
var
  i: Integer;
begin
  for i := 0 to High(FMade) do
    FMade[i].Img.Free;
  FLock.Free;
  inherited Destroy;
end;

{ the main thread asks for these slots next (the ones in view) }
procedure TzGlyphThread.Prioritise(const ASlots: array of Integer);
var
  i: Integer;
begin
  FLock.Enter;
  try
    SetLength(FFront, Length(ASlots));
    for i := 0 to High(ASlots) do
      FFront[i] := ASlots[i];
  finally
    FLock.Leave;
  end;
end;

{ the owner made this slot itself: the thread need not }
procedure TzGlyphThread.MarkDone(ASlot: Integer);
begin
  FLock.Enter;
  try
    if (ASlot >= 0) and (ASlot < Length(FSlotJob)) and (FSlotJob[ASlot] >= 0) then
    begin
      FDone[FSlotJob[ASlot]] := True;
      FByOwner[FSlotJob[ASlot]] := True;
    end;
  finally
    FLock.Leave;
  end;
end;

{ the next job not done: the front slots first, then on through the list; -1 when all are done. It is marked taken. }
function TzGlyphThread.NextJob: Integer;
var
  i, J: Integer;
begin
  Result := -1;
  FLock.Enter;
  try
    while Length(FFront) > 0 do
    begin
      J := -1;
      if (FFront[0] >= 0) and (FFront[0] < Length(FSlotJob)) then
        J := FSlotJob[FFront[0]];
      for i := 1 to High(FFront) do
        FFront[i - 1] := FFront[i];
      SetLength(FFront, Length(FFront) - 1);
      if (J >= 0) and not FDone[J] then
      begin
        FDone[J] := True;
        Result := J;
        Exit;
      end;
    end;
    while FCursor < Length(FJobs) do
    begin
      if not FDone[FCursor] then
      begin
        FDone[FCursor] := True;
        Result := FCursor;
        Inc(FCursor);
        Exit;
      end;
      Inc(FCursor);
    end;
  finally
    FLock.Leave;
  end;
end;

{ PNG bytes -> a FPixels square picture (area averaged when the stored size differs); nil when it cannot be read }
function TzGlyphThread.Decode(const Png: String): TLazIntfImage;
var
  Src: TFPMemoryImage;
  Rd: TFPReaderPNG;
  Ms: TMemoryStream;
  x, y, sx, sy, x0, x1, y0, y1, n: Integer;
  R, G, B, A: QWord;
  C: TFPColor;
begin
  Result := nil;
  Src := TFPMemoryImage.Create(0, 0);
  Rd := TFPReaderPNG.Create;
  Ms := TMemoryStream.Create;
  try
    try
      Ms.WriteBuffer(Png[1], Length(Png));
      Ms.Position := 0;
      Src.LoadFromStream(Ms, Rd);
      if (Src.Width < 1) or (Src.Height < 1) then
        Exit;
      Result := TLazIntfImage.Create(FPixels, FPixels, [riqfRGB]);
      for y := 0 to FPixels - 1 do
      begin
        y0 := y * Src.Height div FPixels;
        y1 := Max((y + 1) * Src.Height div FPixels, y0 + 1);
        for x := 0 to FPixels - 1 do
        begin
          x0 := x * Src.Width div FPixels;
          x1 := Max((x + 1) * Src.Width div FPixels, x0 + 1);
          R := 0; G := 0; B := 0; A := 0; n := 0;
          for sy := y0 to Min(y1, Src.Height) - 1 do
            for sx := x0 to Min(x1, Src.Width) - 1 do
            begin
              C := Src.Colors[sx, sy];
              Inc(R, C.Red); Inc(G, C.Green); Inc(B, C.Blue); Inc(A, C.Alpha);
              Inc(n);
            end;
          if n = 0 then
            n := 1;
          C.Red := R div n; C.Green := G div n; C.Blue := B div n; C.Alpha := A div n;
          Result.Colors[x, y] := C;
        end;
      end;
    except
      FreeAndNil(Result);
    end;
  finally
    Ms.Free;
    Rd.Free;
    Src.Free;
  end;
end;

{ main thread: the pictures made so far go into the image list and the owner is told }
procedure TzGlyphThread.Deliver;
var
  i, N: Integer;
  Bmp: TBitmap;
  Res: TGlyphResults;
begin
  if Terminated then
    Exit;
  SetLength(Res, Length(FMade));
  N := 0;
  for i := 0 to High(FMade) do
  begin
    Res[N] := FMade[i].Res;
    if FByOwner[FSlotJob[Res[N].Slot]] then
      Res[N].ImageIndex := -2                // (the owner made this one while the thread did: not added)
    else if Res[N].ImageIndex = -3 then
      // (left for the owner)
    else if FMade[i].Img <> nil then
    begin
      Bmp := TBitmap.Create;
      try
        try
          Bmp.LoadFromIntfImage(FMade[i].Img);
          Res[N].ImageIndex := FList.Add(Bmp, nil);
        except
          Res[N].ImageIndex := -3;
        end;
      finally
        Bmp.Free;
      end;
    end;
    Inc(N);
  end;
  SetLength(Res, N);
  Inc(FDelivered, N);
  if Assigned(FOnBatch) then
    FOnBatch(Res);
end;

procedure TzGlyphThread.FlushBatch;
var
  i: Integer;
begin
  if Length(FMade) = 0 then
    Exit;
  if not Terminated then
    Synchronize(@Deliver);
  for i := 0 to High(FMade) do
    FMade[i].Img.Free;
  SetLength(FMade, 0);
end;

procedure TzGlyphThread.Execute;
var
  Rd: TGlyphReader;
  J, Sz: Integer;
  Png: String;
  T0: QWord;
  Failed: Boolean;
begin
  Rd := nil;
  try
    Rd := TGlyphReader.Create(FFile);
  except
    Rd := nil;                       // (every part is then given back to the owner (-3), who reads it itself on the main connection)
  end;
  try
    T0 := GetTickCount64;
    while not Terminated do
    begin
      J := NextJob;
      if J < 0 then
        Break;
      Sz := 0;
      Png := '';
      Failed := Rd = nil;
      if Rd <> nil then
        try
          Png := Rd.Png(FJobs[J].PartID, FPixels, Sz);
        except
          Png := '';
          Failed := True;
        end;
      SetLength(FMade, Length(FMade) + 1);
      with FMade[High(FMade)] do
      begin
        Res.Slot := FJobs[J].Slot;
        Res.ImageIndex := -1;
        Res.StoredSize := Sz;
        if Png <> '' then
          Img := Decode(Png)
        else
          Img := nil;
        if Failed or ((Png <> '') and (Img = nil)) then
          Res.ImageIndex := -3;
      end;
      if (Length(FMade) >= BATCH_COUNT) or (GetTickCount64 - T0 >= BATCH_MS) then
      begin
        FlushBatch;
        T0 := GetTickCount64;
      end;
    end;
    FlushBatch;
  finally
    Rd.Free;
  end;
  for J := 0 to High(FMade) do
    FMade[J].Img.Free;
  SetLength(FMade, 0);
end;

{ ends the thread and waits for it (the main thread; groups waiting to be delivered are dropped) }
procedure TzGlyphThread.Stop;
begin
  Terminate;
  WaitFor;
end;

end.
