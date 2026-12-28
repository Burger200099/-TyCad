// SPDX-License-Identifier: LGPL-2.1-or-later
{ The layout of a sheet's details block (title block) as a tree of rectangles, so that the user can arrange it (TfrmDetailsBlockEditor).

  Every node has a rectangle in page units (5 per millimetre, as the rest of the sheet) and the nodes are in a hierarchy: a group holds other nodes (moving a group moves what is in it). The kinds:
    bkGroup   holds children, draws nothing
    bkFrame   a rectangle outline
    bkLabel   fixed text: it stands on the rectangle's bottom edge, from its left edge
    bkField   a value of the sheet (Source: title, author, org, file, docno, sheets, date, revision) in the same place as a label, cut at the right edge
    bkMemo    a value of several lines (Source: notes, reference): wrapped to the rectangle, the first line a line height below its top
    bkTable   the revision table: its heading and the newest revisions, in columns of the given shares (Shares: "50,100,330,80")
    bkImage   a picture stretched into the rectangle (kept in the layout as bytes)
  A text may have a font of its own (FontName <> ''), otherwise it is the sheet's text font.

  FromStyle makes the layout of the Limited, Extended, Full Page Bottom or Full Page Side block (what UPainter draws for those styles), so that an editing session starts from a style. The layout is saved in
  the details of the sheet as a BLOCKLAYOUT element (which TinyCAD skips).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UBlockLayout;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Contnrs, Math, UTitleBlock, UXMLReader, UXMLWriter;

type
  TBlockKind = (bkGroup, bkFrame, bkLabel, bkField, bkMemo, bkTable, bkImage);

  { TBlockNode }

  TBlockNode = class
  private
    FChildren: TObjectList;
    FParent: TBlockNode;
    function GetChild(Index: Integer): TBlockNode;
    function GetCount: Integer;
  public
    Name: String;
    Kind: TBlockKind;
    Source: String;            // bkField / bkMemo: which value
    Text: String;              // bkLabel: the text
    Left, Top, Right, Bottom: Double;
    FontName: String;          // '' = the sheet's text font
    FontPoints: Integer;
    FontBold, FontItalic: Boolean;
    Centre: Boolean;           // bkLabel / bkField: centred on the rectangle instead of from its left edge
    Turn: Integer;             // quarter turns counter-clockwise the node is drawn turned (0 none, 1 = 90 CCW: text reads upwards, 2 = 180, 3 = 90 CW: text reads downwards); the rectangle is the one on the page
    Shares: String;            // bkTable: the column shares
    ImageType: String;         // bkImage: 'png', 'jpg', 'bmp'...
    ImageData: TBytes;
    constructor Create(AKind: TBlockKind; const AName: String = '');
    destructor Destroy; override;
    function Add(AChild: TBlockNode): TBlockNode;
    procedure Insert(Index: Integer; AChild: TBlockNode);
    function Extract(AChild: TBlockNode): TBlockNode;       // takes it out without freeing it
    function IndexOf(AChild: TBlockNode): Integer;
    function Clone: TBlockNode;
    procedure Move(DX, DY: Double);                         // this node and all it holds
    { turns this node and all it holds 90 degrees counter-clockwise on a page that is VirtualWidth wide (a point (x, y) goes to (y, VirtualWidth - x)); each node's Turn goes up by one }
    procedure RotateCCW(VirtualWidth: Double);
    { turns this node (and all it holds) a quarter turn about its own top left corner: Left and Top stay, width and height change places }
    procedure RotateQuarter(CW: Boolean);
    procedure SetRect(ALeft, ATop, ARight, ABottom: Double);
    function Width: Double;
    function Height: Double;
    function Contains(X, Y: Double): Boolean;
    function IsAncestorOf(ANode: TBlockNode): Boolean;
    property Parent: TBlockNode read FParent;
    property Count: Integer read GetCount;
    property Children[Index: Integer]: TBlockNode read GetChild; default;
  end;

  { TBlockLayout }

  TBlockLayout = class
  private
    FRoot: TBlockNode;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    function Clone: TBlockLayout;
    { the layout of one of the styles, for a page of that size }
    procedure FromStyle(Style: TBlockStyle; PageWidth, PageHeight: Integer; HasRulers: Boolean);
    function NodeCount: Integer;
    { every item that is not a group, one per line as  name:kind:left,top,right,bottom:rotated  (for tests) }
    function Dump: String;
    { the deepest node at the point, last drawn first (nil when none) }
    function NodeAt(X, Y: Double): TBlockNode;
    { what the drawing area has to keep clear: the layout's top edge when it lies along the bottom, or its left edge when it is a strip on the right (-1 for the one that does not apply) }
    procedure KeepClear(PageWidth, PageHeight: Integer; out BlockTop, SideLeft: Double);
    procedure WriteXML(W: TXMLWriter);
    procedure ReadXML(R: TXMLReader);
    property Root: TBlockNode read FRoot;
  end;

const
  BLOCK_SOURCES: array[0..9] of String = ('title', 'author', 'org', 'file', 'docno', 'sheets', 'date', 'revision', 'notes', 'reference');
  BLOCK_KIND_NAMES: array[TBlockKind] of String = ('group', 'frame', 'label', 'field', 'memo', 'table', 'image');

function BlockKindFromName(const S: String; out Kind: TBlockKind): Boolean;
{ the column shares of a table as numbers (four of them; the default ones when the text is not four positive numbers) }
function ParseShares(const S: String; out Shares: array of Double): Boolean;

implementation

uses UStrings, base64;

function BlockKindFromName(const S: String; out Kind: TBlockKind): Boolean;
var
  K: TBlockKind;
begin
  Result := False;
  Kind := bkGroup;
  for K := Low(TBlockKind) to High(TBlockKind) do
    if SameText(BLOCK_KIND_NAMES[K], S) then
    begin
      Kind := K;
      Exit(True);
    end;
end;

function ParseShares(const S: String; out Shares: array of Double): Boolean;
var
  SL: TStringList;
  i: Integer;
  V: Double;
  Fs: TFormatSettings;
begin
  Result := False;
  for i := 0 to High(Shares) do
    Shares[i] := TB_COLUMN_SHARE[Min(i, 3)];
  Fs := DefaultFormatSettings;
  Fs.DecimalSeparator := '.';
  SL := TStringList.Create;
  try
    SL.CommaText := S;
    if SL.Count <> Length(Shares) then
      Exit;
    for i := 0 to SL.Count - 1 do
    begin
      if not TryStrToFloat(Trim(SL[i]), V, Fs) or (V <= 0) then
        Exit;
    end;
    for i := 0 to SL.Count - 1 do
      Shares[i] := StrToFloat(Trim(SL[i]), Fs);
    Result := True;
  finally
    SL.Free;
  end;
end;

{ ---- TBlockNode ---- }

constructor TBlockNode.Create(AKind: TBlockKind; const AName: String);
begin
  inherited Create;
  Kind := AKind;
  Name := AName;
  FChildren := TObjectList.Create(True);
  FontPoints := 0;
  Shares := '50,100,330,80';
end;

destructor TBlockNode.Destroy;
begin
  FChildren.Free;
  inherited Destroy;
end;

function TBlockNode.GetChild(Index: Integer): TBlockNode;
begin
  Result := TBlockNode(FChildren[Index]);
end;

function TBlockNode.GetCount: Integer;
begin
  Result := FChildren.Count;
end;

function TBlockNode.Add(AChild: TBlockNode): TBlockNode;
begin
  AChild.FParent := Self;
  FChildren.Add(AChild);
  Result := AChild;
end;

procedure TBlockNode.Insert(Index: Integer; AChild: TBlockNode);
begin
  AChild.FParent := Self;
  FChildren.Insert(Max(0, Min(Index, FChildren.Count)), AChild);
end;

function TBlockNode.Extract(AChild: TBlockNode): TBlockNode;
begin
  FChildren.Extract(AChild);
  AChild.FParent := nil;
  Result := AChild;
end;

function TBlockNode.IndexOf(AChild: TBlockNode): Integer;
begin
  Result := FChildren.IndexOf(AChild);
end;

function TBlockNode.Clone: TBlockNode;
var
  i: Integer;
begin
  Result := TBlockNode.Create(Kind, Name);
  Result.Source := Source;
  Result.Text := Text;
  Result.Left := Left; Result.Top := Top; Result.Right := Right; Result.Bottom := Bottom;
  Result.FontName := FontName;
  Result.FontPoints := FontPoints;
  Result.FontBold := FontBold;
  Result.FontItalic := FontItalic;
  Result.Centre := Centre;
  Result.Turn := Turn;
  Result.Shares := Shares;
  Result.ImageType := ImageType;
  Result.ImageData := Copy(ImageData, 0, Length(ImageData));       // (a dynamic array is shared when copied by assignment)
  for i := 0 to Count - 1 do
    Result.Add(Children[i].Clone);
end;

procedure TBlockNode.Move(DX, DY: Double);
var
  i: Integer;
begin
  Left := Left + DX; Right := Right + DX;
  Top := Top + DY; Bottom := Bottom + DY;
  for i := 0 to Count - 1 do
    Children[i].Move(DX, DY);
end;

procedure TBlockNode.RotateCCW(VirtualWidth: Double);
var
  L, T, R, B: Double;
  i: Integer;
begin
  L := Left; T := Top; R := Right; B := Bottom;
  Left := T; Right := B;
  Top := VirtualWidth - R; Bottom := VirtualWidth - L;
  Turn := (Turn + 1) mod 4;
  for i := 0 to Count - 1 do
    Children[i].RotateCCW(VirtualWidth);
end;

procedure TBlockNode.RotateQuarter(CW: Boolean);
var
  OX, OY, OW, OH: Double;
  procedure Apply(N: TBlockNode);
  var
    L, T, R, B: Double;
    i: Integer;
  begin
    L := N.Left - OX; T := N.Top - OY; R := N.Right - OX; B := N.Bottom - OY;
    if CW then
    begin
      N.Left := OX + OH - B; N.Right := OX + OH - T;
      N.Top := OY + L; N.Bottom := OY + R;
      N.Turn := (N.Turn + 3) mod 4;
    end
    else
    begin
      N.Left := OX + T; N.Right := OX + B;
      N.Top := OY + OW - R; N.Bottom := OY + OW - L;
      N.Turn := (N.Turn + 1) mod 4;
    end;
    for i := 0 to N.Count - 1 do
      Apply(N.Children[i]);
  end;
begin
  OX := Left; OY := Top; OW := Right - Left; OH := Bottom - Top;
  Apply(Self);
end;

procedure TBlockNode.SetRect(ALeft, ATop, ARight, ABottom: Double);
begin
  Left := Min(ALeft, ARight); Right := Max(ALeft, ARight);
  Top := Min(ATop, ABottom); Bottom := Max(ATop, ABottom);
end;

function TBlockNode.Width: Double;
begin
  Result := Right - Left;
end;

function TBlockNode.Height: Double;
begin
  Result := Bottom - Top;
end;

function TBlockNode.Contains(X, Y: Double): Boolean;
begin
  Result := (X >= Left) and (X <= Right) and (Y >= Top) and (Y <= Bottom);
end;

function TBlockNode.IsAncestorOf(ANode: TBlockNode): Boolean;
begin
  Result := False;
  while ANode <> nil do
  begin
    if ANode = Self then
      Exit(True);
    ANode := ANode.Parent;
  end;
end;

{ ---- TBlockLayout ---- }

constructor TBlockLayout.Create;
begin
  inherited Create;
  FRoot := TBlockNode.Create(bkGroup, 'Details block');
end;

destructor TBlockLayout.Destroy;
begin
  FRoot.Free;
  inherited Destroy;
end;

procedure TBlockLayout.Clear;
begin
  FRoot.Free;
  FRoot := TBlockNode.Create(bkGroup, 'Details block');
end;

function TBlockLayout.Clone: TBlockLayout;
begin
  Result := TBlockLayout.Create;
  Result.FRoot.Free;
  Result.FRoot := FRoot.Clone;
end;

function CountNodes(N: TBlockNode): Integer;
var
  i: Integer;
begin
  Result := 1;
  for i := 0 to N.Count - 1 do
    Inc(Result, CountNodes(N[i]));
end;

function TBlockLayout.NodeCount: Integer;
begin
  Result := CountNodes(FRoot) - 1;
end;

function TBlockLayout.Dump: String;
  procedure Walk(N: TBlockNode);
  var
    i: Integer;
  begin
    if N.Kind <> bkGroup then
      Result := Result + Format('%s:%s:%g,%g,%g,%g:%d|', [N.Name, BLOCK_KIND_NAMES[N.Kind], N.Left, N.Top, N.Right, N.Bottom, N.Turn], DefaultFormatSettings);
    for i := 0 to N.Count - 1 do
      Walk(N[i]);
  end;
begin
  Result := '';
  Walk(FRoot);
end;

function DeepestAt(N: TBlockNode; X, Y: Double): TBlockNode;
var
  i: Integer;
begin
  Result := nil;
  for i := N.Count - 1 downto 0 do
  begin
    Result := DeepestAt(N[i], X, Y);
    if Result <> nil then
      Exit;
  end;
  if (N.Kind <> bkGroup) and N.Contains(X, Y) then
    Result := N;
end;

function TBlockLayout.NodeAt(X, Y: Double): TBlockNode;
begin
  Result := DeepestAt(FRoot, X, Y);
end;

{ ===========================================================================
  TBlockLayout.FromStyle  (procedure)
  Parameters:
    Style: TBlockStyle - Limited, Extended, Full Page Bottom or Full Page Side (Custom is the same as Limited)
    PageWidth, PageHeight: Integer - the page, page units
    HasRulers: Boolean - flag
  Notes:
    The nodes are the lines, captions and values that UPainter draws for the style, with the positions of UTitleBlock: a frame, caption and value for each of the seven cells of the standard block (the lines
    of the block are the edges of the frames), then for the other styles the revision table and the NOTES and REFERENCE cells.
  =========================================================================== }
procedure TBlockLayout.FromStyle(Style: TBlockStyle; PageWidth, PageHeight: Integer; HasRulers: Boolean);
const
  LH = TB_LINE_HEIGHT;
var
  L: TExtendedLayout;
  TS, TLx, TLy, BRx, BottomRow, MiddleRow, Y: Double;
  Std, Ext: TBlockNode;
  i: Integer;
  function Node(Parent: TBlockNode; K: TBlockKind; const AName: String; A, B, C, D: Double): TBlockNode;
  begin
    Result := TBlockNode.Create(K, AName);
    Result.SetRect(A, B, C, D);
    Parent.Add(Result);
  end;
  procedure Cell(const AName, Caption, Src: String; X1, Y1, X2, Y2, CaptionLine, ValueLine: Double; Org: Boolean);
  var
    G: TBlockNode;
  begin
    G := Node(Std, bkGroup, AName, X1, Y1, X2, Y2);
    Node(G, bkFrame, AName + ' frame', X1, Y1, X2, Y2);
    with Node(G, bkLabel, AName + ' caption', X1 + TS, Y1 + CaptionLine * LH - LH, X2, Y1 + CaptionLine * LH) do
      Text := Caption;
    if Src <> '' then
      with Node(G, bkField, AName, X1 + TS * 2, Y1 + ValueLine * LH - LH, X2 - TS, Y1 + ValueLine * LH) do
        Source := Src;
    if Org then
      with Node(G, bkField, 'Organisation', X1 + TS * 2, Y1 + 2 * LH, X2 - TS, Y1 + 3 * LH) do
        Source := 'org';
  end;
  procedure Memo(const AName, Caption, Src: String; X1, Y1, X2, Y2: Double);
  var
    G: TBlockNode;
  begin
    G := Node(Ext, bkGroup, AName, X1, Y1, X2, Y2);
    Node(G, bkFrame, AName + ' frame', X1, Y1, X2, Y2);
    with Node(G, bkLabel, AName + ' caption', X1 + TS, Y1 + LH - LH, X2, Y1 + LH) do
      Text := Caption;
    with Node(G, bkMemo, AName, X1 + TS, Y1 + LH, X2 - TS, Y2) do
      Source := Src;
  end;
begin
  if Style = bsFullSide then
  begin
    { the side style is the bottom style of a page turned on its side (as wide as this one is high), turned 90 degrees counter-clockwise: what is at the right end of the bottom
      strip is at the top of the side strip, and the text reads upwards }
    FromStyle(bsFullBottom, PageHeight, PageWidth, HasRulers);
    for i := 0 to FRoot.Count - 1 do
      FRoot[i].RotateCCW(PageHeight);
    Exit;
  end;
  Clear;
  TS := LH / 2;
  L := BlockLayout(Style, PageWidth, PageHeight, HasRulers);
  TLx := L.BlockLeft; TLy := L.BlockTop; BRx := L.BlockRight;
  BottomRow := (BRx - TLx) / 3;
  MiddleRow := BRx - (BRx - TLx) / 5;
  Std := Node(FRoot, bkGroup, 'Standard block', TLx, TLy, BRx, L.BlockBottom);
  Y := TLy;
  Cell('Title', rsTitle, 'title', TLx, Y, BRx, Y + 2 * LH, 1, 2, False);
  Cell('Author', rsAuthor, 'author', TLx, Y + 2 * LH, BRx, Y + 5 * LH, 1, 2, True);
  Cell('File', rsFile, 'file', TLx, Y + 5 * LH, MiddleRow, Y + 7 * LH, 1, 2, False);
  Cell('Sheets', rsSheets, 'sheets', MiddleRow, Y + 5 * LH, BRx, Y + 7 * LH, 1, 2, False);
  Cell('Document', rsDocument, 'docno', TLx, Y + 7 * LH, TLx + BottomRow, Y + 9 * LH, 1, 2, False);
  Cell('Date', rsDate, 'date', TLx + BottomRow, Y + 7 * LH, MiddleRow, Y + 9 * LH, 1, 2, False);
  Cell('Revision', rsRevision, 'revision', MiddleRow, Y + 7 * LH, BRx, Y + 9 * LH, 1, 2, False);
  if Style in [bsLimited, bsCustom] then
    Exit;
  Ext := Node(FRoot, bkGroup, 'Extended information', Min(L.ColX[0], Min(L.NoteL, L.RefL)), Min(L.RowY[0], Min(L.NoteT, L.RefT)), BRx, TLy + 9 * LH);
  with Node(Ext, bkTable, 'Revision table', L.ColX[0], L.RowY[0], L.ColX[4], L.RowY[TB_ROWS]) do
    if Style = bsExtended then
      Shares := '50,100,330,80'
    else
      Shares := '64,96,160,80';
  Memo('Notes', 'NOTES', 'notes', L.NoteL, L.NoteT, L.NoteR, L.NoteB);
  Memo('Reference', 'REFERENCE', 'reference', L.RefL, L.RefT, L.RefR, L.RefB);
end;

{ ---- XML ---- }

function BytesToStr(const B: TBytes): String;
begin
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function StrToBytes(const S: String): TBytes;
begin
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

function FloatText(V: Double): String;
var
  Fs: TFormatSettings;
begin
  Fs := DefaultFormatSettings;
  Fs.DecimalSeparator := '.';
  Result := FloatToStr(RoundTo(V, -4), Fs);
end;

procedure WriteNode(W: TXMLWriter; N: TBlockNode);
var
  i: Integer;
begin
  W.AddTag('NODE');
  W.AddAttribute('kind', BLOCK_KIND_NAMES[N.Kind]);
  W.AddAttribute('name', N.Name);
  W.AddAttribute('rect', FloatText(N.Left) + ',' + FloatText(N.Top) + ',' + FloatText(N.Right) + ',' + FloatText(N.Bottom));
  if N.Source <> '' then
    W.AddAttribute('source', N.Source);
  if N.Text <> '' then
    W.AddAttribute('text', N.Text);
  if N.FontName <> '' then
  begin
    W.AddAttribute('font', N.FontName);
    W.AddAttribute('points', N.FontPoints);
    if N.FontBold then W.AddAttribute('bold', 1);
    if N.FontItalic then W.AddAttribute('italic', 1);
  end;
  if N.Centre then
    W.AddAttribute('centre', 1);
  if N.Turn <> 0 then
    W.AddAttribute('rotated', N.Turn);
  if N.Kind = bkTable then
    W.AddAttribute('shares', N.Shares);
  if (N.Kind = bkImage) and (Length(N.ImageData) > 0) then
  begin
    W.AddAttribute('imagetype', N.ImageType);
    W.AddAttribute('image', EncodeStringBase64(BytesToStr(N.ImageData)));
  end;
  for i := 0 to N.Count - 1 do
    WriteNode(W, N[i]);
  W.CloseTag;
end;

procedure Bounds(N: TBlockNode; var L, T, R, B: Double; var Any: Boolean);
var
  i: Integer;
begin
  if N.Kind <> bkGroup then
  begin
    if not Any then
    begin
      L := N.Left; T := N.Top; R := N.Right; B := N.Bottom; Any := True;
    end
    else
    begin
      L := Min(L, N.Left); T := Min(T, N.Top); R := Max(R, N.Right); B := Max(B, N.Bottom);
    end;
  end;
  for i := 0 to N.Count - 1 do
    Bounds(N[i], L, T, R, B, Any);
end;

procedure TBlockLayout.KeepClear(PageWidth, PageHeight: Integer; out BlockTop, SideLeft: Double);
var
  L, T, R, B: Double;
  Any: Boolean;
begin
  BlockTop := -1;
  SideLeft := -1;
  Any := False;
  L := 0; T := 0; R := 0; B := 0;
  Bounds(FRoot, L, T, R, B, Any);
  if not Any then
    Exit;
  if (L > PageWidth / 2) and (T < PageHeight / 2) then
    SideLeft := L                      // a strip down the right side
  else if T > PageHeight / 2 then
    BlockTop := T                      // along the bottom
end;

procedure TBlockLayout.WriteXML(W: TXMLWriter);
var
  i: Integer;
begin
  W.AddTag('BLOCKLAYOUT');
  for i := 0 to FRoot.Count - 1 do
    WriteNode(W, FRoot[i]);
  W.CloseTag;
end;

procedure ReadNode(R: TXMLReader; Parent: TBlockNode);
var
  N: TBlockNode;
  K: TBlockKind;
  S, Nm: String;
  SL: TStringList;
  Fs: TFormatSettings;
  I: Integer;
begin
  S := 'frame';
  R.GetAttribute('kind', S);
  if not BlockKindFromName(S, K) then
    K := bkFrame;
  N := TBlockNode.Create(K, '');
  Parent.Add(N);
  S := '';
  R.GetAttribute('name', S); N.Name := S;
  S := '';
  R.GetAttribute('source', S); N.Source := S;
  S := '';
  R.GetAttribute('text', S); N.Text := S;
  S := '';
  R.GetAttribute('font', S); N.FontName := S;
  I := 0;
  R.GetAttribute('points', I); N.FontPoints := I;
  I := 0;
  R.GetAttribute('bold', I); N.FontBold := I <> 0;
  I := 0;
  R.GetAttribute('italic', I); N.FontItalic := I <> 0;
  I := 0;
  R.GetAttribute('centre', I); N.Centre := I <> 0;
  I := 0;
  R.GetAttribute('rotated', I); N.Turn := ((I mod 4) + 4) mod 4;
  S := '';
  R.GetAttribute('shares', S);
  if S <> '' then N.Shares := S;
  S := '';
  R.GetAttribute('imagetype', S); N.ImageType := S;
  S := '';
  R.GetAttribute('image', S);
  if S <> '' then
    N.ImageData := StrToBytes(DecodeStringBase64(S));
  S := '';
  R.GetAttribute('rect', S);
  Fs := DefaultFormatSettings;
  Fs.DecimalSeparator := '.';
  SL := TStringList.Create;
  try
    SL.CommaText := S;
    if SL.Count = 4 then
      N.SetRect(StrToFloatDef(SL[0], 0, Fs), StrToFloatDef(SL[1], 0, Fs), StrToFloatDef(SL[2], 0, Fs), StrToFloatDef(SL[3], 0, Fs));
  finally
    SL.Free;
  end;
  R.IntoTag;
  while R.NextTag(Nm) do
    if Nm = 'NODE' then
      ReadNode(R, N);
  R.OutOfTag;
end;

procedure TBlockLayout.ReadXML(R: TXMLReader);
var
  Nm: String;
begin
  Clear;
  R.IntoTag;
  while R.NextTag(Nm) do
    if Nm = 'NODE' then
      ReadNode(R, FRoot);
  R.OutOfTag;
end;

end.
