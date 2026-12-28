// SPDX-License-Identifier: LGPL-2.1-or-later
{ Where everything of the extended title block goes, worked out from the page alone, so that the painter only has to draw it and a test can check the numbers.

  The standard block is TinyCAD's: 400 units wide and 9 lines of 18 units high in the bottom right corner of the page (set in from the edge by the width of the
  rulers when they are on). The extended information adds:
    - a revision table to the LEFT of it, as high as the block, six rows (a heading and the five newest revisions: REV, DATE, DESCRIPTION, BY), each a line and a
      half high, 560 units wide (or what room the page leaves, never less than 100) shared 50 : 100 : 330 : 80 between the four columns
    - a cell ABOVE the two together, as wide as both and as high as the Title cell (two block lines), divided into two equal halves for NOTES (left) and REFERENCE (right)

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UTitleBlock;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, UGeometry, UDrawingObjects;

const
  TB_BOX_WIDTH = 400;        // CDetails::M_NBOXWIDTH: the width of the standard block
  TB_LINE_HEIGHT = 18;       // M_NLINEHEIGHT: the standard block is 9 of these high
  TB_RULER_HEIGHT = 15;      // M_NRULERHEIGHT
  TB_TABLE_WIDTH = 560;      // the revision table's width when the page has room
  TB_TABLE_MIN = 100;        // and the least it is drawn at
  TB_ROWS = 6;               // heading and five revisions
  TB_NOTES_HEIGHT = 36;      // the height of the notes and reference cell: two block lines, the same as the Title cell
  TB_COLUMN_SHARE: array[0..3] of Integer = (50, 100, 330, 80);    // REV, DATE, DESCRIPTION, BY
  TB_FULL_SHARE: array[0..3] of Integer = (64, 96, 160, 80);       // the same in the full page styles, whose table is narrower (about 400 to 430 wide): REV and DATE are not cut short

