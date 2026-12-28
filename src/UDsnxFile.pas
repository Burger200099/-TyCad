// SPDX-License-Identifier: LGPL-2.1-or-later
unit UDsnxFile;

{ The .dsnx design file: a zip file holding one .dsn of the same name. This unit only zips and unzips; the XML inside is read and written by the usual design
  reader and writer (UDesign), which are handed the stream of the .dsn. The extension of the file name decides: .dsnx is zipped, anything else is a plain file.

  Licence: LGPL 2.1 or later, as the rest of this port. }

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Zipper, zstream;

{ True for a .dsnx file }
function IsZippedDesign(const AFileName: String): Boolean;

{ The stream of the design's XML, to be freed by the caller: the file itself, or for a .dsnx the .dsn of the same name in it (else the first .dsn), in memory.
  Raises an exception when the zip file has no .dsn. }
function OpenDesignStream(const AFileName: String; AShare: Word): TStream;

{ Writes the XML in AStream (from its start) to the file: as it is, or for a .dsnx as the one .dsn of the same name in a zip file }
procedure WriteDesignFile(const AFileName: String; AStream: TStream);

implementation

uses UStrings;

type
  { TSkipStream: takes and drops what is written to it (an entry of the zip file that is not wanted) }
  TSkipStream = class(TStream)
  public
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(Offset: Longint; Origin: Word): Longint; override;
  end;

  { TZipPick: gives the unzipper a memory stream for the entry wanted and a null stream for the others }
  TZipPick = class
  public
    Wanted: String;
    Data: TMemoryStream;
    procedure DoCreate(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
    procedure DoDone(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
  end;

function TSkipStream.Read(var Buffer; Count: Longint): Longint;
begin
  Result := 0;
end;

function TSkipStream.Write(const Buffer; Count: Longint): Longint;
begin
  Result := Count;
end;

function TSkipStream.Seek(Offset: Longint; Origin: Word): Longint;
begin
  Result := 0;
end;

procedure TZipPick.DoCreate(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  if (Data = nil) and SameText(ExtractFileExt(AItem.ArchiveFileName), '.dsn') and ((Wanted = '') or SameText(ExtractFileName(AItem.ArchiveFileName), Wanted)) then
  begin
    Data := TMemoryStream.Create;
    AStream := Data;
  end
  else
    AStream := TSkipStream.Create;
end;

procedure TZipPick.DoDone(Sender: TObject; var AStream: TStream; AItem: TFullZipFileEntry);
begin
  if AStream <> Data then
    AStream.Free;
  AStream := nil;
end;

function IsZippedDesign(const AFileName: String): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.dsnx');
end;

function OpenDesignStream(const AFileName: String; AShare: Word): TStream;
var
  UZ: TUnZipper;
  Pick: TZipPick;
  procedure Extract(const AWanted: String);
  begin
    Pick.Wanted := AWanted;
    UZ.OnCreateStream := @Pick.DoCreate;
    UZ.OnDoneStream := @Pick.DoDone;
    UZ.UnZipAllFiles;
  end;
begin
  if not IsZippedDesign(AFileName) then
    Exit(TFileStream.Create(AFileName, fmOpenRead or AShare));
  Pick := TZipPick.Create;
  UZ := TUnZipper.Create;
  try
    UZ.FileName := AFileName;
    Extract(ChangeFileExt(ExtractFileName(AFileName), '.dsn'));
    if Pick.Data = nil then
      Extract('');
    if Pick.Data = nil then
      raise Exception.Create(rsNoDsnInDsnx);
    Pick.Data.Position := 0;
    Result := Pick.Data;
  finally
    UZ.Free;
    Pick.Free;
  end;
end;

procedure WriteDesignFile(const AFileName: String; AStream: TStream);
var
  FS: TFileStream;
  Z: TZipper;
begin
  AStream.Position := 0;
  if IsZippedDesign(AFileName) then
  begin
    Z := TZipper.Create;
    try
      Z.Entries.AddFileEntry(AStream, ChangeFileExt(ExtractFileName(AFileName), '.dsn')).CompressionLevel := clDefault;
      Z.SaveToFile(AFileName);
    finally
      Z.Free;
    end;
  end
  else
  begin
    FS := TFileStream.Create(AFileName, fmCreate);
    try
      FS.CopyFrom(AStream, AStream.Size);
    finally
      FS.Free;
    end;
  end;
end;

end.
