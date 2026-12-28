// SPDX-License-Identifier: LGPL-2.1-or-later
{ The symbol library panel: a frame that shows every open symbol library (.TCLib file) as a tree. The
  top level of the tree is the library file and its children are the symbols (records) in it, so
  several libraries can be open at once, as in TinyCAD. Selecting a symbol shows a preview; double
  clicking it (or clicking the preview) asks the owner to place it.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QLibPanel;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Contnrs, Forms, Controls, ExtCtrls, StdCtrls, ComCtrls, Menus, Graphics, Math, Types,
  UDPoint, UDrawTypes, UGeometry, UDrawingObjects, USymbols, UDesign, ULibrary, UPainter, UPartsDb, UPartPreview, UGlyph, zGlyphThread, Dialogs, Clipbrd, StrUtils;

type
  TPlaceRequest = procedure(Sender: TObject; Lib: TSymbolLibrary; SetIndex, RecIndex: Integer) of object;
  { what the pop-up menu asks for on the library or symbol under the pointer: the symbol commands of TinyCAD's library window }
  TSymbolCommand = (scNew, scEdit, scDelete, scDuplicate, scProperties, scExportSymbol, scExportLibrary, scImport);
  TSymbolCommandEvent = procedure(Sender: TObject; Cmd: TSymbolCommand) of object;
  TCopyToEvent = procedure(Sender: TObject; TargetIndex: Integer) of object;
  TPartRequest = procedure(Sender: TObject; PartIndex: Integer) of object;
  TCloseLibraryQuery = procedure(Sender: TObject; const FileName: String; var Allow: Boolean) of object;

  { one open library file }
  TLibEntry = class
  public
    FileName: String;
    Lib: TSymbolLibrary;
    destructor Destroy; override;
  end;

  { what a symbol node of the tree stands for }
  TLibNodeRef = class
  public
    Entry: TLibEntry;
    SetIndex, RecIndex: Integer;
  end;

  { TfrLibraryPanel }

  TfrLibraryPanel = class(TFrame)
    btnPartsClose: TButton;
    btnPartsOpen: TButton;
    btnPartsRecent: TButton;
    cbPartsLib: TComboBox;
    pnlPartsLibs: TPanel;
    cbPartsGroup: TCheckBox;
    edPartsFilter: TEdit;
    pnlPartsFilter: TPanel;
    dlgPartsOpen: TOpenDialog;
    dlgPartsNew: TSaveDialog;
    edFilter: TEdit;
    ilParts: TImageList;
    lbPartsCaption: TLabel;
    lvParts: TListView;
    lbCaption: TLabel;
    miLibraries: TMenuItem;
    miCloseAllLibs: TMenuItem;
    miCloseLib: TMenuItem;
    miSep: TMenuItem;
    miCopyTo: TMenuItem;
    miImport: TMenuItem;
    miExportLib: TMenuItem;
    miExportSym: TMenuItem;
    miProperties: TMenuItem;
    miDuplicate: TMenuItem;
    miDelete: TMenuItem;
    miEdit: TMenuItem;
    miNew: TMenuItem;
    pcLibrary: TPageControl;
    pbPreview: TPaintBox;
    pbPartPreview: TPaintBox;
    Splitter2: TSplitter;
    pmLibView: TPopupMenu;
    Splitter1: TSplitter;
    tsSymbols: TTabSheet;
    tsParts: TTabSheet;
    tvLib: TTreeView;
    procedure PartsOpenClick(Sender: TObject);
    procedure PartsDblClick(Sender: TObject);
    procedure PartsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure PartsLibChange(Sender: TObject);
    procedure PartsCloseClick(Sender: TObject);
    procedure PartsRecentClick(Sender: TObject);
    procedure PartsRecentItemClick(Sender: TObject);
    procedure PartsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure PartsMenuPopup(Sender: TObject);
    procedure PartsMenuClick(Sender: TObject);
    procedure PartsIconsClick(Sender: TObject);
    procedure PartsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure PartsMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure PartsFilterChange(Sender: TObject);
    procedure PartsGroupClick(Sender: TObject);
    procedure PartsColumnClick(Sender: TObject; Column: TListColumn);
    procedure PartsCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure ShowPartPreview(PartIndex: Integer);
    procedure FilterChange(Sender: TObject);
    procedure PreviewPaint(Sender: TObject);
    procedure TreeChange(Sender: TObject; Node: TTreeNode);
    procedure ListDblClick(Sender: TObject);
    procedure PopupClose(Sender: TObject);
    procedure PopupOpen(Sender: TObject);
    procedure PopupCommand(Sender: TObject);
    procedure PopupCopyTo(Sender: TObject);
    procedure PopupCloseAll(Sender: TObject);
    procedure PopupLibraries(Sender: TObject);
    procedure TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  private
    FEntries: TObjectList;       // the open libraries (TLibEntry, owned)
    FRefs: TObjectList;          // what the symbol nodes stand for (TLibNodeRef, owned; rebuilt with the tree)
    FRebuilding: Boolean;
    FPreviewDesign: TDesignFile;
    FPreviewMethod: TDrawMethod;
    FPartPreview: TSymbolPreview;     // the default symbol of the part chosen on the Parts tab
    FOnPlace: TPlaceRequest;
    FOnChanged: TNotifyEvent;
    FOnPartsFileChanged: TNotifyEvent;
    FOnSymbolCommand: TSymbolCommandEvent;
    FOnCopyTo: TCopyToEvent;
    FOnQueryClose: TCloseLibraryQuery;
    FOnLibraries: TNotifyEvent;
    FCommandItems: array[TSymbolCommand] of TMenuItem;
    FCopyToItem: TMenuItem;
    FPopup: TPopupMenu;
    FLibs: TObjectList;            // the open parts libraries (TPartsLibrary, owned), in the order opened
    FRecent: TStringList;          // the parts files opened lately, newest first
    FRecentMenu: TPopupMenu;
    FPartsLib: TPartsLibrary;      // the parts library the Parts tab shows (one of FLibs), nil for none
    FPartsError: String;
    FOnPartSelected, FOnPartPlace: TPartRequest;
    FGlyphSz: array of Integer;    // the size each part's picture was stored at
    FGlyph: array of Integer;      // the image of each part of the library in ilParts (-1 none), made once for a library
    FGlyphThread: TzGlyphThread;   // reads and draws the icons in the background (zGlyphThread.pas); nil when none is running
    FGlyphPending: Integer;        // icons not read yet
    FRowOfSlot: array of Integer;  // the row of the list that shows each part (-1 not shown)
    FLoadMs, FShowMs: QWord;       // how long the last LoadPartGlyphs and ShowParts took (milliseconds; the performance test reads them)
    FDragRow: TListItem;           // the part row the left button went down on (a drag may start from it)
    FDragFrom: TPoint;
    FDragging: Boolean;
    FPartsMenu: TPopupMenu;        // the pop-up menu of the Parts list (made in code: Place, Edit part, Show products, Copy GUID)
    FPartsMenuItems: array[0..3] of TMenuItem;
    FIconsItem: TMenuItem;
    FGlyphRetry: Boolean;          // the thread gave some icons back (it could not read or decode them): the rows in view are read by the main thread
    FIconLogical: Integer;         // the picture size as set (16..64, at 100 percent screen scaling)
    FScalePct: Integer;            // the screen scaling in percent (100, 125, 150 ..), from the system; the script can set it to test         // Make missing icons
    FOnPartEdit, FOnPartProducts: TPartRequest;
    FHintItem: TListItem;          // the row the hint of the list is made for
    FOnPartsIconSize: TNotifyEvent;
    FPartsShown: Integer;          // how many parts the list shows (a filter hides some)
    FPartsSortCol: Integer;        // -1 = the library's order (class, then name), 0 = by part name, 1 = by class
    FPartsSortAsc: Boolean;
    FPartsGroup: Boolean;
    procedure FillParts;
    procedure SetActiveLib(Index: Integer);
    procedure UpdateLibCombo;
    procedure AddRecent(const FileName: String);
    procedure LoadPartGlyphs;
    procedure LoadOneGlyph(Ix: Integer);
    procedure LoadVisibleGlyphs;
    procedure LoadRowGlyphs(Row, Count: Integer);
    procedure GlyphBatch(const Results: TGlyphResults);
    procedure StopGlyphThread;
    procedure PrioritiseVisible;
    procedure PartsViewChanged(Sender: TObject);
    procedure PartsViewKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PartsViewMouse(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ShowParts;
    function PartMatches(Index: Integer; const Words: TStringArray; const Extra: array of TInt64Array): Boolean;
    procedure Changed;
    procedure Rebuild;
    procedure BuildPreview;
    procedure ClearPreview;
    procedure UpdateCaption;
    function SelectedRef: TLibNodeRef;
    function SelectedEntry: TLibEntry;
    function FindEntry(const FileName: String): Integer;
    function RecordNode(Index: Integer): TTreeNode;
    function CanCloseEntry(Index: Integer): Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenLibrary(const FileName: String);
    procedure CloseLibrary(Index: Integer);
    procedure CloseAll;
    { the index of the open library for a file, or -1 }
    function IndexOfFile(const FileName: String): Integer;
    function LibCount: Integer;
    { CLibraryCollection::GetSymbol + GetDesignSymbol(sheet, 0): the first record of the first set that has a record of this name (ignoring case), in the open libraries; nil when none }
    function FindSymbolByName(const SymName: String; Sheet: TDesignSheet): TDesignFileSymbol;
    { the library of the selected node (a library or one of its symbols), -1 for none; the position of the selected symbol's set in it, -1 when a library is selected }
    function SelectedLibIndex: Integer;
    function SelectedSetIndex: Integer;
    { which record (name) of that symbol is selected, -1 when none }
    function SelectedRecIndex: Integer;
    { show the libraries as they are now (after one was changed under the panel), keeping the selection when the symbol is still there }
    procedure Reload;
    { select a symbol by its id in a library, opening the library }
    function SelectSymbolId(LibIndex: Integer; SymbolId: Int64): Boolean;
    { ask the owner for a symbol command, as the pop-up menu does (nothing when no event is set) }
    procedure Command(Cmd: TSymbolCommand);
    { a pop-up menu item: its text, and whether it is enabled now (as when the menu opens) }
    function CommandEnabled(Cmd: TSymbolCommand): Boolean;
    function LibFileName(Index: Integer): String;
    function LibAt(Index: Integer): TSymbolLibrary;
    procedure SelectRow(Index: Integer);
    procedure PlaceSelected;
    function RowCount: Integer;
    function RowText(Index: Integer): String;
    { the library of the selected node, else the first open library, else nil }
    function Lib: TSymbolLibrary;
    { Parts tab: opens a TCParts file and lists its parts with their icons (24 pixels). False with PartsError set when the file cannot be used. }
    function OpenPartsFile(const FileName: String): Boolean;
    { makes a new, empty parts library at FileName (named after the file) and shows it in the Parts tab; False (PartsError says why) when it could not }
    function NewPartsFile(const FileName: String): Boolean;
    { Parts > New Parts Library...: asks where to save it (an existing file is replaced only after the person agreed in the dialog), then NewPartsFile }
    function NewPartsLibrary: Boolean;
    { the file of the open parts library, '' for none }
    function PartsFileName: String;
    { reads the part list from the file again (after the library editor changed it) and shows it }
    procedure ReloadParts;
    { C4: several parts libraries can be open; the Parts tab shows one (the drop-down above the list). PartsLibrary and PartsFileName are that one. }
    function PartsLibraryCount: Integer;
    function PartsLibraryAt(Index: Integer): TPartsLibrary;
    function ActivePartsIndex: Integer;
    procedure ActivatePartsLibrary(Index: Integer);
    { the open library that has the part with that GUID (the shown one first); the shown one when none has it, nil when none is open }
    function PartsLibraryFor(const PartUID: String): TPartsLibrary;
    { the open library with that file name (nil for none) }
    function PartsLibraryOfFile(const FileName: String): TPartsLibrary;
    { a library file was changed by the editor: that library is read again (and its list shown again when it is the one shown) }
    procedure ReloadPartsFile(const FileName: String);
    { the files of the open libraries and the recent ones, as one text each with | between the names; SetRecentFiles starts the recent list (from the settings) }
    function OpenFilesText: String;
    function RecentFilesText: String;
    procedure SetRecentFiles(const AText: String);
    function RecentCount: Integer;
    function RecentFile(Index: Integer): String;
    procedure ClosePartsFile;
    function PartsRowCount: Integer;
    function PartsRowText(Index: Integer): String;
    function PartsRowImage(Index: Integer): Integer;
    procedure SelectPartRow(Index: Integer);
    { for the self-test script: does the preview under the Parts list show a symbol; a double click on it places the chosen part }
    function PartPreviewShown: Boolean;
    procedure DoubleClickPartPreview;
    function SelectedPartIndex: Integer;
    { C5: a part row can be dragged onto the sheet; the owner's drop handler asks IsPartsDrag(Source) and takes SelectedPartIndex }
    function IsPartsDrag(Source: TObject): Boolean;
    { starts the drag as the mouse would after moving off the row (the self-test script); False when no part is chosen }
    function StartPartsDrag: Boolean;
    procedure PartsDragEnd(Sender, Target: TObject; X, Y: Integer);
    procedure LoadAllGlyphs;
    { draws and stores the icon of every part that has a symbol but no icon, then shows them; returns how many parts got one }
    function MakeMissingIcons: Integer;
    { the screen scaling the pictures follow (percent); a change makes the pictures again at the new size. For a screen whose scaling changed while the program runs, and the self-test. }
    procedure SetScalePercent(Percent: Integer);
    function ScalePercent: Integer;
    function IconPixels: Integer;
    property PartsGlyphPending: Integer read FGlyphPending;
    function PartsGlyphsMade: Integer;           // icons in the image list now (not read on demand)
    function PartsThreadDelivered: Integer;      // icons the thread has put in so far (-1 no thread)
    property PartsLoadMs: QWord read FLoadMs;
    property PartsShowMs: QWord read FShowMs;
    property PartsDragging: Boolean read FDragging;
    { C1: the search text (words are all needed; each is looked for in the name, class and description of a part, in the manufacturer, model number and series of its products, and in its
      tags), grouping by class, and the sort (click on a column heading: the same heading again turns the order round) }
    procedure SetPartsFilter(const AText: String);
    procedure SetPartsGroup(Value: Boolean);
    procedure ClickPartsColumn(Index: Integer);
    function PartsRowIsGroup(Index: Integer): Boolean;
    function PartsShownCount: Integer;
    { C2: the hint of a row (name and class, description, reference letters, how many products are suggested); '' for a class heading }
    function PartHintText(Row: Integer): String;
    { the side of the pictures in the list in pixels (16 to 64); the pictures are picked again from the nearest size each part stores. Ctrl and the mouse wheel over the list change it }
    procedure SetPartIconSize(Size: Integer);
    function PartIconSize: Integer;
    { the size of the picture a row shows, as stored with the part (0 for none) }
    function PartsRowGlyphSize(Row: Integer): Integer;
    { C3: the pop-up menu of the Parts list. The commands act on the part under the pointer (it is chosen first): 0 Place (the same as a double click), 1 Edit part (the owner opens it in the
      parts library editor), 2 Show products (the Products page of the editor for that part), 3 Copy GUID (the part's UID goes on the clipboard) }
    procedure PartsMenuCommand(Cmd: Integer);
    { which commands are enabled now, e.g. '1111' (none for a class heading or no choice) }
    function PartsMenuState: String;
    property OnPartEdit: TPartRequest read FOnPartEdit write FOnPartEdit;
    property OnPartProducts: TPartRequest read FOnPartProducts write FOnPartProducts;
    property OnPartsIconSizeChanged: TNotifyEvent read FOnPartsIconSize write FOnPartsIconSize;
    property PartsLibrary: TPartsLibrary read FPartsLib;
    property PartsError: String read FPartsError;
    { a part of the Parts tab was chosen (OnPartSelected) or double clicked (OnPartPlace: the owner places it) }
    property OnPartSelected: TPartRequest read FOnPartSelected write FOnPartSelected;
    property OnPartPlace: TPartRequest read FOnPartPlace write FOnPartPlace;
    { a parts file was opened or closed (the owner keeps its name to open it again next time) }
    property OnPartsFileChanged: TNotifyEvent read FOnPartsFileChanged write FOnPartsFileChanged;
    property OnPlace: TPlaceRequest read FOnPlace write FOnPlace;
    { a library was opened, closed or read again: the list of libraries in use changed }
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property OnSymbolCommand: TSymbolCommandEvent read FOnSymbolCommand write FOnSymbolCommand;
    { Copy to: the library chosen in the pop-up menu's submenu }
    property OnCopyTo: TCopyToEvent read FOnCopyTo write FOnCopyTo;
    { a library is about to be closed: the owner can refuse (a symbol of it is being edited) }
    property OnQueryClose: TCloseLibraryQuery read FOnQueryClose write FOnQueryClose;
    { Libraries... in the pop-up menu: the owner shows its library list }
    property OnLibraries: TNotifyEvent read FOnLibraries write FOnLibraries;
  end;

implementation

uses UStrings;

{$R *.lfm}

const
  RECENT_PARTS_MAX = 8;       // how many files the recent list keeps

{ ===========================================================================
  TLibEntry.Destroy  (destructor)
  Parameters:  none
  Notes:
    Frees the library this entry holds.
  =========================================================================== }
destructor TLibEntry.Destroy;
begin
  Lib.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TfrLibraryPanel.FilterChange  (procedure)
  Parameters:
    Sender: TObject - the filter box
  Notes:
    Event handler: the filter text changed, so rebuild the tree.
  =========================================================================== }
procedure TfrLibraryPanel.FilterChange(Sender: TObject);
begin
  Rebuild;
end;

{ ===========================================================================
  TfrLibraryPanel.TreeChange  (procedure)
  Parameters:
    Sender: TObject - the tree
    Node: TTreeNode - the node now selected
  Notes:
    Event handler: the selection in the tree changed, so show the preview of the selected symbol
    (nothing is shown for a library node). Ignored while the tree is being rebuilt.
  =========================================================================== }
procedure TfrLibraryPanel.TreeChange(Sender: TObject; Node: TTreeNode);
begin
  if FRebuilding then
    Exit;
  BuildPreview;
  pbPreview.Invalidate;
end;

{ ===========================================================================
  TfrLibraryPanel.ListDblClick  (procedure)
  Parameters:
    Sender: TObject - the tree or the preview
  Notes:
    Event handler: a double click on the tree or a click on the preview asks the owner to place
    the selected symbol. On a library node it does nothing, so the tree's own double-click opens
    or closes it.
  =========================================================================== }
procedure TfrLibraryPanel.ListDblClick(Sender: TObject);
begin
  if Sender = pbPartPreview then
    PartsDblClick(Sender)      // the preview of the Parts tab places the chosen part
  else
    PlaceSelected;      // a library node just opens or closes as the tree does by itself
end;

{ ===========================================================================
  TfrLibraryPanel.PreviewPaint  (procedure)
  Parameters:
    Sender: TObject - the paint box
  Notes:
    Draws the selected symbol, scaled to fit, in the preview area.
  =========================================================================== }
procedure TfrLibraryPanel.PreviewPaint(Sender: TObject);
var
  C: TCanvas;
  T: TTransform;
  P: TSchematicPainter;
  L, Tp, R, B, W, H, Z: Double;
begin
  if Sender = pbPartPreview then
  begin
    FPartPreview.Paint(pbPartPreview.Canvas, Rect(0, 0, pbPartPreview.Width, pbPartPreview.Height));
    Exit;
  end;
  C := pbPreview.Canvas;
  C.Brush.Color := clWhite;
  C.Pen.Color := clSilver;
  C.Rectangle(0, 0, pbPreview.Width, pbPreview.Height);
  if FPreviewMethod = nil then
    Exit;
  L := Min(FPreviewMethod.PointA.x, FPreviewMethod.PointB.x);
  R := Max(FPreviewMethod.PointA.x, FPreviewMethod.PointB.x);
  Tp := Min(FPreviewMethod.PointA.y, FPreviewMethod.PointB.y);
  B := Max(FPreviewMethod.PointA.y, FPreviewMethod.PointB.y);
  W := Max(20, R - L + 40);
  H := Max(20, B - Tp + 40);
  Z := Min((pbPreview.Width - 10) / W, (pbPreview.Height - 10) / H);
  Z := Min(Z, 2.0);
  T := TTransform.Create;
  try
    T.SetZoomFactor(Z);
    T.SetOrigin(DPoint(L - 20 - ((pbPreview.Width - 10) / Z - W) / 2, Tp - 20 - ((pbPreview.Height - 10) / Z - H) / 2));
    P := TSchematicPainter.Create(C, T);
    try
      P.PaintObject(FPreviewMethod, False);
    finally
      P.Free;
    end;
  finally
    T.Free;
  end;
end;

{ ===========================================================================
  TfrLibraryPanel.SelectedRef  (function)
  Parameters:  none
  Returns:
    TLibNodeRef - the symbol's library, set and record, or nil when a library node or nothing is
    selected
  Notes:
    What the selected symbol node stands for.
  =========================================================================== }
function TfrLibraryPanel.SelectedRef: TLibNodeRef;
var
  N: TTreeNode;
begin
  Result := nil;
  N := tvLib.Selected;
  if (N <> nil) and (N.Level = 1) then
    Result := TLibNodeRef(N.Data);
end;

{ ===========================================================================
  TfrLibraryPanel.SelectedEntry  (function)
  Parameters:  none
  Returns:
    TLibEntry - the library entry, or nil when nothing is selected
  Notes:
    The library the selected node belongs to, whether the node is the library itself or one of
    its symbols.
  =========================================================================== }
function TfrLibraryPanel.SelectedEntry: TLibEntry;
var
  N: TTreeNode;
begin
  Result := nil;
  N := tvLib.Selected;
  if N = nil then
    Exit;
  if N.Level = 0 then
    Result := TLibEntry(N.Data)
  else
    Result := TLibNodeRef(N.Data).Entry;
end;

{ ===========================================================================
  TfrLibraryPanel.FindEntry  (function)
  Parameters:
    const FileName: String - full path of the library file
  Returns:
    Integer - its position in the list of open libraries, or -1
  Notes:
    Finds an open library by its file name (ignoring case on systems where that is how files are
    named).
  =========================================================================== }
function TfrLibraryPanel.FindEntry(const FileName: String): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to FEntries.Count - 1 do
    if SameFileName(TLibEntry(FEntries[i]).FileName, FileName) then
    begin
      Result := i;
      Exit;
    end;
end;

{ ===========================================================================
  TfrLibraryPanel.UpdateCaption  (procedure)
  Parameters:  none
  Notes:
    Sets the caption above the tree: none open, the name of the one open library, or how many
    are open.
  =========================================================================== }
procedure TfrLibraryPanel.UpdateCaption;
begin
  case FEntries.Count of
    0: lbCaption.Caption := rsSymbolLibrariesNoneOpen;
    1: lbCaption.Caption := Format(rsSymbolLibrary, [ChangeFileExt(ExtractFileName(TLibEntry(FEntries[0]).FileName), '')]);
  else
    lbCaption.Caption := Format(rsSymbolLibrariesOpen, [FEntries.Count]);
  end;
end;

{ ===========================================================================
  CompareLibNames  (function)
  Parameters:
    List: TStringList
    Index1: Integer - whole number
    Index2: Integer - whole number
  Returns:
    Integer
  Notes:
    Orders the symbols of a library: by the name's characters (so 0 to 9 come before a to z),
    ignoring case; equal names keep the library's order.
  =========================================================================== }
function CompareLibNames(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := CompareStr(List[Index1], List[Index2]);
  if Result = 0 then
    Result := PtrInt(List.Objects[Index1]) - PtrInt(List.Objects[Index2]);
end;

{ ===========================================================================
  TfrLibraryPanel.Rebuild  (procedure)
  Parameters:  none
  Notes:
    Rebuilds the tree from the open libraries: a node per library (with the number of symbols
    shown) and a child per symbol, keeping only the symbols whose name or description contains
    the filter text. While filtering, libraries without a match disappear and the others are
    opened; otherwise each library stays open or closed as it was. The selected symbol stays
    selected if it is still listed.
  =========================================================================== }
procedure TfrLibraryPanel.Rebuild;
var
  i, j, k, m, Matches: Integer;
  Order: TStringList;
  E: TLibEntry;
  Rec: TLibraryRecord;
  Filt, Txt, SelFile: String;
  SelSet, SelRec: Integer;
  Open: TStringList;
  FileNode, RecNode, Reselect: TTreeNode;
  Ref: TLibNodeRef;
  Sel: TLibNodeRef;
begin
  Open := TStringList.Create;
  FRebuilding := True;
  try
    { remember which libraries were expanded and which symbol was selected }
    for i := 0 to tvLib.Items.Count - 1 do
      if (tvLib.Items[i].Level = 0) and tvLib.Items[i].Expanded then
        Open.Add(TLibEntry(tvLib.Items[i].Data).FileName);
    Sel := SelectedRef;
    SelFile := '';
    SelSet := -1;
    SelRec := -1;
    if Sel <> nil then
    begin
      SelFile := Sel.Entry.FileName;
      SelSet := Sel.SetIndex;
      SelRec := Sel.RecIndex;
    end;
    Reselect := nil;
    Filt := LowerCase(Trim(edFilter.Text));
    tvLib.Items.BeginUpdate;
    try
      tvLib.Items.Clear;     // (before the references go, so nothing points at freed data)
      FRefs.Clear;
      for i := 0 to FEntries.Count - 1 do
      begin
        E := TLibEntry(FEntries[i]);
        FileNode := tvLib.Items.Add(nil, '');
        FileNode.Data := E;
        Matches := 0;
        { the symbols of the library in alphabetical order (digits before letters, capitals and small letters alike) }
        Order := TStringList.Create;
        try
          for j := 0 to E.Lib.SetCount - 1 do
            for k := 0 to E.Lib.Sets[j].RecordCount - 1 do
              Order.AddObject(LowerCase(E.Lib.Sets[j].Records[k].Name), TObject(PtrInt(j * 100000 + k)));
          Order.CustomSort(@CompareLibNames);
          for m := 0 to Order.Count - 1 do
          begin
            j := PtrInt(Order.Objects[m]) div 100000;
            k := PtrInt(Order.Objects[m]) mod 100000;
            Rec := E.Lib.Sets[j].Records[k];
            if Rec.Description <> '' then
              Txt := Rec.Name + '  -  ' + Rec.Description
            else
              Txt := Rec.Name;
            if (Filt <> '') and (Pos(Filt, LowerCase(Txt)) = 0) then
              Continue;
            Ref := TLibNodeRef.Create;
            Ref.Entry := E;
            Ref.SetIndex := j;
            Ref.RecIndex := k;
            FRefs.Add(Ref);
            RecNode := tvLib.Items.AddChild(FileNode, Txt);
            RecNode.Data := Ref;
            Inc(Matches);
            if (SameFileName(E.FileName, SelFile)) and (j = SelSet) and (k = SelRec) then
              Reselect := RecNode;
          end;
        finally
          Order.Free;
        end;
        FileNode.Text := ChangeFileExt(ExtractFileName(E.FileName), '') + '  (' + IntToStr(Matches) + ')';
        if Matches = 0 then
        begin
          if Filt <> '' then
            tvLib.Items.Delete(FileNode);     // nothing in this library matches the filter
        end
        else
          { while filtering every library that has a match is open, otherwise they stay as they were }
          FileNode.Expanded := (Filt <> '') or (Open.IndexOf(E.FileName) >= 0);
      end;
    finally
      tvLib.Items.EndUpdate;
    end;
    if Reselect <> nil then
      tvLib.Selected := Reselect;
  finally
    FRebuilding := False;
    Open.Free;
  end;
  ClearPreview;
  BuildPreview;
  pbPreview.Invalidate;
end;

{ ===========================================================================
  TfrLibraryPanel.BuildPreview  (procedure)
  Parameters:  none
  Notes:
    Builds the one-symbol design that the preview draws from the selected symbol, or clears the
    preview when no symbol is selected.
  =========================================================================== }
procedure TfrLibraryPanel.BuildPreview;
var
  Id: Integer;
  Sheet: TDesignSheet;
  Sym: TDesignFileSymbol;
  Ref: TLibNodeRef;
begin
  ClearPreview;
  Ref := SelectedRef;
  if Ref = nil then
    Exit;
  FPreviewDesign := TDesignFile.Create;
  Sheet := FPreviewDesign.AddSheet;
  Sym := Ref.Entry.Lib.GetDesignSymbol(Sheet, Ref.Entry.Lib.Sets[Ref.SetIndex], Ref.RecIndex);
  if Sym = nil then
    Exit;
  Id := Sheet.Options.AddSymbol(Sym);
  FPreviewMethod := TDrawMethod.CreateFromSymbol(Sheet.Options, Id, 0);
  Sheet.Drawing.Add(FPreviewMethod);
  Sheet.UpdateLayout;
end;

{ ===========================================================================
  TfrLibraryPanel.ClearPreview  (procedure)
  Parameters:  none
  Notes:
    Throws away the preview design.
  =========================================================================== }
procedure TfrLibraryPanel.ClearPreview;
begin
  FPreviewMethod := nil;
  FreeAndNil(FPreviewDesign);
end;

{ ===========================================================================
  TfrLibraryPanel.TreeMouseDown  (procedure)
  Parameters:
    Sender: TObject - the tree
    Button: TMouseButton - which button
    Shift: TShiftState - modifier keys
    X: Integer - x in the tree
    Y: Integer - y in the tree
  Notes:
    A right click selects the node under the pointer, so the pop-up menu acts on it.
  =========================================================================== }
procedure TfrLibraryPanel.TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  N: TTreeNode;
begin
  { a right click selects the node under the pointer, so the pop-up menu acts on it }
  if Button = mbRight then
  begin
    N := tvLib.GetNodeAt(X, Y);
    if N <> nil then
      tvLib.Selected := N;
  end;
end;

{ ===========================================================================
  TfrLibraryPanel.PopupClose  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Pop-up menu handler: closes the library the selected node belongs to.
  =========================================================================== }
procedure TfrLibraryPanel.PopupClose(Sender: TObject);
var
  E: TLibEntry;
begin
  E := SelectedEntry;
  if E <> nil then
    CloseLibrary(FEntries.IndexOf(E));
end;

{ ===========================================================================
  TfrLibraryPanel.CanCloseEntry  (function)
  Parameters:
    Index: Integer - position in the list of open libraries
  Returns:
    Boolean - True when the library may be closed
  Notes:
    Asks the owner (OnQueryClose) whether the library can be closed; it cannot while a symbol of
    it is being edited.
  =========================================================================== }
function TfrLibraryPanel.CanCloseEntry(Index: Integer): Boolean;
begin
  Result := True;
  if Assigned(FOnQueryClose) then
    FOnQueryClose(Self, TLibEntry(FEntries[Index]).FileName, Result);
end;

{ ===========================================================================
  TfrLibraryPanel.SelectedLibIndex  (function)
  Parameters:  none
  Returns:
    Integer - the position among the open libraries, -1 when nothing is selected
  Notes:
    The library of the selected node, whether the node is the library or one of its symbols.
  =========================================================================== }
function TfrLibraryPanel.SelectedLibIndex: Integer;
var
  E: TLibEntry;
begin
  E := SelectedEntry;
  if E = nil then
    Result := -1
  else
    Result := FEntries.IndexOf(E);
end;

{ ===========================================================================
  TfrLibraryPanel.SelectedSetIndex  (function)
  Parameters:  none
  Returns:
    Integer - the position of the symbol's set in its library, -1 when a library or nothing is
    selected
  Notes:
    Which symbol is selected.
  =========================================================================== }
function TfrLibraryPanel.SelectedSetIndex: Integer;
var
  R: TLibNodeRef;
begin
  R := SelectedRef;
  if R = nil then
    Result := -1
  else
    Result := R.SetIndex;
end;

{ ===========================================================================
  TfrLibraryPanel.SelectedRecIndex  (function)
  Parameters:  none
  Returns:
    Integer
  Notes:
    Which name of the symbol is selected (a symbol can have several names).
  =========================================================================== }
function TfrLibraryPanel.SelectedRecIndex: Integer;
var
  R: TLibNodeRef;
begin
  R := SelectedRef;
  if R = nil then
    Result := -1
  else
    Result := R.RecIndex;
end;

{ ===========================================================================
  TfrLibraryPanel.Reload  (procedure)
  Parameters:  none
  Notes:
    Shows the libraries as they are now, after one was changed under the panel (a symbol was
    stored, deleted or copied); what was open stays open.
  =========================================================================== }
procedure TfrLibraryPanel.Reload;
begin
  Rebuild;
  UpdateCaption;
end;

{ ===========================================================================
  TfrLibraryPanel.SelectSymbolId  (function)
  Parameters:
    LibIndex: Integer - position among the open libraries
    SymbolId: Int64 - the id of the symbol's set in that library
  Returns:
    Boolean - True when the symbol is listed (the filter may hide it)
  Notes:
    Opens the library and selects the symbol, showing its preview.
  =========================================================================== }
function TfrLibraryPanel.SelectSymbolId(LibIndex: Integer; SymbolId: Int64): Boolean;
var
  i: Integer;
  R: TLibNodeRef;
begin
  Result := False;
  if (LibIndex < 0) or (LibIndex >= FEntries.Count) then
    Exit;
  for i := 0 to tvLib.Items.Count - 1 do
    if tvLib.Items[i].Level = 1 then
    begin
      R := TLibNodeRef(tvLib.Items[i].Data);
      if (R.Entry = TLibEntry(FEntries[LibIndex])) and (R.Entry.Lib.Sets[R.SetIndex].SymbolID = SymbolId) then
      begin
        tvLib.Items[i].Parent.Expanded := True;
        tvLib.Selected := tvLib.Items[i];
        BuildPreview;
        pbPreview.Invalidate;
        Result := True;
        Exit;
      end;
    end;
end;

{ ===========================================================================
  TfrLibraryPanel.CommandEnabled  (function)
  Parameters:
    Cmd: TSymbolCommand - the command
  Returns:
    Boolean - True when it can be asked for now
  Notes:
    New needs a library (or one of its symbols) to be selected; the others need a symbol.
  =========================================================================== }
function TfrLibraryPanel.CommandEnabled(Cmd: TSymbolCommand): Boolean;
begin
  if Cmd in [scNew, scExportLibrary, scImport] then
    Result := SelectedLibIndex >= 0
  else
    Result := SelectedSetIndex >= 0;
end;

{ ===========================================================================
  TfrLibraryPanel.Command  (procedure)
  Parameters:
    Cmd: TSymbolCommand - the command
  Notes:
    Asks the owner (OnSymbolCommand) to do a symbol command on the selection, when it can be
    done.
  =========================================================================== }
procedure TfrLibraryPanel.Command(Cmd: TSymbolCommand);
begin
  if CommandEnabled(Cmd) and Assigned(FOnSymbolCommand) then
    FOnSymbolCommand(Self, Cmd);
end;

{ ===========================================================================
  TfrLibraryPanel.PopupCommand  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Pop-up menu handler for the symbol commands.
  =========================================================================== }
procedure TfrLibraryPanel.PopupCommand(Sender: TObject);
begin
  Command(TSymbolCommand((Sender as TMenuItem).Tag));
end;

{ ===========================================================================
  TfrLibraryPanel.PopupCopyTo  (procedure)
  Parameters:
    Sender: TObject - the menu item (its Tag is the library's position)
  Notes:
    Pop-up menu handler for Copy to.
  =========================================================================== }
procedure TfrLibraryPanel.PopupCopyTo(Sender: TObject);
begin
  if Assigned(FOnCopyTo) and (SelectedSetIndex >= 0) then
    FOnCopyTo(Self, (Sender as TMenuItem).Tag);
end;

{ ===========================================================================
  TfrLibraryPanel.PopupOpen  (procedure)
  Parameters:
    Sender: TObject - the pop-up menu
  Notes:
    As the menu opens the commands are enabled or dimmed for the selection, and Copy to lists
    the open libraries (TinyCAD's FillLibraryNames).
  =========================================================================== }
procedure TfrLibraryPanel.PopupOpen(Sender: TObject);
var
  Cmd: TSymbolCommand;
  i: Integer;
  Item: TMenuItem;
begin
  for Cmd := Low(TSymbolCommand) to High(TSymbolCommand) do FCommandItems[Cmd].Enabled := CommandEnabled(Cmd);
  FCopyToItem.Clear;
  for i := 0 to FEntries.Count - 1 do
  begin
    Item := TMenuItem.Create(FCopyToItem);
    Item.Caption := ChangeFileExt(ExtractFileName(TLibEntry(FEntries[i]).FileName), '');
    Item.Tag := i;
    Item.OnClick := @PopupCopyTo;
    FCopyToItem.Add(Item);
  end;
  FCopyToItem.Enabled := (SelectedSetIndex >= 0) and (FEntries.Count > 0);
end;

{ ===========================================================================
  TfrLibraryPanel.PopupCloseAll  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Pop-up menu handler: closes every library.
  =========================================================================== }
procedure TfrLibraryPanel.PopupCloseAll(Sender: TObject);
begin
  CloseAll;
end;

{ ===========================================================================
  TfrLibraryPanel.PopupLibraries  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Pop-up menu handler: asks the owner (OnLibraries) to show the libraries window.
  =========================================================================== }
procedure TfrLibraryPanel.PopupLibraries(Sender: TObject);
begin
  if Assigned(FOnLibraries) then
    FOnLibraries(Self);
end;

{ ===========================================================================
  TfrLibraryPanel.Create  (constructor)
  Parameters:
    AOwner: TComponent - owner of the frame
  Notes:
    Creates the panel: the lists of open libraries and of symbol references, and the pop-up menu
    (Close library, Close all libraries) of the tree.
  =========================================================================== }
constructor TfrLibraryPanel.Create(AOwner: TComponent);
var
  k: Integer;
  Sep: TMenuItem;
begin
  inherited Create(AOwner);
  FEntries := TObjectList.Create(True);
  FRefs := TObjectList.Create(True);
  FPartPreview := TSymbolPreview.Create;
  FPartsSortCol := -1;
  FIconLogical := 24;
  FScalePct := Max(100, Scale96ToScreen(100));
  ilParts.Width := ((FIconLogical * FScalePct + 50) div 100);
  ilParts.Height := ilParts.Width;
  lvParts.OnResize := @PartsViewChanged;
  lvParts.OnKeyUp := @PartsViewKey;
  lvParts.OnMouseUp := @PartsViewMouse;
  FLibs := TObjectList.Create(True);
  FRecent := TStringList.Create;
  FRecentMenu := TPopupMenu.Create(Self);
  FPartsMenu := TPopupMenu.Create(Self);
  FPartsMenu.OnPopup := @PartsMenuPopup;
  for k := 0 to 3 do
  begin
    FPartsMenuItems[k] := TMenuItem.Create(FPartsMenu);
    FPartsMenuItems[k].Tag := k;
    FPartsMenuItems[k].OnClick := @PartsMenuClick;
    if k = 3 then
    begin
      Sep := TMenuItem.Create(FPartsMenu);
      Sep.Caption := '-';
      FPartsMenu.Items.Add(Sep);
    end;
    FPartsMenu.Items.Add(FPartsMenuItems[k]);
  end;
  FPartsMenuItems[0].Caption := rsPartMenuPlace;
  FPartsMenuItems[0].Hint := rsPartMenuPlaceHint;
  FPartsMenuItems[1].Caption := rsPartMenuEdit;
  FPartsMenuItems[1].Hint := rsPartMenuEditHint;
  FPartsMenuItems[2].Caption := rsPartMenuProducts;
  FPartsMenuItems[2].Hint := rsPartMenuProductsHint;
  FPartsMenuItems[3].Caption := rsPartMenuCopyGuid;
  FPartsMenuItems[3].Hint := rsPartMenuCopyGuidHint;
  Sep := TMenuItem.Create(FPartsMenu);
  Sep.Caption := '-';
  FPartsMenu.Items.Add(Sep);
  FIconsItem := TMenuItem.Create(FPartsMenu);
  FIconsItem.Caption := rsPartMenuMakeIcons;
  FIconsItem.Hint := rsPartMenuMakeIconsHint;
  FIconsItem.OnClick := @PartsIconsClick;
  FPartsMenu.Items.Add(FIconsItem);
  lvParts.PopupMenu := FPartsMenu;
  lvParts.OnMouseDown := @PartsMouseDown;
  lvParts.OnEndDrag := @PartsDragEnd;
  FPartsSortAsc := True;
  { the pop-up menu is in the designer (pmLibView); the code keeps the items its commands and the Copy to list belong to }
  FPopup := pmLibView;
  FCommandItems[scNew] := miNew;
  FCommandItems[scEdit] := miEdit;
  FCommandItems[scDelete] := miDelete;
  FCommandItems[scDuplicate] := miDuplicate;
  FCommandItems[scProperties] := miProperties;
  FCommandItems[scExportSymbol] := miExportSym;
  FCommandItems[scExportLibrary] := miExportLib;
  FCommandItems[scImport] := miImport;
  FCopyToItem := miCopyTo;
  UpdateCaption;
end;

{ ===========================================================================
  TfrLibraryPanel.Destroy  (destructor)
  Parameters:  none
  Notes:
    Drops the preview and the tree, then frees the references and the open libraries.
  =========================================================================== }
destructor TfrLibraryPanel.Destroy;
begin
  StopGlyphThread;
  FPartPreview.Free;
  FLibs.Free;
  FRecent.Free;
  ClearPreview;
  if tvLib <> nil then
    tvLib.Items.Clear;     // (not there if the frame could not be created)
  FRefs.Free;
  FEntries.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TfrLibraryPanel.OpenLibrary  (procedure)
  Parameters:
    const FileName: String - path of the .TCLib file
  Notes:
    Opens a symbol library and adds it to the tree, opened and selected. A library that is
    already open is read again instead of being listed twice. If the file cannot be read the
    error is raised and the tree is unchanged. The filter is cleared so the new library is
    visible.
  =========================================================================== }
procedure TfrLibraryPanel.OpenLibrary(const FileName: String);
var
  New: TSymbolLibrary;
  E: TLibEntry;
  Full: String;
  At, i: Integer;
begin
  Full := ExpandFileName(FileName);
  At := FindEntry(Full);
  if At >= 0 then
  begin
    { already open: read it again (it may have changed); the library object stays, because a symbol being edited holds it }
    New := nil;
    TLibEntry(FEntries[At]).Lib.Reread;
  end
  else
  begin
    New := TSymbolLibrary.Create;
    try
      New.Open(Full);
    except
      New.Free;
      raise;
    end;
  end;
  ClearPreview;
  if At >= 0 then
    E := TLibEntry(FEntries[At])
  else
  begin
    E := TLibEntry.Create;
    E.FileName := Full;
    E.Lib := New;
    FEntries.Add(E);
  end;
  edFilter.Text := '';          // (Rebuild runs from the filter's change event when it had text)
  Rebuild;
  UpdateCaption;
  Changed;
  { open the library that was just opened and select it }
  for i := 0 to tvLib.Items.Count - 1 do
    if (tvLib.Items[i].Level = 0) and (TLibEntry(tvLib.Items[i].Data) = E) then
    begin
      tvLib.Items[i].Expanded := True;
      tvLib.Selected := tvLib.Items[i];
      Break;
    end;
end;

{ ===========================================================================
  TfrLibraryPanel.CloseLibrary  (procedure)
  Parameters:
    Index: Integer - position in the list of open libraries (out of range is ignored)
  Notes:
    Closes one library and removes it from the tree.
  =========================================================================== }
procedure TfrLibraryPanel.CloseLibrary(Index: Integer);
begin
  if (Index < 0) or (Index >= FEntries.Count) then
    Exit;
  if not CanCloseEntry(Index) then
    Exit;
  ClearPreview;
  FRebuilding := True;
  try
    tvLib.Items.Clear;
    FRefs.Clear;
  finally
    FRebuilding := False;
  end;
  FEntries.Delete(Index);       // frees the library
  Rebuild;
  UpdateCaption;
  Changed;
end;

{ ===========================================================================
  TfrLibraryPanel.OpenPartsFile  (function)
  Parameters:
    const FileName: String - the TCParts file
  Returns:
    Boolean - True when it was opened
  Notes:
    Opens a TyCAD parts library for the Parts tab and lists its parts. A file that cannot be used (missing, newer than this program, not a TyCAD parts file)
    leaves the tab as it was and PartsError says why.
  =========================================================================== }
function TfrLibraryPanel.OpenPartsFile(const FileName: String): Boolean;
var
  New: TPartsLibrary;
  At: Integer;
begin
  Result := False;
  FPartsError := '';
  { a file that is open already is shown, not opened twice }
  for At := 0 to FLibs.Count - 1 do
    if SameFileName(TPartsLibrary(FLibs[At]).FileName, FileName) then
    begin
      AddRecent(FileName);
      SetActiveLib(At);
      Exit(True);
    end;
  New := TPartsLibrary.Create;
  try
    New.Open(FileName);
  except
    on E: EPartsError do
    begin
      New.Free;
      FPartsError := E.Message;
      Exit;
    end;
  end;
  FLibs.Add(New);
  AddRecent(FileName);
  SetActiveLib(FLibs.Count - 1);
  Result := True;
end;

{ ===========================================================================
  TfrLibraryPanel.NewPartsFile  (function)
  Parameters:
    const FileName: String - the file to make
  Returns:
    Boolean - True when it was made and opened
  Notes:
    Makes a new parts library (UPartsDb.CreatePartsFile: the schema, the starting classes and rating quantities, no parts) whose name is the file's name without
    its extension, and opens it in the Parts tab. An existing file at FileName is replaced (the caller has asked the person). When it cannot be made, or the
    file made cannot be opened, the tab stays as it was and PartsError says why.
  =========================================================================== }
function TfrLibraryPanel.NewPartsFile(const FileName: String): Boolean;
begin
  Result := False;
  FPartsError := '';
  try
    if FileExists(FileName) then
    begin
      if PartsLibraryOfFile(FileName) <> nil then
      begin
        ActivatePartsLibrary(FLibs.IndexOf(PartsLibraryOfFile(FileName)));
        ClosePartsFile;
      end;
      if not DeleteFile(FileName) then
        raise EPartsError.Create(Format(rsTheExistingFileCannotBe, [FileName]));
    end;
    CreatePartsFile(FileName, ChangeFileExt(ExtractFileName(FileName), ''), '', '');
  except
    on E: EPartsError do
    begin
      FPartsError := E.Message;
      Exit;
    end;
  end;
  Result := OpenPartsFile(FileName);
end;

{ ===========================================================================
  TfrLibraryPanel.NewPartsLibrary  (procedure)
  Parameters:  none
  Notes:
    Parts > New Parts Library...: the Save dialog asks for the file (its own prompt covers replacing a file); a library that cannot be made is explained in a message.
  =========================================================================== }
function TfrLibraryPanel.NewPartsLibrary: Boolean;
begin
  Result := False;
  if not dlgPartsNew.Execute then
    Exit;
  Result := NewPartsFile(dlgPartsNew.FileName);
  if not Result then
    MessageDlg(rsPartsLibrary, FPartsError, mtError, [mbOK], 0);
end;

{ ===========================================================================
  TfrLibraryPanel.PartsFileName  (function)
  Returns:
    String - the file of the open parts library, empty when none is open
  Notes:
    Which file the Parts tab shows.
  =========================================================================== }
function TfrLibraryPanel.PartsFileName: String;
begin
  if FPartsLib <> nil then
    Result := FPartsLib.FileName
  else
    Result := '';
end;

{ ===========================================================================
  TfrLibraryPanel.ReloadParts  (procedure)
  Notes:
    The parts file was changed by the library editor: the library is read again (class tree and parts) and the list is rebuilt, keeping the choice where it can.
  =========================================================================== }
procedure TfrLibraryPanel.ReloadParts;
begin
  if FPartsLib = nil then
    Exit;
  FPartsLib.Reload;
  FillParts;
end;

{ ===========================================================================
  TfrLibraryPanel.ClosePartsFile  (procedure)
  Parameters:  none
  Notes:
    Closes the parts library and empties the list.
  =========================================================================== }
procedure TfrLibraryPanel.ClosePartsFile;
var
  At: Integer;
begin
  At := FLibs.IndexOf(FPartsLib);
  if At < 0 then
    Exit;
  FPartsLib := nil;
  FLibs.Delete(At);                       // (frees the library)
  if At >= FLibs.Count then
    At := FLibs.Count - 1;
  SetActiveLib(At);
end;

{ ===========================================================================
  TfrLibraryPanel.FillParts  (procedure)
  Parameters:  none
  Notes:
    Lists the parts of the open parts library: the icon (the stored size nearest to the 24 pixels of the image list, drawn into it at that size), the name and
    the class. A icon that is not a PNG that can be read is left out (the part is listed without one).
  =========================================================================== }
procedure TfrLibraryPanel.FillParts;
var
  T0: QWord;
begin
  T0 := GetTickCount64;
  LoadPartGlyphs;
  FLoadMs := GetTickCount64 - T0;
  ShowParts;
end;

{ ===========================================================================
  TfrLibraryPanel.LoadPartGlyphs  (procedure)
  Notes:
    Makes the images of the parts of the open library once (the stored size nearest to the 24 pixels of the image list, drawn into it at that size): FGlyph holds the place of each
    part's image in the image list, so showing the list again (a new search, another sort) does not read the pictures again. A picture that is not a PNG that can be read is left out.
  =========================================================================== }
procedure TfrLibraryPanel.LoadPartGlyphs;
var
  i: Integer;
  Jobs: TGlyphJobs;
begin
  { the icons are made by a thread (zGlyphThread): every part's icon waits (-2) until the thread has put it in the image list; a row that needs its icon sooner reads it itself }
  StopGlyphThread;
  ilParts.Clear;
  FGlyphRetry := False;
  SetLength(FGlyph, 0);
  SetLength(FGlyphSz, 0);
  SetLength(FRowOfSlot, 0);
  FGlyphPending := 0;
  if FPartsLib = nil then
    Exit;
  SetLength(FGlyph, FPartsLib.PartCount);
  SetLength(FGlyphSz, FPartsLib.PartCount);
  SetLength(FRowOfSlot, FPartsLib.PartCount);
  for i := 0 to High(FGlyph) do
  begin
    FGlyph[i] := -2;
    FRowOfSlot[i] := -1;
  end;
  FGlyphPending := Length(FGlyph);
  if (FPartsLib.FileName = '') or (Length(FGlyph) = 0) then
    Exit;
  SetLength(Jobs, Length(FGlyph));
  for i := 0 to High(Jobs) do
  begin
    Jobs[i].Slot := i;
    Jobs[i].PartID := FPartsLib.Parts[i].ID;
  end;
  FGlyphThread := TzGlyphThread.Create(FPartsLib.FileName, Jobs, ilParts, ilParts.Width, @GlyphBatch);
end;

function TfrLibraryPanel.PartsGlyphsMade: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to High(FGlyph) do
    if FGlyph[i] >= 0 then
      Inc(Result);
end;

function TfrLibraryPanel.PartsThreadDelivered: Integer;
begin
  if FGlyphThread = nil then
    Result := -1
  else
    Result := FGlyphThread.Delivered;
end;

procedure TfrLibraryPanel.StopGlyphThread;
begin
  if FGlyphThread = nil then
    Exit;
  FGlyphThread.Stop;
  FreeAndNil(FGlyphThread);
end;

{ the main thread, after the thread put a group of pictures in the image list: they go on the rows that show them }
procedure TfrLibraryPanel.GlyphBatch(const Results: TGlyphResults);
var
  i, Slot, Row: Integer;
begin
  lvParts.Items.BeginUpdate;
  try
    for i := 0 to High(Results) do
    begin
      Slot := Results[i].Slot;
      if (Slot < 0) or (Slot >= Length(FGlyph)) or (FGlyph[Slot] <> -2) or (Results[i].ImageIndex = -2) then
        Continue;
      if Results[i].ImageIndex = -3 then
      begin
        FGlyphRetry := True;               // (the thread could not make this one: it stays waiting (-2) and is read here, on the main connection, when a row shows it)
        Continue;
      end;
      FGlyph[Slot] := Results[i].ImageIndex;
      FGlyphSz[Slot] := Results[i].StoredSize;
      Dec(FGlyphPending);
      Row := FRowOfSlot[Slot];
      if (Row >= 0) and (Row < lvParts.Items.Count) and (lvParts.Items[Row].ImageIndex <> FGlyph[Slot]) then
        lvParts.Items[Row].ImageIndex := FGlyph[Slot];
    end;
  finally
    lvParts.Items.EndUpdate;
  end;
  if FGlyphRetry then
    LoadVisibleGlyphs;
end;

{ the icons of the rows in view and a screenful after them are read here, in the main thread (for what the background thread could not do) }
procedure TfrLibraryPanel.LoadVisibleGlyphs;
var
  TopRow, Vis: Integer;
begin
  if lvParts.Items.Count = 0 then
    Exit;
  TopRow := 0;
  if lvParts.TopItem <> nil then
    TopRow := lvParts.TopItem.Index;
  Vis := lvParts.Height div Max(ilParts.Height + 4, 16) + 2;
  LoadRowGlyphs(TopRow, 2 * Vis);
end;

{ the rows in view (and a screenful after them) are done next }
procedure TfrLibraryPanel.PrioritiseVisible;
var
  TopRow, Vis, k, Ix, N: Integer;
  Slots: array of Integer;
begin
  LoadVisibleGlyphs;                 // (the rows in view get their icons now, whatever the thread is doing: a slot done here is marked done for the thread)
  if (FGlyphThread = nil) or (lvParts.Items.Count = 0) then
    Exit;
  TopRow := 0;
  if lvParts.TopItem <> nil then
    TopRow := lvParts.TopItem.Index;
  Vis := lvParts.Height div Max(ilParts.Height + 4, 16) + 2;
  SetLength(Slots, 2 * Vis);
  N := 0;
  for k := TopRow to Min(TopRow + 2 * Vis - 1, lvParts.Items.Count - 1) do
  begin
    Ix := PtrInt(lvParts.Items[k].Data);
    if (Ix >= 0) and (Ix < Length(FGlyph)) and (FGlyph[Ix] = -2) then
    begin
      Slots[N] := Ix;
      Inc(N);
    end;
  end;
  SetLength(Slots, N);
  FGlyphThread.Prioritise(Slots);
end;

procedure TfrLibraryPanel.PartsViewChanged(Sender: TObject);
begin
  PrioritiseVisible;
end;

procedure TfrLibraryPanel.PartsViewKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  PrioritiseVisible;
end;

procedure TfrLibraryPanel.PartsViewMouse(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  PrioritiseVisible;
end;

{ reads the icon of one part when that was not done yet; the row (if one shows it) gets it }
procedure TfrLibraryPanel.LoadOneGlyph(Ix: Integer);
var
  Sz: Integer;
  Png: String;
  Ms: TMemoryStream;
  G: TPortableNetworkGraphic;
  Bmp: TBitmap;
begin
  if (Ix < 0) or (Ix >= Length(FGlyph)) or (FGlyph[Ix] <> -2) then
    Exit;
  FGlyph[Ix] := -1;
  Dec(FGlyphPending);
  if FGlyphThread <> nil then
    FGlyphThread.MarkDone(Ix);
  Png := FPartsLib.GlyphPng(FPartsLib.Parts[Ix].ID, ilParts.Width, Sz);
  FGlyphSz[Ix] := Sz;
  if Png = '' then
    Exit;
  Ms := TMemoryStream.Create;
  G := TPortableNetworkGraphic.Create;
  Bmp := TBitmap.Create;
  try
    try
      Ms.WriteBuffer(Png[1], Length(Png));
      Ms.Position := 0;
      G.LoadFromStream(Ms);
      Bmp.SetSize(ilParts.Width, ilParts.Height);
      Bmp.Canvas.Brush.Color := clWhite;
      Bmp.Canvas.FillRect(0, 0, ilParts.Width, ilParts.Height);
      Bmp.Canvas.StretchDraw(Rect(0, 0, ilParts.Width, ilParts.Height), G);      // (the same size draws 1:1; another size is scaled)
      FGlyph[Ix] := ilParts.Add(Bmp, nil);
    except
      FGlyph[Ix] := -1;
    end;
  finally
    Bmp.Free;
    G.Free;
    Ms.Free;
  end;
end;

{ reads the icons of the rows Row .. Row+Count-1 of the list (only the ones not read yet) and puts them on the rows }
procedure TfrLibraryPanel.LoadRowGlyphs(Row, Count: Integer);
var
  k, Ix: Integer;
begin
  for k := Max(Row, 0) to Min(Row + Count - 1, lvParts.Items.Count - 1) do
  begin
    Ix := PtrInt(lvParts.Items[k].Data);
    if (Ix >= 0) and (Ix < Length(FGlyph)) then
    begin
      if FGlyph[Ix] = -2 then
        LoadOneGlyph(Ix);
      if lvParts.Items[k].ImageIndex <> FGlyph[Ix] then
        lvParts.Items[k].ImageIndex := FGlyph[Ix];
    end;
  end;
end;

{ every icon is read now (the self-test script, and anything that needs them all) }
procedure TfrLibraryPanel.LoadAllGlyphs;
begin
  LoadRowGlyphs(0, lvParts.Items.Count);
end;

{ ===========================================================================
  TfrLibraryPanel.PartMatches  (function)
  Parameters:
    Index: Integer - the part
    const Words: TStringArray - the search words (lower case)
    const Extra: array of TInt64Array - for each word the IDs of the parts it is found in beyond name, class and description
  Returns:
    Boolean - True when every word is found
  =========================================================================== }
function TfrLibraryPanel.PartMatches(Index: Integer; const Words: TStringArray; const Extra: array of TInt64Array): Boolean;
var
  w, k: Integer;
  Hay: String;
  Found: Boolean;
begin
  Result := True;
  with FPartsLib.Parts[Index] do
    Hay := LowerCase(Name + #1 + ClassName + #1 + Description);
  for w := 0 to High(Words) do
  begin
    Found := Pos(Words[w], Hay) > 0;
    if not Found then
      for k := 0 to High(Extra[w]) do
        if Extra[w][k] = FPartsLib.Parts[Index].ID then
        begin
          Found := True;
          Break;
        end;
    if not Found then
      Exit(False);
  end;
end;

{ ===========================================================================
  TfrLibraryPanel.ShowParts  (procedure)
  Notes:
    C1. Fills the list from the open library: the parts that match the search words, sorted by the heading last clicked (the library's order, class then name, until one is), and with a
    heading row for each class when grouping is on (the headings follow the class order of the sort; the parts under a heading by name, turned round when the name heading was clicked
    twice). The part that was chosen stays chosen when it is still shown.
  =========================================================================== }
procedure TfrLibraryPanel.ShowParts;
type
  TRow = record
    Idx: Integer;
    Name, Cls: String;
  end;
var
  Rows: array of TRow;
  Words: TStringArray;
  Extra: array of TInt64Array;
  i, j, n, Chosen: Integer;
  It: TListItem;
  Cnt, Total: Integer;
  Cur: String;
  T: String;
  Tmp: TRow;
  T0: QWord;

  { is A to come before B? }
  function Before(const A, B: TRow): Boolean;
  var
    c: Integer;
  begin
    if FPartsGroup or (FPartsSortCol <> 0) then
    begin
      { class first (grouping, sorting by class, or the library's order): in the class heading's direction when that is the sort, else ascending }
      c := CompareText(A.Cls, B.Cls);
      if c <> 0 then
      begin
        if (FPartsSortCol = 1) and not FPartsSortAsc then
          Exit(c > 0)
        else
          Exit(c < 0);
      end;
    end;
    c := CompareText(A.Name, B.Name);
    if c = 0 then
      Exit(A.Idx < B.Idx);
    if (FPartsSortCol = 0) and not FPartsSortAsc then
      Result := c > 0
    else
      Result := c < 0;
  end;

begin
  T0 := GetTickCount64;
  Chosen := SelectedPartIndex;
  lvParts.Items.BeginUpdate;
  try
    lvParts.Items.Clear;
    FPartPreview.Clear;
    pbPartPreview.Invalidate;
    FPartsShown := 0;
    if FPartsLib = nil then
    begin
      lbPartsCaption.Caption := rsPartsLibraryNoneOpen;
      Exit;
    end;
    { the search words }
    SetLength(Words, 0);
    T := LowerCase(Trim(edPartsFilter.Text));
    while T <> '' do
    begin
      n := Pos(' ', T);
      SetLength(Words, Length(Words) + 1);
      if n = 0 then
      begin
        Words[High(Words)] := T;
        T := '';
      end
      else
      begin
        Words[High(Words)] := Copy(T, 1, n - 1);
        T := TrimLeft(Copy(T, n + 1, MaxInt));
      end;
    end;
    SetLength(Extra, Length(Words));
    for i := 0 to High(Words) do
      Extra[i] := FPartsLib.PartIDsWithText(Words[i]);
    SetLength(Rows, 0);
    Total := FPartsLib.PartCount;
    for i := 0 to Total - 1 do
      if PartMatches(i, Words, Extra) then
      begin
        SetLength(Rows, Length(Rows) + 1);
        Rows[High(Rows)].Idx := i;
        Rows[High(Rows)].Name := FPartsLib.Parts[i].Name;
        Rows[High(Rows)].Cls := FPartsLib.Parts[i].ClassName;
      end;
    { sort (insertion would be slow for thousands: a merge sort by halves is not needed, the library is already in class and name order, so most orders are nearly sorted) }
    if (FPartsSortCol >= 0) or FPartsGroup then
      for i := 1 to High(Rows) do
      begin
        Tmp := Rows[i];
        j := i - 1;
        while (j >= 0) and Before(Tmp, Rows[j]) do
        begin
          Rows[j + 1] := Rows[j];
          Dec(j);
        end;
        Rows[j + 1] := Tmp;
      end;
    FPartsShown := Length(Rows);
    Cur := #0;
    i := 0;
    while i <= High(Rows) do
    begin
      if FPartsGroup and (CompareText(Rows[i].Cls, Cur) <> 0) then
      begin
        Cur := Rows[i].Cls;
        Cnt := 0;
        for j := i to High(Rows) do
          if CompareText(Rows[j].Cls, Cur) = 0 then
            Inc(Cnt)
          else
            Break;
        It := lvParts.Items.Add;
        It.Caption := Format('%s (%d)', [Cur, Cnt]);
        It.SubItems.Add('');
        It.Data := Pointer(PtrInt(-1));
        It.ImageIndex := -1;
      end;
      It := lvParts.Items.Add;
      It.Caption := Rows[i].Name;
      It.SubItems.Add(Rows[i].Cls);
      It.Data := Pointer(PtrInt(Rows[i].Idx));
      if FGlyph[Rows[i].Idx] >= 0 then
        It.ImageIndex := FGlyph[Rows[i].Idx]
      else
        It.ImageIndex := -1;
      Inc(i);
    end;
    if (Length(Words) > 0) then
      lbPartsCaption.Caption := Format(rsPartsLibraryFiltered, [FPartsLib.LibraryName, FPartsShown, Total])
    else
      lbPartsCaption.Caption := Format(rsPartsLibrary2, [FPartsLib.LibraryName]);
    lvParts.Columns[0].SortIndicator := siNone;
    lvParts.Columns[1].SortIndicator := siNone;
    if FPartsSortCol in [0, 1] then
    begin
      if FPartsSortAsc then
        lvParts.Columns[FPartsSortCol].SortIndicator := siAscending
      else
        lvParts.Columns[FPartsSortCol].SortIndicator := siDescending;
    end;
  finally
    lvParts.Items.EndUpdate;
  end;
  for i := 0 to High(FRowOfSlot) do
    FRowOfSlot[i] := -1;
  for i := 0 to lvParts.Items.Count - 1 do
    if (PtrInt(lvParts.Items[i].Data) >= 0) and (PtrInt(lvParts.Items[i].Data) < Length(FRowOfSlot)) then
      FRowOfSlot[PtrInt(lvParts.Items[i].Data)] := i;
  PrioritiseVisible;
  { the part that was chosen stays chosen }
  if Chosen >= 0 then
    for i := 0 to lvParts.Items.Count - 1 do
      if PtrInt(lvParts.Items[i].Data) = Chosen then
      begin
        lvParts.Selected := lvParts.Items[i];
        Break;
      end;
  FShowMs := GetTickCount64 - T0;
end;

procedure TfrLibraryPanel.PartsFilterChange(Sender: TObject);
begin
  ShowParts;
end;

procedure TfrLibraryPanel.PartsGroupClick(Sender: TObject);
begin
  FPartsGroup := cbPartsGroup.Checked;
  ShowParts;
end;

procedure TfrLibraryPanel.PartsColumnClick(Sender: TObject; Column: TListColumn);
begin
  ClickPartsColumn(Column.Index);
end;

{ the heading of a column was clicked: sort by it; the same heading again turns the order round }
procedure TfrLibraryPanel.ClickPartsColumn(Index: Integer);
begin
  if (Index < 0) or (Index > 1) then
    Exit;
  if FPartsSortCol = Index then
    FPartsSortAsc := not FPartsSortAsc
  else
  begin
    FPartsSortCol := Index;
    FPartsSortAsc := True;
  end;
  ShowParts;
end;

procedure TfrLibraryPanel.SetPartsFilter(const AText: String);
begin
  edPartsFilter.Text := AText;      // (OnChange shows the list)
end;

procedure TfrLibraryPanel.SetPartsGroup(Value: Boolean);
begin
  cbPartsGroup.Checked := Value;    // (OnClick shows the list)
end;

{ bold class headings }
procedure TfrLibraryPanel.PartsCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if PtrInt(Item.Data) < 0 then
    Sender.Canvas.Font.Style := [fsBold]
  else
    Sender.Canvas.Font.Style := [];
end;

{ ===========================================================================
  TfrLibraryPanel.PartsOpenClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    The Open button of the Parts tab: asks for a file and opens it; a file that cannot be used is explained in a message.
  =========================================================================== }
procedure TfrLibraryPanel.PartsOpenClick(Sender: TObject);
begin
  if dlgPartsOpen.Execute and not OpenPartsFile(dlgPartsOpen.FileName) then
    MessageDlg(rsPartsLibrary, FPartsError, mtError, [mbOK], 0);
end;

{ ===========================================================================
  TfrLibraryPanel.PartsSelectItem  (procedure)
  Parameters:
    Sender: TObject - the list
    Item: TListItem - the item
    Selected: Boolean - whether it became selected
  Notes:
    Tells the owner which part is chosen.
  =========================================================================== }
procedure TfrLibraryPanel.PartsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and (PtrInt(Item.Data) < 0) then       // a class heading is no part
  begin
    ShowPartPreview(-1);
    Exit;
  end;
  if Selected then
    ShowPartPreview(PtrInt(Item.Data));
  if Selected and Assigned(FOnPartSelected) then
    FOnPartSelected(Self, PtrInt(Item.Data));
end;

{ ===========================================================================
  TfrLibraryPanel.ShowPartPreview  (procedure)
  Parameters:
    PartIndex: Integer - the part chosen on the Parts tab (its index in the open parts library)
  Notes:
    Draws the part's default symbol in the preview under the list; a part without a symbol shows an empty box. A double click on the preview places the part, as one on the list does.
  =========================================================================== }
procedure TfrLibraryPanel.ShowPartPreview(PartIndex: Integer);
begin
  if (FPartsLib <> nil) and (PartIndex >= 0) and (PartIndex < FPartsLib.PartCount) then
    FPartPreview.SetXml(FPartsLib.SymbolXml(FPartsLib.Parts[PartIndex].ID), FPartsLib.Parts[PartIndex].Name)
  else
    FPartPreview.Clear;
  pbPartPreview.Invalidate;
end;

{ ===========================================================================
  TfrLibraryPanel.PartsDblClick  (procedure)
  Parameters:
    Sender: TObject - the list
  Notes:
    A double click on a part asks the owner to place it.
  =========================================================================== }
procedure TfrLibraryPanel.PartsDblClick(Sender: TObject);
begin
  if (lvParts.Selected <> nil) and (PtrInt(lvParts.Selected.Data) >= 0) and Assigned(FOnPartPlace) then
    FOnPartPlace(Self, PtrInt(lvParts.Selected.Data));
end;

function TfrLibraryPanel.PartsRowCount: Integer;
begin
  Result := lvParts.Items.Count;
end;

function TfrLibraryPanel.PartsRowText(Index: Integer): String;
begin
  Result := lvParts.Items[Index].Caption + '|' + lvParts.Items[Index].SubItems[0];
end;

function TfrLibraryPanel.PartsRowImage(Index: Integer): Integer;
begin
  LoadRowGlyphs(Index, 1);
  Result := lvParts.Items[Index].ImageIndex;
end;

function TfrLibraryPanel.PartsRowIsGroup(Index: Integer): Boolean;
begin
  Result := PtrInt(lvParts.Items[Index].Data) < 0;
end;

function TfrLibraryPanel.PartsShownCount: Integer;
begin
  Result := FPartsShown;
end;

function TfrLibraryPanel.PartPreviewShown: Boolean;
begin
  Result := FPartPreview.HasSymbol;
end;

procedure TfrLibraryPanel.DoubleClickPartPreview;
begin
  pbPartPreview.OnDblClick(pbPartPreview);
end;

procedure TfrLibraryPanel.SelectPartRow(Index: Integer);
begin
  lvParts.Selected := lvParts.Items[Index];
end;

function TfrLibraryPanel.SelectedPartIndex: Integer;
begin
  if lvParts.Selected = nil then
    Result := -1
  else
    Result := PtrInt(lvParts.Selected.Data);       // (a class heading is -1 too)
end;

{ ===========================================================================
  TfrLibraryPanel.CloseAll  (procedure)
  Parameters:  none
  Notes:
    Closes every library and empties the tree.
  =========================================================================== }
procedure TfrLibraryPanel.CloseAll;
var
  i: Integer;
begin
  for i := 0 to FEntries.Count - 1 do
    if not CanCloseEntry(i) then
      Exit;           // one is in use: all stay open
  ClearPreview;
  FRebuilding := True;
  try
    tvLib.Items.Clear;
    FRefs.Clear;
  finally
    FRebuilding := False;
  end;
  FEntries.Clear;
  UpdateCaption;
  pbPreview.Invalidate;
  Changed;
end;

{ ===========================================================================
  TfrLibraryPanel.Changed  (procedure)
  Parameters:  none
  Notes:
    Tells the owner (OnChanged) that the libraries in use are not the same any more.
  =========================================================================== }
procedure TfrLibraryPanel.Changed;
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

{ ===========================================================================
  TfrLibraryPanel.IndexOfFile  (function)
  Parameters:
    const FileName: String - path of the file
  Returns:
    Integer - the position among the open libraries, or -1
  Notes:
    Finds the open library read from a file (the same file under another spelling of its path
    counts as the same).
  =========================================================================== }
function TfrLibraryPanel.IndexOfFile(const FileName: String): Integer;
begin
  Result := FindEntry(ExpandFileName(FileName));
end;

{ ===========================================================================
  TfrLibraryPanel.LibCount  (function)
  Parameters:  none
  Returns:
    Integer - the count
  Notes:
    How many libraries are open.
  =========================================================================== }
function TfrLibraryPanel.LibCount: Integer;
begin
  Result := FEntries.Count;
end;

{ ===========================================================================
  TfrLibraryPanel.FindSymbolByName  (function)
  Parameters:
    const SymName: String - text
    Sheet: TDesignSheet - the sheet
  Returns:
    TDesignFileSymbol
  Notes:
    CLibraryCollection::GetSymbol followed by GetDesignSymbol(sheet, 0): the libraries are
    searched in the order they were opened, then their symbols, and the first symbol with a name
    of that spelling (ignoring case) wins. Its first name's definition is built, as the C++ does
    whichever name matched. Used for the oldest binary design objects, which store the symbol by
    name.
  =========================================================================== }
function TfrLibraryPanel.FindSymbolByName(const SymName: String; Sheet: TDesignSheet): TDesignFileSymbol;
var
  e, i, r: Integer;
  SLib: TSymbolLibrary;
  St: TLibrarySymbolSet;
begin
  Result := nil;
  if SymName = '' then
    Exit;
  for e := 0 to FEntries.Count - 1 do
  begin
    SLib := TLibEntry(FEntries[e]).Lib;
    for i := 0 to SLib.SetCount - 1 do
    begin
      St := SLib.Sets[i];
      for r := 0 to St.RecordCount - 1 do
        if CompareText(St.Records[r].Name, SymName) = 0 then
        begin
          Result := SLib.GetDesignSymbol(Sheet, St, 0);
          Exit;
        end;
    end;
  end;
end;

{ ===========================================================================
  TfrLibraryPanel.LibFileName  (function)
  Parameters:
    Index: Integer - position in the list of open libraries
  Returns:
    String - the full path
  Notes:
    The file an open library was read from.
  =========================================================================== }
function TfrLibraryPanel.LibFileName(Index: Integer): String;
begin
  Result := TLibEntry(FEntries[Index]).FileName;
end;

{ ===========================================================================
  TfrLibraryPanel.LibAt  (function)
  Parameters:
    Index: Integer - position in the list of open libraries
  Returns:
    TSymbolLibrary - the library (owned by the panel)
  Notes:
    An open library.
  =========================================================================== }
function TfrLibraryPanel.LibAt(Index: Integer): TSymbolLibrary;
begin
  Result := TLibEntry(FEntries[Index]).Lib;
end;

{ ===========================================================================
  TfrLibraryPanel.Lib  (function)
  Parameters:  none
  Returns:
    TSymbolLibrary - the library, or nil when none is open
  Notes:
    The library of the selected node, otherwise the first open library.
  =========================================================================== }
function TfrLibraryPanel.Lib: TSymbolLibrary;
var
  E: TLibEntry;
begin
  E := SelectedEntry;
  if E <> nil then
    Result := E.Lib
  else if FEntries.Count > 0 then
    Result := TLibEntry(FEntries[0]).Lib
  else
    Result := nil;
end;

{ ===========================================================================
  TfrLibraryPanel.RecordNode  (function)
  Parameters:
    Index: Integer - symbol position, 0-based
  Returns:
    TTreeNode - the node, or nil
  Notes:
    The node of the n-th symbol in tree order (across all libraries, whether or not its library
    is open).
  =========================================================================== }
function TfrLibraryPanel.RecordNode(Index: Integer): TTreeNode;
var
  i, n: Integer;
begin
  Result := nil;
  n := 0;
  for i := 0 to tvLib.Items.Count - 1 do
    if tvLib.Items[i].Level = 1 then
    begin
      if n = Index then
      begin
        Result := tvLib.Items[i];
        Exit;
      end;
      Inc(n);
    end;
end;

{ ===========================================================================
  TfrLibraryPanel.SelectRow  (procedure)
  Parameters:
    Index: Integer - symbol position, 0-based
  Notes:
    Selects the n-th symbol in tree order, opening its library, and shows its preview. An index
    out of range is ignored.
  =========================================================================== }
procedure TfrLibraryPanel.SelectRow(Index: Integer);
var
  N: TTreeNode;
begin
  N := RecordNode(Index);
  if N = nil then
    Exit;
  N.Parent.Expanded := True;
  tvLib.Selected := N;
  BuildPreview;
  pbPreview.Invalidate;
end;

{ ===========================================================================
  TfrLibraryPanel.PlaceSelected  (procedure)
  Parameters:  none
  Notes:
    Asks the owner to place the selected symbol (OnPlace); a library node or no selection does
    nothing.
  =========================================================================== }
procedure TfrLibraryPanel.PlaceSelected;
var
  Ref: TLibNodeRef;
begin
  Ref := SelectedRef;
  if Ref = nil then
    Exit;
  if Assigned(FOnPlace) then
    FOnPlace(Self, Ref.Entry.Lib, Ref.SetIndex, Ref.RecIndex);
end;

{ ===========================================================================
  TfrLibraryPanel.RowCount  (function)
  Parameters:  none
  Returns:
    Integer - the count
  Notes:
    How many symbols the tree lists (those matching the filter), across all libraries.
  =========================================================================== }
function TfrLibraryPanel.RowCount: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to tvLib.Items.Count - 1 do
    if tvLib.Items[i].Level = 1 then
      Inc(Result);
end;

{ ===========================================================================
  TfrLibraryPanel.RowText  (function)
  Parameters:
    Index: Integer - symbol position, 0-based
  Returns:
    String - the text, or empty when out of range
  Notes:
    The text of the n-th symbol in tree order: its name and description.
  =========================================================================== }
function TfrLibraryPanel.RowText(Index: Integer): String;
var
  N: TTreeNode;
begin
  N := RecordNode(Index);
  if N = nil then
    Result := ''
  else
    Result := N.Text;
end;

{ ===========================================================================
  TfrLibraryPanel.PartHintText  (function)
  Parameters:
    Row: Integer - the row of the list
  Returns:
    String - the lines of the hint, '' for a class heading or a row that is not there
  =========================================================================== }
function TfrLibraryPanel.PartHintText(Row: Integer): String;
var
  Ix: Integer;
begin
  Result := '';
  if (FPartsLib = nil) or (Row < 0) or (Row >= lvParts.Items.Count) then
    Exit;
  Ix := PtrInt(lvParts.Items[Row].Data);
  if Ix < 0 then
    Exit;
  with FPartsLib.Parts[Ix] do
  begin
    Result := Name + ' (' + ClassName + ')';
    if Description <> '' then
      Result := Result + LineEnding + Description;
    if RefPrefix <> '' then
      Result := Result + LineEnding + Format(rsPartHintRef, [RefPrefix]);
    Result := Result + LineEnding + Format(rsPartHintProducts, [FPartsLib.SuggestedProductCount(ID)]);
  end;
end;

{ the pointer moves over the list: the hint is the one of the row under it }
procedure TfrLibraryPanel.PartsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  It: TListItem;
begin
  { C5: the left button held and moved a few pixels off the part it went down on starts a drag }
  if (ssLeft in Shift) and (FDragRow <> nil) and not FDragging and
     ((Abs(X - FDragFrom.X) >= 6) or (Abs(Y - FDragFrom.Y) >= 6)) then
  begin
    lvParts.Selected := FDragRow;
    FDragging := True;
    lvParts.BeginDrag(True);
    Exit;
  end;
  It := lvParts.GetItemAt(X, Y);
  if It = FHintItem then
    Exit;
  FHintItem := It;
  if It = nil then
    lvParts.Hint := rsPartsListHint
  else if PartHintText(It.Index) = '' then
    lvParts.Hint := rsPartsListHint
  else
    lvParts.Hint := PartHintText(It.Index);
  Application.CancelHint;
end;

function TfrLibraryPanel.PartIconSize: Integer;
begin
  Result := FIconLogical;
end;

function TfrLibraryPanel.PartsRowGlyphSize(Row: Integer): Integer;
var
  Ix: Integer;
begin
  Result := 0;
  if (Row < 0) or (Row >= lvParts.Items.Count) then
    Exit;
  LoadRowGlyphs(Row, 1);
  Ix := PtrInt(lvParts.Items[Row].Data);
  if (Ix >= 0) and (Ix < Length(FGlyphSz)) then
    Result := FGlyphSz[Ix];
end;

procedure TfrLibraryPanel.SetPartIconSize(Size: Integer);
begin
  if Size < 16 then
    Size := 16;
  if Size > 64 then
    Size := 64;
  if (Size = FIconLogical) and (ilParts.Width = ((Size * FScalePct + 50) div 100)) then
    Exit;
  FIconLogical := Size;
  ilParts.Width := ((Size * FScalePct + 50) div 100);       // (C8: the picture is as many pixels as the screen scaling makes of Size: 24 is 36 at 150 percent)
  ilParts.Height := ilParts.Width;
  FHintItem := nil;
  if FPartsLib <> nil then
  begin
    LoadPartGlyphs;
    ShowParts;
  end;
  if Assigned(FOnPartsIconSize) then
    FOnPartsIconSize(Self);
end;

{ Ctrl and the wheel over the list make the pictures larger or smaller, one step of 16, 20, 24, 32, 40, 48, 64 each notch }
procedure TfrLibraryPanel.PartsMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
const
  Steps: array[0..6] of Integer = (16, 20, 24, 32, 40, 48, 64);
var
  i, At: Integer;
begin
  if not (ssCtrl in Shift) then
  begin
    PrioritiseVisible;
    Exit;
  end;
  At := 0;
  for i := 0 to High(Steps) do
    if Steps[i] <= FIconLogical then
      At := i;
  if WheelDelta > 0 then
    Inc(At)
  else
    Dec(At);
  if At < 0 then
    At := 0;
  if At > High(Steps) then
    At := High(Steps);
  SetPartIconSize(Steps[At]);
  Handled := True;
end;

{ a right click over a row chooses it first (a class heading or empty space chooses nothing) }
procedure TfrLibraryPanel.PartsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  It: TListItem;
begin
  It := lvParts.GetItemAt(X, Y);
  if Button = mbLeft then
  begin
    if (It <> nil) and (PtrInt(It.Data) >= 0) then
      FDragRow := It
    else
      FDragRow := nil;
    FDragFrom := Point(X, Y);
    Exit;
  end;
  if Button <> mbRight then
    Exit;
  if (It <> nil) and (PtrInt(It.Data) >= 0) then
    lvParts.Selected := It;
end;

function TfrLibraryPanel.IsPartsDrag(Source: TObject): Boolean;
begin
  Result := (Source = lvParts) and (SelectedPartIndex >= 0);
end;

function TfrLibraryPanel.StartPartsDrag: Boolean;
begin
  Result := SelectedPartIndex >= 0;
  FDragging := Result;
end;

procedure TfrLibraryPanel.PartsDragEnd(Sender, Target: TObject; X, Y: Integer);
begin
  FDragging := False;
  FDragRow := nil;
end;

{ ===========================================================================
  TfrLibraryPanel.PartsMenuState  (function)
  Parameters:  none
  Notes:
    Return one enabled flag for each of the four parts menu commands based on the active library and
    selected row.
  =========================================================================== }
function TfrLibraryPanel.PartsMenuState: String;
var
  i: Integer;
  Ok: Boolean;
begin
  Ok := (FPartsLib <> nil) and (lvParts.Selected <> nil) and (PtrInt(lvParts.Selected.Data) >= 0);
  Result := '';
  for i := 0 to 3 do
    Result := Result + IfThen(Ok and ((i = 0) or (i = 3) or (FPartsLib.FileName <> '')), '1', '0');
end;

{ ===========================================================================
  TfrLibraryPanel.PartsMenuPopup  (procedure)
  Parameters:
    Sender: TObject - Parts popup menu
  Notes:
    Update the enabled state of the parts menu items immediately before the popup opens.
  =========================================================================== }
procedure TfrLibraryPanel.PartsMenuPopup(Sender: TObject);
var
  St: String;
  i: Integer;
begin
  St := PartsMenuState;
  for i := 0 to 3 do
    FPartsMenuItems[i].Enabled := St[i + 1] = '1';
  FIconsItem.Enabled := FPartsLib <> nil;
end;

procedure TfrLibraryPanel.SetScalePercent(Percent: Integer);
begin
  if Percent < 100 then
    Percent := 100;
  if Percent > 400 then
    Percent := 400;
  if Percent = FScalePct then
    Exit;
  FScalePct := Percent;
  ilParts.Width := ((FIconLogical * FScalePct + 50) div 100);
  ilParts.Height := ilParts.Width;
  FHintItem := nil;
  if FPartsLib <> nil then
  begin
    LoadPartGlyphs;
    ShowParts;
  end;
end;

function TfrLibraryPanel.ScalePercent: Integer;
begin
  Result := FScalePct;
end;

function TfrLibraryPanel.IconPixels: Integer;
begin
  Result := ilParts.Width;
end;

function TfrLibraryPanel.MakeMissingIcons: Integer;
var
  Tmp: TPartsLibrary;
begin
  Result := 0;
  if FPartsLib = nil then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    try
      { the Parts tab reads the file only; the pictures are written by a copy opened for editing (refused when the editor has the file) }
      Tmp := TPartsLibrary.Create;
      try
        Tmp.OpenForEdit(FPartsLib.FileName);
        Result := MakeMissingGlyphs(Tmp);
      finally
        Tmp.Free;
      end;
    except
      on E: EPartsError do
        FPartsError := E.Message;       // (the menu command shows it)
    end;
    if Result > 0 then
      FillParts;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrLibraryPanel.PartsIconsClick(Sender: TObject);
begin
  FPartsError := '';
  MakeMissingIcons;
  if FPartsError <> '' then
    MessageDlg(rsPartsLibrary, FPartsError, mtError, [mbOK], 0);
end;

procedure TfrLibraryPanel.PartsMenuClick(Sender: TObject);
begin
  PartsMenuCommand((Sender as TMenuItem).Tag);
end;

{ ===========================================================================
  TfrLibraryPanel.PartsMenuCommand  (procedure)
  Parameters:
    Cmd: Integer - Command number stored in the menu item tag
  Notes:
    Dispatch the requested library command using the current parts list selection.
  =========================================================================== }
procedure TfrLibraryPanel.PartsMenuCommand(Cmd: Integer);
var
  Ix: Integer;
begin
  if PartsMenuState[Cmd + 1] <> '1' then
    Exit;
  Ix := PtrInt(lvParts.Selected.Data);
  case Cmd of
    0: if Assigned(FOnPartPlace) then FOnPartPlace(Self, Ix);
    1: if Assigned(FOnPartEdit) then FOnPartEdit(Self, Ix);
    2: if Assigned(FOnPartProducts) then FOnPartProducts(Self, Ix);
    3: Clipboard.AsText := FPartsLib.Parts[Ix].UID;
  end;
end;

{ ===========================================================================
  TfrLibraryPanel.SetActiveLib  (procedure)
  Parameters:
    Index: Integer - the library to show, -1 for none
  Notes:
    C4. Shows that library in the Parts tab (the list, the drop-down, the caption) and tells the owner (OnPartsFileChanged).
  =========================================================================== }
procedure TfrLibraryPanel.SetActiveLib(Index: Integer);
begin
  if (Index >= 0) and (Index < FLibs.Count) then
    FPartsLib := TPartsLibrary(FLibs[Index])
  else
    FPartsLib := nil;
  FHintItem := nil;
  UpdateLibCombo;
  FillParts;
  if Assigned(FOnPartsFileChanged) then
    FOnPartsFileChanged(Self);
end;

{ the drop-down lists the open libraries by name (with the file name too when two have the same name) }
procedure TfrLibraryPanel.UpdateLibCombo;
var
  i, j: Integer;
  Nm: String;
  Dup: Boolean;
begin
  cbPartsLib.Items.BeginUpdate;
  try
    cbPartsLib.Items.Clear;
    for i := 0 to FLibs.Count - 1 do
    begin
      Nm := TPartsLibrary(FLibs[i]).LibraryName;
      Dup := False;
      for j := 0 to FLibs.Count - 1 do
        if (j <> i) and SameText(TPartsLibrary(FLibs[j]).LibraryName, Nm) then
          Dup := True;
      if Dup then
        Nm := Nm + ' (' + ExtractFileName(TPartsLibrary(FLibs[i]).FileName) + ')';
      cbPartsLib.Items.Add(Nm);
    end;
    cbPartsLib.ItemIndex := FLibs.IndexOf(FPartsLib);
  finally
    cbPartsLib.Items.EndUpdate;
  end;
  btnPartsClose.Enabled := FPartsLib <> nil;
end;

procedure TfrLibraryPanel.PartsLibChange(Sender: TObject);
begin
  if cbPartsLib.ItemIndex <> FLibs.IndexOf(FPartsLib) then
    SetActiveLib(cbPartsLib.ItemIndex);
end;

procedure TfrLibraryPanel.PartsCloseClick(Sender: TObject);
begin
  ClosePartsFile;
end;

function TfrLibraryPanel.PartsLibraryCount: Integer;
begin
  Result := FLibs.Count;
end;

function TfrLibraryPanel.PartsLibraryAt(Index: Integer): TPartsLibrary;
begin
  Result := TPartsLibrary(FLibs[Index]);
end;

function TfrLibraryPanel.ActivePartsIndex: Integer;
begin
  Result := FLibs.IndexOf(FPartsLib);
end;

procedure TfrLibraryPanel.ActivatePartsLibrary(Index: Integer);
begin
  if (Index >= 0) and (Index < FLibs.Count) and (TPartsLibrary(FLibs[Index]) <> FPartsLib) then
    SetActiveLib(Index);
end;

function TfrLibraryPanel.PartsLibraryFor(const PartUID: String): TPartsLibrary;
var
  i: Integer;
begin
  Result := FPartsLib;
  if (PartUID = '') or (FPartsLib = nil) or (FPartsLib.FindPart(PartUID) >= 0) then
    Exit;
  for i := 0 to FLibs.Count - 1 do
    if TPartsLibrary(FLibs[i]).FindPart(PartUID) >= 0 then
      Exit(TPartsLibrary(FLibs[i]));
end;

function TfrLibraryPanel.PartsLibraryOfFile(const FileName: String): TPartsLibrary;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FLibs.Count - 1 do
    if SameFileName(TPartsLibrary(FLibs[i]).FileName, FileName) then
      Exit(TPartsLibrary(FLibs[i]));
end;

procedure TfrLibraryPanel.ReloadPartsFile(const FileName: String);
var
  L: TPartsLibrary;
begin
  L := PartsLibraryOfFile(FileName);
  if L = nil then
    Exit;
  L.Reload;
  if L = FPartsLib then
    FillParts;
end;

function TfrLibraryPanel.OpenFilesText: String;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FLibs.Count - 1 do
    Result := Result + IfThen(i > 0, '|', '') + TPartsLibrary(FLibs[i]).FileName;
end;

function TfrLibraryPanel.RecentFilesText: String;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FRecent.Count - 1 do
    Result := Result + IfThen(i > 0, '|', '') + FRecent[i];
end;

procedure TfrLibraryPanel.SetRecentFiles(const AText: String);
var
  T, Item: String;
  n: Integer;
begin
  FRecent.Clear;
  T := AText;
  while T <> '' do
  begin
    n := Pos('|', T);
    if n = 0 then
    begin
      Item := T;
      T := '';
    end
    else
    begin
      Item := Copy(T, 1, n - 1);
      T := Copy(T, n + 1, MaxInt);
    end;
    if (Item <> '') and (FRecent.Count < RECENT_PARTS_MAX) then
      FRecent.Add(Item);
  end;
end;

function TfrLibraryPanel.RecentCount: Integer;
begin
  Result := FRecent.Count;
end;

function TfrLibraryPanel.RecentFile(Index: Integer): String;
begin
  Result := FRecent[Index];
end;

{ the file is put first in the recent list (once), the list keeps RECENT_PARTS_MAX files }
procedure TfrLibraryPanel.AddRecent(const FileName: String);
var
  i: Integer;
begin
  for i := FRecent.Count - 1 downto 0 do
    if SameFileName(FRecent[i], FileName) then
      FRecent.Delete(i);
  FRecent.Insert(0, ExpandFileName(FileName));
  while FRecent.Count > RECENT_PARTS_MAX do
    FRecent.Delete(FRecent.Count - 1);
end;

{ the Recent button: a menu of the files opened lately (the ones that are no longer there are left out) }
procedure TfrLibraryPanel.PartsRecentClick(Sender: TObject);
var
  i: Integer;
  Mi: TMenuItem;
  P: TPoint;
begin
  FRecentMenu.Items.Clear;
  for i := 0 to FRecent.Count - 1 do
    if FileExists(FRecent[i]) then
    begin
      Mi := TMenuItem.Create(FRecentMenu);
      Mi.Caption := FRecent[i];
      Mi.Tag := i;
      Mi.OnClick := @PartsRecentItemClick;
      FRecentMenu.Items.Add(Mi);
    end;
  if FRecentMenu.Items.Count = 0 then
  begin
    Mi := TMenuItem.Create(FRecentMenu);
    Mi.Caption := rsPartsNoRecent;
    Mi.Enabled := False;
    FRecentMenu.Items.Add(Mi);
  end;
  P := btnPartsRecent.ClientToScreen(Point(0, btnPartsRecent.Height));
  FRecentMenu.PopUp(P.X, P.Y);
end;

procedure TfrLibraryPanel.PartsRecentItemClick(Sender: TObject);
begin
  if not OpenPartsFile(FRecent[(Sender as TMenuItem).Tag]) then
    MessageDlg(rsPartsLibrary, FPartsError, mtError, [mbOK], 0);
end;

end.