type
  { how much of the details block a sheet shows: the standard block only (TinyCAD's), the block with the revision table and the notes cell round it, or a block over the whole bottom or right side of the page }
  TBlockStyle = (bsLimited, bsExtended, bsFullBottom, bsFullSide, bsCustom);

  TExtendedLayout = record
    { the standard block (what CDetails::DisplayBox draws) }
    BlockLeft, BlockTop, BlockRight, BlockBottom: Double;
    { the revision table: the x of the five vertical edges (left edge, three dividers, right edge = the block's left) and the y of the seven horizontal ones }
    ColX: array[0..4] of Double;
    RowY: array[0..TB_ROWS] of Double;
    RowHeight: Double;
    { the notes and reference cell }
    NotesLeft, NotesTop, NotesRight, NotesBottom, NotesMid: Double;
    { every style: the NOTES cell and the REFERENCE cell on their own (for the extended style they are the two halves of the cell above) }
    NoteL, NoteT, NoteR, NoteB: Double;
    RefL, RefT, RefR, RefB: Double;
    { the whole of what is added to the standard block: its top and its left edge (what the drawing area has to keep clear) }
    StripTop, StripLeft: Double;
  end;
  TStringArray = array of String;

{ the layout for a page of that size (design units), with or without the rulers }
function ExtendedLayout(PageWidth, PageHeight: Integer; HasRulers: Boolean): TExtendedLayout;
{ the layout of a style other than the limited one:
    bsExtended    as ExtendedLayout
    bsFullBottom  a block over the whole bottom of the page: [ NOTES | REFERENCE | revision table | standard block ], all as high as the standard block (9 lines)
    bsFullSide    the bottom style turned 90 degrees counter-clockwise: a block down the right side of the page, the standard block at its top, then the revision table, REFERENCE and NOTES, the text reading upwards
                  (made by UBlockLayout from the bottom style of a page turned on its side) }
function BlockLayout(Style: TBlockStyle; PageWidth, PageHeight: Integer; HasRulers: Boolean): TExtendedLayout;
{ Text cut into lines no wider than MaxWidth (by the metrics of that font), at most MaxLines of them: lines break at the LF line ends and between words, a word that is
  wider than a line is broken, and if there is more than fits the last line ends with "...". Blank lines are kept. }
function WrapToWidth(const Text: String; MaxWidth: Double; Opts: TDocOptionsBase; FontNumber, MaxLines: Integer): TStringArray;

implementation

{ ===========================================================================
  ExtendedLayout  (function)
  Parameters:
    PageWidth: Integer - whole number
    PageHeight: Integer - whole number
    HasRulers: Boolean - flag
  Returns:
    TExtendedLayout
  Notes:
    The standard block is as CDetails::DisplayBox places it (2 units in from the page edge, and
    the width of the rulers further in when they are on). The table fills the height of the
    block, so each of its six rows is a line and a half; it is 560 wide if the page has room
    between the block and the left edge (or the inner border of the rulers), otherwise as wide
    as the room allows but at least 100. The notes cell (the height of the Title cell) stands on the block's top edge and the
    table's, and reaches to the block's right.
  =========================================================================== }
function ExtendedLayout(PageWidth, PageHeight: Integer; HasRulers: Boolean): TExtendedLayout;
var
  Room, W, Share, X: Double;
  i, Total: Integer;
begin
  Result.BlockLeft := PageWidth - TB_BOX_WIDTH - 2;
  Result.BlockTop := PageHeight - TB_LINE_HEIGHT * 9 - 2;
  Result.BlockRight := PageWidth - 2;
  Result.BlockBottom := PageHeight - 2;
  if HasRulers then
  begin
    Result.BlockLeft := Result.BlockLeft - TB_RULER_HEIGHT;
    Result.BlockTop := Result.BlockTop - TB_RULER_HEIGHT;
    Result.BlockRight := Result.BlockRight - TB_RULER_HEIGHT;
    Result.BlockBottom := Result.BlockBottom - TB_RULER_HEIGHT;
    Room := Result.BlockLeft - (TB_RULER_HEIGHT + 2);
  end
  else
    Room := Result.BlockLeft - 2;
  W := TB_TABLE_WIDTH;
  if Room < W then
    W := Room;
  if W < TB_TABLE_MIN then
    W := TB_TABLE_MIN;
  Total := 0;
  for i := 0 to 3 do Total := Total + TB_COLUMN_SHARE[i];
  X := Result.BlockLeft - W;
  Result.ColX[0] := X;
  Share := 0;
  for i := 0 to 3 do
  begin
    Share := Share + TB_COLUMN_SHARE[i];
    Result.ColX[i + 1] := X + W * Share / Total;
  end;
  Result.ColX[4] := Result.BlockLeft;                  // (exactly the block's left edge, whatever the rounding)
  Result.RowHeight := (Result.BlockBottom - Result.BlockTop) / TB_ROWS;
  for i := 0 to TB_ROWS do Result.RowY[i] := Result.BlockTop + Result.RowHeight * i;
  Result.NotesLeft := Result.ColX[0];
  Result.NotesRight := Result.BlockRight;
  Result.NotesBottom := Result.BlockTop;
  Result.NotesTop := Result.BlockTop - TB_NOTES_HEIGHT;
  Result.NotesMid := (Result.NotesLeft + Result.NotesRight) / 2;
  Result.NoteL := Result.NotesLeft; Result.NoteT := Result.NotesTop; Result.NoteR := Result.NotesMid; Result.NoteB := Result.NotesBottom;
  Result.RefL := Result.NotesMid; Result.RefT := Result.NotesTop; Result.RefR := Result.NotesRight; Result.RefB := Result.NotesBottom;
  Result.StripTop := Result.NotesTop;
  Result.StripLeft := Result.ColX[0];
end;

{ ===========================================================================
  BlockLayout  (function)
  Parameters:
    Style: TBlockStyle - which block
    PageWidth, PageHeight: Integer - the page
    HasRulers: Boolean - flag
  Returns:
    TExtendedLayout
  Notes:
    See the declaration. The revision table keeps its six rows and the column shares of the extended style; in the full styles it is a line and a half per row (the
    height of the standard block), so it is 162 units high. At the bottom the table is 560 wide or two fifths of the room if that is less (never under 100); NOTES and
    REFERENCE share what is left. At the side the strip is the standard block's width and runs from the top edge of the page (inside the rulers) to the block.
  =========================================================================== }
function BlockLayout(Style: TBlockStyle; PageWidth, PageHeight: Integer; HasRulers: Boolean): TExtendedLayout;
var
  Edge, Avail, W, Share, X, Mid, TableTop: Double;
  i, Total: Integer;
  procedure Table(AX, AW, ATop: Double);
  var
    k: Integer;
  begin
    Result.ColX[0] := AX;
    Share := 0;
    for k := 0 to 3 do
    begin
      Share := Share + TB_FULL_SHARE[k];
      Result.ColX[k + 1] := AX + AW * Share / Total;
    end;
    Result.ColX[4] := AX + AW;
    Result.RowHeight := (Result.BlockBottom - Result.BlockTop) / TB_ROWS;
    for k := 0 to TB_ROWS do
      Result.RowY[k] := ATop + Result.RowHeight * k;
  end;
begin
  Result := ExtendedLayout(PageWidth, PageHeight, HasRulers);
  if Style in [bsLimited, bsExtended, bsCustom, bsFullSide] then      // (the side style is the bottom one turned: UBlockLayout)
    Exit;
  Total := 0;
  for i := 0 to 3 do Total := Total + TB_FULL_SHARE[i];
  Edge := 2;
  if HasRulers then
    Edge := TB_RULER_HEIGHT + 2;
  if Style = bsFullBottom then
  begin
    Avail := Result.BlockLeft - Edge;
    W := Avail * 2 / 5;
    if W > TB_TABLE_WIDTH then W := TB_TABLE_WIDTH;
    if W < TB_TABLE_MIN then W := TB_TABLE_MIN;
    X := Result.BlockLeft - W;
    Table(X, W, Result.BlockTop);
    Mid := (Edge + X) / 2;
    Result.NoteL := Edge; Result.NoteR := Mid; Result.NoteT := Result.BlockTop; Result.NoteB := Result.BlockBottom;
    Result.RefL := Mid; Result.RefR := X; Result.RefT := Result.BlockTop; Result.RefB := Result.BlockBottom;
    Result.StripTop := Result.BlockTop;
    Result.StripLeft := Edge;
  end;
  { the fields of the extended style that the full styles have no use for are given the cells' outer edge }
  Result.NotesLeft := Result.NoteL; Result.NotesTop := Result.NoteT; Result.NotesRight := Result.RefR; Result.NotesBottom := Result.RefB;
  Result.NotesMid := Result.NoteR;
end;

{ ===========================================================================
  WrapToWidth  (function)
  Parameters:
    const Text: String - the text
    MaxWidth: Double - number
    Opts: TDocOptionsBase - the sheet options
    FontNumber: Integer - whole number
    MaxLines: Integer - whole number
  Returns:
    TStringArray
  Notes:
    Each line of the text is filled word by word; spaces where a line breaks are dropped, blank
    lines are kept, and a word wider than MaxWidth is cut where it no longer fits. When there is
    more text than room the last line is shortened and ends with "..." so it can be seen that
    something was left out.
  =========================================================================== }
function WrapToWidth(const Text: String; MaxWidth: Double; Opts: TDocOptionsBase; FontNumber, MaxLines: Integer): TStringArray;
var
  Lines: array of String;
  Paras: TStringArray;
  P, W, Cur, Cand: String;
  i, k, n, Start: Integer;
  procedure Emit(const S: String);
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := S;
  end;
  function Wide(const S: String): Double;
  begin
    if S = '' then
      Result := 0
    else
      Result := Opts.TextExtent(S, FontNumber).cx;
  end;
begin
  SetLength(Result, 0);
  if MaxLines <= 0 then
    Exit;
  { the paragraphs, at the LF line ends }
  n := 0; Start := 1;
  SetLength(Paras, 0);
  P := StringReplace(Text, #13, '', [rfReplaceAll]);
  for i := 1 to Length(P) + 1 do
    if (i > Length(P)) or (P[i] = #10) then
    begin
      SetLength(Paras, n + 1);
      Paras[n] := Copy(P, Start, i - Start);
      Inc(n);
      Start := i + 1;
    end;
  if (Length(Paras) = 1) and (Paras[0] = '') then
    Exit;
  for k := 0 to High(Paras) do
  begin
    P := Paras[k];
    if Trim(P) = '' then begin
      Emit('');
      Continue;
    end;
    Cur := '';
    i := 1;
    while i <= Length(P) do
    begin
      { the next word, with the spaces before it }
      while (i <= Length(P)) and (P[i] = ' ') do Inc(i);
      if i > Length(P) then
        Break;
      W := '';
      while (i <= Length(P)) and (P[i] <> ' ') do begin
        W := W + P[i];
        Inc(i);
      end;
      if Cur = '' then
        Cand := W
      else
        Cand := Cur + ' ' + W;
      if Wide(Cand) <= MaxWidth then
        Cur := Cand
      else
      begin
        if Cur <> '' then begin
          Emit(Cur);
          Cur := '';
        end;
        { a word on its own: cut it where it stops fitting }
        while (W <> '') and (Wide(W) > MaxWidth) do
        begin
          n := Length(W);
          while (n > 1) and (Wide(Copy(W, 1, n)) > MaxWidth) do Dec(n);
          Emit(Copy(W, 1, n));
          W := Copy(W, n + 1, MaxInt);
        end;
        Cur := W;
      end;
    end;
    if Cur <> '' then
      Emit(Cur);
  end;
  if Length(Lines) > MaxLines then
  begin
    SetLength(Lines, MaxLines);
    { the last line gives up its end to say there is more }
    Cur := Lines[MaxLines - 1];
    while (Cur <> '') and (Wide(Cur + '...') > MaxWidth) do SetLength(Cur, Length(Cur) - 1);
    Lines[MaxLines - 1] := Cur + '...';
  end;
  SetLength(Result, Length(Lines));
  for i := 0 to High(Lines) do Result[i] := Lines[i];
end;

end.
