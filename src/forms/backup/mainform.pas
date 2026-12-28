{ The main window: main menu, a top-aligned page control that is the ribbon, the symbol library
  panel, the drawing area, sheet tabs and a status bar. Built entirely in code.

  The ribbon tabs hold plain buttons (Home, Draw, Ladder, Library, View) and a Properties tab whose
  editors are made from whatever is selected: one object shows its properties; several objects show
  the properties they share and a change applies to all of them (the mass change). Nothing pops up.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit MainForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, Menus, ComCtrls, ExtCtrls, StdCtrls, Buttons,
  LCLType, LCLProc, TypInfo, Math, Spin, UDPoint, UDrawTypes, UGeometry, UResources, UDrawingObjects, USymbols, UDesign, UDsnBinary, ULibrary, ULibXML, UPaper,
  UProps, UUndo, UView, UDialogs, consts, Fnewdoc, Fabout, QLibPanel, QFindPanel, UDocs, USettings, UOptions, Foptions, {Fcolors,}
  UFind, Fdetails, Fpagesetup, Fpartslist, UPartsList, Fnetlist, UNetWriters, USpiceVhdl, UErc, Fercopts, Fercwin, UAnnotate, Fannotate, Types,
  Finput, Fbase, QPropFrame, QPropFrameList, StrUtils, Printers, PrintersDlgs, UPrint, UPrintRun, Fprint, Fpreview, UExport, Fexport, Flibraries,
  ULibManager, USymEdit, Fsymprops, Fsymparts, FPropTester, QPropBase, FFillDropDown, FDropDownBase, FBusDropDown, osver, UDocTabs, URibbon, UViewRulers;

const
  PROPS_TAB = 'View';          // the ribbon page that holds the Properties panel of the selection (there is no Properties page)
  CHOOSE_ACTION: array[TAnnotateAction] of String = ('add', 'remove');
  CHOOSE_WHICH: array[TAnnotateWhich] of String = ('all', 'unnum', 'match');
  CHOOSE_VALUE: array[TAnnotateStart] of String = ('default', 'start');

type
  { which setting of the sheet's details panel on the ribbon is being applied }
  TSheetDetail = (sdRulers, sdCols, sdRows, sdBorder, sdMargin, sdExtended);

  TPropEditor = record
    Def: TPropDef;
    Control: TControl;
    Mixed: Boolean;
    Shown: Double;       // for a number box: the value it was last given, so an edit that changed nothing is not applied (and rounded)
    ShownText: String;   // for a box holding text or a number as text (a font name, a size): the text it was last given
    Mode: TBindMode;     // how the control edits its choice or yes/no (bmNormal for every control BuildEditors makes)
    OldClick: TNotifyEvent;   // the frame's own OnClick of a button, which is still called
  end;

  TControlCracker = class(TControl);      // (Click is protected)
  PPropEditor = ^TPropEditor;
  TPropEditorArray = array of TPropEditor;

  { TfrmMain }

  TfrmMain = class(TForm)
    cbSheetDetailsShowRuler: TCheckBox;
    cbSheetDetailsBorder: TCheckBox;
    cbSheetDetailsExtended: TCheckBox;
    cbViewPositionShow: TCheckBox;
    edSheetDetailsCols: TEdit;
    edSheetDetailsRows: TEdit;
    edSheetDetailsMargin: TEdit;
    frameLibraryPanel: TfrLibraryPanel;
    Label1: TLabel;
    lbPropsProperties: TLabel;
    lbDrawMeasure: TLabel;
    lbDrawLadder: TLabel;
    lbDrawWires: TLabel;
    lbViewGrid: TLabel;
    lbViewView: TLabel;
    lbSheetDetailsMargin: TLabel;
    lbSheetDetailsRows: TLabel;
    lbSheetDetailsCols: TLabel;
    lbSheetDetails: TLabel;
    lbSheetDoc: TLabel;
    lbSheetSheets: TLabel;
    lbHomeFile: TLabel;
    lbHomeSelection: TLabel;
    lbHomeEdit: TLabel;
    mEdit: TMenuItem;
    mDelete: TMenuItem;
    mAddSheet: TMenuItem;
    MenuItem1: TMenuItem;
    Separator7: TMenuItem;
    miRotateL: TMenuItem;
    miRotateR: TMenuItem;
    miFlip: TMenuItem;
    miBringFront: TMenuItem;
    miSendBack: TMenuItem;
    miColors: TMenuItem;
    miReplaceSymbol: TMenuItem;
    miDocList: TMenuItem;
    miPrevDoc: TMenuItem;
    miNextDoc: TMenuItem;
    miDrawInsertPicture: TSpeedButton;
    miDrawPin: TSpeedButton;
    Separator12: TMenuItem;
    miZoomOut: TMenuItem;
    miZoomIn: TMenuItem;
    miObjProps: TMenuItem;
    miInsertPicture: TMenuItem;
    Separator11: TMenuItem;
    miCopyTo: TMenuItem;
    miFindPrev: TMenuItem;
    miFindNext: TMenuItem;
    miFindReplace: TMenuItem;
    miFind: TMenuItem;
    miSearch: TMenuItem;
    miFileImport: TMenuItem;
    miDrawContact: TMenuItem;
    miDrawRefLine: TMenuItem;
    plPropsProperties: TPanel;
    plSep13: TPanel;
    plSelect: TPanel;
    sbDrawSelect: TSpeedButton;
    Separator10: TMenuItem;
    miExportImage: TMenuItem;
    Separator2: TMenuItem;
    miShowPositionBar: TMenuItem;
    miShowViewRulers: TMenuItem;
    miLadderRails: TMenuItem;
    miLadderRungs: TMenuItem;
    miDrawRulerAB: TMenuItem;
    miDrawRulerH: TMenuItem;
    miDrawRulerV: TMenuItem;
    miDrawCloud: TMenuItem;
    miDrawNote: TMenuItem;
    miDrawArc: TMenuItem;
    miDrawCircle: TMenuItem;
    miDrawRect: TMenuItem;
    miDrawPolygon: TMenuItem;
    miDrawLine: TMenuItem;
    miDrawText: TMenuItem;
    miSymNew, miSymEdit, miSymDelete, miSymDuplicate, miSymCommandProps, miSymPin, miSymOrigin, miSymStore, miSymProps, miSymParts, miSymPrevPart, miSymNextPart, miSymExport, miSymExportLib, miSymImport: TMenuItem;
    sepSymbol1, sepSymbol2, sepSymbol3: TMenuItem;
    miDrawBusSlash: TMenuItem;
    miDrawBus: TMenuItem;
    miDrawPower: TMenuItem;
    miDrawWireNoCon: TMenuItem;
    miDrawJunction: TMenuItem;
    miDrawLabel: TMenuItem;
    miDrawWire: TMenuItem;
    miMeasure: TMenuItem;
    miShapes: TMenuItem;
    miWires: TMenuItem;
    miMoveSheetRight: TMenuItem;
    miMoveSheetLeft: TMenuItem;
    Panel1: TPanel;
    plDrawLadder: TPanel;
    plSep12: TPanel;
    plSep11: TPanel;
    plDrawShapes: TPanel;
    plDrawMeasure: TPanel;
    plSep10: TPanel;
    rpDrawWires: TPanel;
    sbDrawLadderAdd: TSpeedButton;
    sbDrawLadderLink: TSpeedButton;
    sbDrawLadderContact: TSpeedButton;
    sbDrawLadderRungs: TSpeedButton;
    sbDrawShapesArc: TSpeedButton;
    sbDrawMeasureRulerV: TSpeedButton;
    sbDrawShapesNote: TSpeedButton;
    sbDrawShapesCloud: TSpeedButton;
    sbDrawMeasureRulerH: TSpeedButton;
    sbDrawShapesRect: TSpeedButton;
    sbDrawShapesPoly: TSpeedButton;
    sbDrawShapesCircle: TSpeedButton;
    sbDrawMeasureRulerAB: TSpeedButton;
    sbDrawWiresText: TSpeedButton;
    sbDrawWiresJunction: TSpeedButton;
    sbDrawWiresPower: TSpeedButton;
    sbDrawWiresNoConnect: TSpeedButton;
    sbDrawWiresBus: TSpeedButton;
    sbDrawWiresBusSlash: TSpeedButton;
    sbDrawShapesLine: TSpeedButton;
    sbDrawWiresWireLabel: TSpeedButton;
    sbHomeFilePrint: TSpeedButton;
    sbHomeFilePrintPreview: TSpeedButton;
    sbHomeFilePageSetup: TSpeedButton;
    sbHomeFilePrintSetup: TSpeedButton;
    sbDrawWiresWire: TSpeedButton;
    Separator9: TMenuItem;
    miRenameSheet: TMenuItem;
    miCloseAll: TMenuItem;
    miClose: TMenuItem;
    miDetails: TMenuItem;
    Separator8: TMenuItem;
    miSelect: TMenuItem;
    Separator6: TMenuItem;
    miDupe: TMenuItem;
    miPaste: TMenuItem;
    miCopy: TMenuItem;
    miCut: TMenuItem;
    mTheme: TMenuItem;
    mWindow: TMenuItem;
    mOpenLibs: TMenuItem;
    mLibraries: TMenuItem;
    sepLibraries: TMenuItem;
    mRedo: TMenuItem;
    mUndo: TMenuItem;
    mSepPrint: TMenuItem;
    mPrint: TMenuItem;
    mPrintPreview: TMenuItem;
    mPageSetup: TMenuItem;
    miPropTest: TMenuItem;
    mPrintSetup: TMenuItem;
    FRibbon: TPageControl;
    rpSep6: TPanel;
    rpSep7: TPanel;
    rpViewGrid: TPanel;
    rpViewPosition: TPanel;
    cbShowViewRulers: TCheckBox;
    cbOnePxGrid: TCheckBox;
    miAlignToGrid: TMenuItem;
    rpViewView: TPanel;
    rpSheetDetails: TPanel;
    rpSep3: TPanel;
    rpSep4: TPanel;
    rpSheetDoc: TPanel;
    rpSheetSheets: TPanel;
    rpHomeSelection: TPanel;
    rpSep2: TPanel;
    rpHomeEdit: TPanel;
    rpSep1: TPanel;
    rpHomeFile: TPanel;
    pbRibbonDisplay: TPaintBox;
    pnlLeft: TPanel;
    pnlMain: TPanel;
    sbHomeDocFindReplace: TSpeedButton;
    sbHomeEditCut: TSpeedButton;
    sbHomeEditCopy: TSpeedButton;
    sbHomeEditDupe: TSpeedButton;
    sbHomeEditPaste: TSpeedButton;
    sbHomeFileNew1: TSpeedButton;
    sbHomeDocFind: TSpeedButton;
    sbHomeFileSave: TSpeedButton;
    sbViewGridSize: TSpeedButton;
    sbViewGridSizeUp: TSpeedButton;
    sbViewGridSnapTo: TSpeedButton;
    sbViewGridShow: TSpeedButton;
    pnlPosition: TPanel;
    lbZoomPct, lblPosition: TLabel;
    sbPosSnap: TSpeedButton;
    sbPosGridSize: TSpeedButton;
    edPosGrid: TEdit;
    lblPosUnits: TLabel;
    lbViewPosition: TLabel;
    mShowPosition: TMenuItem;
    mSaveAll: TMenuItem;
    mSpecial: TMenuItem;
    mPartsList: TMenuItem;
    mNetList: TMenuItem;
    mCheckRules: TMenuItem;
    mVhdlCheck: TMenuItem;
    mAnnotate: TMenuItem;
    mSpecialSep1: TMenuItem;
    mSpice: TMenuItem;
    mSpecialSep2: TMenuItem;
    mVhdl: TMenuItem;
    mSpecialSep3, mSpecialSep4, mSheetSep3, mInsertDesign, mAddHierSymbol, mReloadHier, mChangeHier, mOpenHier, mAddHierSheet: TMenuItem;
    sbHomeFileSaveAll: TSpeedButton;
    mRepeatDirections: TMenuItem;
    mRepeatNameUp: TMenuItem;
    mRepeatNameDown: TMenuItem;
    mRepeatPinUp: TMenuItem;
    mRepeatPinDown: TMenuItem;
    mSepRepeat: TMenuItem;
    mSepRepeatPin: TMenuItem;
    sbViewViewZoomIn: TSpeedButton;
    sbSheetSheetsRename: TSpeedButton;
    sbSheetSheetsRemove: TSpeedButton;
    sbSheetSheetsLeft: TSpeedButton;
    sbHomeDocClose: TSpeedButton;
    sbHomeDocCloseAll: TSpeedButton;
    sbHomeDocDetails: TSpeedButton;
    sbHomeDocSetup: TSpeedButton;
    sbSheetSheetsRight: TSpeedButton;
    sbViewViewZoomFit: TSpeedButton;
    sbViewViewZoomPage: TSpeedButton;
    sbViewViewZoomOut: TSpeedButton;
    Separator4: TMenuItem;
    mLibSymbol: TMenuItem;
    mLIbrary: TMenuItem;
    mHelp: TMenuItem;
    mAbout: TMenuItem;
    Separator3: TMenuItem;
    mShowGrid: TMenuItem;
    mZoom100: TMenuItem;
    mZoomPage: TMenuItem;
    mZoomOut: TMenuItem;
    mZoomIn: TMenuItem;
    mView: TMenuItem;
    mRemoveSheet: TMenuItem;
    mSheet: TMenuItem;
    mLadder: TMenuItem;
    Separator1: TMenuItem;
    mInsert: TMenuItem;
    mOptions: TMenuItem;
    mSelectAll: TMenuItem;
    mExit: TMenuItem;
    mSep1: TMenuItem;
    mSaveAs: TMenuItem;
    mSave: TMenuItem;
    mOpenFile: TMenuItem;
    mNewProject: TMenuItem;
    mMain: TMainMenu;
    pmSheet: TPopupMenu;
    pmSheetUndo: TMenuItem;
    pmSheetRedo: TMenuItem;
    pmSheetSep1: TMenuItem;
    pmSheetZOrder: TMenuItem;
    pmSheetBringFront: TMenuItem;
    pmSheetSendBack: TMenuItem;
    pmSheetSep2: TMenuItem;
    pmSheetCut: TMenuItem;
    pmSheetCopy: TMenuItem;
    pmSheetPaste: TMenuItem;
    pmSheetDuplicate: TMenuItem;
    pmSheetSelectAll: TMenuItem;
    pmSheetSelectAllAlike: TMenuItem;
    pmSheetSep3: TMenuItem;
    pmSheetDelete: TMenuItem;
    pmSheetSep4: TMenuItem;
    pmSheetRotateLeft: TMenuItem;
    pmSheetRotateRight: TMenuItem;
    pmSheetFlip: TMenuItem;
    pmSheetSep5: TMenuItem;
    pmSheetZoomIn: TMenuItem;
    pmSheetZoomOut: TMenuItem;
    mFile: TMenuItem;
    Separator5: TMenuItem;
    sbMainBar: TStatusBar;
    sbHomeFileNew: TSpeedButton;
    sbHomeFileOpen: TSpeedButton;
    sbHomeEditUndo: TSpeedButton;
    sbHomeEditRedo: TSpeedButton;
    sbHomeEditDelete: TSpeedButton;
    sbHomeSelectOne: TSpeedButton;
    sbHomeSelectAll: TSpeedButton;
    sbHomeSelectRLeft: TSpeedButton;
    sbHomeSelectRRight: TSpeedButton;
    sbHomeSelectFlip: TSpeedButton;
    sbHomeSelectBackward: TSpeedButton;
    sbHomeSelectForward: TSpeedButton;
    Splitter1: TSplitter;
    FTabHome: TTabSheet;
    FSheet: TTabSheet;
    FTabView: TTabSheet;
    FTabDraw: TTabSheet;
    pnlPropsSep: TPanel;
    tcSheetTabs: TTabControl;
    pmSheetTabs: TPopupMenu;
    pmTabInsert, pmTabDelete, pmTabRename, pmTabSep1, pmTabMoveLeft, pmTabMoveRight, pmTabSep2, pmTabHier: TMenuItem;
    procedure SheetTabImage(Sender: TObject; TabIndex: Integer; var ImageIndex: Integer);
    procedure MakeSheetTabMarks;
    procedure QueueSheetTabRefresh;
    procedure RememberLayout;
    procedure ApplyLayout;
    procedure FormShow(Sender: TObject);
    procedure RefreshSheetTabs(Data: PtrInt);
    procedure tcSheetTabsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure pmSheetTabsPopup(Sender: TObject);
    procedure SheetTabRightClick(Index: Integer);
    { form handlers }
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    function EditDeleteForward(AControl: TWinControl): Boolean;
    procedure DoTheme(Sender: TObject);
    procedure ApplyTheme(Dark: Boolean);
    procedure AppHint(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure mAboutClick(Sender: TObject);
    { menu handlers }
    procedure DoProperties(Sender: TObject);
    procedure DoInsertLadder(Sender: TObject);
    procedure DoRemoveSheet(Sender: TObject);
    procedure DoNew(Sender: TObject);
    procedure DoOpen(Sender: TObject);
    procedure DoSave(Sender: TObject);
    procedure DoSaveAs(Sender: TObject);
    procedure DoSaveAll(Sender: TObject);
    procedure DoPartsList(Sender: TObject);
    procedure DoNetList(Sender: TObject);
    procedure DoCheckRules(Sender: TObject);
    procedure DoVhdlCheckRules(Sender: TObject);
    procedure DoAnnotate(Sender: TObject);
    procedure ErcAnnotate(Sender: TObject);
    procedure DoSpiceNetList(Sender: TObject);
    procedure DoVhdlFile(Sender: TObject);
    procedure ErcItemChosen(Sender: TObject; Index: Integer);
    procedure ErcRecheck(Sender: TObject);
    procedure ErcCloseRequest(Sender: TObject);
    procedure ErcPcbNetlist(Sender: TObject);
    procedure ErcSpiceNetlist(Sender: TObject);
    procedure pnlMainClick(Sender: TObject);
    procedure ShowErcList(ADoc: TDocument; Lines: TStrings);
    procedure CloseErcWindow(DoClear: Boolean);
    procedure DoOpenLibrary(Sender: TObject);
    procedure DoLibraries(Sender: TObject);
    procedure DoSymbolCommand(Sender: TObject; Cmd: TSymbolCommand);
    procedure DoSymbolCopyTo(Sender: TObject; TargetIndex: Integer);
    procedure LibraryQueryClose(Sender: TObject; const FileName: String; var Allow: Boolean);
    procedure DoSymbolMenuCommand(Sender: TObject);
    procedure DoStoreSymbol(Sender: TObject);
    procedure DoSymbolProps(Sender: TObject);
    procedure DoSymbolParts(Sender: TObject);
    procedure DoSymbolPart(Sender: TObject);
    procedure BuildSymbolMenu;
    function IsSymbolDoc: Boolean;
    function SheetTabCaption(Index: Integer): String;
    function SymbolSheetsLocked: Boolean;
    function StartSymbolDoc(Ed: TSymbolEditor; const LibFile: String): TDocument;
    procedure UpdateSymbolMenu;
    procedure DoFileExit(Sender: TObject);
    procedure DoDelete(Sender: TObject);
    procedure DoSelectAll(Sender: TObject);
    procedure DoSelectAllAlike(Sender: TObject);
    procedure ColorButtonClick(Sender: TObject);
    procedure DoPlaceSymbol(Sender: TObject);
    procedure DoAddSheet(Sender: TObject);
    procedure DoInsertDesign(Sender: TObject);
    procedure DoAddHierarchicalSymbol(Sender: TObject);
    procedure DoReloadHierSymbol(Sender: TObject);
    procedure DoChangeHierDesign(Sender: TObject);
    procedure DoOpenHierDesign(Sender: TObject);
    procedure HierarchyMenuOpen(Sender: TObject);
    function ChooseDesignFile(const ATitle: String): String;
    procedure DoZoomIn(Sender: TObject);
    procedure DoZoomOut(Sender: TObject);
    procedure DoZoomFit(Sender: TObject);
    procedure DoZoom100(Sender: TObject);
    procedure DoToggleGrid(Sender: TObject);
    procedure DoAbout(Sender: TObject);
    procedure DoUndo(Sender: TObject);
    procedure DoRedo(Sender: TObject);
    procedure DoCut(Sender: TObject);
    procedure DoCopy(Sender: TObject);
    procedure DoPaste(Sender: TObject);
    procedure DoDuplicate(Sender: TObject);
    procedure DoDesignDetails(Sender: TObject);
    procedure DoPageSetup(Sender: TObject);
    procedure DoPrint(Sender: TObject);
    procedure DoPrintPreview(Sender: TObject);
    procedure DoPrintSetup(Sender: TObject);
    procedure DoExportImage(Sender: TObject);
    procedure DoTestPropRibbon(Sender: TObject);
    procedure ReplaceDlgFind(Sender: TObject);
    procedure ReplaceDlgReplace(Sender: TObject);
    procedure DoFind(Sender: TObject);
    procedure DoOptions(Sender: TObject);
    procedure DoColors(Sender: TObject);
    procedure DoShowPosition(Sender: TObject);
    procedure DoShowViewRulers(Sender: TObject);
    procedure ViewMovedForRulers(Sender: TObject);
    procedure ArcTypeChangedByView(Sender: TObject);
    procedure DoRepeatNameUp(Sender: TObject);
    procedure DoRepeatNameDown(Sender: TObject);
    procedure DoRepeatPinUp(Sender: TObject);
    procedure DoRepeatPinDown(Sender: TObject);
    procedure DoToggleGridSize(Sender: TObject);
    procedure DoCopyTo(Sender: TObject);
    procedure DoImport(Sender: TObject);
    procedure DoInsertPicture(Sender: TObject);
    procedure DoFindReplace(Sender: TObject);
    procedure DoFindNext(Sender: TObject);
    procedure DoFindPrevious(Sender: TObject);
    procedure DoCloseDocument(Sender: TObject);
    procedure DoCloseAllDocuments(Sender: TObject);
    procedure DoNextDocument(Sender: TObject);
    procedure DoPrevDocument(Sender: TObject);
    procedure DoWindowItem(Sender: TObject);
    procedure DoRenameSheet(Sender: TObject);
    procedure DoMoveSheetLeft(Sender: TObject);
    procedure DoMoveSheetRight(Sender: TObject);
    procedure DoRotateLeft(Sender: TObject);
    procedure DoRotateRight(Sender: TObject);
    procedure DoFlip(Sender: TObject);
    procedure DoBringToFront(Sender: TObject);
    procedure DoAlignToGrid(Sender: TObject);
    procedure DoOnePxGrid(Sender: TObject);
    procedure ApplyOnePxGrid(AOn: Boolean);
    function GridForAlign: Double;
    procedure DoSendToBack(Sender: TObject);
    procedure pnlLeftClick(Sender: TObject);
    procedure SheetTabChange(Sender: TObject);
    { ribbon handlers }
    procedure RibbonTabsPaint(Sender: TObject);
    procedure RibbonTabsMouseMove(Sender: TObject;
      Shift: TShiftState; X, Y: Integer);
    procedure RibbonTabsMouseLeave(Sender: TObject);
    procedure RibbonTabsMouseDown(Sender: TObject;
      Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure RibbonPageChange(Sender: TObject);
    procedure DoToolButton(Sender: TObject);
    procedure DoToolMenu(Sender: TObject);
    procedure DoToggleSnap(Sender: TObject);
    procedure DoGridButton(Sender: TObject);
    procedure DoGridSize(Sender: TObject);
    procedure DoGridCustom(Sender: TObject);
    procedure ViewSelection(Sender: TObject);
    procedure DoDesignDetailsBorder(Sender: TObject);
    procedure DoDesignDetailsExtended(Sender: TObject);
    procedure DoDesignDetailsRuler(Sender: TObject);
    procedure DoGridSizeUp(Sender: TObject);
    procedure DoReplaceSymbol(Sender: TObject);
  private
//    FRibbon: TPageControl;
//    FStatus: TStatusBar;
//    FSheetTabs: TTabControl;
//    FLibPanel: TLibraryPanel;
//    FSplitter: TSplitter;
    FRibbonTabs: TRibbonTabStrip;    // the painted tab headings of the ribbon (URibbon); the *_Ribbon* handlers below only pass the paint box's events to it
    { the open documents; FView, FDesign, FFileName and FModified are those of the current one }
    FDocs: TDocumentList;
    FCurrent: Integer;               // index of the current document, -1 when none is open
    FPlaceholder: TSchematicView;    // the empty drawing area shown while no document is open
    tcDocs: TDocTabStrip;            // one tab per open document, above the drawing area (UDocTabs)
    FDelKeyInEdit: Boolean;          // Del was pressed while a text box has the focus (set by FormKeyDown, cleared when the key is up); DoDelete then edits the text
    FDocPopup: TPopupMenu;
    FContextExtra: TList;            // the items of the right click menu that depend on the object (made in code; freed at the next click)
    FTabRefreshQueued: Boolean;        // a rebuild of the sheet tabs is waiting (QueueSheetTabRefresh)
    FContextPoint: TDPoint;          // where on the sheet it was opened
    FUpdatingTabs: Boolean;
    FFind: TFindSession;             // what Find and Replace is looking for, and where it found it last
    FFindOpen: Boolean;              // the Find and Replace dialog is on screen
    FAutoSaveTimer: TTimer;          // saves a copy of every named design now and then (Options)
    FPrinterPicked: Integer;         // the printer last chosen in the Print dialog's drop down (for tests), -1 before
    FErcForm: TfrmErcList;           // the Design Markers window (the result list of the design rules check), nil until a check has shown it
    FAnnotate: TAnnotateSetup;       // Generate Symbol References: the choices of the last time
    FErcDoc: TDocument;              // the document the markers and the list belong to, nil if the window is not showing
    FFindDoc: TDocument;             // the document the find results (and their red circles) belong to, nil if the find panel is closed
    FFindHits: TObjectHitArray;      // what the list of the find panel shows
    frameFindPanel: TfrFindPanel;    // the find panel, made by FormCreate (not by the form file) and owned by the form
    FRecentItems: TList;             // the menu items of the recently used files (owned by the File menu)
    FQuiet: Boolean;                 // messages go to the status bar instead of a dialog (scripts)
    FUpdatingRibbon: Boolean;        // the ribbon's details controls are being set from the sheet, not by the user
    FToolButtons: array[TViewTool] of TSpeedButton;
    FToolMenus: array[TViewTool] of TMenuItem;
    {FBtnUndo, FBtnRedo, FBtnSnap, FBtnGrid: TSpeedButton;}
    FGridMenu: TPopupMenu;
//    {FTabHome,} {FTabDraw, }{FTabLadder, }{FTabLibrary, }{FTabView,} FTabProps: TTabSheet;
    FPropLabel: TLabel;
    FPropFrame: TFrame;            // the property frame shown in plPropsProperties for the selection (nil: the editors BuildEditors made)
    FPropBind: TFrameBindings;
    FPropProblems: TStringList;    // what was wrong with the frame of the selection (see QPropFrame.BindPropFrame)
    FToolFrame: TFrame;            // the same for the tool's panel on the Draw ribbon
    FToolBind: TFrameBindings;
    FToolProblems: TStringList;
    FPropTimer: TTimer;            // applies a number box a moment after its last change (PropSpinDelay)
    FSpinPending: TControl;        // the number box waiting for it
    FTabBeforeProps: String;       // the ribbon tab that was showing when selecting brought the Properties tab forward ("" when none to go back to)
    FProps: TPropEditorArray;
    FUpdatingProps: Boolean;
    FRulerTop, FRulerLeft: TViewRuler;  // the rulers along the top and left of the drawing area (UViewRulers)
    FShowingRulers: Boolean;          // ShowViewRulers is setting the check box (its OnChange is not a request)
    FRulersWanted: Boolean;           // the option: the rulers are shown while a document is open
    FShowingPosition: Boolean;        // ShowPositionBar is setting the check box of the ribbon (its OnChange is not a request)
    FFillDrop: TfrmFillDropDown;      // the menu of the Fill button of the property panels (made when first needed)
    FBusDrop: TfrmBusDropDown;        // the panel of the Phases button of the bus property panels (made when first needed)
    FUpdatingPosition: Boolean;       // the 1 px grid check box is being set from the document, not clicked
    FDestroying: Boolean;             // the window is being freed: a view letting go of its design must not rebuild the property panel
    FBusTag: Integer;                 // the Tag of the editor it was dropped down from
    FFillTag: Integer;                // the Tag of the editor it was dropped down from
    FToolSep, FToolPanel: TPanel;       // the Draw ribbon's Properties panel of the tool in use (made when a draw tool is chosen, freed when Select is)
    FToolLabel: TLabel;
    FToolEditors: TPropEditorArray;
    FToolOf: TViewTool;
    FTheme: TLDTheme;
    FActivated: Boolean;               // the form has been activated once (the ribbon was put on its first page)
    function AddButton(ATab: TTabSheet; var X: Integer; const ACaption, AHint: String;
      AHandler: TNotifyEvent; AWidth: Integer = 64): TSpeedButton;
    function AddToolButton(ATab: TTabSheet; var X: Integer; ATool: TViewTool; const ACaption: String): TSpeedButton;
    function SetToolButton(Button: TSpeedButton; ATool: TViewTool; MenuItem: TMenuItem = nil): boolean;
    procedure Gap(var X: Integer);
    procedure BuildRibbon;
    procedure BuildLayout;
    function GetCurDoc: TDocument;
    function GetView: TSchematicView;
    function GetDesign: TDesignFile;
    function GetFileName: String;
    procedure SetFileName(const Value: String);
    function GetModified: Boolean;
    procedure SetModified(Value: Boolean);
    function CreateView: TSchematicView;
    function AddDocument(ADesign: TDesignFile; const AFileName: String): TDocument;
    procedure ShowNoDocument;
    procedure RefreshAfterDocumentChange;
    procedure UpdateDocTabs;
    procedure RebuildWindowMenu;
    procedure FocusView;
    function ConfirmCloseDocument(Index: Integer): Boolean;
    procedure DocTabChange(Sender: TObject);
    procedure DetailsApplyRequest(Sender: TObject);
    procedure DocTabClose(Sender: TObject; Index: Integer);
    property CurDoc: TDocument read GetCurDoc;
    property FView: TSchematicView read GetView;
    property FDesign: TDesignFile read GetDesign;
    property FFileName: String read GetFileName write SetFileName;
    property FModified: Boolean read GetModified write SetModified;
    procedure RebuildSheetTabs;
    procedure AddSheetFromTab(Data: PtrInt);
    function SheetTabsMatch: Boolean;
    procedure UpdateFormTitle(NewTitle: string = '');
    procedure UpdatePaperStatus;
    procedure UpdateRibbonState;
    function DescribeSelection: String;
    function ShowFrame(AParent: TWinControl; AOwner: TComponent; const AKey: String; const Defs: TPropDefArray; ATagBase: Integer; var Items: TPropEditorArray;
      var AFrame: TFrame; var ABind: TFrameBindings; AProblems: TStringList): Integer;
    function FrameOwnsCaption(AFrame: TFrame): Boolean;
    function FrameLabelsItself(AFrame: TFrame): Boolean;
    function ToolFrameKey(ATool: TViewTool): String;
    function SelectionFrameKey: String;
    procedure ShowEditorValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
    function EditorOfTag(ATag: Integer): PPropEditor;
    function CurrentChoice(ATag: Integer): String;
    procedure PropComboDone(Sender: TObject);
    procedure PropComboKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PropSpeedClick(Sender: TObject);
    procedure PropFillClick(Sender: TObject);
    procedure PropBusClick(Sender: TObject);
    function IsBusButton(AControl: TComponent): Boolean;
    procedure BusPicked(Sender: TObject; APhases: Integer; ASpacingMm: Double);
    procedure ShowBusGlyph(AButton: TSpeedButton; APhases: Integer; ASpacingMm: Double);
    function IsFillButton(AControl: TComponent): Boolean;
    procedure FillPicked(Sender: TObject; AChoice: Integer; AColor: TColor);
    function FillColorOf(ATag: Integer): String;
    procedure CommitNamed(ATag: Integer; const AName, AValue: String);
    procedure ShowFillGlyph(AButton: TSpeedButton; AChoice: Integer; AColor: TColor);
    function BuildEditors(APanel: TPanel; const Defs: TPropDefArray; ATagBase: Integer; var Items: TPropEditorArray): Integer;
    procedure RebuildProps;
    procedure UpdateToolPanel;
    procedure FreeToolPanel;
    procedure ShowToolPropValues;
    procedure CommitToolProp(Index: Integer; const Value: String);
    procedure CommitAny(Index: Integer; const Value: String);
    procedure SizePropsPanel(ANeeded: Integer);
    procedure ClearPropEditors;
    procedure ShowPropValues;
    procedure PropEditDone(Sender: TObject);
    procedure PropEditChange(Sender: TObject);
    procedure FocusToolText;
    procedure FocusToolTextAsync(Data: PtrInt);
    procedure PropChoiceChange(Sender: TObject);
    procedure PaintLineStyleItem(ACanvas: TCanvas; const ARect: TRect; AIndex: Integer; ASelected: Boolean);
    procedure LineStyleDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure PropBoolClick(Sender: TObject);
    procedure PropColorChanged(Sender: TObject);
    procedure PropNumberChange(Sender: TObject);
    procedure PropNumberDone(Sender: TObject);
    procedure PropTimerTick(Sender: TObject);
    procedure CommitNumber(ABox: TCustomFloatSpinEdit);
    procedure ShowNumberValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
    procedure CommitProp(Index: Integer; const Value: String);
    { handlers }
    procedure ViewStatus(Sender: TObject; const Msg: String);
    procedure ViewModified(Sender: TObject);
    procedure ViewToolChanged(Sender: TObject);
    procedure ViewZoomChanged(Sender: TObject);
    procedure UpdateZoomDisplay;
    procedure ViewUndoChanged(Sender: TObject);
    procedure ViewPlaced(Sender: TObject; Obj: TDrawingObject);
    procedure LibPlace(Sender: TObject; Lib: TSymbolLibrary; SetIndex, RecIndex: Integer);
    procedure UpdateRibbonFromView;
    procedure SyncFindFromDialog;
    function FindStep(Down: Boolean): Boolean;
    procedure ShowFound;
    procedure FindMessage(const Msg: String);
    procedure ReplaceDlgClose(Sender: TObject);
    procedure FindPanelFind(Sender: TObject);
    procedure FindPanelResultSelected(Sender: TObject; Index: Integer);
    procedure FindPanelClose(Sender: TObject);
    procedure FindMarkerClicked(Sender: TObject; Index: Integer);
    procedure CloseFindPanel;
    procedure AutoSaveTick(Sender: TObject);
    procedure ViewPosition(Sender: TObject; const Msg: String);
    procedure UpdatePositionBar;
    procedure UpdateRepeatMenu;
    procedure SetupAutoSave;
    procedure UseSettingsAsDefaults;
    procedure OptionsApplyRequest(Sender: TObject);
    procedure RefreshGridMenuCaptions(Units: Integer);
    procedure CloseFindDocMarkers;
    procedure RebuildRecentMenu;
    procedure NoteFileUsed(const AFileName: String);
    procedure DoOpenRecent(Sender: TObject);
    procedure ReportProblem(const Msg: String);
    procedure LibrariesChanged(Sender: TObject);
    procedure ApplySheetDetail(What: TSheetDetail);
    function DetailFor(Sender: TObject): TSheetDetail;
    procedure DetailsFieldExit(Sender: TObject);
    procedure DetailsFieldKeyPress(Sender: TObject; var Key: Char);
  public
    { what the program shares between its forms lives in FSharedCtls (frmSharedControls, created first): these are the same objects, taken from it when this form is made }
    OpenDlg: TOpenDialog;
    SaveDlg: TSaveDialog;
    PrintDlg: TPrintDialog;
    dlgPrinterSetup: TPrinterSetupDialog;
    dlgPageSetup: TPageSetupDialog;
    ReplaceDlg: TReplaceDialog;
    ilSpeedBtn: TImageList;
    ilTinyIcons: TImageList;
    ilListBoxImages: TImageList;
    AnnotateScript: TStrings;          // for tests: answers for the Generate Symbol References dialog (nil: the dialog is shown)
    AnnotateReport: String;            // ... and what the last answered dialog showed and did
    PrintSinkDir: String;              // for tests: not empty prints on A4 bitmap pages (written to this folder as page_<n>.png) instead of the printer
    PrintTestDpi: Integer;             // ... and the resolution of those pages
    PrintScript: TStrings;             // for tests: answers for the Print dialog (nil: the dialog is shown)
    PrintReport: String;               // ... and what the last answered dialog showed and did
    PreviewScript: TStrings;           // for tests: what is done in the Print Preview window (nil: the window is shown)
    PreviewReport: String;
    PrinterPageScript: String;         // for tests: the answer of the printer for the Page Setup dialog's Printer buttons: 'none' or '<width>x<height>' (mm); empty asks the printer
    TestLibInUse: TStrings;            // for tests: the files of libraries that count as in use (being edited); nil for none
    { Library > Libraries...: the Library Setup dialog filled as it starts (BeginLibraries); a library is in use when it is being edited (no editor yet, so only
      TestLibInUse). RestoreLibraries opens the libraries of the last run (those that cannot be opened are left out) and returns how many are open }
    function BeginLibraries: TfrmLibraries;
    property CurrentDocument: TDocument read GetCurDoc;
    procedure LibraryMenuOpen(Sender: TObject);
    function SheetTabsAreRight: Boolean;
    function LibraryIsInUse(const FileName: String): Boolean;
    function RestoreLibraries: Integer;
    { ---- the symbol editor: a library symbol is a document of its own (TDocument.Symbol), drawn with the pin and origin tools and stored back in its library ---- }
    { the document of a symbol being edited (library file and the symbol's id in it), or -1 }
    function SymbolDocIndex(const LibFile: String; SymbolId: Int64): Integer;
    { Edit symbol: opens a symbol of the library at LibIndex of the panel (a symbol already open is shown); nil when it cannot be opened }
    function OpenSymbolDoc(LibIndex, SetIndex: Integer): TDocument;
    { New symbol: an empty symbol for the library at LibIndex }
    function NewSymbolDoc(LibIndex: Integer): TDocument;
    { Store in library: checks the symbol and stores it, replacing the symbol it came from. False with the errors in Msg when it has any; Msg holds the warnings otherwise }
    function StoreSymbolDoc(Doc: TDocument; out Msg: String): Boolean;
    function DeleteLibrarySymbol(LibIndex, SetIndex: Integer; out Msg: String): Boolean;
    function ExportLibrarySymbols(LibIndex, SetIndex: Integer; const AFileName: String; out Msg: String): Boolean;
    function ImportLibrarySymbols(LibIndex: Integer; const AFileName: String; out Msg: String): Boolean;
    procedure ExportLibraryDialog(ALibIndex, ASetIndex: Integer);
    procedure ImportLibraryDialog(ALibIndex: Integer);
    { ---- the pop-up menu of a right click on the sheet ---- }
    function BuildContextMenu(const P: TDPoint): TPopupMenu;
    function ContextMenuNow: TPopupMenu;
    procedure ViewContext(Sender: TObject; X, Y: Integer; const P: TDPoint);
    procedure ContextPolyClick(Sender: TObject);
    procedure ContextLineClick(Sender: TObject);
    function ReplaceSymbolWith(LibIndex, SetIndex, RecIndex: Integer; KeepFields: Boolean; out Msg: String): Boolean;
    function DuplicateLibrarySymbol(LibIndex, SetIndex: Integer; out Msg: String): Boolean;
    function CopyLibrarySymbol(LibIndex, SetIndex, TargetIndex: Integer; out Msg: String): Boolean;
    { Symbol Properties (names, description, attributes, SPICE) of the symbol being edited: the dialog filled, and what OK or Cancel does }
    function BeginSymbolProps: TfrmSymbolProps;
    procedure EndSymbolProps(F: TfrmSymbolProps; Accept: Boolean);
    { Symbol properties of a symbol chosen in the library list: the dialog on its own (no editor tab), OK stores the change in the library }
    function BeginLibraryProps(LibIndex, SetIndex: Integer; out Ed: TSymbolEditor): TfrmSymbolProps;
    function EndLibraryProps(F: TfrmSymbolProps; Ed: TSymbolEditor; Accept: Boolean; out Msg: String): Boolean;
    procedure LibrarySymbolProps(LibIndex, SetIndex: Integer);
    { Parts per Package }
    function BeginSymbolParts: TfrmSymbolParts;
    procedure EndSymbolParts(F: TfrmSymbolParts; Accept: Boolean);
    { the part drawn on a drawing the parts share (0-based) and the text for the status bar; a symbol with a drawing for each part has a sheet for each instead }
    procedure ShowSymbolPart(Part: Integer);
    function SymbolPartText: String;
    function RibbonPaintCount: Integer;
    function RecentMenuText: String;
    { Find and Replace: where the last search stands, as text (for tests) }
    function FindInfoText: String;
    { the find panel (TinyCAD's Find: every object that mentions a text, listed, with a red circle on each) }
    procedure RunFindPanel(const AText: String);
    procedure ChooseFindResult(Index: Integer);
    function FindPanelText: String;
    { ---- Options ---- }
    { what the Options dialog shows now: the open design's settings (or the program's, with no design open) }
    function CurrentOptions: TOptionsData;
    { apply options to the open design (every sheet of it), keep them as what new designs start with and restart the automatic save; False if they cannot be used }
    function ApplyOptions(const D: TOptionsData): Boolean;
    { save a copy of every named design as <name>.autosave; returns how many were saved }
    function AutoSaveAll: Integer;
    { the automatic save as text, for tests }
    function AutoSaveInfo: String;
    { Save All: every design with unsaved changes is saved to its file; returns how many were saved (see the notes of the routine) }
    function SaveAllDocuments(AskNames: Boolean; out Skipped: Integer; out FailedNames: String): Integer;
    { the designs that are open, remembered when the program closes and opened again at the next start if Options says so }
    procedure SaveSession;
    function RestoreSession: Integer;
    { show or hide the Position bar (and, if Keep, keep the choice for the next run) }
    procedure ShowPositionBar(AShow, Keep: Boolean);
    procedure ShowViewRulers(AShow, Keep: Boolean);
    procedure UpdateViewRulers;
    function WritePartsList(const AFileName: String; const Opt: TBomOptions): Boolean;
    function CurrentFileName: String;
    function ExportNetList(F: TfrmNetlist): Boolean;
    { File > Export Image...: the dialog filled as it starts and what Export does (it writes the picture of the selection, or of the sheet when nothing is selected) }
    function BeginExportImage: TfrmExportImage;
    function ExportImageFile(F: TfrmExportImage): Boolean;
    { Special > Check Design Rules / V&HDL Check Design Rules: the options dialog filled as it starts (BeginErcDialog), then what Check does with it (FinishErcDialog);
      RunCheck is the check itself (TinyCAD's DoSpecialCheck / DoSpecialVHDLCheck): it returns the number of errors and shows the Design Markers window when there
      are some, or when AlwaysShow. The commands that make a netlist check first without showing anything unless there are errors (the BeginNetList, BeginSpice and
      BeginVhdl methods do that and then give what the command's own dialog starts with) }
    function BeginErcDialog: TfrmErcOptions;
    function FinishErcDialog(F: TfrmErcOptions; Vhdl: Boolean): Integer;
    function RunCheck(Vhdl, AlwaysShow: Boolean): Integer;
    { Special > Generate Symbol References: the dialog filled as it starts (BeginAnnotateDialog) and what its buttons do (FinishAnnotateDialog: mrOK numbers the
      symbols and returns True when a symbol had no definition; mrYes starts the reference painter). The choices of the last time are kept in FAnnotate for this run
      of the program, as the C++ keeps theASetup }
    function BeginAnnotateDialog: TfrmAnnotate;
    function FinishAnnotateDialog(F: TfrmAnnotate; Res: TModalResult): Boolean;
    { for tests: the dialog filled as a person would fill it from the options (name=value), a button pressed, and a report of what it showed and what happened;
      while AnnotateScript is set the command's dialog is answered this way in place of being shown (the report is kept in AnnotateReport) }
    function AnnotateScriptRun(Opts: TStrings): String;
    function AnnotateRefsText: String;
    { File > Print...: the dialog filled as it starts (BeginPrintDialog: any drawing tool is put away) and what its buttons do (FinishPrintDialog: OK keeps the scale and
      prints, returning the number of pages sent, or -1 when nothing was printed). The Printer button shows the system's own Print dialog (PrintDlg) for the printer,
      pages and copies. MakePrintSink gives the printer (or, for tests, bitmap pages); with no printer installed the dialog shows an A4 page to lay the pages out on and
      OK is dimmed }
    function PrinterInstalled: Boolean;
    function MakePrintSink(Portrait: Boolean): TPrintSink;
    function BeginPrintDialog: TfrmPrint;
    function FinishPrintDialog(F: TfrmPrint; Res: TModalResult): Integer;
    function PrinterSetupInDialog(Sender: TObject): Boolean;
    procedure PrinterPickedInDialog(Sender: TObject; Index: Integer);
    procedure PrintDialogPaintPage(Sender: TObject; const L: TPrintLayout; const Dev: TPrintDevice; PageNo: Integer; ACanvas: TCanvas; PxW, PxH: Integer; Black: Boolean;
      Factor: Double);
    function PrinterNames(out AIndex: Integer): TStringList;
    function PrintScriptRun(Opts: TStrings): String;
    { File > Print Preview: the window made for the sheet showing, and the same worked by a list of actions for tests }
    function BeginPreview: TfrmPreview;
    function PreviewScriptRun(Ops: TStrings): String;
    { the Printer Paper and Printer Setup buttons of the Page Setup dialog: the size of the printer's page in mm, after the printer's page setup dialog when Choose }
    function PrinterPageFor(Choose: Boolean; out HorzMm, VertMm: Integer): Boolean;
    function BeginNetList: TfrmNetlist;
    function BeginSpice: String;
    function BeginVhdl: String;
    { the Design Markers window as text for tests: whether it is open, which document, the lines, the selected line, the markers by sheet and which is selected }
    function ErcWindowText: String;
    function ErcMarkersText: String;
    procedure ErcChoose(Index: Integer);
    procedure ErcPress(const AButton: String);
    function ErcWindowOpen: Boolean;
    { Special > Create Spice Net List / Create VHDL file: the name the Save dialog proposes, and what happens once a name is chosen }
    function SpiceProposedName: String;
    function VhdlProposedName: String;
    function ExportSpice(const AFileName: String): Boolean;
    function ExportVhdl(const AFileName: String): Boolean;
    function WriteNetList(const AFileName: String; AFormat: Integer): Boolean;
    { the Position bar as text, for tests }
    function PositionInfo: String;
    procedure SetOnePxGridBox(AChecked: Boolean);
    procedure RefreshSymbolControls;
    function OnePxGridChecked: Boolean;
    function OnePxGridEnabled: Boolean;
    function AlignGridUnits: Double;
    procedure AlignMenuOpen;
    function AlignItemVisible: Boolean;
    function AlignItemEnabled: Boolean;
    { the Repeat Directions as text, for tests }
    function RepeatInfo: String;
    { ---- the Colors dialog ---- }
    { apply the colors a Colors dialog holds to every sheet of the open design, keep the ten it lists that differ from the factory colors as the ones new designs
      start with, and redraw }
    procedure ApplyColors(F: TfrmOptions);
    { Copy to: save the selected objects as a design file of their own; returns how many were written }
    function CopySelectionTo(const AFileName: String): Integer;
    { Import: bring another design into this sheet as a block that follows the mouse; returns how many objects were read }
    function ImportDesign(const AFileName: String): Integer;
    { Insert picture: a PNG, JPEG or BMP file becomes a picture that follows the mouse until it is placed; False if it cannot be inserted }
    function InsertPicture(const AFileName: String): Boolean;
    { Special > Insert another design as symbol: reads the design and starts placing it on this sheet; False (with a message) when it cannot be read }
    function InsertDesign(const AFileName: String): Boolean;
    { Special > Add hierarchical symbol: adds the sheet that draws this design as a symbol, in front, and shows it; False when the design has one }
    function AddHierarchicalSymbol: Boolean;
    { the one placed design that is selected, or nil }
    function SelectedHierarchical: TDrawHierarchicalSymbol;
    { Special > Reload symbol from design; False when no placed design is selected or it cannot be read }
    function ReloadSelectedDesign: Boolean;
    { Special > Change design of symbol: the selected placed design is given another design file (one undo step) }
    function ChangeSelectedDesign(const AFileName: String): Boolean;
    { Special > Open design of symbol: opens the selected placed design's file in a document of its own }
    function OpenSelectedDesign: Boolean;
    function FindHitsText: String;
    { open the n-th recently used file (0 is the newest), as choosing it in the File menu does }
    procedure OpenRecentFile(Index: Integer);
    property Quiet: Boolean read FQuiet write FQuiet;
    property FindPanel: TfrFindPanel read frameFindPanel;
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenDesignFile(const FileName: String);
    { documents: switch to one, close one (Confirm asks about unsaved changes), how many are open }
    procedure ActivateDocument(Index: Integer);
    function CloseDocument(Index: Integer; Confirm: Boolean): Boolean;
    { apply what the Design Details / Page Setup dialog holds to the current sheet, as one undo step;
      False if it changed nothing }
    function ApplyDesignDetails(F: TfrmDetails): Boolean;
    function ApplyPageSetup(F: TfrmPageSetup): Boolean;
    function DetailsInfoText: String;
    { save the current document under a name without asking (what Save As does after the dialog) }
    procedure SaveCurrentAs(const AFileName: String);
    function DocumentCount: Integer;
    function DocumentIndex: Integer;
    function DocumentCaption(Index: Integer): String;
    function WindowMenuText: String;
    { the strip of document tabs (tests click on it) }
    property DocTabs: TDocTabStrip read tcDocs;
    property RulerTop: TViewRuler read FRulerTop;
    property RulerLeft: TViewRuler read FRulerLeft;
    property RulersWanted: Boolean read FRulersWanted;
    { sheets: remove the current one, give it a name, move it left or right among the others }
    function RemoveCurrentSheet(Confirm: Boolean): Boolean;
    procedure RenameCurrentSheet(const NewName: String);
    procedure MoveCurrentSheet(Delta: Integer);
    procedure NewDesignWith(const PaperName: String; Landscape: Boolean);
    procedure OpenLibraryFile(const FileName: String);
    function InsertLadderMm(X1, Y1, X2, Y2: Double): TDrawLadder;
    procedure PlaceLibraryRow(Row: Integer; Xmm, Ymm: Double);
    { used by the self-test script: the same handlers a click or an edit would reach }
    function PressRibbon(const ACaption: String): Boolean;
    function SetPropertyText(const PropName, Value: String): Boolean;
    function LineStyleItemStats(AIndex: Integer): String;
    function LineStyleComboInfo: String;
    function ToolPanelInfo: Boolean;
    function ToolEditorNames: TStringArray;
    function TypeNumber(const AName: String; AValue: Double; AToolPanel, AFinish: Boolean): Boolean;
    procedure PropFramesChanged;
    function FrameInfo(ATool: Boolean): TStringArray;
    function FrameComboItems(ATool: Boolean; const AName: String): String;
    function BusDropAct(const AAct: String): String;
    function BusDropForm: TForm;
    function FillDropAct(const AAct: String): String;
    function FillDropForm: TForm;
    function FrameGlyph(ATool: Boolean; const AName: String): String;
    procedure FocusTextEditor;
    procedure PropEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    function ControlShown(AControl: TControl): String;
    function FrameAct(ATool: Boolean; const AName, AAction, AValue: String): Boolean;
    function SetToolPropertyText(const AName, AValue: String): Boolean;
    function PropertyDump: String;
    procedure ShowRibbonTab(const ATitle: String);
    procedure ChooseRibbonTab(const ATitle: String);
    function RibbonTabTitle: String;
    procedure SetGridMmFromScript(Mm: Double);
    procedure SetRibbonTheme(RibbonTheme: TLDTheme);
    property View: TSchematicView read GetView;
//    property LibPanel: TfrLibraryPanel read FLibPanel;
    property Design: TDesignFile read GetDesign;
    property RibbonTabs: TPageControl read FRibbon;
    property Theme: TLDTheme read FTheme write SetRibbonTheme;
  end;

implementation

uses LazUTF8, FSharedCtls{$IFDEF WINDOWS}, OSPrinters{$ENDIF};

var
  RungIconIndex: Integer = -1;

{ ===========================================================================
  RungButtonIcon  (function)
  Parameters:  none
  Returns:
    Integer - the image index in the shared speed button images
  Notes:
    The picture of the rung numbers button: three numbered rows beside a rail, drawn here with
    the canvas and added once to the shared speed button images (later calls give the same
    index). Replace it with a drawn icon in the image list when there is one.
  =========================================================================== }
function RungButtonIcon: Integer;
var
  B: TBitmap;
  i: Integer;
begin
  if RungIconIndex < 0 then
  begin
    B := TBitmap.Create;
    try
      B.SetSize(32, 32);
      B.Canvas.Brush.Color := clFuchsia;
      B.Canvas.FillRect(0, 0, 32, 32);
      B.Canvas.Pen.Color := clBlack;
      B.Canvas.Pen.Width := 2;
      B.Canvas.Line(6, 3, 6, 29);
      B.Canvas.Pen.Width := 1;
      B.Canvas.Brush.Style := bsClear;
      B.Canvas.Font.Color := clBlack;
      B.Canvas.Font.Height := -9;
      for i := 0 to 2 do
      begin
        B.Canvas.TextOut(10, 3 + i * 9, IntToStr(i + 1));
        B.Canvas.Line(20, 8 + i * 9, 28, 8 + i * 9);
      end;
      RungIconIndex := frmSharedControls.ilSpeedBtn.AddMasked(B, clFuchsia);
    finally
      B.Free;
    end;
  end;
  Result := RungIconIndex;
end;

{ ===========================================================================
  RadioChoice  (function)
  Parameters:
    ARadio: TRadioButton
    const AChoices: String - text
  Returns:
    Integer
  Notes:
    The caption is the choice ('in', 'out'); an accelerator mark & is ignored and so is the
    case.
  =========================================================================== }
function RadioChoice(ARadio: TRadioButton; const AChoices: String): Integer;
begin
  Result := ChoiceIndex(AChoices, Trim(StringReplace(ARadio.Caption, '&', '', [rfReplaceAll])));
end;

{ ===========================================================================
  PropRowTop  (function)
  Parameters:
    ARow: Integer - whole number
  Returns:
    Integer
  Notes:
    Rows of the Properties panel are PropRowHeight (36) pixels high: the first starts at PropTop
    (5), the second PropRowStep (51) below it, at 56.
  =========================================================================== }
function PropRowTop(ARow: Integer): Integer;
begin
  Result := PropTop + ARow * PropRowStep;      // rows of PropRowHeight pixels: the first at 5, the second at 56
end;

{$R *.lfm}

const
  ADD_SHEET_TAB = '+';       // the caption of the last sheet tab, which adds a sheet

type
  { gives access to the protected OnDblClick of a control }
  TCrackControl = class(TControl)
  end;

const
//  APP_NAME = 'Schematic';
  BTN_H = 58;

{ ------------------------------------------------------------------ construction }

{ ===========================================================================
  TfrmMain.Create  (constructor)
  Parameters:
    TheOwner: TComponent - owner (the application)
  Notes:
    Creates the main window by loading the designed form (menus, status bar, file dialogs) from
    mainform.lfm; the run-time setup is done in FormCreate.
  =========================================================================== }
constructor TfrmMain.Create(TheOwner: TComponent);
begin
  inherited Create(TheOwner);   // Create (not CreateNew) so that frmMain.lfm is read and the menu and dialogs exist
end;

{ ===========================================================================
  TfrmMain.Destroy  (destructor)
  Parameters:  none
  Notes:
    Frees the property editors and the documents (each detaches and frees its own view and
    design). Safe if construction failed part way.
  =========================================================================== }
destructor TfrmMain.Destroy;
var
  i: Integer;
begin
  FDestroying := True;
  FreeAndNil(FContextExtra);
  Application.RemoveAsyncCalls(Self);
  SaveSettings;
  ClearPropEditors;
  FPropProblems.Free;
  FToolProblems.Free;
  if FDocs <> nil then
    for i := 0 to FDocs.Count - 1 do
      if FDocs[i].View <> nil then
      begin
        FDocs[i].View.OnSelectionChange := nil;      { (freeing a document makes its view let go of the design; nothing of this window is wanted then) }
        FDocs[i].View.OnStatus := nil;
        FDocs[i].View.OnPosition := nil;
        FDocs[i].View.OnModified := nil;
        FDocs[i].View.OnToolChanged := nil;
        FDocs[i].View.OnZoomChanged := nil;
        FDocs[i].View.OnUndoChanged := nil;
        FDocs[i].View.OnObjectPlaced := nil;
        FDocs[i].View.OnContext := nil;
        FDocs[i].View.OnViewMoved := nil;
        FDocs[i].View.OnArcTypeChanged := nil;
      end;
  FDocs.Free;
  FRecentItems.Free;
  FFind.Free;      // each document detaches and frees its own view and design
  inherited Destroy;
end;

{ ===========================================================================
  TfrmMain.BuildLayout  (procedure)
  Parameters:  none
  Notes:
    Creates the run-time controls: ribbon page control, status bar, sheet tabs, symbol library
    panel, splitter and the drawing view, and connects their events.
  =========================================================================== }
procedure TfrmMain.BuildLayout;
var
  Panel: TPanel;
begin
{  FRibbon := TPageControl.Create(Self);
  FRibbon.Parent := Self;
  FRibbon.Align := alTop;
  FRibbon.Height := 108;
  FRibbon.TabPosition := tpTop;}

{  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.SimplePanel := False;
  with FStatus.Panels.Add do begin Width := 620; Text := 'Ready'; end;
  with FStatus.Panels.Add do begin Width := 420; Text := ''; end;
  with FStatus.Panels.Add do begin Width := 300; Text := ''; end;}

{  FSheetTabs := TTabControl.Create(Self);
  FSheetTabs.Parent := Self;
  FSheetTabs.Align := alBottom;
  FSheetTabs.Height := 28;
  FSheetTabs.TabPosition := tpBottom;
  FSheetTabs.OnChange := @SheetTabChange;}

{  Panel := TPanel.Create(Self);
  Panel.Parent := Self;
  Panel.Align := alLeft;
  Panel.Width := 260;
  Panel.BevelOuter := bvNone;}
{  FLibPanel := TLibraryPanel.Create(Self);
  FLibPanel.Parent := pnlLeft;
  FLibPanel.Align := alClient;
  FLibPanel.OnPlace := @LibPlace;}

{  FSplitter := TSplitter.Create(Self);
  FSplitter.Parent := Self;
  FSplitter.Align := alLeft;
  FSplitter.Left := Panel.Width + 1;
  FSplitter.Width := 5;}
  FRibbon.Height := 128;

  FPlaceholder := CreateView;       // shown while no document is open
  FPlaceholder.Visible := True;
  { one tab per open document, above the drawing area }
  tcDocs := TDocTabStrip.Create(Self);
  tcDocs.Parent := pnlMain;
  tcDocs.Align := alTop;
  tcDocs.Images := frmSharedControls.ilDocTabs;
  tcDocs.Visible := False;
  tcDocs.OnChange := @DocTabChange;
  tcDocs.OnTabClose := @DocTabClose;
  { the rulers along the top and left of the drawing area: the top one under the tabs, the left one down the side; the view takes what is left }
  FRulerTop := TViewRuler.Create(Self, False);
  FRulerTop.Parent := pnlMain;
  FRulerTop.Align := alTop;
  FRulerTop.Top := tcDocs.Top + tcDocs.Height;
  FRulerTop.Height := Scale96ToForm(ViewRulerSize);
  FRulerTop.Thickness := FRulerTop.Height;
  FRulerTop.Visible := False;
  FRulerLeft := TViewRuler.Create(Self, True);
  FRulerLeft.Parent := pnlMain;
  FRulerLeft.Align := alLeft;
  FRulerLeft.Width := Scale96ToForm(ViewRulerSize);
  FRulerLeft.Thickness := FRulerLeft.Width;
  FRulerLeft.Visible := False;
  FRulerTop.Font.Name := 'Segoe UI';
  FRulerLeft.Font.Name := 'Segoe UI';
  FDocPopup := TPopupMenu.Create(Self);
  FDocPopup.Items.Add(TMenuItem.Create(FDocPopup));
  FDocPopup.Items[0].Caption := 'Close';
  FDocPopup.Items[0].OnClick := @DoCloseDocument;
  FDocPopup.Items.Add(TMenuItem.Create(FDocPopup));
  FDocPopup.Items[1].Caption := 'Close all';
  FDocPopup.Items[1].OnClick := @DoCloseAllDocuments;
  tcDocs.PopupMenu := FDocPopup;
  frameLibraryPanel.OnPlace := @LibPlace;
  frameLibraryPanel.OnChanged := @LibrariesChanged;
  frameLibraryPanel.OnSymbolCommand := @DoSymbolCommand;
  frameLibraryPanel.OnCopyTo := @DoSymbolCopyTo;
  frameLibraryPanel.OnQueryClose := @LibraryQueryClose;
  frameLibraryPanel.OnLibraries := @DoLibraries;
  BuildSymbolMenu;
  mLIbrary.OnClick := @LibraryMenuOpen;
  mSpecial.OnClick := @HierarchyMenuOpen;
  mSheet.OnClick := @HierarchyMenuOpen;
  MakeSheetTabMarks;
  TCrackControl(tcSheetTabs).OnDblClick := @DoRenameSheet;      // double-click a sheet tab to rename the sheet     // a symbol chosen in the library tree starts placing it
end;

{ ------------------------------------------------------------------ the ribbon }

{ ===========================================================================
  TfrmMain.AddButton  (function)
  Parameters:
    ATab: TTabSheet - the ribbon tab
    var X: Integer - left position (advanced past the button)
    const ACaption: String - button text
    const AHint: String - tooltip
    AHandler: TNotifyEvent - click handler
    AWidth: Integer - button width
  Returns:
    TSpeedButton - the button
  Notes:
    Adds a ribbon button to a tab at the position X and moves X along for the next one.
  =========================================================================== }
function TfrmMain.AddButton(ATab: TTabSheet; var X: Integer; const ACaption, AHint: String;
  AHandler: TNotifyEvent; AWidth: Integer): TSpeedButton;
begin
  Result := TSpeedButton.Create(Self);
  Result.Parent := ATab;
  Result.SetBounds(X, 2, AWidth, BTN_H);
  Result.Caption := ACaption;
  Result.Hint := AHint;
  Result.ShowHint := True;
  Result.OnClick := AHandler;
  Result.Font.Size := 9;
  Inc(X, AWidth + 3);
end;

{ ===========================================================================
  TfrmMain.AddToolButton  (function)
  Parameters:
    ATab: TTabSheet - the ribbon tab
    var X: Integer - left position (advanced)
    ATool: TViewTool - the tool it starts
    const ACaption: String - button text
  Returns:
    TSpeedButton - the button
  Notes:
    Adds a ribbon button that selects a drawing tool; it joins the group of tool buttons so one
    stays pressed, and its Tag holds the tool number.
  =========================================================================== }
function TfrmMain.AddToolButton(ATab: TTabSheet; var X: Integer; ATool: TViewTool;
  const ACaption: String): TSpeedButton;
begin
  Result := AddButton(ATab, X, ACaption, ACaption, @DoToolButton, 62);
  Result.GroupIndex := 1;
  Result.AllowAllUp := True;
  Result.Tag := Ord(ATool);
  FToolButtons[ATool] := Result;
end;

{ ===========================================================================
  TfrmMain.SetToolButton  (function)
  Parameters:
    Button: TSpeedButton - which mouse button
    ATool: TViewTool - TViewTool
    MenuItem: TMenuItem
  Returns:
    boolean - boolean
  Notes:
    Sets everything AddToolButton does, but does not create the button; it joins the group of
    tool buttons so one stays pressed, and its Tag holds the tool number.
  =========================================================================== }
function TfrmMain.SetToolButton(Button: TSpeedButton; ATool: TViewTool;
  MenuItem: TMenuItem): boolean;
begin
  if Assigned(Button) then
    try
      Button.GroupIndex := 1;
      Button.AllowAllUp := true;      // (so UpdateRibbonState can release it: the buttons sit in different panels, where the toolkit's own group does not reach)
      Button.Tag := Ord(ATool);
      FToolButtons[ATool] := Button;
      if Assigned(MenuItem) then
        begin
            MenuItem.GroupIndex := 2;
            MenuItem.AutoCheck := false;      // the check follows the active tool (UpdateRibbonState), whichever way it was chosen
            MenuItem.Tag := Ord(ATool);
            MenuItem.RadioItem := true;
            FToolMenus[ATool] := MenuItem;
        end;
      Result := true;
    except
      Result := false;  // why though?
    end
  else
    Result := false;  // why though?
end;

{ ===========================================================================
  TfrmMain.Gap  (procedure)
  Parameters:
    var X: Integer - left position (advanced)
  Notes:
    Leaves a small gap between groups of ribbon buttons.
  =========================================================================== }
procedure TfrmMain.Gap(var X: Integer);
begin
  Inc(X, 12);
end;

{ ===========================================================================
  TfrmMain.BuildRibbon  (procedure)
  Parameters:  none
  Notes:
    Fills the ribbon: Home (undo, redo, snap, grid size, select, delete), Draw, Ladder, Library
    and View buttons, the grid-size menu, and the Properties tab's scrolling editor area.
  =========================================================================== }
procedure TfrmMain.BuildRibbon;
var
  X, i: Integer;
  Item: TMenuItem;
//  Sizes: array[0..6] of Double;
begin
//  FTabHome := FRibbon.AddTabSheet; FTabHome.Caption := 'Home';
//  FTabDraw := FRibbon.AddTabSheet; FTabDraw.Caption := 'Draw';
//  FTabLadder := FRibbon.AddTabSheet; FTabLadder.Caption := 'Ladder';
//  FTabLibrary := FRibbon.AddTabSheet; FTabLibrary.Caption := 'Library';
//  FTabView := FRibbon.AddTabSheet; FTabView.Caption := 'View';

  { Home: undo, redo, grid, select, delete }
  X := 804;
{  FBtnUndo := AddButton(FTabHome, X, 'Undo', 'Undo (Ctrl+Z)', @DoUndo);
  FBtnRedo := AddButton(FTabHome, X, 'Redo', 'Redo (Ctrl+Y)', @DoRedo);
  Gap(X);}
//  FBtnSnap := AddButton(FTabHome, X, 'Snap to grid', 'Turn snapping to the grid on or off', @DoToggleSnap, 84);
//  FBtnSnap.GroupIndex := 2;
//  FBtnSnap.AllowAllUp := True;
//  FBtnGrid := AddButton(FTabHome, X, 'Grid size', 'Change the grid size', @DoGridButton, 76);
  Gap(X);
//  AddToolButton(FTabHome, X, vtSelect, 'Select');
  sbHomeSelectOne.Tag := Ord(vtSelect);
  miSelect.Tag := Ord(vtSelect);
  { the Select button is one of the tool buttons: pressed while Select is the tool, released when another is chosen }
//  sbHomeSelectOne.OnClick := @DoToolButton;
//  sbHomeSelectOne.GroupIndex := 1;
//  sbHomeSelectOne.AllowAllUp := False;
  FToolButtons[vtSelect] := sbHomeSelectOne;
  FToolMenus[vtSelect] := miSelect;
  { the two Select buttons (Home and Draw ribbons) have groups of their own, so the draw tool last chosen stays pressed while Select is the tool }
  sbHomeSelectOne.GroupIndex := 8; sbHomeSelectOne.AllowAllUp := True;
  sbDrawSelect.GroupIndex := 9; sbDrawSelect.AllowAllUp := True;      // (Down is set by UpdateRibbonState; a click on it is put right in DoToolButton)
  sbDrawSelect.Tag := Ord(vtSelect);
//  AddButton(FTabHome, X, 'Delete', 'Delete the selection (Del)', @DoDelete);
//  AddButton(FTabHome, X, 'Select all', 'Select everything (Ctrl+A)', @DoSelectAll);
//  Gap(X);
//  AddButton(FTabHome, X, 'Rotate left', 'Rotate the selection left (Ctrl+L)', @DoRotateLeft, 84);
//  AddButton(FTabHome, X, 'Rotate right', 'Rotate the selection right (Ctrl+R)', @DoRotateRight, 88);
//  AddButton(FTabHome, X, 'Flip', 'Flip the selection left to right', @DoFlip, 56);
//  AddButton(FTabHome, X, 'To front', 'Bring the selection to the front', @DoBringToFront, 70);
//  AddButton(FTabHome, X, 'To back', 'Send the selection to the back', @DoSendToBack, 70);
//  Gap(X);
//  AddButton(FTabHome, X, 'Rename sheet', 'Rename the current sheet (or double-click its tab)', @DoRenameSheet, 90);
//  AddButton(FTabHome, X, 'Remove sheet', 'Remove the current sheet', @DoRemoveSheet, 90);
//  AddButton(FTabHome, X, 'Sheet <', 'Move the current sheet left', @DoMoveSheetLeft, 60);
//  AddButton(FTabHome, X, 'Sheet >', 'Move the current sheet right', @DoMoveSheetRight, 60);
//  Gap(X);
//  AddButton(FTabHome, X, 'Close', 'Close this document (Ctrl+W)', @DoCloseDocument, 56);
//  AddButton(FTabHome, X, 'Next doc', 'Show the next open document (Ctrl+Tab)', @DoNextDocument, 70);
//  Gap(X);
//  AddButton(FTabHome, X, 'Design details', 'Title block, rulers, border and revisions of this sheet (Ctrl+D)', @DoDesignDetails, 100);
//  AddButton(FTabHome, X, 'Page setup', 'Paper size and orientation of this sheet', @DoPageSetup, 84);
{  Gap(X);
  AddButton(FTabHome, X, 'Cut', 'Cut the selection (Ctrl+X)', @DoCut, 56);
  AddButton(FTabHome, X, 'Copy', 'Copy the selection (Ctrl+C)', @DoCopy, 56);
  AddButton(FTabHome, X, 'Paste', 'Paste, then click to place (Ctrl+V)', @DoPaste, 56);
  AddButton(FTabHome, X, 'Duplicate', 'Copy and paste the selection (Ctrl+U)', @DoDuplicate, 76);}

  { the grid size menu }
  FGridMenu := TPopupMenu.Create(Self);
//  Sizes[0] := 0.5; Sizes[1] := 1; Sizes[2] := 1.27; Sizes[3] := 2; Sizes[4] := 2.54; Sizes[5] := 5; Sizes[6] := 10;
  for i := 0 to High(GridSizeMM) do
  begin
    Item := TMenuItem.Create(Self);
    if GridSizeMM[i] = 1270 then
      Item.Caption := '1.27 mm (0.05 in)'
    else if GridSizeMM[i] = 2540 then
      Item.Caption := '2.54 mm (0.1 in)'
    else
      Item.Caption := FloatToStr((GridSizeMM[i] / 1000)) + ' mm';
    Item.Tag := Round(GridSizeMM[i] / 10);
    Item.RadioItem := True;
    Item.GroupIndex := 1;
    Item.OnClick := @DoGridSize;
    FGridMenu.Items.Add(Item);
  end;
  // separator
  Item := TMenuItem.Create(Self);
  Item.Caption := '-';
  FGridMenu.Items.Add(Item);
  // custom dialog
  Item := TMenuItem.Create(Self);
  Item.Caption := 'Custom...';
  Item.OnClick := @DoGridCustom;
  FGridMenu.Items.Add(Item);

  // check the default grid so size up button works.
  for i := 0 to FGridMenu.Items.Count - 2 do
    FGridMenu.Items[i].Checked := Abs(FGridMenu.Items[i].Tag / 100 - FView.GridMm) < 0.001;


  { Draw }
  X := 4;
//  AddToolButton(FTabDraw, X, vtWire, 'Wire');
  SetToolButton(sbDrawWiresWire, vtWire, miDrawWire);
//  AddToolButton(FTabDraw, X, vtLabel, 'Wire label');
  SetToolButton(sbDrawWiresWirelabel, vtLabel, miDrawLabel);
//  AddToolButton(FTabDraw, X, vtJunction, 'Junction');
  SetToolButton(sbDrawWiresJunction, vtJunction, miDrawJunction);
//  AddToolButton(FTabDraw, X, vtNoConnect, 'No connect');
  SetToolButton(sbDrawWiresNoConnect, vtNoConnect, miDrawWireNoCon);
//  AddToolButton(FTabDraw, X, vtPower, 'Power');
  SetToolButton(sbDrawWiresPower, vtPower, miDrawPower);
//  AddToolButton(FTabDraw, X, vtBus, 'Bus');
  SetToolButton(sbDrawWiresBus, vtBus, miDrawBus);
//  AddToolButton(FTabDraw, X, vtBusSlash, 'Bus slash');
  SetToolButton(sbDrawWiresBusSlash, vtBusSlash, miDrawBusSlash);
//  AddToolButton(FTabDraw, X, vtText, 'Text');
  SetToolButton(sbDrawWiresText, vtText, miDrawText);
//  Gap(X);
//  AddToolButton(FTabDraw, X, vtLine, 'Line');
  SetToolButton(sbDrawShapesLine, vtLine, miDrawLine);
  SetToolButton(miDrawPin, vtPin, nil);      { (the Pin tool: its button is shown only while a symbol is being edited, UpdateSymbolMenu) }
//  AddToolButton(FTabDraw, X, vtPolygon, 'Polygon');
  SetToolButton(sbDrawShapesPoly, vtPolygon, miDrawPolygon);
//  AddToolButton(FTabDraw, X, vtRect, 'Rectangle');
  SetToolButton(sbDrawShapesRect, vtRect, miDrawRect);
//  AddToolButton(FTabDraw, X, vtCircle, 'Circle');
  SetToolButton(sbDrawShapesCircle, vtCircle, miDrawCircle);
//  AddToolButton(FTabDraw, X, vtArc, 'Arc');
  SetToolButton(sbDrawShapesArc, vtArc, miDrawArc);
//  AddToolButton(FTabDraw, X, vtNote, 'Note');
  SetToolButton(sbDrawShapesNote, vtNote, miDrawNote);
//  AddToolButton(FTabDraw, X, vtCloud, 'Cloud');
  SetToolButton(sbDrawShapesCloud, vtCloud, miDrawCloud);
//  Gap(X);
//  AddToolButton(FTabDraw, X, vtRulerH, 'Ruler ---');
  SetToolButton(sbDrawMeasureRulerH, vtRulerH, miDrawRulerH);
//  AddToolButton(FTabDraw, X, vtRulerV, 'Ruler |');
  SetToolButton(sbDrawMeasureRulerV, vtRulerV, miDrawRulerV);
//  AddToolButton(FTabDraw, X, vtMeasure, 'Measure A-B');
  SetToolButton(sbDrawmeasureRulerAB, vtMeasure, miDrawRulerAB);

  { Ladder }
//  X := 4;
//  AddToolButton(FTabLadder, X, vtLadder, 'Ladder rails');
  SetToolButton(sbDrawLadderAdd, vtLadder, miLadderRails);
//  Gap(X);
//  AddToolButton(FTabLadder, X, vtXRefLine, 'Line link');
  SetToolButton(sbDrawLadderLink, vtXRefLine, miDrawRefLine);
//  AddToolButton(FTabLadder, X, vtXRefContacts, 'Contacts link');
  SetToolButton(sbDrawLadderContact, vtXRefContacts, miDrawContact);
  SetToolButton(sbDrawLadderRungs, vtRungs, miLadderRungs);
  sbDrawLadderRungs.ImageIndex := RungButtonIcon;

  { Library }
//  X := 4;
//  AddButton(FTabLibrary, X, 'Open library', 'Open a .TCLib symbol library', @DoOpenLibrary, 88);
//  AddButton(FTabLibrary, X, 'Place symbol', 'Place the selected symbol', @DoPlaceSymbol, 88);

  { View }
{  X := 4;
  AddButton(FTabView, X, 'Zoom in', 'Zoom in', @DoZoomIn);
  AddButton(FTabView, X, 'Zoom out', 'Zoom out', @DoZoomOut);
  AddButton(FTabView, X, 'Fit page', 'Show the whole page', @DoZoomFit);
  AddButton(FTabView, X, '100%', 'Actual size', @DoZoom100);}
  Gap(X);
//  AddButton(FTabView, X, 'Show grid', 'Show or hide the grid dots', @DoToggleGrid, 76);
  AddButton(FTabView, X, 'Add sheet', 'Add a sheet to the drawing', @DoAddSheet, 76);

  { Properties: filled in from the selection }
  FPropProblems := TStringList.Create;
  FToolProblems := TStringList.Create;
  RegisterAllPropFrames;
  FPropTimer := TTimer.Create(Self);
  FPropTimer.Enabled := False;
  FPropTimer.Interval := PropSpinDelay;
  FPropTimer.OnTimer := @PropTimerTick;
  FPropLabel := lbPropsProperties;      // the panel plPropsProperties holds the editors; this label (at its foot) says what is selected
  FPropLabel.Caption := 'Nothing selected';
  FPropLabel.Font.Style := [fsBold];
  FPropLabel.Hint := 'What is selected; the properties the selection shares are beside it';
  FPropLabel.ShowHint := True;
  SizePropsPanel(0);

  { set default look }
  edSheetDetailsCols.Text := '';
  edSheetDetailsRows.Text := '';
  edSheetDetailsMargin.Text := '';
  cbSheetDetailsShowRuler.OnClick(Self);
  cbSheetDetailsBorder.OnClick(Self);
end;

{ ===========================================================================
  TfrmMain.UpdateRibbonState  (procedure)
  Parameters:  none
  Notes:
    Brings ribbon buttons in line with the program: undo / redo enabled and their hints, snap
    toggle, grid size caption, and which tool button is pressed.
  =========================================================================== }
procedure TfrmMain.UpdateRibbonState;
var
  T: TViewTool;
begin
  sbHomeEditUndo.Enabled := (FView.Undo <> nil) and FView.Undo.CanUndo;
  sbHomeEditRedo.Enabled := (FView.Undo <> nil) and FView.Undo.CanRedo;
  if (FView.Undo <> nil) and FView.Undo.CanUndo then
    sbHomeEditUndo.Hint := 'Undo ' + FView.Undo.UndoCaption
  else
    sbHomeEditUndo.Hint := 'Undo (Ctrl+Z)';
  if (FView.Undo <> nil) and FView.Undo.CanRedo then
    sbHomeEditRedo.Hint := 'Redo ' + FView.Undo.RedoCaption
  else
    sbHomeEditRedo.Hint := 'Redo (Ctrl+Y)';
  sbViewGridSnapTo.Down := FView.SnapEnabled;
  mPartsList.Enabled := FDesign <> nil;
  mNetList.Enabled := FDesign <> nil;
  mCheckRules.Enabled := FDesign <> nil;
  mVhdlCheck.Enabled := FDesign <> nil;
  mAnnotate.Enabled := FDesign <> nil;
  mPrint.Enabled := FDesign <> nil;
  mPrintPreview.Enabled := FDesign <> nil;
  mPageSetup.Enabled := FDesign <> nil;
  mSpice.Enabled := FDesign <> nil;
  mVhdl.Enabled := FDesign <> nil;
  if FView.Sheet <> nil then
    sbViewGridSize.Caption := 'Grid: ' + LengthText(FView.GridMm, FView.Sheet.Options.Units)
  else
    sbViewGridSize.Caption := 'Grid: ' + LengthText(FView.GridMm, EditDefaults.Units);
  for T := Low(TViewTool) to High(TViewTool) do
  begin
    { only the button of the tool in use is pressed (none of the draw buttons while Select is the tool: its own buttons are).
      The toolkit's group only reaches buttons on the same panel, so the others are released here }
    if (FToolButtons[T] <> nil) and (T <> vtSelect) then
      FToolButtons[T].Down := T = FView.Tool;
    if FToolMenus[T] <> nil then
      FToolMenus[T].Checked := T = FView.Tool;     // the Insert menu's tools are one group over all its submenus
  end;
  miExportImage.Enabled := FDesign <> nil;
  sbHomeSelectOne.Down := FView.Tool = vtSelect;
  sbDrawSelect.Down := FView.Tool = vtSelect;
  UpdateToolPanel;           // the Properties panel of the draw tool in use
  UpdateRibbonFromView;      // the rulers and border of this sheet
  UpdatePositionBar;         // the grid size, snap and units of the Position bar
  UpdateRepeatMenu;          // the Repeat Directions of this design
  UpdateSymbolMenu;          // the symbol editor's commands
end;

{ ------------------------------------------------------------------ properties on the ribbon }

{ ===========================================================================
  DisconnectEvents  (procedure)
  Parameters:
    AComponent: TComponent
  Notes:
    Sets every event (OnClick, OnChange, OnExit ...) of the component and of everything it owns
    to nil, so that a control that lives a little longer (it is freed when the event being
    handled is over) cannot call the main form's handlers again, which would act on the editors
    that replaced it.
  =========================================================================== }
procedure DisconnectEvents(AComponent: TComponent);
var
  List: PPropList;
  N, I: Integer;
  NoMethod: TMethod;
begin
  NoMethod.Code := nil;
  NoMethod.Data := nil;
  N := GetPropList(AComponent, List);
  if List <> nil then
  begin
    try
      for I := 0 to N - 1 do
        if List^[I]^.PropType^.Kind = tkMethod then
          try
            SetMethodProp(AComponent, List^[I], NoMethod);
          except
            // (a read-only event: left as it is)
          end;
    finally
      FreeMem(List);
    end;
  end;
  for I := 0 to AComponent.ComponentCount - 1 do
    DisconnectEvents(AComponent.Components[I]);
end;

{ ===========================================================================
  TfrmMain.ClearPropEditors  (procedure)
  Parameters:  none
  Notes:
    Removes all property editors from the Properties tab.
  =========================================================================== }
procedure TfrmMain.ClearPropEditors;
var
  i: Integer;
  Fr: TFrame;
begin
  FPropTimer.Enabled := False;      // (a number box waiting to be applied goes with the editors)
  FSpinPending := nil;
  if FPropFrame <> nil then
  begin
    SetLength(FProps, 0);           // (the editors are the frame's: they go with it)
    SetLength(FPropBind, 0);
    { not freed here and now: this can run inside an event of the frame's own boxes (a click on the sheet takes the focus from the text box, whose
      exit event can end in a new selection), and a control freed under its own event is an access violation when the event returns; the frame is
      taken off the panel at once and the application frees it when the event is over }
    Fr := FPropFrame;
    FPropFrame := nil;
    DisconnectEvents(Fr);
    Fr.Visible := False;
    Fr.Parent := nil;
    Application.ReleaseComponent(Fr);
  end;
  for i := High(FProps) downto 0 do
  begin
    FProps[i].Control.Free;
  end;
  SetLength(FProps, 0);
  i := plPropsProperties.ControlCount - 1;      // the captions (everything but the label at the foot)
  while i >= 0 do
  begin
    if plPropsProperties.Controls[i] <> lbPropsProperties then
      plPropsProperties.Controls[i].Free;
    Dec(i);
  end;
end;

{ ===========================================================================
  HexOfColor  (function)
  Parameters:
    C: TColor - the color
  Returns:
    String - six hex digits
  Notes:
    Converts a Lazarus color to RRGGBB text for properties.
  =========================================================================== }
function HexOfColor(C: TColor): String;
var
  V: Integer;
begin
  V := ColorToRGB(C);
  Result := IntToHex(V and $FF, 2) + IntToHex((V shr 8) and $FF, 2) + IntToHex((V shr 16) and $FF, 2);
end;

{ ===========================================================================
  ColorOfHex  (function)
  Parameters:
    const S: String - six hex digits
  Returns:
    TColor - the color
  Notes:
    Converts RRGGBB text to a Lazarus color.
  =========================================================================== }
function ColorOfHex(const S: String): TColor;
var
  V: Integer;
begin
  V := StrToIntDef('$' + S, 0);
  Result := TColor(((V shr 16) and $FF) or (V and $FF00) or ((V and $FF) shl 16));
end;

{ ===========================================================================
  TfrmMain.FrameOwnsCaption  (function)
  Parameters:
    AFrame: TFrame
  Returns:
    Boolean
  Notes:
    Then the label the program puts at the foot of the panel is not shown as well: the frame's
    caption says what the panel is.
  =========================================================================== }
function TfrmMain.FrameOwnsCaption(AFrame: TFrame): Boolean;
begin
  Result := (AFrame is TfmPropertyBase) and TfmPropertyBase(AFrame).lbCaption.Visible;
end;

{ ===========================================================================
  TfrmMain.FillDropAct  (function)
  Parameters:
    const AAct: String - text
  Returns:
    String
  Notes:
    For the self-test script: turns the wheel and presses the keys on the menu the Fill button
    dropped down, through the handlers a person's wheel and keys run.
  =========================================================================== }
function TfrmMain.FillDropAct(const AAct: String): String;
var
  Handled: Boolean;
  Key: Word;
begin
  Result := 'visible=0';
  if FFillDrop = nil then
    Exit;
  Handled := False;
  Key := 0;
  if AAct = 'wheel-up' then
    FFillDrop.MouseWheel(FFillDrop, [], 120, Point(0, 0), Handled)
  else if AAct = 'wheel-down' then
    FFillDrop.MouseWheel(FFillDrop, [], -120, Point(0, 0), Handled)
  else if AAct = 'up' then
    Key := VK_UP
  else if AAct = 'down' then
    Key := VK_DOWN
  else if AAct = 'home' then
    Key := VK_HOME
  else if AAct = 'end' then
    Key := VK_END
  else if AAct = 'enter' then
    Key := VK_RETURN
  else if AAct = 'esc' then
    Key := VK_ESCAPE
  else if AAct = 'close' then
    FFillDrop.Close
  else if Copy(AAct, 1, 6) = 'color ' then
    FFillDrop.ColorChosen(ColorOfHex(Trim(Copy(AAct, 7, MaxInt))));      { (what the color dialog gives back) }
  if Key <> 0 then
    FFillDrop.PressKey(Key, []);
  Result := Format('visible=%d sel=%d choice=%d color=%s', [Ord(FFillDrop.Visible), FFillDrop.Selected, FFillDrop.Choice, HexOfColor(FFillDrop.Color)]);
end;

{ ===========================================================================
  TfrmMain.FillDropForm  (function)
  Parameters:  none
  Returns:
    TForm
  Notes:
    For the self-test script, which takes a picture of it.
  =========================================================================== }
function TfrmMain.FillDropForm: TForm;
begin
  Result := FFillDrop;
end;

{ ===========================================================================
  TfrmMain.FrameGlyph  (function)
  Parameters:
    ATool: Boolean - flag
    const AName: String - the name
  Returns:
    String
  Notes:
    For the self-test script: counts the pixels of the picture on the Fill button (the outline
    is black, the box white, the fill another color).
  =========================================================================== }
function TfrmMain.FrameGlyph(ATool: Boolean; const AName: String): String;
var
  Fr: TFrame;
  C: TComponent;
  G: TBitmap;
  X, Y, Black, White, Ink: Integer;
  Px, InkColor: TColor;
begin
  Result := '(none)';
  if ATool then
    Fr := FToolFrame
  else
    Fr := FPropFrame;
  if Fr = nil then
    Exit;
  C := Fr.FindComponent(AName);
  if not IsFillButton(C) then
    Exit;
  G := TSpeedButton(C).Glyph;
  Black := 0; White := 0; Ink := 0; InkColor := clNone;
  for Y := 0 to G.Height - 1 do
    for X := 0 to G.Width - 1 do
    begin
      Px := G.Canvas.Pixels[X, Y];
      if Px = clBlack then
        Inc(Black)
      else if Px = clWhite then
        Inc(White)
      else
      begin
        Inc(Ink);
        InkColor := Px;
      end;
    end;
  Result := Format('size=%dx%d black=%d white=%d ink=%d inkcolor=%s', [G.Width, G.Height, Black, White, Ink, HexOfColor(InkColor)]);
end;

{ ===========================================================================
  TfrmMain.FrameComboItems  (function)
  Parameters:
    ATool: Boolean - flag
    const AName: String - the name
  Returns:
    String
  Notes:
    For the self-test script (a list that holds an item twice shows up here).
  =========================================================================== }
function TfrmMain.FrameComboItems(ATool: Boolean; const AName: String): String;
var
  Fr: TFrame;
  C: TComponent;
begin
  Result := '(none)';
  if ATool then
    Fr := FToolFrame
  else
    Fr := FPropFrame;
  if Fr = nil then
    Exit;
  C := Fr.FindComponent(AName);
  if C is TComboBox then
    Result := TComboBox(C).Items.DelimitedText;
end;

{ ===========================================================================
  TfrmMain.FrameLabelsItself  (function)
  Parameters:
    AFrame: TFrame
  Returns:
    Boolean
  Notes:
    A frame either shows lbCaption or (lbCaption hidden) puts a caption on each of its panels,
    as the Note frame does with Font and Note. In both cases the label the program adds at the
    foot of the panel is not wanted.
  =========================================================================== }
function TfrmMain.FrameLabelsItself(AFrame: TFrame): Boolean;
begin
  Result := AFrame is TfmPropertyBase;
end;

{ ===========================================================================
  TfrmMain.ToolFrameKey  (function)
  Parameters:
    ATool: TViewTool
  Returns:
    String
  Notes:
    wire, bus, line, polygon, arc, rect, circle, note, cloud, measure, text, label or power.
  =========================================================================== }
function TfrmMain.ToolFrameKey(ATool: TViewTool): String;
begin
  case ATool of
    vtWire: Result := 'wire';
    vtBus: Result := 'bus';
    vtLine: Result := 'line';
    vtPolygon: Result := 'polygon';
    vtArc: Result := 'arc';
    vtRect: Result := 'rect';
    vtCircle: Result := 'circle';
    vtNote: Result := 'note';
    vtCloud: Result := 'cloud';
    vtMeasure: Result := 'measure';
    vtText: Result := 'text';
    vtLabel: Result := 'label';
    vtPower: Result := 'power';
  else
    Result := '';
  end;
end;

{ ===========================================================================
  TfrmMain.SelectionFrameKey  (function)
  Parameters:  none
  Returns:
    String
  Notes:
    A selection of one kind of object (several wires, say) uses the frame of that kind.
  =========================================================================== }
function TfrmMain.SelectionFrameKey: String;
var
  i: Integer;
  K: String;
begin
  Result := '';
  if (FView = nil) or (FView.SelectedCount = 0) then
    Exit;
  Result := PropFrameKeyOfObject(FView.SelectedObject(0));
  for i := 1 to FView.SelectedCount - 1 do
  begin
    K := PropFrameKeyOfObject(FView.SelectedObject(i));
    if K <> Result then
      Exit('');
  end;
end;

{ ===========================================================================
  TfrmMain.ShowFrame  (function)
  Parameters:
    AParent: TWinControl
    AOwner: TComponent
    const AKey: String - text
    const Defs: TPropDefArray
    ATagBase: Integer - whole number
    var Items: TPropEditorArray - in/out: changed by the call
    var AFrame: TFrame - in/out: changed by the call
    var ABind: TFrameBindings - in/out: changed by the call
    AProblems: TStringList
  Returns:
    Integer
  Notes:
    Makes the registered frame of the designer in place of BuildEditors: the frame fills the
    panel (above the label at its foot), its editors are found by their names
    (QPropFrame.BindPropFrame), and each is given what BuildEditors gives its editors: a Tag,
    the event that applies a change, the choices of a drop-down.
  =========================================================================== }
function TfrmMain.ShowFrame(AParent: TWinControl; AOwner: TComponent; const AKey: String; const Defs: TPropDefArray; ATagBase: Integer; var Items: TPropEditorArray;
  var AFrame: TFrame; var ABind: TFrameBindings; AProblems: TStringList): Integer;
var
  Cls: TPropFrameClass;
  i, Groups: Integer;      // (Groups: counts the blank items)
  C: TControl;
  Sl: TStringList;
  Cb: TComboBox;
begin
  Result := -1;
  Cls := PropFrameFor(AKey);
  if Cls = nil then
    Exit;
  AProblems.Clear;
  AFrame := Cls.Create(AOwner);
  Result := AFrame.Width;      { the width it was designed with, before it is made to fill the panel }
  AFrame.Parent := AParent;
  AFrame.Align := alClient;
  if AFrame is TfmPropertyBase then
    TfmPropertyBase(AFrame).AfterCreate;      { (the frame's own set-up: the font list, the pictures of a list) }
  BindPropFrame(AFrame, Defs, PropFrameAliases(AKey), ABind, AProblems);
  SetLength(Items, Length(ABind));
  for i := 0 to High(ABind) do
  begin
    C := ABind[i].Control;
    Items[i].Def := ABind[i].Def;
    Items[i].Control := C;
    Items[i].Mixed := False;
    Items[i].Mode := ABind[i].Mode;
    Items[i].OldClick := nil;
    C.Tag := ATagBase + i;
    if C is TCustomFloatSpinEdit then
    begin
      TCustomFloatSpinEdit(C).OnChange := @PropNumberChange;
      if C is TSpinEdit then
        TSpinEdit(C).OnEditingDone := @PropNumberDone
      else if C is TFloatSpinEdit then
        TFloatSpinEdit(C).OnEditingDone := @PropNumberDone;
    end
    else if C is TColorButton then
      begin
        TColorButton(C).OnColorChanged := @PropColorChanged;
        TColorButton(C).OnClick := @ColorButtonClick;
      end
    else if C is TComboBox then
    begin
      Cb := TComboBox(C);
      if ABind[i].Def.Kind = pkChoice then
      begin
        { the list is the choices of the property, unless the frame made one of its own of the right length (blank items drawn as pictures, say) }
        Sl := TStringList.Create;
        try
          Sl.Delimiter := '|'; Sl.StrictDelimiter := True; Sl.DelimitedText := ABind[i].Def.Choices;
          if Cb.Items.Count <> Sl.Count then
          begin
            if Assigned(Cb.OnDrawItem) then
            begin
              Sl.Clear;
              for Groups := 1 to ChoiceCount(ABind[i].Def.Choices) do Sl.Add('');      { (the frame draws pictures, not words) }
            end;
            Cb.Items.Assign(Sl);
          end;
        finally
          Sl.Free;
        end;
        if (ABind[i].Def.Choices = DashChoices) and not Assigned(Cb.OnDrawItem) then
        begin
          Cb.Style := csOwnerDrawFixed;
          Cb.ItemHeight := ilListBoxImages.Height;
          Cb.OnDrawItem := @LineStyleDrawItem;
        end;
        Cb.OnSelect := @PropChoiceChange;
      end
      else
      begin
        Cb.OnSelect := @PropComboDone;      { a font name or a size: chosen from the list or typed }
        Cb.OnCloseUp := @PropComboDone;     { (the list closed with Enter after typing, which selects nothing) }
        Cb.OnKeyDown := @PropComboKeyDown;
        Cb.OnExit := @PropComboDone;
      end;
    end
    else if C is TRadioButton then
      TRadioButton(C).OnClick := @PropBoolClick      { (one of the radio buttons of a choice) }
    else if C is TCheckBox then
    begin
      TCheckBox(C).AllowGrayed := False;
      TCheckBox(C).OnClick := @PropBoolClick;
    end
    else if (C is TSpeedButton) and (ABind[i].Mode = bmDrop) then
      TSpeedButton(C).OnClick := @PropBusClick      { (the phases of the bus: the picture, and the panel it drops down) }
    else if (C is TSpeedButton) and (ABind[i].Mode = bmFill) then
      TSpeedButton(C).OnClick := @PropFillClick      { (the whole fill editor: the picture of the fill, and the menu it drops down) }
    else if C is TSpeedButton then
    begin
      Items[i].OldClick := TSpeedButton(C).OnClick;
      if ABind[i].Mode = bmNormal then
      begin
        if TSpeedButton(C).GroupIndex = 0 then
          TSpeedButton(C).GroupIndex := 100 + i;      { a button that stays down }
        TSpeedButton(C).AllowAllUp := True;
      end;
      TSpeedButton(C).OnClick := @PropSpeedClick;
    end
    else if C is TEdit then
      begin TEdit(C).OnEditingDone := @PropEditDone; TEdit(C).OnKeyDown := @PropEditKeyDown; TEdit(C).OnChange := @PropEditChange; end;
  end;
end;

{ ===========================================================================
  TfrmMain.PropFramesChanged  (procedure)
  Parameters:  none
  Notes:
    The registered frames changed (the self-test script registers some): make the tool's panel
    and the selection's editors again.
  =========================================================================== }
procedure TfrmMain.PropFramesChanged;
begin
  FreeToolPanel;
  UpdateToolPanel;
  RebuildProps;
end;

{ ===========================================================================
  TfrmMain.ControlShown  (function)
  Parameters:
    AControl: TControl
  Returns:
    String
  Notes:
    For the self-test script.
  =========================================================================== }
function TfrmMain.ControlShown(AControl: TControl): String;
begin
  if AControl is TCustomFloatSpinEdit then
  begin
    if TCustomFloatSpinEdit(AControl).ValueEmpty then
      Result := ''
    else
      Result := FloatText(TCustomFloatSpinEdit(AControl).Value);
  end
  else if AControl is TColorButton then
    Result := HexOfColor(TColorButton(AControl).ButtonColor)
  else if AControl is TComboBox then
    Result := 'item=' + IntToStr(TComboBox(AControl).ItemIndex) + ' text=' + TComboBox(AControl).Text
  else if AControl is TCheckBox then
    Result := IntToStr(Ord(TCheckBox(AControl).Checked))
  else if AControl is TRadioButton then
    Result := IntToStr(Ord(TRadioButton(AControl).Checked))
  else if IsFillButton(AControl) or IsBusButton(AControl) then
    Result := 'glyph=' + IntToStr(TSpeedButton(AControl).Glyph.Width) + 'x' + IntToStr(TSpeedButton(AControl).Glyph.Height) + ' ' + AControl.Hint
  else if AControl is TSpeedButton then
    Result := 'down=' + IntToStr(Ord(TSpeedButton(AControl).Down)) + ' image=' + IntToStr(TSpeedButton(AControl).ImageIndex)
  else if AControl is TCustomEdit then
    Result := TCustomEdit(AControl).Text
  else
    Result := '';
end;

{ ===========================================================================
  TfrmMain.FrameAct  (function)
  Parameters:
    ATool: Boolean - flag
    const AName: String - the name
    const AAction: String - text
    const AValue: String - the value
  Returns:
    Boolean
  Notes:
    For the self-test script: does to a control of a frame what a person does with the mouse and
    keyboard, so the events the program attached run.
  =========================================================================== }
function TfrmMain.FrameAct(ATool: Boolean; const AName, AAction, AValue: String): Boolean;
var
  Fr: TFrame;
  C: TComponent;
  Kc: Word;
begin
  Result := False;
  if ATool then
    Fr := FToolFrame
  else
    Fr := FPropFrame;
  if Fr = nil then
    Exit;
  C := Fr.FindComponent(AName);
  if not (C is TControl) then
    Exit;
  if (AAction = 'click') and (C is TRadioButton) then
  begin
    TRadioButton(C).Checked := True;      { (a click ticks it, and clears the others of its group, then the event) }
    TControlCracker(C).Click;
    Result := True;
  end
  else if (AAction = 'click') and (C is TCheckBox) then
  begin
    TCheckBox(C).Checked := not TCheckBox(C).Checked;      { (a mouse click changes the state, then the event) }
    TControlCracker(C).Click;
    Result := True;
  end
  else if (AAction = 'click') and (C is TSpeedButton) then
  begin
    if (FBusDrop <> nil) and IsBusButton(C) then
      FBusDrop.ForgetClose;
    if (FFillDrop <> nil) and IsFillButton(C) then
      FFillDrop.ForgetClose;      { (a person's second click comes later than the script's) }
    if TSpeedButton(C).GroupIndex <> 0 then
      TSpeedButton(C).Down := not TSpeedButton(C).Down;      { (a mouse click presses it before the event) }
    TControlCracker(C).Click;
    Result := True;
  end
  else if (AAction = 'pick') and IsFillButton(C) then
  begin
    { a style (and color) chosen on the Fill menu: 'pick 4' or 'pick 4 #FF0000' }
    FFillTag := C.Tag;
    if Pos(' ', AValue) > 0 then
      FillPicked(nil, StrToIntDef(Copy(AValue, 1, Pos(' ', AValue) - 1), 0), ColorOfHex(Trim(Copy(AValue, Pos(' ', AValue) + 1, MaxInt))))
    else
      FillPicked(nil, StrToIntDef(AValue, 0), ColorOfHex(FillColorOf(C.Tag)));
    Result := True;
  end
  else if (AAction = 'choose') and (C is TComboBox) then
  begin
    TComboBox(C).ItemIndex := StrToIntDef(AValue, -1);
    if Assigned(TComboBox(C).OnSelect) then
      TComboBox(C).OnSelect(C);
    Result := True;
  end
  else if (AAction = 'enter') and (C is TComboBox) then
  begin
    { the text typed in the box and Enter pressed, with the focus still in the box (no Exit) }
    TComboBox(C).Text := AValue;
    if Assigned(TComboBox(C).OnKeyDown) then
    begin
      Kc := 13;
      TComboBox(C).OnKeyDown(C, Kc, []);
    end;
    Result := True;
  end
  else if (AAction = 'text') and (C is TComboBox) then
  begin
    TComboBox(C).Text := AValue;
    if Assigned(TComboBox(C).OnExit) then
      TComboBox(C).OnExit(C);
    Result := True;
  end
  else if (AAction = 'type') and (C is TEdit) then
  begin
    TEdit(C).Text := AValue;       // (the box's OnChange runs, as with each keystroke)
    Result := True;
  end
  else if (AAction = 'text') and (C is TEdit) then
  begin
    TEdit(C).Text := AValue;
    if Assigned(TEdit(C).OnEditingDone) then
      TEdit(C).OnEditingDone(C);
    Result := True;
  end
  else if (AAction = 'text') and (C is TSpinEdit) then
  begin
    TSpinEdit(C).Value := StrToIntDef(AValue, TSpinEdit(C).Value);       // a number typed and committed
    if Assigned(TSpinEdit(C).OnEditingDone) then
      TSpinEdit(C).OnEditingDone(C);
    Result := True;
  end
  else if (AAction = 'color') and (C is TColorButton) then
  begin
    TColorButton(C).ButtonColor := ColorOfHex(AValue);
    if Assigned(TColorButton(C).OnColorChanged) then
      TColorButton(C).OnColorChanged(C);
    Result := True;
  end;
end;

{ ===========================================================================
  IsBound  (function)
  Parameters:
    const ABind: TFrameBindings
    AControl: TControl
  Returns:
    Boolean
  Notes:
    For FrameInfo: a control that was linked and is disabled by the frame itself is not one that
    BindPropFrame disabled.
  =========================================================================== }
function IsBound(const ABind: TFrameBindings; AControl: TControl): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(ABind) do
    if ABind[i].Control = AControl then
      Exit(True);
end;

{ ===========================================================================
  TfrmMain.FrameInfo  (function)
  Parameters:
    ATool: Boolean - flag
  Returns:
    TStringArray
  Notes:
    For the self-test script.
  =========================================================================== }
function TfrmMain.FrameInfo(ATool: Boolean): TStringArray;
var
  Fr: TFrame;
  Problems: TStringList;
  Bind: TFrameBindings;
  i: Integer;
  C: TControl;
begin
  SetLength(Result, 0);
  if ATool then begin Fr := FToolFrame; Problems := FToolProblems; Bind := FToolBind; end else begin Fr := FPropFrame; Problems := FPropProblems; Bind := FPropBind; end;
  if Fr = nil then
  begin
    SetLength(Result, 1);
    Result[0] := 'none';
    Exit;
  end;
  SetLength(Result, 1);
  Result[0] := Fr.ClassName + ' width=' + IntToStr(Fr.Parent.ClientWidth) + ' align=' + IntToStr(Ord(Fr.Align)) + ' problems=' + IntToStr(Problems.Count)
    + ' captionvisible=' + IntToStr(Ord(FrameOwnsCaption(Fr)));
  { every editor that is bound, in the order of the bindings }
  for i := 0 to High(Bind) do
  begin
    C := Bind[i].Control;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := C.Name + ' ' + C.ClassName + ' ' + Bind[i].Def.Name + ' mode=' + IntToStr(Ord(Bind[i].Mode)) + ' visible=' + IntToStr(Ord(C.Visible and C.Parent.Visible))
      + ' enabled=' + IntToStr(Ord(C.Enabled)) + ' tag=' + IntToStr(C.Tag) + ' shown=[' + ControlShown(C) + ']';
  end;
  for i := 0 to Fr.ComponentCount - 1 do      { an editor named after a property the tool or selection has not got: hidden }
    if (Fr.Components[i] is TControl) and not TControl(Fr.Components[i]).Visible and (PropKeyOfControlName(TControl(Fr.Components[i]).Name) <> '') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := TControl(Fr.Components[i]).Name + ' ' + Fr.Components[i].ClassName + ' ' + PropKeyOfControlName(TControl(Fr.Components[i]).Name) + ' hidden';
    end;
  for i := 0 to Fr.ComponentCount - 1 do      { an editor named after a property that could not be linked and was disabled }
    if (Fr.Components[i] is TControl) and not TControl(Fr.Components[i]).Enabled and (PropKeyOfControlName(TControl(Fr.Components[i]).Name) <> '')
      and not IsBound(Bind, TControl(Fr.Components[i])) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := TControl(Fr.Components[i]).Name + ' ' + Fr.Components[i].ClassName + ' ' + PropKeyOfControlName(TControl(Fr.Components[i]).Name) + ' disabled';
    end;
  for i := 0 to Problems.Count - 1 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := 'PROBLEM ' + Problems[i];
  end;
end;

{ ===========================================================================
  TfrmMain.BuildEditors  (function)
  Parameters:
    APanel: TPanel
    const Defs: TPropDefArray
    ATagBase: Integer - whole number
    var Items: TPropEditorArray - in/out: changed by the call
  Returns:
    Integer
  Notes:
    Makes a caption and an editor (text box, number box, drop-down, check box or color button)
    for each property and places them: PropRowsPerColumn (two) to a column, the first row at 5,
    5 and the second at 5, 56 (36 pixel rows, a shorter control centred on the row), PropGap
    pixels between columns. The values are filled in by the caller.
  =========================================================================== }
function TfrmMain.BuildEditors(APanel: TPanel; const Defs: TPropDefArray; ATagBase: Integer; var Items: TPropEditorArray): Integer;
var
  i, Row, Col, X, LabW, CtlW, CtlH, RightEnd: Integer;
  Lab: TLabel;
  Ed: TEdit;
  Cb: TComboBox;
  Ck: TCheckBox;
  Bt: TColorButton;
  Si: TSpinEdit;
  Fl: TFloatSpinEdit;
  Sl: TStringList;
  W: array of Integer;      // the widest of each column (caption, gap and editor)
  Ctl: array of TControl;
  Cap: array of TLabel;
begin
  SetLength(Items, Length(Defs));
  SetLength(Ctl, Length(Defs));
  SetLength(Cap, Length(Defs));
  SetLength(W, (Length(Defs) + PropRowsPerColumn - 1) div PropRowsPerColumn);
  for i := 0 to High(W) do W[i] := 0;
  APanel.Canvas.Font.Assign(APanel.Font);
  { make the controls, with their sizes }
  for i := 0 to High(Defs) do
  begin
    Items[i].Def := Defs[i];
    Lab := TLabel.Create(APanel);
    Lab.Parent := APanel;
    Lab.AutoSize := False;
    Lab.Caption := Defs[i].Caption + ':';
    LabW := APanel.Canvas.TextWidth(Lab.Caption) + PropCaptionPad;
    Lab.SetBounds(0, 0, LabW, APanel.Canvas.TextHeight('Wg') + PropCaptionHeightPad);
    Cap[i] := Lab;
    case Defs[i].Kind of
      pkChoice:
        begin
          Cb := TComboBox.Create(APanel);
          Cb.Parent := APanel;
          Cb.Style := csDropDownList;
          if Defs[i].Choices = DashChoices then
          begin
            { any list of line styles (the choices are Solid, Dash, Dot, Dash-dot, Dash-dot-dot) shows them as pictures (ilListBoxImages: dash, dot, dash-dot, dash-dot-dot; Solid is drawn) }
            Cb.Style := csOwnerDrawFixed;
            Cb.ItemHeight := ilListBoxImages.Height;
            Cb.OnDrawItem := @LineStyleDrawItem;
          end;
          Sl := TStringList.Create;
          try
            Sl.Delimiter := '|'; Sl.StrictDelimiter := True; Sl.DelimitedText := Defs[i].Choices;
            Cb.Items.Assign(Sl);
          finally
            Sl.Free;
          end;
          Cb.Tag := ATagBase + i;
          Cb.OnChange := @PropChoiceChange;
          if Defs[i].Choices = DashChoices then
            Cb.SetBounds(0, 0, ilListBoxImages.Width + PropLineStyleExtra, PropEditHeight)
          else
            Cb.SetBounds(0, 0, PropComboWidth, PropEditHeight);
          Items[i].Control := Cb;
        end;
      pkBool:
        begin
          Ck := TCheckBox.Create(APanel);
          Ck.Parent := APanel;
          Ck.AllowGrayed := False;
          Ck.Tag := ATagBase + i;
          Ck.OnClick := @PropBoolClick;
          Ck.SetBounds(0, 0, PropCheckWidth, PropCheckHeight);
          Items[i].Control := Ck;
        end;
      pkColor:
        begin
          Bt := TColorButton.Create(APanel);      { the standard color button: it shows the color and asks for another when pressed }
          Bt.Parent := APanel;
          Bt.BorderWidth := PropColorBorder;
          Bt.ButtonColorSize := PropColorSwatch;
          Bt.Tag := ATagBase + i;
          Bt.OnColorChanged := @PropColorChanged;
          Bt.OnClick := @ColorButtonClick;
          Bt.SetBounds(0, 0, PropColorWidth, PropEditHeight);
          Items[i].Control := Bt;
        end;
      pkInt:
        begin
          Si := TSpinEdit.Create(APanel);       { a whole number: a number box with arrows }
          Si.Parent := APanel;
          Si.MinValue := PropIntMin;
          Si.MaxValue := PropIntMax;
          Si.Increment := PropIntStep;
          Si.Tag := ATagBase + i;
          Si.OnChange := @PropNumberChange;
          Si.OnEditingDone := @PropNumberDone;
          Si.SetBounds(0, 0, PropNumWidth, PropEditHeight);
          Items[i].Control := Si;
        end;
      pkFloat:
        begin
          Fl := TFloatSpinEdit.Create(APanel);  { a fractional number: the same with decimals }
          Fl.Parent := APanel;
          Fl.DecimalPlaces := PropFloatDecimals;
          Fl.MinValue := PropFloatMin;
          Fl.MaxValue := PropFloatMax;
          Fl.Increment := PropFloatStep;
          Fl.Tag := ATagBase + i;
          Fl.OnChange := @PropNumberChange;
          Fl.OnEditingDone := @PropNumberDone;
          Fl.SetBounds(0, 0, PropNumWidth, PropEditHeight);
          Items[i].Control := Fl;
        end;
    else
      begin
        Ed := TEdit.Create(APanel);
        Ed.Parent := APanel;
        Ed.Tag := ATagBase + i;
        Ed.OnEditingDone := @PropEditDone;
        Ed.OnKeyDown := @PropEditKeyDown;
        Ed.OnChange := @PropEditChange;
        Ed.SetBounds(0, 0, PropTextWidth, PropEditHeight);
        Items[i].Control := Ed;
      end;
    end;
    Ctl[i] := Items[i].Control;
    Col := i div PropRowsPerColumn;
    if Cap[i].Width + PropPairGap + Ctl[i].Width > W[Col] then
      W[Col] := Cap[i].Width + PropPairGap + Ctl[i].Width;
  end;
  { place them: two rows (the first starts at 5, 5 and the second at 5, 56, in 36 pixel high rows); a control
    shorter than that is centred on the row's middle; PropGap pixels between the columns }
  X := PropLeft;
  RightEnd := X;
  for Col := 0 to High(W) do
  begin
    for Row := 0 to PropRowsPerColumn - 1 do
    begin
      i := Col * PropRowsPerColumn + Row;
      if i > High(Defs) then
        Break;
      CtlH := Ctl[i].Height;
      Cap[i].SetBounds(X, PropRowTop(Row) + (PropRowHeight - Cap[i].Height) div 2, Cap[i].Width, Cap[i].Height);
      CtlW := Ctl[i].Width;
      Ctl[i].SetBounds(X + Cap[i].Width + PropPairGap, PropRowTop(Row) + (PropRowHeight - CtlH) div 2, CtlW, CtlH);
    end;
    Inc(X, W[Col] + PropGap);
  end;
  if Length(W) > 0 then
    RightEnd := X - PropGap;
  if Length(Defs) = 0 then
    Result := 0
  else
    Result := RightEnd + PropLeft;
end;

{ ===========================================================================
  TfrmMain.RebuildProps  (procedure)
  Parameters:  none
  Notes:
    Rebuilds the Properties tab for the current selection: one editor per property the selected
    objects share (text box, drop-down, check box or color swatch), two per column, then fills
    in their values.
  =========================================================================== }
procedure TfrmMain.RebuildProps;
var
  Defs: TPropDefArray;
  Need: Integer;
begin
  FUpdatingProps := True;
  try
    ClearPropEditors;
    if FView.SelectedCount = 0 then
    begin
      FPropLabel.Caption := 'Nothing selected';
      FPropLabel.Visible := True;
      SizePropsPanel(0);
      pnlPropsSep.Visible := False;       { nothing to show: the separator and the panel are off the View ribbon }
      plPropsProperties.Visible := False;
      Exit;
    end;
    Defs := CommonProps(FView.SelectedList);
    pnlPropsSep.Left := 5000;             { alLeft controls line up by Left: the separator first (after Position), then the panel }
    plPropsProperties.Left := 5002;
    pnlPropsSep.Visible := True;          { the properties are shown: a 2 pixel separator and then the panel, at the right of the View ribbon }
    plPropsProperties.Visible := True;
    FPropLabel.Caption := DescribeSelection;
    Need := ShowFrame(plPropsProperties, nil, SelectionFrameKey, Defs, 0, FProps, FPropFrame, FPropBind, FPropProblems);
    FPropLabel.Visible := not FrameLabelsItself(FPropFrame);      { a frame labels itself (lbCaption, or a caption on each panel), so the form's label is not added }
    if FrameOwnsCaption(FPropFrame) then
      TfmPropertyBase(FPropFrame).lbCaption.Caption := FPropLabel.Caption;
    if Need >= 0 then
      SizePropsPanel(Need + (plPropsProperties.Width - plPropsProperties.ClientWidth))      { the frame as it was designed, and the panel's border }
    else
      SizePropsPanel(BuildEditors(plPropsProperties, Defs, 0, FProps));
  finally
    FUpdatingProps := False;
  end;
  ShowPropValues;
end;

{ ===========================================================================
  TfrmMain.SizePropsPanel  (procedure)
  Parameters:
    ANeeded: Integer - whole number
  Notes:
    Gives plPropsProperties (the panel on the Properties ribbon that holds the editors) the
    width of the editors, or at least what the label at its foot (lbPropsProperties, which says
    what is selected) needs; the label is as wide as the panel.
  =========================================================================== }
procedure TfrmMain.SizePropsPanel(ANeeded: Integer);
var
  W: Integer;
begin
  lbPropsProperties.Canvas.Font.Assign(lbPropsProperties.Font);
  W := lbPropsProperties.Canvas.TextWidth(lbPropsProperties.Caption) + 2 * PropLeft + 4;
  if ANeeded > W then
    W := ANeeded;
  plPropsProperties.Width := W;
end;

{ ===========================================================================
  TfrmMain.FreeToolPanel  (procedure)
  Parameters:  none
  Notes:
    Removes the Properties panel (and its separator) of a draw tool from the Draw ribbon.
  =========================================================================== }
procedure TfrmMain.FreeToolPanel;
begin
  if FPropTimer <> nil then
    FPropTimer.Enabled := False;
  FSpinPending := nil;
  SetLength(FToolEditors, 0);
  SetLength(FToolBind, 0);
  FToolFrame := nil;           // (it goes with the panel)
  FreeAndNil(FToolPanel);      // (its label and editors go with it)
  FreeAndNil(FToolSep);
  FToolLabel := nil;
end;

{ ===========================================================================
  TfrmMain.UpdateToolPanel  (procedure)
  Parameters:  none
  Notes:
    While a draw tool is in use, the Draw ribbon ends with a separator and a panel captioned
    Properties that holds editors for what the tool draws (line colour, width and style; fill;
    font; label type ...), placed like the rest of the ribbon. Choosing Select, or a tool with
    nothing to choose, removes them. The values chosen are kept by the view and given to every
    new object.
  =========================================================================== }
procedure TfrmMain.UpdateToolPanel;
var
  Defs: TPropDefArray;
  Need, W: Integer;
begin
  if (FView = nil) or (FView.Sheet = nil) or (FView.Tool = vtSelect) then
  begin
    FreeToolPanel;
    Exit;
  end;
  Defs := FView.ToolPropDefs(FView.Tool);
  if Length(Defs) = 0 then
  begin
    FreeToolPanel;
    Exit;
  end;
  if (FToolPanel <> nil) and (FToolOf = FView.Tool) and ((FToolFrame <> nil) or (Length(FToolEditors) = Length(Defs))) then
  begin
    ShowToolPropValues;      // the same tool again
    Exit;
  end;
  FreeToolPanel;
  FToolOf := FView.Tool;
  FToolSep := TPanel.Create(Self);
  FToolSep.Caption := '';
  FToolSep.Width := 2;
  FToolSep.Align := alLeft;
  FToolSep.Left := 100000;      // (after everything else on the sheet)
  FToolSep.Parent := FTabDraw;
  FToolPanel := TPanel.Create(Self);
  FToolPanel.Caption := '';
  FToolPanel.BevelOuter := bvNone;
  FToolPanel.Align := alLeft;
  FToolPanel.Left := 100001;
  FToolPanel.Parent := FTabDraw;
  FToolLabel := TLabel.Create(FToolPanel);
  FToolLabel.Parent := FToolPanel;
  FToolLabel.Align := alBottom;
  FToolLabel.Alignment := taCenter;
  FToolLabel.Caption := 'Properties';
  FUpdatingProps := True;
  try
    Need := ShowFrame(FToolPanel, FToolPanel, ToolFrameKey(FView.Tool), Defs, TOOLPROP_BASE, FToolEditors, FToolFrame, FToolBind, FToolProblems);
    FToolLabel.Visible := not FrameLabelsItself(FToolFrame);
    if Need < 0 then
      Need := BuildEditors(FToolPanel, Defs, TOOLPROP_BASE, FToolEditors);
  finally
    FUpdatingProps := False;
  end;
  FToolPanel.Canvas.Font.Assign(FToolPanel.Font);
  W := FToolPanel.Canvas.TextWidth('Properties') + 2 * PropLeft;
  if Need > W then
    W := Need;
  FToolPanel.Width := Scale96ToForm(W);
  ShowToolPropValues;
  if FView.Tool in [vtText, vtLabel] then
    FocusToolText;
end;

{ ===========================================================================
  TfrmMain.LineStyleItemStats  (function)
  Parameters:
    AIndex: Integer - whole number
  Returns:
    String
  Notes:
    For the self-test script.
  =========================================================================== }
function TfrmMain.LineStyleItemStats(AIndex: Integer): String;
var
  B: TBitmap;
  x, y, N, First, Last: Integer;
  C: TColor;
begin
  B := TBitmap.Create;
  try
    B.SetSize(ilListBoxImages.Width + 40, ilListBoxImages.Height);
    PaintLineStyleItem(B.Canvas, Rect(0, 0, B.Width, B.Height), AIndex, False);
    N := 0; First := -1; Last := -1;
    for x := 0 to B.Width - 1 do
      for y := 0 to B.Height - 1 do
      begin
        C := ColorToRGB(B.Canvas.Pixels[x, y]);
        if (C and $FF) + ((C shr 8) and $FF) + ((C shr 16) and $FF) < 3 * 100 then
        begin
          Inc(N);
          if First < 0 then
            First := x;
          Last := x;
        end;
      end;
    Result := IntToStr(N) + ' ' + IntToStr(First) + ' ' + IntToStr(Last);
  finally
    B.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.LineStyleComboInfo  (function)
  Parameters:  none
  Returns:
    String
  Notes:
    For the self-test script.
  =========================================================================== }
function TfrmMain.LineStyleComboInfo: String;
var
  i: Integer;
begin
  Result := 'none';
  for i := 0 to High(FToolEditors) do
    if (FToolEditors[i].Def.Choices = DashChoices) and (FToolEditors[i].Control is TComboBox) then
      with FToolEditors[i].Control as TComboBox do
        Result := 'style=' + IntToStr(Ord(Style)) + ' itemheight=' + IntToStr(ItemHeight) + ' ownerdraw=' + IntToStr(Ord(Assigned(OnDrawItem))) + ' width=' + IntToStr(Width) + ' images=' + IntToStr(ilListBoxImages.Count) + ' imgw=' + IntToStr(ilListBoxImages.Width);
end;

{ ===========================================================================
  TfrmMain.ToolPanelInfo  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    For the self-test script: prints one line about the panel and the separator before it.
  =========================================================================== }
function TfrmMain.ToolPanelInfo: Boolean;
var
  k: Integer;
  Caps: String;
begin
  Result := FToolPanel <> nil;
  Caps := '';
  if Result then
    for k := 0 to FToolPanel.ControlCount - 1 do
      if (FToolPanel.Controls[k] is TLabel) and (FToolPanel.Controls[k] <> FToolLabel) then
      begin
        if Caps <> '' then
          Caps := Caps + '|';
        Caps := Caps + TLabel(FToolPanel.Controls[k]).Caption;
      end;
  if Result then
    WriteLn('TOOLPANEL tool=', Ord(FToolOf), ' sepwidth=', FToolSep.Width, ' sepalign=', Ord(FToolSep.Align), ' sepcaption=[', FToolSep.Caption, '] sepleft=', FToolSep.Left,
      ' panelalign=', Ord(FToolPanel.Align), ' bevel=', Ord(FToolPanel.BevelOuter), ' caption=[', FToolPanel.Caption, '] left=', FToolPanel.Left, ' width=', FToolPanel.Width,
      ' parent=', FToolPanel.Parent.Name, ' label=[', FToolLabel.Caption, '] labelalign=', Ord(FToolLabel.Align), ' labelalignment=', Ord(FToolLabel.Alignment),
      ' ladderright=', plDrawLadder.Left + plDrawLadder.Width, ' editors=', Length(FToolEditors), ' captions=[', Caps, ']')
  else
    WriteLn('TOOLPANEL none');
end;

{ ===========================================================================
  TfrmMain.ToolEditorNames  (function)
  Parameters:  none
  Returns:
    TStringArray
  Notes:
    For the self-test script.
  =========================================================================== }
function TfrmMain.ToolEditorNames: TStringArray;
var
  i: Integer;
begin
  SetLength(Result, Length(FToolEditors));
  for i := 0 to High(FToolEditors) do
    with FToolEditors[i].Control do
      Result[i] := FToolEditors[i].Def.Name + ' ' + ClassName + ' ' + IntToStr(Left) + ' ' + IntToStr(Top) + ' ' + IntToStr(Width) + ' ' + IntToStr(Height);
end;

{ ===========================================================================
  TfrmMain.SetToolPropertyText  (function)
  Parameters:
    const AName: String - the name
    const AValue: String - the value
  Returns:
    Boolean
  Notes:
    For the self-test script: the same as choosing the value in the tool's Properties panel.
  =========================================================================== }
function TfrmMain.SetToolPropertyText(const AName, AValue: String): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(FToolEditors) do
    if FToolEditors[i].Def.Name = AName then
    begin
      CommitToolProp(i, AValue);
      Result := True;
    end;
end;

{ ===========================================================================
  TfrmMain.ShowToolPropValues  (procedure)
  Parameters:  none
  Notes:
    Puts the values the tool in use will give new objects into its editors on the Draw ribbon.
  =========================================================================== }
procedure TfrmMain.ShowToolPropValues;
var
  i: Integer;
begin
  FUpdatingProps := True;
  try
    for i := 0 to High(FToolEditors) do
      ShowEditorValue(FToolEditors[i], FView.ToolPropValue(FToolOf, FToolEditors[i].Def.Name), False);
  finally
    FUpdatingProps := False;
  end;
end;

{ ===========================================================================
  TfrmMain.CommitToolProp  (procedure)
  Parameters:
    Index: Integer - zero-based index
    const Value: String - the value
  Notes:
    A value was chosen in the tool's Properties panel: new objects of that tool get it from now
    on.
  =========================================================================== }
procedure TfrmMain.CommitToolProp(Index: Integer; const Value: String);
begin
  if FUpdatingProps or (Index < 0) or (Index > High(FToolEditors)) then
    Exit;
  FView.SetToolDefault(FToolOf, FToolEditors[Index].Def.Name, Value);
  ShowToolPropValues;
end;

{ ===========================================================================
  TfrmMain.CommitAny  (procedure)
  Parameters:
    Index: Integer - zero-based index
    const Value: String - the value
  Notes:
    Sends a value from an editor of the selection (Tag below TOOLPROP_BASE) or of the tool in
    use to where it belongs.
  =========================================================================== }
procedure TfrmMain.CommitAny(Index: Integer; const Value: String);
begin
  if Index >= TOOLPROP_BASE then
    CommitToolProp(Index - TOOLPROP_BASE, Value)
  else
    CommitProp(Index, Value);
end;

{ ===========================================================================
  TfrmMain.ShowPropValues  (procedure)
  Parameters:  none
  Notes:
    Put the current values into the editors (a "mixed" value is shown empty)
  =========================================================================== }
procedure TfrmMain.ShowPropValues;
var
  i: Integer;
  V: String;
  Mixed: Boolean;
begin
  FUpdatingProps := True;
  try
    for i := 0 to High(FProps) do
    begin
      V := CommonValue(FView.SelectedList, FProps[i].Def.Name, Mixed);
      FProps[i].Mixed := Mixed;
      ShowEditorValue(FProps[i], V, Mixed);
    end;
  finally
    FUpdatingProps := False;
  end;
end;

{ ===========================================================================
  TfrmMain.ShowEditorValue  (procedure)
  Parameters:
    var AEditor: TPropEditor - in/out: changed by the call
    const AValue: String - the value
    AMixed: Boolean - flag
  Notes:
    Puts a value into an editor of the selection or of the tool (the caller has FUpdatingProps
    set). What is shown depends on the control: a choice in a drop-down is selected by its
    position, in a check box it is ticked when the choice is not the first, on a button the
    picture of the direction is chosen; a yes/no in a check box is ticked, on a toggle button
    the button is pressed; a number in a number box (or as text in a drop-down); a color on a
    color button; text in a box or a drop-down.
  =========================================================================== }
procedure TfrmMain.ShowEditorValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
var
  C: TControl;
  K: Integer;
begin
  C := AEditor.Control;
  AEditor.ShownText := '';
  case AEditor.Def.Kind of
    pkChoice:
      begin
        K := -1;
        if not AMixed then
          K := ChoiceIndex(AEditor.Def.Choices, AValue);
        if C is TComboBox then
          TComboBox(C).ItemIndex := K
        else if C is TRadioButton then
          TRadioButton(C).Checked := (K >= 0) and (K = RadioChoice(TRadioButton(C), AEditor.Def.Choices))
        else if C is TCheckBox then
          TCheckBox(C).Checked := K > 0
        else if (C is TSpeedButton) and (AEditor.Mode = bmDrop) then
          ShowBusGlyph(TSpeedButton(C), IfThen(K = 1, 3, IfThen(K = 0, 1, 0)), 0)
        else if (C is TSpeedButton) and (AEditor.Mode = bmFill) then
          ShowFillGlyph(TSpeedButton(C), K, ColorOfHex(FillColorOf(C.Tag)))
        else if C is TSpeedButton then
        begin
          if AEditor.Def.Choices = DirChoices then
            K := ChoiceIndex(PropDirRotation, AValue)
          else
            K := ChoiceIndex(AEditor.Def.Choices, AValue);
          if K >= 0 then
            TSpeedButton(C).ImageIndex := PropDirGlyph + K;      { (the pictures of the directions, in the frame's own image list) }
        end;
      end;
    pkInt, pkFloat:
      if C is TCustomComboBox then
      begin
        if AMixed then
          AEditor.ShownText := ''
        else
          AEditor.ShownText := IntToStr(Round(ParseFloat(AValue, 0)));
        TCustomComboBox(C).Text := AEditor.ShownText;
      end
      else
        ShowNumberValue(AEditor, AValue, AMixed);
    pkBool:
      begin
        if C is TCheckBox then
        begin
          if AMixed then
            TCheckBox(C).State := cbGrayed
          else
            TCheckBox(C).Checked := AValue = '1';
        end
        else if C is TSpeedButton then
          TSpeedButton(C).Down := (not AMixed) and (AValue = '1');
      end;
    pkColor:
      begin
        if AMixed then
          (C as TColorButton).ButtonColor := clBtnFace
        else
          (C as TColorButton).ButtonColor := ColorOfHex(AValue);
        (C as TColorButton).Hint := AValue;
        (C as TColorButton).ShowHint := True;
      end;
  else
    begin
      if AMixed then
        AEditor.ShownText := ''
      else
        AEditor.ShownText := StringReplace(AValue, #10, '\n', [rfReplaceAll]);
      if C is TCustomComboBox then
      begin
        TCustomComboBox(C).Text := AEditor.ShownText;
        K := TCustomComboBox(C).Items.IndexOf(AEditor.ShownText);
        if K >= 0 then
          TCustomComboBox(C).ItemIndex := K;
      end
      else if C is TCustomEdit then
      begin
        TCustomEdit(C).Text := AEditor.ShownText;
        TCustomEdit(C).TextHint := '(mixed)';
      end;
    end;
  end;
end;

{ ===========================================================================
  TfrmMain.CommitProp  (procedure)
  Parameters:
    Index: Integer - which editor
    const Value: String - the new value
  Notes:
    Applies a value typed or chosen in a property editor to all selected objects as one undo
    step, then refreshes the editors and the status line.
  =========================================================================== }
procedure TfrmMain.CommitProp(Index: Integer; const Value: String);
begin
  if FUpdatingProps then
    Exit;
  if FView.ApplyProperty(FProps[Index].Def.Name, Value) > 0 then
  begin
    FModified := True;
    UpdateFormTitle;
  end;
  ShowPropValues;
  sbMainBar.Panels[1].Text := DescribeSelection;
end;

{ ===========================================================================
  TfrmMain.PropEditChange  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Each change of the text box of the Text or Label tool's panel (a keystroke) becomes the text
    of the tool at once, so the floating text on the sheet follows what is typed. Nothing is
    done for the boxes of a selection, which apply when editing is done.
  =========================================================================== }
procedure TfrmMain.PropEditChange(Sender: TObject);
var
  I: Integer;
begin
  if FUpdatingProps or (FView = nil) then
    Exit;
  I := (Sender as TControl).Tag;
  if (I < TOOLPROP_BASE) or (I - TOOLPROP_BASE > High(FToolEditors)) then
    Exit;
  if (FToolEditors[I - TOOLPROP_BASE].Def.Name <> 'text') or not (FView.Tool in [vtText, vtLabel, vtNote, vtPower]) then
    Exit;
  FView.SetToolDefault(FToolOf, 'text', (Sender as TEdit).Text);
  FView.Invalidate;
end;

{ ===========================================================================
  TfrmMain.FocusToolTextAsync  (procedure)
  Parameters:
    Data: PtrInt
  Notes:
    FocusToolText, called once the events that follow a placement have been handled (they set
    the boxes' text again, which would drop the selection).
  =========================================================================== }
procedure TfrmMain.FocusToolTextAsync(Data: PtrInt);
begin
  if (FView <> nil) and (FView.Tool in [vtText, vtLabel]) then
    FocusToolText;
end;

{ ===========================================================================
  TfrmMain.FocusToolText  (procedure)
  Parameters:  none
  Notes:
    Puts the focus in the text box of the tool's panel with all its text selected, so what is
    typed replaces the text of the next text or label. Does nothing when there is no such box or
    it cannot take the focus.
  =========================================================================== }
procedure TfrmMain.FocusToolText;
var
  i: Integer;
begin
  for i := 0 to High(FToolEditors) do
    if (FToolEditors[i].Def.Name = 'text') and (FToolEditors[i].Control is TEdit) and FToolEditors[i].Control.Visible then
    begin
      try
        (FToolEditors[i].Control as TEdit).SetFocus;
        (FToolEditors[i].Control as TEdit).SelectAll;
      except
        // (not focusable: the tab is not showing, or the window is not shown yet)
      end;
      Exit;
    end;
end;

{ ===========================================================================
  TfrmMain.PropEditDone  (procedure)
  Parameters:
    Sender: TObject - the edit box
  Notes:
    Event handler: a text editor lost focus or Enter was pressed, so apply its text (an
    untouched "mixed" field is left alone).
  =========================================================================== }
procedure TfrmMain.PropEditDone(Sender: TObject);
var
  I: Integer;
  V: String;
begin
  if FUpdatingProps then
    Exit;
  I := (Sender as TControl).Tag;
  V := StringReplace((Sender as TEdit).Text, '\n', #10, [rfReplaceAll]);
  if I >= TOOLPROP_BASE then begin CommitToolProp(I - TOOLPROP_BASE, V); Exit; end;
  if (I < 0) or (I > High(FProps)) then
    Exit;
  { a box that still shows what it was given applies nothing (the box takes the focus when a text is selected, and gives it up again at the next click) }
  if (Sender as TEdit).Text = FProps[I].ShownText then
    Exit;
  { an untouched "mixed" field stays as it is }
  if FProps[I].Mixed and (V = '') then
    Exit;
  CommitProp(I, V);
end;

{ ===========================================================================
  TfrmMain.PaintLineStyleItem  (procedure)
  Parameters:
    ACanvas: TCanvas - the canvas to draw on
    const ARect: TRect
    AIndex: Integer - whole number
    ASelected: Boolean - flag
  Notes:
    Draws a line style as a picture: item N is image N of ilListBoxImages (0 solid, 1 dashed, 2
    dot, 3 dash dot, 4 dash dot dot).
  =========================================================================== }
procedure TfrmMain.PaintLineStyleItem(ACanvas: TCanvas; const ARect: TRect; AIndex: Integer; ASelected: Boolean);
var
  X, Y: Integer;
begin
  if ASelected then
    ACanvas.Brush.Color := clHighlight
  else
    ACanvas.Brush.Color := clWindow;
  ACanvas.FillRect(ARect);
  X := ARect.Left + ((ARect.Right - ARect.Left) - ilListBoxImages.Width) div 2;
  Y := ARect.Top + ((ARect.Bottom - ARect.Top) - ilListBoxImages.Height) div 2;
  if (AIndex >= 0) and (AIndex < ilListBoxImages.Count) then
    ilListBoxImages.Draw(ACanvas, X, Y, AIndex);
end;

{ ===========================================================================
  TfrmMain.LineStyleDrawItem  (procedure)
  Parameters:
    Control: TWinControl
    Index: Integer - zero-based index
    ARect: TRect
    State: TOwnerDrawState
  Notes:
    OnDrawItem of the Line style drop-downs: shows the style as a picture instead of its name.
  =========================================================================== }
procedure TfrmMain.LineStyleDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
begin
  if Index < 0 then
  begin
    (Control as TComboBox).Canvas.Brush.Color := clWindow;
    (Control as TComboBox).Canvas.FillRect(ARect);
    Exit;
  end;
  PaintLineStyleItem((Control as TComboBox).Canvas, ARect, Index, (odSelected in State) and not (odComboBoxEdit in State));
end;

{ ===========================================================================
  TfrmMain.PropChoiceChange  (procedure)
  Parameters:
    Sender: TObject - the combo box
  Notes:
    Event handler: a drop-down choice changed, so apply it.
  =========================================================================== }
procedure TfrmMain.PropChoiceChange(Sender: TObject);
var
  I: Integer;
begin
  if FUpdatingProps then
    Exit;
  I := (Sender as TControl).Tag;
  with Sender as TComboBox do
    if ItemIndex >= 0 then
      CommitAny(I, ChoiceText(EditorOfTag(I)^.Def.Choices, ItemIndex));      { (by position: a list drawn as pictures has no words) }
end;

{ ===========================================================================
  TfrmMain.EditorOfTag  (function)
  Parameters:
    ATag: Integer - whole number
  Returns:
    PPropEditor
  Notes:
    Finds the editor record of a control.
  =========================================================================== }
function TfrmMain.EditorOfTag(ATag: Integer): PPropEditor;
begin
  if ATag >= TOOLPROP_BASE then
    Result := @FToolEditors[ATag - TOOLPROP_BASE]
  else
    Result := @FProps[ATag];
end;

{ ===========================================================================
  TfrmMain.PropComboKeyDown  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    var Key: Word - key code (in/out: changed by the call)
    Shift: TShiftState - modifier keys held down
  Notes:
    Key handling of the font name and size boxes: Enter applies what the box says (a font typed
    to find it, or chosen with the arrow keys), as choosing it with the mouse does, without the
    list having to be opened again.
  =========================================================================== }
procedure TfrmMain.PropComboKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
    PropComboDone(Sender);
end;

{ ===========================================================================
  TfrmMain.PropComboDone  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Event handler: something was chosen or typed in the box. A number that is not one, an empty
    box that was mixed and a text that is the one shown are not applied.
  =========================================================================== }
procedure TfrmMain.PropComboDone(Sender: TObject);
var
  I: Integer;
  V: String;
  Ed: PPropEditor;
begin
  if FUpdatingProps then
    Exit;
  I := (Sender as TControl).Tag;
  Ed := EditorOfTag(I);
  V := Trim((Sender as TCustomComboBox).Text);
  if (V = '') or (V = Ed^.ShownText) then
    Exit;
  if (Ed^.Def.Kind = pkInt) and (StrToIntDef(V, MaxInt) = MaxInt) then
  begin
    FUpdatingProps := True;
    try (Sender as TCustomComboBox).Text := Ed^.ShownText; finally FUpdatingProps := False; end;
    Exit;
  end;
  CommitAny(I, V);
end;

{ ===========================================================================
  TfrmMain.PropSpeedClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Event handler: a toggle button (bold, italic) applies 1 or 0; a button for a choice (the
    direction of a power symbol) goes on to the next choice of PropDirRotation. The frame's own
    OnClick is called first.
  =========================================================================== }
procedure TfrmMain.PropSpeedClick(Sender: TObject);
var
  I: Integer;
  Rot: String;
  Ed: PPropEditor;
begin
  I := (Sender as TControl).Tag;
  Ed := EditorOfTag(I);
  if Assigned(Ed^.OldClick) then
    Ed^.OldClick(Sender);
  if FUpdatingProps then
    Exit;
  if Ed^.Mode = bmCycle then
  begin
    Rot := Ed^.Def.Choices;
    if Rot = DirChoices then
      Rot := PropDirRotation;      { (Up, Right, Down, Left: turning clockwise) }
    CommitAny(I, ChoiceText(Rot, (ChoiceIndex(Rot, CurrentChoice(I)) + 1) mod ChoiceCount(Rot)));
  end
  else if (Sender as TSpeedButton).Down then
    CommitAny(I, '1')
  else
    CommitAny(I, '0');
end;

{ ===========================================================================
  TfrmMain.FillColorOf  (function)
  Parameters:
    ATag: Integer - whole number
  Returns:
    String
  Notes:
    The Fill button edits the fill type; the color it shows and changes is the 'fill.color' of
    the same tool or selection.
  =========================================================================== }
function TfrmMain.FillColorOf(ATag: Integer): String;
var
  Mixed: Boolean;
begin
  if ATag >= TOOLPROP_BASE then
    Result := FView.ToolPropValue(FToolOf, 'fill.color')
  else
  begin
    Result := CommonValue(FView.SelectedList, 'fill.color', Mixed);
    if Mixed then
      Result := '';
  end;
  if Result = '' then
    Result := HexOfColor(clBlack);
end;

{ ===========================================================================
  TfrmMain.ShowFillGlyph  (procedure)
  Parameters:
    AButton: TSpeedButton
    AChoice: Integer - whole number
    AColor: TColor
  Notes:
    Draws the fill on the button as a 32 x 32 picture (DrawFillGlyph: the pattern in the color
    inside a 1 pixel black outline), and puts what it shows in the hint.
  =========================================================================== }
procedure TfrmMain.ShowFillGlyph(AButton: TSpeedButton; AChoice: Integer; AColor: TColor);
var
  B: TBitmap;
begin
  B := TBitmap.Create;
  try
    B.SetSize(32, 32);
    DrawFillGlyph(B.Canvas, Rect(0, 0, 32, 32), AChoice, AColor);
    AButton.Glyph.Assign(B);
  finally
    B.Free;
  end;
  if AChoice < 0 then
    AButton.Hint := 'Fill: mixed'
  else
    AButton.Hint := 'Fill ' + ChoiceText(FillChoices, AChoice) + ' ' + HexOfColor(AColor);
  AButton.ShowHint := True;
end;

{ ===========================================================================
  TfrmMain.IsFillButton  (function)
  Parameters:
    AControl: TComponent
  Returns:
    Boolean
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.IsFillButton(AControl: TComponent): Boolean;
var
  T: Integer;
begin
  Result := False;
  if not (AControl is TSpeedButton) then
    Exit;
  T := TControl(AControl).Tag;
  if T >= TOOLPROP_BASE then
    Result := (T - TOOLPROP_BASE <= High(FToolEditors)) and (FToolEditors[T - TOOLPROP_BASE].Control = AControl) and (FToolEditors[T - TOOLPROP_BASE].Mode = bmFill)
  else
    Result := (T >= 0) and (T <= High(FProps)) and (FProps[T].Control = AControl) and (FProps[T].Mode = bmFill);
end;

{ ===========================================================================
  TfrmMain.PropFillClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Event handler: drops the menu of fill styles down from the button, telling it the fill the
    tool or the selection has now. A click on the button while the menu is open closes it.
  =========================================================================== }
procedure TfrmMain.PropFillClick(Sender: TObject);
var
  I: Integer;
begin
  if FUpdatingProps then
    Exit;
  if FFillDrop = nil then
  begin
    FFillDrop := TfrmFillDropDown.Create(Self);
    FFillDrop.OnPick := @FillPicked;
  end;
  if FFillDrop.Visible then
  begin
    FFillDrop.Close;
    Exit;
  end;
  if FFillDrop.JustClosed then
    Exit;      { (the click that closed it) }
  I := (Sender as TControl).Tag;
  FFillTag := I;
  FFillDrop.SetFill(ChoiceIndex(FillChoices, CurrentChoice(I)), ColorOfHex(FillColorOf(I)));
  FFillDrop.Popup(Sender as TControl);
end;

{ ===========================================================================
  TfrmMain.IsBusButton  (function)
  Parameters:
    AControl: TComponent
  Returns:
    Boolean
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.IsBusButton(AControl: TComponent): Boolean;
var
  T: Integer;
begin
  Result := False;
  if not (AControl is TSpeedButton) then
    Exit;
  T := TControl(AControl).Tag;
  if T >= TOOLPROP_BASE then
    Result := (T - TOOLPROP_BASE <= High(FToolEditors)) and (FToolEditors[T - TOOLPROP_BASE].Control = AControl) and (FToolEditors[T - TOOLPROP_BASE].Mode = bmDrop)
  else
    Result := (T >= 0) and (T <= High(FProps)) and (FProps[T].Control = AControl) and (FProps[T].Mode = bmDrop);
end;

{ ===========================================================================
  TfrmMain.ShowBusGlyph  (procedure)
  Parameters:
    AButton: TSpeedButton
    APhases: Integer - whole number
    ASpacingMm: Double - number
  Notes:
    Draws one line, or three side by side, as a 32 x 32 picture on the button, and puts what it
    shows in the hint.
  =========================================================================== }
procedure TfrmMain.ShowBusGlyph(AButton: TSpeedButton; APhases: Integer; ASpacingMm: Double);
var
  B: TBitmap;
  X: Integer;
begin
  B := TBitmap.Create;
  try
    B.SetSize(32, 32);
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(0, 0, 32, 32);
    B.Canvas.Pen.Color := clBlue;
    B.Canvas.Pen.Width := 3;
    if APhases = 3 then
    begin
      for X := 0 to 2 do
      begin
        B.Canvas.MoveTo(5 + X * 11, 3);
        B.Canvas.LineTo(5 + X * 11, 28);
      end;
    end
    else
    begin
      B.Canvas.MoveTo(16, 3);
      B.Canvas.LineTo(16, 28);
    end;
    AButton.Glyph.Assign(B);
  finally
    B.Free;
  end;
  if APhases = 3 then
    AButton.Hint := 'Bus: 3 phase'
  else if APhases = 1 then
    AButton.Hint := 'Bus: 1 phase'
  else
    AButton.Hint := 'Bus: mixed';
  AButton.ShowHint := True;
end;

{ ===========================================================================
  TfrmMain.PropBusClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Event handler: drops the panel of phases and wire spacing down from the button, telling it
    what the tool or the selected buses have now. A click on the button while the panel is open
    closes it.
  =========================================================================== }
procedure TfrmMain.PropBusClick(Sender: TObject);
var
  I: Integer;
  Mixed: Boolean;
  Sp: String;
  Mm: Double;
begin
  if FUpdatingProps then
    Exit;
  if FBusDrop = nil then
  begin
    FBusDrop := TfrmBusDropDown.Create(Self);
    FBusDrop.OnPick := @BusPicked;
  end;
  if FBusDrop.Visible then
  begin
    FBusDrop.Close;
    Exit;
  end;
  if FBusDrop.JustClosed then
    Exit;      { (the click that closed it) }
  I := (Sender as TControl).Tag;
  FBusTag := I;
  if I >= TOOLPROP_BASE then
    Sp := FView.ToolPropValue(FToolOf, 'bus.spacing')
  else
    Sp := CommonValue(FView.SelectedList, 'bus.spacing', Mixed);
  Mm := ParseFloat(Sp, DefaultPhaseSpacing / UNITS_PER_MM);
  if Mm <= 0 then
    Mm := DefaultPhaseSpacing / UNITS_PER_MM;
  FBusDrop.SetBus(IfThen(ChoiceIndex(PhaseChoices, CurrentChoice(I)) = 1, 3, 1), Mm, FView.Sheet.Snap.Grid / UNITS_PER_MM, FView.Sheet.Options.Units);
  FBusDrop.Popup(Sender as TControl);
end;

{ ===========================================================================
  TfrmMain.BusPicked  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    APhases: Integer - whole number
    ASpacingMm: Double - number
  Notes:
    Callback of the panel: what differs from what the tool or the selected buses have is applied
    (the spacing, then the phases).
  =========================================================================== }
procedure TfrmMain.BusPicked(Sender: TObject; APhases: Integer; ASpacingMm: Double);
var
  I: Integer;
  Mixed: Boolean;
  Sp: String;
begin
  I := FBusTag;
  if ((I >= TOOLPROP_BASE) and (I - TOOLPROP_BASE > High(FToolEditors))) or ((I < TOOLPROP_BASE) and (I > High(FProps))) then
    Exit;      { (the panel was made again while it was open) }
  if I >= TOOLPROP_BASE then
    Sp := FView.ToolPropValue(FToolOf, 'bus.spacing')
  else
    Sp := CommonValue(FView.SelectedList, 'bus.spacing', Mixed);
  if (Sp = '') or (Abs(ParseFloat(Sp, 0) - ASpacingMm) > 0.0005) then
    CommitNamed(I, 'bus.spacing', FloatText(ASpacingMm));
  if ChoiceIndex(PhaseChoices, CurrentChoice(I)) <> IfThen(APhases = 3, 1, 0) then
    CommitAny(I, ChoiceText(PhaseChoices, IfThen(APhases = 3, 1, 0)));
end;

{ ===========================================================================
  TfrmMain.BusDropAct  (function)
  Parameters:
    const AAct: String - text
  Returns:
    String
  Notes:
    For the self-test script.
  =========================================================================== }
function TfrmMain.BusDropAct(const AAct: String): String;
var
  Key: Word;
begin
  if FBusDrop = nil then
  begin
    Result := 'none';
    Exit;
  end;
  if AAct = 'close' then
    FBusDrop.Close
  else if AAct = 'esc' then
  begin
    Key := VK_ESCAPE;
    FBusDrop.PressKey(Key, []);
  end;
  Result := FBusDrop.Act(IfThen((AAct = 'close') or (AAct = 'esc'), '', AAct));
end;

{ ===========================================================================
  TfrmMain.BusDropForm  (function)
  Parameters:  none
  Returns:
    TForm
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.BusDropForm: TForm;
begin
  Result := FBusDrop;
end;

{ ===========================================================================
  TfrmMain.CommitNamed  (procedure)
  Parameters:
    ATag: Integer - whole number
    const AName: String - the name
    const AValue: String - the value
  Notes:
    Applies a property that has no editor of its own (the fill color, which the Fill button
    edits with the fill type) to the tool or to the selected objects.
  =========================================================================== }
procedure TfrmMain.CommitNamed(ATag: Integer; const AName, AValue: String);
begin
  if ATag >= TOOLPROP_BASE then
  begin
    FView.SetToolDefault(FToolOf, AName, AValue);
    ShowToolPropValues;
  end
  else if FView.ApplyProperty(AName, AValue) > 0 then
  begin
    FModified := True;
    UpdateFormTitle;
    ShowPropValues;
    sbMainBar.Panels[1].Text := DescribeSelection;
  end;
end;

{ ===========================================================================
  TfrmMain.FillPicked  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    AChoice: Integer - whole number
    AColor: TColor
  Notes:
    Callback of the menu: what differs from what the tool or the selection has is applied (the
    color, then the style), so choosing the style it already has does nothing.
  =========================================================================== }
procedure TfrmMain.FillPicked(Sender: TObject; AChoice: Integer; AColor: TColor);
var
  I: Integer;
  Hex: String;
begin
  I := FFillTag;
  if ((I >= TOOLPROP_BASE) and (I - TOOLPROP_BASE > High(FToolEditors))) or ((I < TOOLPROP_BASE) and (I > High(FProps))) then
    Exit;      { (the panel was made again while the menu was open) }
  Hex := HexOfColor(AColor);
  if Hex <> FillColorOf(I) then
    CommitNamed(I, 'fill.color', Hex);
  if (AChoice <> ChoiceIndex(FillChoices, CurrentChoice(I))) then
    CommitAny(I, ChoiceText(FillChoices, AChoice));
end;

{ ===========================================================================
  TfrmMain.CurrentChoice  (function)
  Parameters:
    ATag: Integer - whole number
  Returns:
    String
  Notes:
    For a button that steps through the choices.
  =========================================================================== }
function TfrmMain.CurrentChoice(ATag: Integer): String;
var
  Mixed: Boolean;
begin
  if ATag >= TOOLPROP_BASE then
    Result := FView.ToolPropValue(FToolOf, FToolEditors[ATag - TOOLPROP_BASE].Def.Name)
  else
    Result := CommonValue(FView.SelectedList, FProps[ATag].Def.Name, Mixed);
end;

{ ===========================================================================
  TfrmMain.PropBoolClick  (procedure)
  Parameters:
    Sender: TObject - the check box
  Notes:
    Event handler: a check box was clicked, so apply 1 or 0.
  =========================================================================== }
procedure TfrmMain.PropBoolClick(Sender: TObject);
var
  I: Integer;
  Ed: PPropEditor;
begin
  if FUpdatingProps then
    Exit;
  I := (Sender as TControl).Tag;
  Ed := EditorOfTag(I);
  if Ed^.Mode = bmRadio then
  begin
    { the radio button that was ticked: its choice is the value (clearing another one of the group says nothing) }
    if (Sender as TRadioButton).Checked then
      CommitAny(I, ChoiceText(Ed^.Def.Choices, RadioChoice(Sender as TRadioButton, Ed^.Def.Choices)));
    Exit;
  end;
  if Ed^.Mode = bmSwitch then
  begin
    { ticked: the second choice (Solid), not: the first (None) }
    if (Sender as TCheckBox).Checked then
      CommitAny(I, ChoiceText(Ed^.Def.Choices, 1))
    else
      CommitAny(I, ChoiceText(Ed^.Def.Choices, 0));
    Exit;
  end;
  if (Sender as TCheckBox).Checked then
    CommitAny(I, '1')
  else
    CommitAny(I, '0');
end;

{ ===========================================================================
  TfrmMain.PropColorChanged  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    OnColorChanged of the color buttons of the Properties panels: the person chose a color in
    the button's dialog, so apply it. Showing a value (FUpdatingProps) does not come here.
  =========================================================================== }
procedure TfrmMain.PropColorChanged(Sender: TObject);
begin
  if FUpdatingProps then
    Exit;
  CommitAny((Sender as TControl).Tag, HexOfColor((Sender as TColorButton).ButtonColor));
end;

{ ===========================================================================
  TfrmMain.ShowNumberValue  (procedure)
  Parameters:
    var AEditor: TPropEditor - in/out: changed by the call
    const AValue: String - the value
    AMixed: Boolean - flag
  Notes:
    Shows a value in a number box (the caller has FUpdatingProps set, so this is not taken for
    an edit) and remembers it in AEditor.Shown, which is what CommitNumber compares with.
  =========================================================================== }
procedure TfrmMain.ShowNumberValue(var AEditor: TPropEditor; const AValue: String; AMixed: Boolean);
var
  Box: TCustomFloatSpinEdit;
begin
  Box := AEditor.Control as TCustomFloatSpinEdit;
  AEditor.Shown := ParseFloat(AValue, 0);
  Box.ValueEmpty := AMixed;
  if not AMixed then
    Box.Value := AEditor.Shown;
end;

{ ===========================================================================
  TfrmMain.CommitNumber  (procedure)
  Parameters:
    ABox: TCustomFloatSpinEdit
  Notes:
    Applies the value of a number box of the selection or of the tool. Nothing is done for a box
    that is still empty (mixed values) or whose value is the one it was shown with, so passing
    through a box never rounds or changes what an object has.
  =========================================================================== }
procedure TfrmMain.CommitNumber(ABox: TCustomFloatSpinEdit);
var
  I: Integer;
  V, Shown: Double;
begin
  if FUpdatingProps or ABox.ValueEmpty then
    Exit;
  I := ABox.Tag;
  if I >= TOOLPROP_BASE then
  begin
    if (I - TOOLPROP_BASE < 0) or (I - TOOLPROP_BASE > High(FToolEditors)) then
      Exit;
    Shown := FToolEditors[I - TOOLPROP_BASE].Shown;
  end
  else
  begin
    if (I < 0) or (I > High(FProps)) then
      Exit;
    Shown := FProps[I].Shown;
  end;
  V := ABox.Value;
  if ABox.DecimalPlaces = 0 then
  begin
    if Round(V) = Round(Shown) then
      Exit;
    CommitAny(I, IntToStr(Round(V)));
  end
  else
  begin
    if Abs(V - Shown) < 0.5 / IntPower(10, ABox.DecimalPlaces) then
      Exit;
    CommitAny(I, FloatText(V));
  end;
end;

{ ===========================================================================
  TfrmMain.TypeNumber  (function)
  Parameters:
    const AName: String - the name
    AValue: Double - the value
    AToolPanel: Boolean - flag
    AFinish: Boolean - flag
  Returns:
    Boolean
  Notes:
    For the self-test script: does to a number box what typing in it or pressing its arrow does.
  =========================================================================== }
function TfrmMain.TypeNumber(const AName: String; AValue: Double; AToolPanel, AFinish: Boolean): Boolean;
var
  i: Integer;
  Ctl: TControl;
begin
  Result := False;
  Ctl := nil;
  if AToolPanel then
  begin
    for i := 0 to High(FToolEditors) do
      if FToolEditors[i].Def.Name = AName then
        Ctl := FToolEditors[i].Control;
  end
  else
    for i := 0 to High(FProps) do
      if FProps[i].Def.Name = AName then
        Ctl := FProps[i].Control;
  if not (Ctl is TCustomFloatSpinEdit) then
    Exit;
  (Ctl as TCustomFloatSpinEdit).ValueEmpty := False;
  (Ctl as TCustomFloatSpinEdit).Value := AValue;
  if AFinish then
    PropNumberDone(Ctl);
  Result := True;
end;

{ ===========================================================================
  TfrmMain.PropNumberChange  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    OnChange of the number boxes: an arrow was pressed or a digit typed. The value is applied
    PropSpinDelay milliseconds after the last change (PropTimerTick), so typing 12 does not
    apply 1 on the way.
  =========================================================================== }
procedure TfrmMain.PropNumberChange(Sender: TObject);
begin
  if FUpdatingProps then
    Exit;
  FSpinPending := Sender as TControl;
  FPropTimer.Enabled := False;
  FPropTimer.Enabled := True;
end;

{ ===========================================================================
  TfrmMain.PropNumberDone  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    OnEditingDone of the number boxes (Enter, or the box lost focus): applies the value at once.
  =========================================================================== }
procedure TfrmMain.PropNumberDone(Sender: TObject);
begin
  FPropTimer.Enabled := False;
  FSpinPending := nil;
  CommitNumber(Sender as TCustomFloatSpinEdit);
end;

{ ===========================================================================
  TfrmMain.PropTimerTick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The pause after the last change of a number box is over: apply its value.
  =========================================================================== }
procedure TfrmMain.PropTimerTick(Sender: TObject);
var
  Box: TControl;
begin
  FPropTimer.Enabled := False;
  Box := FSpinPending;
  FSpinPending := nil;
  if Box is TCustomFloatSpinEdit then
    CommitNumber(TCustomFloatSpinEdit(Box));
end;

{ ===========================================================================
  TfrmMain.SetPropertyText  (function)
  Parameters:
    const PropName: String - the property name
    const Value: String - the new value
  Returns:
    Boolean - False if the selection has no such property
  Notes:
    Sets a property through the same path as typing it into its editor (used by the self-test
    script).
  =========================================================================== }
function TfrmMain.SetPropertyText(const PropName, Value: String): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(FProps) do
    if FProps[i].Def.Name = PropName then
    begin
      Result := True;
      CommitProp(i, Value);
      Exit;
    end;
end;

{ ===========================================================================
  TfrmMain.PropertyDump  (function)
  Parameters:  none
  Returns:
    String - text like name=value; name=value
  Notes:
    Lists the properties on the ribbon with their values, "(mixed)" where selected objects
    differ; for tests.
  =========================================================================== }
function TfrmMain.PropertyDump: String;
var
  i: Integer;
  V: String;
  Mixed: Boolean;
begin
  Result := '';
  for i := 0 to High(FProps) do
  begin
    if FProps[i].Mode = bmSwitch then
      Continue;      { (a second control for a property that is already listed) }
    if (FProps[i].Mode = bmRadio) and (i > 0) and (FProps[i - 1].Mode = bmRadio) and (FProps[i - 1].Def.Name = FProps[i].Def.Name) then
      Continue;      { (the radio buttons of one property: listed once) }
    V := CommonValue(FView.SelectedList, FProps[i].Def.Name, Mixed);
    if Mixed then
      V := '(mixed)';
    if Result <> '' then
      Result := Result + '; ';
    Result := Result + FProps[i].Def.Name + '=' + StringReplace(V, #10, '\n', [rfReplaceAll]);
  end;
end;

{ ===========================================================================
  TfrmMain.ShowRibbonTab  (procedure)
  Parameters:
    const ATitle: String - the page caption, e.g. Properties
  Notes:
    Brings a ribbon page forward by its caption and repaints the tab strip, which is not done by
    itself when the page is chosen from code.
  =========================================================================== }
procedure TfrmMain.ShowRibbonTab(const ATitle: String);
var
  i: Integer;
begin
  for i := 0 to FRibbon.PageCount - 1 do
    if SameText(FRibbon.Pages[i].Caption, ATitle) then
      FRibbon.ActivePageIndex := i;
  { setting the page in code does not fire the page control's OnChange, which is what repaints the tab strip }
  pbRibbonDisplay.Invalidate;
end;

{ ===========================================================================
  TfrmMain.RibbonTabTitle  (function)
  Parameters:  none
  Returns:
    String - the caption
  Notes:
    Caption of the ribbon tab showing now.
  =========================================================================== }
function TfrmMain.RibbonTabTitle: String;
begin
  if FRibbon.ActivePage <> nil then
    Result := FRibbon.ActivePage.Caption
  else
    Result := '';
end;

{ ===========================================================================
  TfrmMain.PressRibbon  (function)
  Parameters:
    const ACaption: String - the button text
  Returns:
    Boolean - False if no button has that caption
  Notes:
    Presses a ribbon button found by its caption, as if clicked (used by the self-test script).
  =========================================================================== }
function TfrmMain.PressRibbon(const ACaption: String): Boolean;
var
  i, j: Integer;
  B: TControl;
begin
  Result := False;
  for i := 0 to FRibbon.PageCount - 1 do
    for j := 0 to FRibbon.Pages[i].ControlCount - 1 do
    begin
      B := FRibbon.Pages[i].Controls[j];
      if (B is TSpeedButton) and (SameText((B as TSpeedButton).Caption, ACaption) or
         SameText(StringReplace((B as TSpeedButton).Caption, #10, ' ', [rfReplaceAll]), ACaption)) then
      begin
        if (B as TSpeedButton).GroupIndex = 1 then
          (B as TSpeedButton).Down := True;
        (B as TSpeedButton).Click;
        Result := True;
        Exit;
      end;
    end;
end;

{ ===========================================================================
  TfrmMain.SetGridMmFromScript  (procedure)
  Parameters:
    Mm: Double - grid spacing in millimetres
  Notes:
    Sets the grid size and updates the ribbon (used by the self-test script).
  =========================================================================== }
procedure TfrmMain.SetGridMmFromScript(Mm: Double);
begin
  FView.GridMm := Mm;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.SetRibbonTheme  (procedure)
  Parameters:
    RibbonTheme: TLDTheme
  Notes:
    Sets the ribbon theme based on light/dark).
  =========================================================================== }
procedure TfrmMain.SetRibbonTheme(RibbonTheme: TLDTheme);
var
  I: Integer;
  Colors: TRibbonTheme;
begin
  FTheme := RibbonTheme;
  if RibbonTheme = themeLight then
    Colors := RibbonThemes[0]
  else if RibbonTheme = themeDark then
    Colors := RibbonThemes[1];
  if FRibbonTabs <> nil then
    FRibbonTabs.Theme := RibbonTheme;

//  FRibbon.ParentColor := False;
  FRibbon.Color := Colors.ContentColor;
  FRibbon.Font.Color := Colors.ContentTextColor;

  for I := 0 to FRibbon.PageCount - 1 do
  begin
//    FRibbon.Pages[I].ParentColor := False;
    FRibbon.Pages[I].Color := Colors.ContentColor;
    FRibbon.Pages[I].Font.Color := Colors.ContentTextColor;
    FRibbon.Pages[I].Invalidate;
  end;
  pbRibbonDisplay.Invalidate;
end;

{ ------------------------------------------------------------------ document handling }

{ ===========================================================================
  TfrmMain.GetCurDoc  (function)
  Parameters:  none
  Returns:
    TDocument - the document, or nil when none is open
  Notes:
    The document being shown.
  =========================================================================== }
function TfrmMain.GetCurDoc: TDocument;
begin
  Result := nil;
  if (FDocs <> nil) and (FCurrent >= 0) and (FCurrent < FDocs.Count) then
    Result := FDocs[FCurrent];
end;

{ ===========================================================================
  TfrmMain.GetView  (function)
  Parameters:  none
  Returns:
    TSchematicView - the view (never nil once the form is built)
  Notes:
    The drawing area of the current document; while no document is open, the empty placeholder
    view.
  =========================================================================== }
function TfrmMain.GetView: TSchematicView;
begin
  if GetCurDoc <> nil then
    Result := GetCurDoc.View
  else
    Result := FPlaceholder;
end;

{ ===========================================================================
  TfrmMain.GetDesign  (function)
  Parameters:  none
  Returns:
    TDesignFile - the design, or nil when none is open
  Notes:
    The design of the current document.
  =========================================================================== }
function TfrmMain.GetDesign: TDesignFile;
begin
  if GetCurDoc <> nil then
    Result := GetCurDoc.Design
  else
    Result := nil;
end;

{ ===========================================================================
  TfrmMain.GetFileName  (function)
  Parameters:  none
  Returns:
    String - the name, empty if it has never been saved or none is open
  Notes:
    The file name of the current document.
  =========================================================================== }
function TfrmMain.GetFileName: String;
begin
  if GetCurDoc <> nil then
    Result := GetCurDoc.FileName
  else
    Result := '';
end;

{ ===========================================================================
  TfrmMain.SetFileName  (procedure)
  Parameters:
    const Value: String - the new file name
  Notes:
    Gives the current document a file name and updates its tab and the Window menu.
  =========================================================================== }
procedure TfrmMain.SetFileName(const Value: String);
begin
  if GetCurDoc = nil then
    Exit;
  GetCurDoc.FileName := Value;
  UpdateDocTabs;
end;

{ ===========================================================================
  TfrmMain.GetModified  (function)
  Parameters:  none
  Returns:
    Boolean - True if it has
  Notes:
    Whether the current document has unsaved changes.
  =========================================================================== }
function TfrmMain.GetModified: Boolean;
begin
  if GetCurDoc <> nil then
    Result := GetCurDoc.Modified
  else
    Result := False;
end;

{ ===========================================================================
  TfrmMain.SetModified  (procedure)
  Parameters:
    Value: Boolean - True when there are unsaved changes
  Notes:
    Sets or clears the current document's unsaved-changes mark and updates its tab.
  =========================================================================== }
procedure TfrmMain.SetModified(Value: Boolean);
begin
  if GetCurDoc = nil then
    Exit;
  GetCurDoc.Modified := Value;
  UpdateDocTabs;
end;

{ ===========================================================================
  TfrmMain.CreateView  (function)
  Parameters:  none
  Returns:
    TSchematicView - the new view
  Notes:
    Makes a drawing area (hidden) inside the work area and connects its events to the main form.
    Each document has its own, so its undo history, zoom and selection stay with it.
  =========================================================================== }
function TfrmMain.CreateView: TSchematicView;
begin
  Result := TSchematicView.Create(Self);
  Result.Parent := pnlMain;
  Result.Align := alClient;
  Result.Visible := False;
  Result.OnSelectionChange := @ViewSelection;
  Result.OnStatus := @ViewStatus;
  Result.OnPosition := @ViewPosition;
  Result.OnModified := @ViewModified;
  Result.OnToolChanged := @ViewToolChanged;
  Result.OnZoomChanged := @ViewZoomChanged;
  Result.OnUndoChanged := @ViewUndoChanged;
  Result.OnMarkerClick := @FindMarkerClicked;
  Result.OnObjectPlaced := @ViewPlaced;
  Result.OnContext := @ViewContext;
  Result.OnViewMoved := @ViewMovedForRulers;
  Result.OnArcTypeChanged := @ArcTypeChangedByView;
end;

{ ===========================================================================
  TfrmMain.FocusView  (procedure)
  Parameters:  none
  Notes:
    Gives the keyboard focus to the current drawing area, when it can take it.
  =========================================================================== }
procedure TfrmMain.FocusView;
begin
  if FView.CanFocus then
    FView.SetFocus;
end;

{ ===========================================================================
  TfrmMain.AddDocument  (function)
  Parameters:
    ADesign: TDesignFile - the design; the document owns it
    const AFileName: String - the file it came from, or empty for a new design
  Returns:
    TDocument - the new document
  Notes:
    Opens a design as a new document: gives it a view of its own, makes it the current one and
    shows it.
  =========================================================================== }
function TfrmMain.AddDocument(ADesign: TDesignFile; const AFileName: String): TDocument;
var
  i: Integer;
begin
  ADesign.AllowEmptySheets := True;
  Result := FDocs.Add(ADesign, AFileName);
  Result.View := CreateView;
  FCurrent := FDocs.Count - 1;
  for i := 0 to FDocs.Count - 1 do FDocs[i].View.Visible := (i = FCurrent);
  FPlaceholder.Visible := False;
  { the design goes in after the view is shown, so the page is fitted to the real size }
  Result.View.SetDesign(ADesign, 0);
  RefreshAfterDocumentChange;
  FocusView;
end;

{ ===========================================================================
  TfrmMain.ActivateDocument  (procedure)
  Parameters:
    Index: Integer - position in the list of documents
  Notes:
    Makes an open document the current one: shows its view and hides the others, then refreshes
    everything that depends on the current document (sheet tabs, title, paper status, ribbon,
    properties, tabs, Window menu). An index out of range is ignored.
  =========================================================================== }
procedure TfrmMain.ActivateDocument(Index: Integer);
var
  i: Integer;
begin
  if (FDocs = nil) or (Index < 0) or (Index >= FDocs.Count) then
    Exit;
  FCurrent := Index;
  for i := 0 to FDocs.Count - 1 do FDocs[i].View.Visible := (i = FCurrent);
  FPlaceholder.Visible := False;
  RefreshAfterDocumentChange;
  FocusView;
end;

{ ===========================================================================
  TfrmMain.ShowNoDocument  (procedure)
  Parameters:  none
  Notes:
    Goes to the state with no document open: shows the empty placeholder view and refreshes the
    window.
  =========================================================================== }
procedure TfrmMain.ShowNoDocument;
var
  i: Integer;
begin
  FCurrent := -1;
  if FDocs <> nil then
    for i := 0 to FDocs.Count - 1 do FDocs[i].View.Visible := False;
  FPlaceholder.SetDesign(nil, 0);
  FPlaceholder.Visible := True;
  RefreshAfterDocumentChange;
end;

{ ===========================================================================
  TfrmMain.RefreshAfterDocumentChange  (procedure)
  Parameters:  none
  Notes:
    Brings everything that shows the current document up to date after a document was added,
    switched to or closed.
  =========================================================================== }
procedure TfrmMain.RefreshAfterDocumentChange;
begin
  if FFind <> nil then
    FFind.Reset;       // the last place found belongs to the other document
  RebuildSheetTabs;
  UpdateFormTitle;
  UpdatePaperStatus;
  UpdateRibbonState;
  RebuildProps;
  UpdateDocTabs;
  UpdateViewRulers;
end;

{ ===========================================================================
  TfrmMain.UpdateDocTabs  (procedure)
  Parameters:  none
  Notes:
    Makes the document tabs match the list of documents (names, modified marks, which one is
    current), shows the strip only while a document is open, and rebuilds the Window menu.
  =========================================================================== }
procedure TfrmMain.UpdateDocTabs;
var
  i: Integer;
begin
  if (tcDocs = nil) or (FDocs = nil) then
    Exit;
  FUpdatingTabs := True;
  try
    tcDocs.TabCount := FDocs.Count;
    for i := 0 to FDocs.Count - 1 do
      tcDocs.SetTab(i, FDocs[i].DisplayName, FDocs[i].Modified);
    tcDocs.TabIndex := FCurrent;
    tcDocs.Visible := FDocs.Count > 0;
  finally
    FUpdatingTabs := False;
  end;
  RebuildWindowMenu;
end;

{ ===========================================================================
  TfrmMain.RebuildWindowMenu  (procedure)
  Parameters:  none
  Notes:
    Rebuilds the Window menu: next and previous document (Ctrl+Tab, Ctrl+Shift+Tab), close
    document (Ctrl+W), close all, then one numbered entry per document with the current one
    ticked.
  =========================================================================== }
procedure TfrmMain.RebuildWindowMenu;
  function AddItem(const ACaption: String; AHandler: TNotifyEvent; AShortCut: String; AEnabled: Boolean): TMenuItem;
  begin
    Result := TMenuItem.Create(mWindow);
    Result.Caption := ACaption;
    Result.OnClick := AHandler;
    if AShortCut <> '' then
      Result.ShortCut := TextToShortCutRaw(AShortCut);
    Result.Enabled := AEnabled;
    mWindow.Add(Result);
  end;
var
  i: Integer;
  Item: TMenuItem;
begin
  if (mWindow = nil) or (FDocs = nil) then
    Exit;
  mWindow.Clear;
  AddItem('&Next document', @DoNextDocument, 'Ctrl+Tab', FDocs.Count > 1);
  AddItem('&Previous document', @DoPrevDocument, 'Ctrl+Shift+Tab', FDocs.Count > 1);
  AddItem('&Close document', @DoCloseDocument, 'Ctrl+W', FDocs.Count > 0);
  AddItem('Close &all documents', @DoCloseAllDocuments, '', FDocs.Count > 0);
  if FDocs.Count > 0 then
    AddItem('-', nil, '', True);
  for i := 0 to FDocs.Count - 1 do
  begin
    if i < 9 then
      Item := AddItem('&' + IntToStr(i + 1) + ' ' + FDocs[i].TabCaption, @DoWindowItem, '', True)
    else
      Item := AddItem(FDocs[i].TabCaption, @DoWindowItem, '', True);
    Item.Tag := i;
    Item.GroupIndex := 1;
    Item.RadioItem := True;
    Item.Checked := (i = FCurrent);
  end;
end;

{ ===========================================================================
  TfrmMain.DocTabChange  (procedure)
  Parameters:
    Sender: TObject - the tab strip
  Notes:
    Event handler: another document tab was chosen, so show that document. Ignored while the
    tabs are being updated by the program.
  =========================================================================== }
procedure TfrmMain.DocTabChange(Sender: TObject);
begin
  if FUpdatingTabs then
    Exit;
  ActivateDocument(tcDocs.TabIndex);
end;

{ ===========================================================================
  TfrmMain.DocTabClose  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    Index: Integer - zero-based index
  Notes:
    Event handler: closes that document, asking about unsaved changes first (Cancel keeps it).
  =========================================================================== }
procedure TfrmMain.DocTabClose(Sender: TObject; Index: Integer);
begin
  CloseDocument(Index, True);
end;

{ ===========================================================================
  TfrmMain.DocumentCount  (function)
  Parameters:  none
  Returns:
    Integer - the count
  Notes:
    How many documents are open.
  =========================================================================== }
function TfrmMain.DocumentCount: Integer;
begin
  Result := FDocs.Count;
end;

{ ===========================================================================
  TfrmMain.DocumentIndex  (function)
  Parameters:  none
  Returns:
    Integer - its position, or -1 when none is open
  Notes:
    Which document is current.
  =========================================================================== }
function TfrmMain.DocumentIndex: Integer;
begin
  Result := FCurrent;
end;

{ ===========================================================================
  TfrmMain.DocumentCaption  (function)
  Parameters:
    Index: Integer - position in the list of documents
  Returns:
    String - the caption
  Notes:
    The tab caption of a document.
  =========================================================================== }
function TfrmMain.DocumentCaption(Index: Integer): String;
begin
  Result := FDocs[Index].TabCaption;
end;

{ ===========================================================================
  TfrmMain.WindowMenuText  (function)
  Parameters:  none
  Returns:
    String - one entry after another, separated by semicolons
  Notes:
    The Window menu as text (caption, ticked, enabled for each entry), for tests.
  =========================================================================== }
function TfrmMain.WindowMenuText: String;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to mWindow.Count - 1 do
    Result := Result + mWindow.Items[i].Caption + '|' + IntToStr(Ord(mWindow.Items[i].Checked)) + '|' + IntToStr(Ord(mWindow.Items[i].Enabled)) + ';';
end;

{ ===========================================================================
  TfrmMain.CloseDocument  (function)
  Parameters:
    Index: Integer - position in the list of documents
    Confirm: Boolean - True to ask about unsaved changes first
  Returns:
    Boolean - False if the user cancelled or the index is out of range
  Notes:
    Closes a document, with its view and design, and shows the one that takes its place (or the
    empty window when it was the last).
  =========================================================================== }
function TfrmMain.CloseDocument(Index: Integer; Confirm: Boolean): Boolean;
var
  NewIndex: Integer;
begin
  Result := False;
  if (FDocs = nil) or (Index < 0) or (Index >= FDocs.Count) then
    Exit;
  if Confirm and (not ConfirmCloseDocument(Index)) then
    Exit;
  { which one is shown afterwards: the one that took its place, or the one before it }
  if FCurrent > Index then
    NewIndex := FCurrent - 1
  else if FCurrent = Index then
    NewIndex := Index
  else
    NewIndex := FCurrent;
  if FDocs[Index] = FFindDoc then
    CloseFindPanel;      // its find results and red circles go with it
  if FDocs[Index] = FErcDoc then
    CloseErcWindow(False); // its design markers window goes with it (the markers go with the design)
  FCurrent := -1;                  // (FView must not point at the document being freed)
  FDocs.Delete(Index);
  if NewIndex >= FDocs.Count then
    NewIndex := FDocs.Count - 1;
  if NewIndex < 0 then
    ShowNoDocument
  else
    ActivateDocument(NewIndex);
  Result := True;
end;

{ ===========================================================================
  TfrmMain.SaveCurrentAs  (procedure)
  Parameters:
    const AFileName: String - the file to write
  Notes:
    Saves the current document under a name without asking, as Save As does once the file is
    chosen; it then has that name and no unsaved-changes mark.
  =========================================================================== }
procedure TfrmMain.SaveCurrentAs(const AFileName: String);
begin
  if FDesign = nil then
    Exit;
  FFileName := ExpandFileName(AFileName);
  DoSave(nil);
end;

{ ===========================================================================
  TfrmMain.DoDesignDetails  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler (button, Ctrl+D): shows the Design Details dialog for the current sheet. OK applies
    it; Apply applies it and leaves the dialog open.
  =========================================================================== }
procedure TfrmMain.DoDesignDetails(Sender: TObject);
var
  F: TfrmDetails;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F := TfrmDetails.Create(Self);
  try
    F.LoadFromSheet(FView.Sheet, FDesign, FView.SheetIndex);
    F.OnApplyRequest := @DetailsApplyRequest;
    if F.ShowModal = mrOK then
      ApplyDesignDetails(F);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DetailsApplyRequest  (procedure)
  Parameters:
    Sender: TObject - the dialog
  Notes:
    Event handler for the Apply button of the Design Details dialog: applies its values to the
    sheet while the dialog stays open.
  =========================================================================== }
procedure TfrmMain.DetailsApplyRequest(Sender: TObject);
begin
  ApplyDesignDetails(Sender as TfrmDetails);
end;

{ ===========================================================================
  TfrmMain.ApplyDesignDetails  (function)
  Parameters:
    F: TfrmDetails - the dialog
  Returns:
    Boolean - True if something changed
  Notes:
    Applies what a Design Details dialog holds to the current sheet as one undo step named
    "Design details", then re-lays out the sheet (text can show title block variables) and
    updates the paper status. Nothing is recorded if no value changed.
  =========================================================================== }
function TfrmMain.ApplyDesignDetails(F: TfrmDetails): Boolean;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  FView.BeginChange('Design details');
  Result := F.SaveToSheet(FView.Sheet);
  FView.CommitChange(Result);
  if Result then
  begin
    FView.RelayoutAll;          // text that shows title block variables
    UpdatePaperStatus;
  end;
end;

{ ===========================================================================
  TfrmMain.DoPageSetup  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: shows the Page Setup dialog for the current sheet and applies it on OK.
  =========================================================================== }
procedure TfrmMain.DoPageSetup(Sender: TObject);
var
  F: TfrmPageSetup;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F := TfrmPageSetup.Create(Self);
  try
    F.OnPrinterPage := @PrinterPageFor;
    F.LoadFromSheet(FView.Sheet);
    if F.ShowModal = mrOK then
      ApplyPageSetup(F);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.ApplyPageSetup  (function)
  Parameters:
    F: TfrmPageSetup - the dialog
  Returns:
    Boolean - True if a page size changed
  Notes:
    Applies the dialog's page size to the current sheet, or to every sheet when "Use for all
    sheets" is ticked, as one undo step named "Page setup"; the page is then fitted to the
    window again. Refused (nothing changes) when the size is not valid.
  =========================================================================== }
function TfrmMain.ApplyPageSetup(F: TfrmPageSetup): Boolean;
var
  i, W, H: Integer;
  procedure SetSheet(Sh: TDesignSheet);
  begin
    if (Sh.Details.PageWidth <> W) or (Sh.Details.PageHeight <> H) then
    begin
      Sh.Details.PageWidth := W;
      Sh.Details.PageHeight := H;
      Result := True;
    end;
  end;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if F.ValidationError <> '' then
    Exit;
  W := F.PageWidthUnits;
  H := F.PageHeightUnits;
  FView.BeginChange('Page setup');
  if F.ApplyToAllSheets then
    for i := 0 to FDesign.SheetCount - 1 do SetSheet(FDesign.Sheets[i])
  else
    SetSheet(FView.Sheet);
  FView.CommitChange(Result);
  if Result then
  begin
    FView.RelayoutAll;
    FView.ZoomFit;
    UpdatePaperStatus;
  end;
end;

{ ===========================================================================
  TfrmMain.FormKeyDown  (procedure)
  Parameters:
    Sender: TObject - the form
    var Key: Word - the key code (set to 0 when handled)
    Shift: TShiftState - modifier keys
  Notes:
    Key handler for the whole window: Ctrl+D opens Design Details, as in TinyCAD.
  =========================================================================== }
procedure TfrmMain.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { Del in a text box: the form sees the key first and the Delete menu's shortcut would take it from the box (deleting the object);
    the mark makes DoDelete edit the text instead. A plain Del only: Shift or Ctrl with it are the box's own (cut) }
  FDelKeyInEdit := (Key = VK_DELETE) and (Shift = []) and (ActiveControl <> nil) and (ActiveControl is TWinControl) and
    ((ActiveControl is TCustomEdit) or (ActiveControl is TCustomMemo) or (ActiveControl is TCustomComboBox));
  { Esc drops the drawing tool when the focus is somewhere else than on the sheet (the tool's own text box, say); the sheet handles its own Esc, which first ends what is being drawn }
  if (Key = VK_ESCAPE) and (Shift = []) and (FView <> nil) and (FView.Tool <> vtSelect) and (ActiveControl <> FView) then
  begin
    Key := 0;
    FView.CancelTool;
    Exit;
  end;
  { Ctrl+F is Find (the panel that lists everything found), Ctrl+H is Find and Replace; F3 finds the next, Shift+F3 the previous }
  if (FDesign <> nil) and (Key = VK_F) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    DoFind(nil);
    Exit;
  end;
  if (FDesign <> nil) and (Key = VK_I) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    DoImport(nil);
    Exit;
  end;
  if (FDesign <> nil) and (Key = VK_E) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    DoCopyTo(nil);
    Exit;
  end;
  if (FDesign <> nil) and (Key = VK_H) and (Shift = [ssCtrl]) then
  begin
    Key := 0;
    DoFindReplace(nil);
    Exit;
  end;
  if (FDesign <> nil) and (Key = VK_F3) and ((Shift = []) or (Shift = [ssShift])) then
  begin
    if Shift = [] then
      DoFindNext(nil)
    else
      DoFindPrevious(nil);
    Key := 0;
    Exit;
  end;
  { Ctrl+D is Design Details, as in TinyCAD }
  if (Key = VK_D) and (Shift = [ssCtrl]) and (FDesign <> nil) then
  begin
    Key := 0;
    DoDesignDetails(nil);
  end;
end;

{ ===========================================================================
  TfrmMain.DetailsInfoText  (function)
  Parameters:  none
  Returns:
    String - the text, or "no document"
  Notes:
    The current sheet's details on one line (title, author, organisation, document number,
    revision, date, sheets, automatic numbering, title block shown, rulers and their counts,
    border and margin, revision count, page size), for tests.
  =========================================================================== }
function TfrmMain.DetailsInfoText: String;
var
  D: TDetails;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit('no document');
  D := FView.Sheet.Details;
  Result := Format('title=%s|author=%s|org=%s|docno=%s|revision=%s|date=%s|sheets=%s|auto=%d|visible=%d|rulers=%d|h=%d|v=%d|border=%d|margin=%.3f|revs=%d|page=%dx%d|ext=%d|sortrev=%d|notes=%s|reference=%s',
    [D.Title, D.Author, D.Org, D.DocNo, D.EffectiveRevision, D.LastChange, D.Sheets, Ord(D.AutoSheets), Ord(D.IsVisible), Ord(D.HasRulers),
     D.HorizRulerSize, D.VertRulerSize, Ord(D.ShowBorder), D.BorderMargin, Length(D.Revisions), D.PageWidth, D.PageHeight, Ord(D.ExtendedInfo), Ord(D.SortByRevision),
     StringReplace(D.Notes, #10, '\n', [rfReplaceAll]), StringReplace(D.Reference, #10, '\n', [rfReplaceAll])], DefaultFormatSettings);
end;

{ ===========================================================================
  TfrmMain.ReportProblem  (procedure)
  Parameters:
    const Msg: String - the message
  Notes:
    Tells the person something went wrong: a warning box, or, when the program is run from a
    script (quiet), the status bar's first panel, so that scripts and tests can read it.
  =========================================================================== }
procedure TfrmMain.ReportProblem(const Msg: String);
begin
  if FQuiet then
    sbMainBar.Panels[0].Text := Msg
  else
    MessageDlg(lAppName, Msg, mtWarning, [mbOK], 0);
end;

{ ===========================================================================
  TfrmMain.RebuildRecentMenu  (procedure)
  Parameters:  none
  Notes:
    The recently used files go in the File menu between Save As and Exit: a separator, then 1 to
    4 entries
  =========================================================================== }
procedure TfrmMain.RebuildRecentMenu;
  function Short(const AName: String): String;
  begin
    if Length(AName) <= 56 then
      Result := AName
    else
      Result := Copy(AName, 1, 18) + '...' + Copy(AName, Length(AName) - 34, 35);
  end;
var
  i, At: Integer;
  Item: TMenuItem;
begin
  if (FRecentItems = nil) or (mFile = nil) then
    Exit;
  for i := FRecentItems.Count - 1 downto 0 do TMenuItem(FRecentItems[i]).Free;
  FRecentItems.Clear;
  if MRUCount = 0 then
    Exit;
  At := mFile.IndexOf(mSep1);
  if At < 0 then
    At := mFile.Count;
  Item := TMenuItem.Create(mFile);
  Item.Caption := '-';
  mFile.Insert(At, Item);
  FRecentItems.Add(Item);
  for i := 0 to MRUCount - 1 do
  begin
    Item := TMenuItem.Create(mFile);
    Item.Caption := '&' + IntToStr(i + 1) + ' ' + Short(MRUFile(i));
    Item.Hint := MRUFile(i);
    Item.Tag := i;
    Item.OnClick := @DoOpenRecent;
    mFile.Insert(At + 1 + i, Item);
    FRecentItems.Add(Item);
  end;
end;

{ ===========================================================================
  TfrmMain.NoteFileUsed  (procedure)
  Parameters:
    const AFileName: String - the file
  Notes:
    Records that a file was opened or saved: it goes to the top of the recently used files, the
    list is saved to the registry, and the File menu entries are rebuilt.
  =========================================================================== }
procedure TfrmMain.NoteFileUsed(const AFileName: String);
begin
  MRUAdd(AFileName);
  SaveSettings;
  RebuildRecentMenu;
end;

{ ===========================================================================
  TfrmMain.DoOpenRecent  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Click handler of the recently used files in the File menu: opens the file the item stands
    for (its number is in the item's Tag).
  =========================================================================== }
procedure TfrmMain.DoOpenRecent(Sender: TObject);
begin
  OpenRecentFile((Sender as TMenuItem).Tag);
end;

{ ===========================================================================
  TfrmMain.OpenRecentFile  (procedure)
  Parameters:
    Index: Integer - position in the list, 0 for the newest
  Notes:
    Opens the n-th recently used file as a document, as choosing it in the File menu does. A
    file that is no longer there is not opened: it is taken off the list (and the registry), and
    a message says so. Any other error opening it is reported and the list is left alone.
  =========================================================================== }
procedure TfrmMain.OpenRecentFile(Index: Integer);
var
  Path: String;
begin
  Path := MRUFile(Index);
  if Path = '' then
    Exit;
  if not FileExists(Path) then
  begin
    ReportProblem('The file ' + Path + ' is no longer there. It has been taken off the list.');
    MRURemove(Path);
    SaveSettings;
    RebuildRecentMenu;
    Exit;
  end;
  try
    OpenDesignFile(Path);
  except
    on E: Exception do ReportProblem('Cannot open ' + Path + ':' + LineEnding + E.Message);
  end;
end;

{ ===========================================================================
  TfrmMain.RecentMenuText  (function)
  Parameters:  none
  Returns:
    String - the entries, each followed by a semicolon; the separator shows as "-"
  Notes:
    The File menu entries made from the recently used files, as text (caption, then the full
    file name, for each), for tests.
  =========================================================================== }
function TfrmMain.RecentMenuText: String;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to FRecentItems.Count - 1 do
    Result := Result + TMenuItem(FRecentItems[i]).Caption + '|' + TMenuItem(FRecentItems[i]).Hint + ';';
end;

{ ===========================================================================
  TfrmMain.FindMessage  (procedure)
  Parameters:
    const Msg: String - the message
  Notes:
    Puts a message in the status bar.
  =========================================================================== }

{ ===========================================================================
  TfrmMain.DoFind  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The find panel replaces the library panel in the left panel until it is closed
  =========================================================================== }
procedure TfrmMain.DoFind(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  frameLibraryPanel.Visible := False;
  frameFindPanel.Visible := True;
  frameFindPanel.FocusEntry;
end;

{ ===========================================================================
  TfrmMain.CloseFindPanel  (procedure)
  Parameters:  none
  Notes:
    Close the find: the red circles go, and the library panel comes back
  =========================================================================== }
procedure TfrmMain.CloseFindPanel;
var
  i: Integer;
begin
  if (FFindDoc <> nil) and (FDocs <> nil) then
    for i := 0 to FDocs.Count - 1 do
      if FDocs[i] = FFindDoc then
        FFindDoc.View.ClearMarkers;
  FFindDoc := nil;
  SetLength(FFindHits, 0);
  frameFindPanel.ClearResults(' ');
  frameFindPanel.Visible := False;
  frameLibraryPanel.Visible := True;
end;

{ ===========================================================================
  TfrmMain.FindPanelClose  (procedure)
  Parameters:
    Sender: TObject - the panel
  Notes:
    Event handler: the find panel's red X (or Esc) was pressed, so close the find.
  =========================================================================== }
procedure TfrmMain.FindPanelClose(Sender: TObject);
begin
  CloseFindPanel;
end;

{ ===========================================================================
  TfrmMain.FindPanelFind  (procedure)
  Parameters:
    Sender: TObject - the panel
  Notes:
    Event handler: Enter or the Find button of the find panel, so search for the text in its
    entry.
  =========================================================================== }
procedure TfrmMain.FindPanelFind(Sender: TObject);
begin
  RunFindPanel(frameFindPanel.FindText);
end;

{ TinyCAD's Find (CTinyCadView::OnFindFind): every object of the design (all sheets) that mentions the text is listed as
  "<name>: <the text found>", and gets a red circle on the sheet }

{ ===========================================================================
  TfrmMain.RunFindPanel  (procedure)
  Parameters:
    const AText: String - the text to look for
  Notes:
    TinyCAD's Find: lists every object of the design (all sheets) that mentions the text, once
    each, as "name: text", puts a red circle on each, and shows how many were found. Nothing is
    chosen. A find made in another document earlier loses its circles.
  =========================================================================== }
procedure TfrmMain.RunFindPanel(const AText: String);
var
  Items: TStringList;
  Marks: array of TFindMarker;
  i: Integer;
begin
  if FDesign = nil then
    Exit;
  frameFindPanel.FindText := AText;
  if (FFindDoc <> nil) and (FFindDoc <> CurDoc) then
    CloseFindDocMarkers;
  if AText = '' then
    Exit;
  FFindDoc := CurDoc;
  FFindHits := FindObjects(FDesign, AText);
  Items := TStringList.Create;
  try
    SetLength(Marks, Length(FFindHits));
    for i := 0 to High(FFindHits) do
    begin
      Items.Add(FFindHits[i].Name + ': ' + StringReplace(StringReplace(FFindHits[i].Text, #13, '', [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
      Marks[i].Sheet := FFindHits[i].Sheet;
      Marks[i].Point := FFindHits[i].Point;
    end;
    FView.SetMarkers(Marks);
    if Length(FFindHits) = 0 then
    begin
      frameFindPanel.SetResults(Items, 'Not found');
      FindMessage('Cannot find "' + AText + '".');
    end
    else
    begin
      frameFindPanel.SetResults(Items, IntToStr(Length(FFindHits)) + ' found');
      FindMessage(IntToStr(Length(FFindHits)) + ' found.');
    end;
  finally
    Items.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.CloseFindDocMarkers  (procedure)
  Parameters:  none
  Notes:
    Take away the red circles of an earlier find in another document
  =========================================================================== }
procedure TfrmMain.CloseFindDocMarkers;
var
  i: Integer;
begin
  for i := 0 to FDocs.Count - 1 do
    if FDocs[i] = FFindDoc then
      FFindDoc.View.ClearMarkers;
  FFindDoc := nil;
end;

{ ===========================================================================
  TfrmMain.FindPanelResultSelected  (procedure)
  Parameters:
    Sender: TObject - the panel
    Index: Integer - the entry
  Notes:
    Event handler: an entry of the find list was clicked.
  =========================================================================== }
procedure TfrmMain.FindPanelResultSelected(Sender: TObject; Index: Integer);
begin
  ChooseFindResult(Index);
end;

{ ===========================================================================
  TfrmMain.ChooseFindResult  (procedure)
  Parameters:
    Index: Integer - zero-based index
  Notes:
    An entry of the list was chosen: show the sheet with the red circle of that entry, bright
    red, in the middle of the window
  =========================================================================== }
procedure TfrmMain.ChooseFindResult(Index: Integer);
var
  H: TObjectHit;
  At: Integer;
begin
  if (FFindDoc = nil) or (Index < 0) or (Index > High(FFindHits)) then
    Exit;
  At := FDocs.IndexOf(FFindDoc);
  if At < 0 then
    Exit;
  if At <> FCurrent then
    ActivateDocument(At);
  H := FFindHits[Index];
  FView.BeginTool(vtSelect);                 // (as TinyCAD does, any drawing tool is put away first)
  if H.Sheet <> FView.SheetIndex then
  begin
    tcSheetTabs.TabIndex := H.Sheet;         // as clicking that sheet's tab
    SheetTabChange(tcSheetTabs);
  end;
  FView.ClearSelection;
  FView.SelectMarker(Index);
  FView.CenterOnPoint(H.Point);
end;

{ ===========================================================================
  TfrmMain.FindMarkerClicked  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    Index: Integer - zero-based index
  Notes:
    A red circle was clicked on the sheet: its entry in the list is chosen
  =========================================================================== }
procedure TfrmMain.FindMarkerClicked(Sender: TObject; Index: Integer);
begin
  frameFindPanel.SelectResult(Index);
end;

{ ===========================================================================
  TfrmMain.FindHitsText  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    Where each red circle is, as text, for tests: the size of the window, then for each its
    sheet, its position in mm, and its place in the window.
  =========================================================================== }
function TfrmMain.FindHitsText: String;
var
  i: Integer;
  Sc: TPoint;
begin
  { where each red circle is, for tests: the size of the window, then for each its sheet, its position in mm and (for the sheet shown)
    its place in the window }
  Result := Format('%dx%d ', [FView.ClientWidth, FView.ClientHeight]);
  for i := 0 to High(FFindHits) do
  begin
    Sc := FView.DesignToScreen(FFindHits[i].Point);
    Result := Result + Format('%d:%d:%.3f:%.3f:%d:%d;', [i, FFindHits[i].Sheet, FFindHits[i].Point.x / 5, FFindHits[i].Point.y / 5, Sc.x, Sc.y], DefaultFormatSettings);
  end;
end;

{ ===========================================================================
  TfrmMain.FindPanelText  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    The find panel as text, for tests: whether it is shown, the text searched for, the count,
    which entry and circle are chosen, how many circles the view has, which document the find
    belongs to, where the close button is and which picture it shows, and the entries.
  =========================================================================== }
function TfrmMain.FindPanelText: String;
var
  i: Integer;
begin
  { the panel as text, for tests: whether it is shown, the entry and the count, the chosen entry, and the entries }
  Result := Format('shown=%d library=%d text=%s count=%s chosen=%d marker=%d markers=%d doc=%d',
    [Ord(frameFindPanel.Visible), Ord(frameLibraryPanel.Visible), frameFindPanel.FindText, frameFindPanel.lblCount.Caption,
     frameFindPanel.SelectedResult, FView.MarkerSelected, FView.MarkerCount, FDocs.IndexOf(FFindDoc)]);
  with frameFindPanel.btnClose do
    Result := Result + Format(' closebtn=%d,%d,%d,%d visible=%d image=%d panel=%dx%d', [Left, Top, Width, Height, Ord(Visible), ImageIndex,
      frameFindPanel.Width, frameFindPanel.Height]);
  for i := 0 to frameFindPanel.ResultCount - 1 do Result := Result + ' [' + frameFindPanel.ResultText(i) + ']';
end;

{ ===========================================================================
  TfrmMain.FindMessage  (procedure)
  Parameters:
    const Msg: String - the message
  Notes:
    Puts a message in the status bar.
  =========================================================================== }

{ ===========================================================================
  TfrmMain.DoCopyTo  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler (Ctrl+E): Copy to. Asks for a file name (the Design files filter, .dsn added if left
    off, asking before an existing file is replaced) and saves the selected objects there as a
    design file of their own. Nothing happens with nothing selected. The Save dialog's settings
    are put back afterwards, so Save As is not affected.
  =========================================================================== }
procedure TfrmMain.DoCopyTo(Sender: TObject);
var
  OldFilter, OldTitle, OldExt, OldName: String;
  OldOptions: TOpenOptions;
  Target: String;
begin
  if (FDesign = nil) or (FView.SelectedCount = 0) then
    Exit;       // as in TinyCAD, only with something selected
  OldFilter := SaveDlg.Filter; OldTitle := SaveDlg.Title; OldExt := SaveDlg.DefaultExt;
  OldName := SaveDlg.FileName; OldOptions := SaveDlg.Options;
  try
    SaveDlg.Title := 'Copy the selection to';
    SaveDlg.Filter := 'Design files (*.dsn)|*.dsn|All files (*.*)|*.*';
    SaveDlg.DefaultExt := 'dsn';
    SaveDlg.FileName := '';
    SaveDlg.Options := SaveDlg.Options + [ofOverwritePrompt, ofHideReadOnly];
    if not SaveDlg.Execute then
      Exit;
    Target := SaveDlg.FileName;
  finally
    SaveDlg.Filter := OldFilter; SaveDlg.Title := OldTitle; SaveDlg.DefaultExt := OldExt;
    SaveDlg.FileName := OldName; SaveDlg.Options := OldOptions;
  end;
  if ExtractFileExt(Target) = '' then
    Target := Target + '.dsn';
  CopySelectionTo(Target);
end;

{ ===========================================================================
  TfrmMain.CopySelectionTo  (function)
  Parameters:
    const AFileName: String - the file to write
  Returns:
    Integer - how many objects were written, 0 if none
  Notes:
    Copy to without the dialog: saves the selected objects of the current sheet as a design file
    and says in the status bar how many were written. If nothing is selected, or the file cannot
    be written, nothing is written (an existing file is left as it was); an error is reported
    rather than raised.
  =========================================================================== }
function TfrmMain.CopySelectionTo(const AFileName: String): Integer;
begin
  Result := 0;
  if (FDesign = nil) or (FView.SelectedCount = 0) then
    Exit;
  try
    Result := FView.CopySelectionToFile(AFileName);
  except
    on E: Exception do
    begin
      ReportProblem('Cannot write ' + AFileName + ':' + LineEnding + E.Message);
      Exit;
    end;
  end;
  if Result = 0 then
    FindMessage('There is nothing to copy: the selection holds no objects.')
  else if Result = 1 then
    FindMessage('Copied 1 object to ' + AFileName + '.')
  else
    FindMessage('Copied ' + IntToStr(Result) + ' objects to ' + AFileName + '.');
end;

{ ===========================================================================
  TfrmMain.DoImport  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler (Ctrl+I): Import. Asks for a design file (the Design files filter) and brings its
    first sheet into this sheet as a block that follows the mouse until it is placed. The Open
    dialog's settings are put back afterwards, so Open is not affected.
  =========================================================================== }
procedure TfrmMain.DoImport(Sender: TObject);
var
  OldFilter, OldTitle, OldName, Target: String;
  OldOptions: TOpenOptions;
begin
  if FDesign = nil then
    Exit;
  OldFilter := OpenDlg.Filter; OldTitle := OpenDlg.Title; OldName := OpenDlg.FileName; OldOptions := OpenDlg.Options;
  Target := '';
  try
    OpenDlg.Title := 'Import a design';
    OpenDlg.Filter := 'Design files (*.dsn)|*.dsn|All files (*.*)|*.*';
    OpenDlg.FileName := '';
    OpenDlg.Options := OpenDlg.Options - [ofAllowMultiSelect];        // one design at a time
    if OpenDlg.Execute then
      Target := OpenDlg.FileName;
  finally
    OpenDlg.Filter := OldFilter; OpenDlg.Title := OldTitle; OpenDlg.FileName := OldName; OpenDlg.Options := OldOptions;
  end;
  if Target <> '' then
    ImportDesign(Target);
end;

{ ===========================================================================
  TfrmMain.ImportDesign  (function)
  Parameters:
    const AFileName: String - the design file
  Returns:
    Integer - how many objects were read, 0 if none
  Notes:
    Import without the dialog: puts any drawing tool away and clears the selection (as TinyCAD
    does), then reads the design into this sheet as a block that follows the mouse. A file that
    cannot be opened is reported; one that is not a TinyCAD design that can be imported (not
    XML, empty) is reported and changes nothing.
  =========================================================================== }
function TfrmMain.ImportDesign(const AFileName: String): Integer;
begin
  Result := 0;
  if FDesign = nil then
    Exit;
  FView.BeginTool(vtSelect);                // (as TinyCAD does, any drawing tool is put away and the selection cleared first)
  FView.ClearSelection;
  try
    Result := FView.ImportFromFile(AFileName);
  except
    on E: Exception do
    begin
      ReportProblem('Cannot open ' + AFileName + ':' + LineEnding + E.Message);
      Exit;
    end;
  end;
  if Result = 0 then
    ReportProblem(AFileName + ' is not a TinyCAD design that can be imported.');
end;

{ ===========================================================================
  TfrmMain.DoInsertPicture  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: Insert picture. Asks for a PNG, JPEG or BMP file (the Open dialog's settings are
    put back afterwards) and inserts it as a picture that follows the mouse until it is placed.
  =========================================================================== }
procedure TfrmMain.DoInsertPicture(Sender: TObject);
var
  OldFilter, OldTitle, OldName, Target: String;
  OldOptions: TOpenOptions;
begin
  if FDesign = nil then
    Exit;
  OldFilter := OpenDlg.Filter; OldTitle := OpenDlg.Title; OldName := OpenDlg.FileName; OldOptions := OpenDlg.Options;
  Target := '';
  try
    OpenDlg.Title := 'Insert a picture';
    OpenDlg.Filter := 'Pictures (*.png;*.jpg;*.jpeg;*.jpe;*.bmp)|*.png;*.jpg;*.jpeg;*.jpe;*.bmp|All files (*.*)|*.*';
    OpenDlg.FileName := '';
    OpenDlg.Options := OpenDlg.Options - [ofAllowMultiSelect];
    if OpenDlg.Execute then
      Target := OpenDlg.FileName;
  finally
    OpenDlg.Filter := OldFilter; OpenDlg.Title := OldTitle; OpenDlg.FileName := OldName; OpenDlg.Options := OldOptions;
  end;
  if Target <> '' then
    InsertPicture(Target);
end;

{ ===========================================================================
  TfrmMain.InsertPicture  (function)
  Parameters:
    const AFileName: String - the picture file
  Returns:
    Boolean - True if the picture was inserted
  Notes:
    Insert picture without the dialog: puts any drawing tool away and clears the selection, then
    inserts the file as a picture that follows the mouse. A file that cannot be inserted (not a
    picture, missing, damaged, a Windows metafile) is reported and changes nothing.
  =========================================================================== }
function TfrmMain.InsertPicture(const AFileName: String): Boolean;
var
  Err: String;
begin
  Result := False;
  if FDesign = nil then
    Exit;
  FView.BeginTool(vtSelect);                // (any drawing tool is put away and the selection cleared first)
  FView.ClearSelection;
  try
    Result := FView.InsertPictureFile(AFileName, Err);
  except
    on E: Exception do
    begin
      ReportProblem('Cannot insert ' + AFileName + ':' + LineEnding + E.Message);
      Exit;
    end;
  end;
  if not Result then
    ReportProblem(Err);
end;

{ ===========================================================================
  The Position bar (TinyCAD's View > Show Position): the pointer's position, a snap button, a button that goes through the standard grid sizes, and the grid size and its
  units. It is brought up to date whenever the ribbon is (every change of the grid, of the snap, of the sheet or of the units goes through UpdateRibbonState).
  =========================================================================== }

{ ===========================================================================
  TfrmMain.ViewPosition  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    const Msg: String - the message
  Notes:
    The position goes to the bar when it is shown, and to the status message when it is hidden,
    so that it can always be seen somewhere.
  =========================================================================== }
procedure TfrmMain.ViewPosition(Sender: TObject; const Msg: String);
begin
  if pnlPosition.Visible then
    lblPosition.Caption := Msg
  else
    sbMainBar.Panels[1].Text := Msg;
end;

{ ===========================================================================
  TfrmMain.ShowPositionBar  (procedure)
  Parameters:
    AShow: Boolean - flag
    Keep: Boolean - flag
  Notes:
    Shows or hides the bar and brings the View menu item and the ribbon button into line with
    it.
  =========================================================================== }
procedure TfrmMain.ShowPositionBar(AShow, Keep: Boolean);
begin
  pnlPosition.Visible := AShow;
  mShowPosition.Checked := AShow;
  FShowingPosition := True;
  try
    cbViewPositionShow.Checked := AShow;      // (its OnChange is DoShowPosition: not a request now)
  finally
    FShowingPosition := False;
  end;
  miShowPositionBar.Checked := AShow;
  if AShow then
    sbMainBar.Panels[1].Text := '';
  if Keep then
  begin
    ProgramSettings.ShowPosition := AShow;
    SaveSettings;
  end;
  UpdatePositionBar;
end;

{ ===========================================================================
  TfrmMain.DoShowPosition  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (View > Show Position, the ribbon): shows the bar if it is hidden and hides it if it
    is shown. The choice is kept for the next run.
  =========================================================================== }
procedure TfrmMain.DoShowPosition(Sender: TObject);
begin
  if FShowingPosition then
    Exit;
  if Sender = cbViewPositionShow then
    ShowPositionBar(cbViewPositionShow.Checked, True)      // (the check box says what is wanted)
  else
    ShowPositionBar(not pnlPosition.Visible, True);
end;

{ ===========================================================================
  TfrmMain.ShowViewRulers  (procedure)
  Parameters:
    AShow: Boolean - flag
    Keep: Boolean - flag
  Notes:
    Turns the rulers along the top and left of the drawing area on or off and brings the View
    menu item and the ribbon's check box into line with it. They are only seen while a document
    is open (UpdateViewRulers).
  =========================================================================== }
procedure TfrmMain.ShowViewRulers(AShow, Keep: Boolean);
begin
  FRulersWanted := AShow;
  miShowViewRulers.Checked := AShow;
  FShowingRulers := True;
  try
    cbShowViewRulers.Checked := AShow;      // (its OnChange is DoShowViewRulers: not a request now)
  finally
    FShowingRulers := False;
  end;
  if Keep then
  begin
    ProgramSettings.ShowViewRulers := AShow;
    SaveSettings;
  end;
  UpdateViewRulers;
end;

{ ===========================================================================
  TfrmMain.DoShowViewRulers  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: shows the rulers if they are hidden and hides them if they are shown. The choice is
    kept for the next run.
  =========================================================================== }
procedure TfrmMain.DoShowViewRulers(Sender: TObject);
begin
  if FShowingRulers then
    Exit;
  if Sender = cbShowViewRulers then
    ShowViewRulers(cbShowViewRulers.Checked, True)      // (the check box says what is wanted)
  else
    ShowViewRulers(not FRulersWanted, True);
end;

{ ===========================================================================
  TfrmMain.UpdateViewRulers  (procedure)
  Parameters:  none
  Notes:
    Points both rulers at the current document's view and shows them if they are wanted and a
    document is open. The view gets the room that is left when they come or go and fits the page
    again if it was showing the whole page.
  =========================================================================== }
procedure TfrmMain.UpdateViewRulers;
var
  Want: Boolean;
begin
  if FRulerTop = nil then
    Exit;
  Want := FRulersWanted and (FDesign <> nil);
  FRulerTop.View := FView;
  FRulerLeft.View := FView;
  if FRulerTop.Visible <> Want then
  begin
    FRulerTop.Visible := Want;
    FRulerLeft.Visible := Want;
  end;
  FRulerTop.Sync;
  FRulerLeft.Sync;
end;

{ ===========================================================================
  TfrmMain.ArcTypeChangedByView  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The Arc tool's kind of arc changed (its menu, or the turn after each arc drawn): the in /
    out buttons of its panel show it.
  =========================================================================== }
procedure TfrmMain.ArcTypeChangedByView(Sender: TObject);
begin
  if (Sender = FView) and (FToolPanel <> nil) and (FToolOf = vtArc) then
    ShowToolPropValues;
end;

{ ===========================================================================
  TfrmMain.ViewMovedForRulers  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The rulers follow the current view's zoom, scroll and pointer; what other views do does not
    matter.
  =========================================================================== }
procedure TfrmMain.ViewMovedForRulers(Sender: TObject);
begin
  if (FRulerTop = nil) or (Sender <> FView) then
    Exit;
  FRulerTop.Sync;
  FRulerLeft.Sync;
end;

{ ===========================================================================
  TfrmMain.DoToggleGridSize  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler of the bar's grid size button (CTinyCadView::OnToggleGridSize): the sheet's grid
    goes to the next of the standard sizes (see NextGridUnits).
  =========================================================================== }
procedure TfrmMain.DoToggleGridSize(Sender: TObject);
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  FView.GridMm := NextGridUnits(FView.Sheet.Snap.Grid) / UNITS_PER_MM;
  FView.Invalidate;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.GridForAlign  (function)
  Parameters:  none
  Returns:
    Double
  Notes:
    The sheet's grid. The 1 px grid check box only changes how the dots are drawn, not the grid.
  =========================================================================== }
function TfrmMain.GridForAlign: Double;
begin
  if FView.Sheet <> nil then
    Result := FView.Sheet.Snap.Grid
  else
    Result := 0;
end;

{ ===========================================================================
  TfrmMain.ApplyOnePxGrid  (procedure)
  Parameters:
    AOn: Boolean - flag
  Notes:
    Changes only the drawing of the grid dots (they otherwise grow with the zoom), for fine work
    on wire and pin alignment. The grid spacing and snapping are not touched. Does nothing for a
    design.
  =========================================================================== }
procedure TfrmMain.ApplyOnePxGrid(AOn: Boolean);
begin
  if (not IsSymbolDoc) or (FDesign = nil) or (FView.Sheet = nil) or (CurDoc.OnePxGrid = AOn) then
    Exit;
  CurDoc.OnePxGrid := AOn;
  FView.OnePxDots := AOn;
  FView.Invalidate;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.AlignMenuOpen  (procedure)
  Parameters:  none
  Notes:
    As the sheet pop-up menu opens: Align to Grid is there only while a symbol is being edited,
    and can be used when something is selected.
  =========================================================================== }
procedure TfrmMain.AlignMenuOpen;
begin
  miAlignToGrid.Visible := IsSymbolDoc;
  miAlignToGrid.Enabled := FView.SelectedCount > 0;
end;

{ ===========================================================================
  TfrmMain.RefreshSymbolControls  (procedure)
  Parameters:  none
  Notes:
    The next functions only read or set the controls above, for the self-test script.
  =========================================================================== }
procedure TfrmMain.RefreshSymbolControls;
begin
  UpdateSymbolMenu;
end;

{ ===========================================================================
  TfrmMain.SetOnePxGridBox  (procedure)
  Parameters:
    AChecked: Boolean - flag
  Notes:
    TODO: describe.
  =========================================================================== }
procedure TfrmMain.SetOnePxGridBox(AChecked: Boolean);
begin
  UpdatePositionBar;
  if cbOnePxGrid.Enabled then
    cbOnePxGrid.Checked := AChecked;      { (its OnChange is DoOnePxGrid) }
end;

{ ===========================================================================
  TfrmMain.OnePxGridChecked  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.OnePxGridChecked: Boolean;
begin
  Result := cbOnePxGrid.Checked;
end;

{ ===========================================================================
  TfrmMain.OnePxGridEnabled  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.OnePxGridEnabled: Boolean;
begin
  Result := cbOnePxGrid.Enabled;
end;

{ ===========================================================================
  TfrmMain.AlignGridUnits  (function)
  Parameters:  none
  Returns:
    Double
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.AlignGridUnits: Double;
begin
  Result := GridForAlign;
end;

{ ===========================================================================
  TfrmMain.AlignItemVisible  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.AlignItemVisible: Boolean;
begin
  Result := miAlignToGrid.Visible;
end;

{ ===========================================================================
  TfrmMain.AlignItemEnabled  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    TODO: describe.
  =========================================================================== }
function TfrmMain.AlignItemEnabled: Boolean;
begin
  Result := miAlignToGrid.Enabled;
end;

{ ===========================================================================
  TfrmMain.DoOnePxGrid  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: draws the grid dots one pixel wide, or back to the usual size.
  =========================================================================== }
procedure TfrmMain.DoOnePxGrid(Sender: TObject);
begin
  if FUpdatingPosition then
    Exit;
  ApplyOnePxGrid(cbOnePxGrid.Checked);
end;

{ ===========================================================================
  TfrmMain.DoAlignToGrid  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler of Z-Order > Align to Grid (symbol editing): each selected object is shifted so its
    first end, or a pin's connection end, is on the nearest grid dot. Its shape is not changed.
  =========================================================================== }
procedure TfrmMain.DoAlignToGrid(Sender: TObject);
var
  N: Integer;
begin
  N := FView.AlignSelectionToGrid(GridForAlign);
  if N = 0 then
    sbMainBar.Panels[1].Text := 'Already on the grid'
  else
    sbMainBar.Panels[1].Text := Format('%d object(s) moved to the grid', [N]);
end;

{ ===========================================================================
  TfrmMain.UpdatePositionBar  (procedure)
  Parameters:  none
  Notes:
    Shows the sheet's grid size (in tenths of a millimetre or thousandths of an inch, as TinyCAD
    does) and its units, and puts the snap buttons and the Show grid button and menu item in
    line with the sheet. With no design open the bar is empty and its buttons cannot be used.
  =========================================================================== }
procedure TfrmMain.UpdatePositionBar;
var
  Have: Boolean;
  U: Integer;
begin
  Have := (FDesign <> nil) and (FView.Sheet <> nil);
  sbPosSnap.Enabled := Have;
  sbPosGridSize.Enabled := Have;
  FUpdatingPosition := True;
  try
    cbOnePxGrid.Enabled := Have and IsSymbolDoc;
    cbOnePxGrid.Checked := Have and IsSymbolDoc and CurDoc.OnePxGrid;
    FView.OnePxDots := Have and IsSymbolDoc and CurDoc.OnePxGrid;
  finally
    FUpdatingPosition := False;
  end;
  if Have then
  begin
    U := FView.Sheet.Options.Units;
    edPosGrid.Text := GridSizeText(FView.Sheet.Snap.Grid, U);
    lblPosUnits.Caption := GridSizeUnitsText(U);
    sbPosSnap.Down := FView.SnapEnabled;
    sbViewGridSnapTo.Down := FView.SnapEnabled;
    mShowGrid.Checked := FView.ShowGrid;
    sbViewGridShow.Down := FView.ShowGrid;
  end
  else
  begin
    edPosGrid.Text := '';
    lblPosUnits.Caption := GridSizeUnitsText(EditDefaults.Units);
    sbPosSnap.Down := False;
    lblPosition.Caption := ' ';
  end;
end;

{ ===========================================================================
  TfrmMain.PositionInfo  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    The position bar as text, for tests: whether it is shown, the position and grid size it
    shows with the units, the state of the snap and Show grid controls, the View menu tick and
    the ribbon button.
  =========================================================================== }
function TfrmMain.PositionInfo: String;
begin
  UpdatePositionBar;
  Result := Format('visible=%d text=[%s] grid=%s units=%s snap=%d%d grid_show=%d%d%d size_enabled=%d snap_enabled=%d menu=%d ribbon=%d status=[%s] caption=[%s]',
    [Ord(pnlPosition.Visible), lblPosition.Caption, edPosGrid.Text, lblPosUnits.Caption, Ord(sbPosSnap.Down), Ord(sbViewGridSnapTo.Down),
     Ord(mShowGrid.Checked), Ord(sbViewGridShow.Down), Ord(FView.ShowGrid), Ord(sbPosGridSize.Enabled), Ord(sbPosSnap.Enabled), Ord(mShowPosition.Checked),
     Ord(cbViewPositionShow.Checked), sbMainBar.Panels[1].Text, sbViewGridSize.Caption]);
end;

{ ===========================================================================
  Repeat Directions (TinyCAD's Options > Repeat Directions): which way names and pin numbers count when things are placed one after another. There are two choices, each
  Increment or Decrement, kept for each open design (and not saved in its file, as in TinyCAD); both start as Increment.
  =========================================================================== }

{ ===========================================================================
  TfrmMain.DoRepeatNameUp  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Repeat Directions > Name Increment): the number in the next label or text counts
    up.
  =========================================================================== }
procedure TfrmMain.DoRepeatNameUp(Sender: TObject);
begin
  if FDesign <> nil then
    FView.NameDir := 1;
  UpdateRepeatMenu;
end;

{ ===========================================================================
  TfrmMain.DoRepeatNameDown  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (Repeat Directions > Name Decrement): the number in the next label or text counts
    down.
  =========================================================================== }
procedure TfrmMain.DoRepeatNameDown(Sender: TObject);
begin
  if FDesign <> nil then
    FView.NameDir := -1;
  UpdateRepeatMenu;
end;

{ ===========================================================================
  TfrmMain.DoRepeatPinUp  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (Repeat Directions > Pin Increment): pin numbers count up as pins are placed one
    after another.
  =========================================================================== }
procedure TfrmMain.DoRepeatPinUp(Sender: TObject);
begin
  if FDesign <> nil then
    FView.PinDir := 1;
  UpdateRepeatMenu;
end;

{ ===========================================================================
  TfrmMain.DoRepeatPinDown  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (Repeat Directions > Pin Decrement): pin numbers count down as pins are placed one
    after another.
  =========================================================================== }
procedure TfrmMain.DoRepeatPinDown(Sender: TObject);
begin
  if FDesign <> nil then
    FView.PinDir := -1;
  UpdateRepeatMenu;
end;

{ ===========================================================================
  TfrmMain.UpdateRepeatMenu  (procedure)
  Parameters:  none
  Notes:
    Ticks the choices of the open design (Increment for both when no design is open, as for a
    new one), and makes the menu items unusable with no design.
  =========================================================================== }
procedure TfrmMain.UpdateRepeatMenu;
var
  N, P: Integer;
  Have: Boolean;
begin
  Have := (FDesign <> nil) and (FView <> nil);
  if Have then begin N := FView.NameDir; P := FView.PinDir; end else begin N := 1; P := 1; end;
  mRepeatNameUp.Checked := N = 1;
  mRepeatNameDown.Checked := N = -1;
  mRepeatPinUp.Checked := P = 1;
  mRepeatPinDown.Checked := P = -1;
  mRepeatNameUp.Enabled := Have;
  mRepeatNameDown.Enabled := Have;
  mRepeatPinUp.Enabled := Have;
  mRepeatPinDown.Enabled := Have;
end;

{ ===========================================================================
  TfrmMain.RepeatInfo  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    The Repeat Directions as text, for tests: the name and pin directions, which menu items are
    ticked, and whether they can be used.
  =========================================================================== }
function TfrmMain.RepeatInfo: String;
var
  N, P: Integer;
begin
  UpdateRepeatMenu;
  if (FDesign <> nil) and (FView <> nil) then begin N := FView.NameDir; P := FView.PinDir; end else begin N := 1; P := 1; end;
  Result := Format('name=%d pin=%d menu=%d%d%d%d enabled=%d', [N, P, Ord(mRepeatNameUp.Checked), Ord(mRepeatNameDown.Checked),
    Ord(mRepeatPinUp.Checked), Ord(mRepeatPinDown.Checked), Ord(mRepeatNameUp.Enabled)]);
end;

{ ===========================================================================
  TfrmMain.UseSettingsAsDefaults  (procedure)
  Parameters:  none
  Notes:
    Makes what the program has saved the start of every new design: the grid spacing, snapping
    and showing, the units and the auto drag, snap and junction settings.
  =========================================================================== }
procedure TfrmMain.UseSettingsAsDefaults;
begin
  with ProgramSettings do
  begin
    EditDefaults.ShowGrid := ShowGrid;
    EditDefaults.SnapGrid := SnapGrid;
    EditDefaults.GridMm := GridMm;
    EditDefaults.Units := Units;
    EditDefaults.AutoDrag := AutoDrag;
    EditDefaults.AutoSnap := AutoSnap;
    EditDefaults.AutoJunction := AutoJunction;
    EditDefaults.AutoSnapRange := AutoSnapRange;
  end;
end;

{ ===========================================================================
  TfrmMain.CurrentOptions  (function)
  Parameters:  none
  Returns:
    TOptionsData - the values
  Notes:
    What the Options dialog should show now: the open design's own settings, or the program's
    when no design is open.
  =========================================================================== }
function TfrmMain.CurrentOptions: TOptionsData;
begin
  Result := OptionsFromSettings;
  if (FDesign <> nil) and (FView.Sheet <> nil) then
  begin
    Result.ShowGrid := FView.ShowGrid;
    Result.SnapGrid := FView.SnapEnabled;
    Result.GridMm := FView.GridMm;
    with FView.Sheet.Options do
    begin
      Result.Units := Units;
      Result.AutoDrag := AutoDrag;
      Result.AutoSnap := AutoSnap;
      Result.AutoJunction := AutoJunction;
      Result.AutoSnapRange := AutoSnapRange;
    end;
  end;
end;

{ ===========================================================================
  TfrmMain.RefreshGridMenuCaptions  (procedure)
  Parameters:
    Units: Integer - UNITS_MM or UNITS_INCHES
  Notes:
    Writes the usual grid sizes of the grid menu in the units the design now shows lengths in.
  =========================================================================== }
procedure TfrmMain.RefreshGridMenuCaptions(Units: Integer);
var
  i: Integer;
begin
  if FGridMenu = nil then
    Exit;
  for i := 0 to Min(High(GridSizeMM), FGridMenu.Items.Count - 3) do
    FGridMenu.Items[i].Caption := LengthText(GridSizeMM[i] / 1000, Units);
end;

{ ===========================================================================
  TfrmMain.ApplyOptions  (function)
  Parameters:
    const D: TOptionsData
  Returns:
    Boolean
  Notes:
    The open design takes the values for every one of its sheets (TinyCAD applies them to the
    sheet showing; a design whose sheets differed would be confusing): the grid spacing,
    snapping and showing, the units, and the auto drag, snap and junction settings. They are
    then kept as what new designs start with (and saved in the registry), and the automatic save
    is restarted. As in TinyCAD, this does not mark the design as changed.
  =========================================================================== }
function TfrmMain.ApplyOptions(const D: TOptionsData): Boolean;
var
  i: Integer;
  Sh: TDesignSheet;
begin
  Result := False;
  if OptionsError(D) <> '' then
    Exit;
  if FDesign <> nil then
  begin
    for i := 0 to FDesign.SheetCount - 1 do
    begin
      Sh := FDesign.Sheets[i];
      Sh.Snap.Grid := D.GridMm * UNITS_PER_MM;
      Sh.Snap.GridSnap := Ord(D.SnapGrid);
      with Sh.Options do
      begin
        Units := D.Units;
        GridShow := Ord(D.ShowGrid);
        AutoDrag := D.AutoDrag;
        AutoSnap := D.AutoSnap;
        AutoJunction := D.AutoJunction;
        AutoSnapRange := D.AutoSnapRange;
      end;
    end;
    FView.ShowGrid := D.ShowGrid;
    FView.SnapEnabled := D.SnapGrid;
    FView.Invalidate;
  end;
  OptionsToSettings(D);
  UseSettingsAsDefaults;
  SaveSettings;
  SetupAutoSave;
  RefreshGridMenuCaptions(D.Units);
  RefreshAfterDocumentChange;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.OptionsApplyRequest  (procedure)
  Parameters:
    Sender: TObject - the dialog
  Notes:
    The Apply button of the Options dialog: applies the dialog's values now, if they can be
    used.
  =========================================================================== }
procedure TfrmMain.OptionsApplyRequest(Sender: TObject);
var
  D: TOptionsData;
begin
  if (Sender as TfrmOptions).ReadData(D) = '' then
    ApplyOptions(D);
end;

{ ===========================================================================
  TfrmMain.DoOptions  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Shows the Options dialog with the open design's values (or the program's, with no design
    open). OK applies them and closes; Apply applies them and leaves the dialog open; Cancel
    changes nothing.
  =========================================================================== }
procedure TfrmMain.DoOptions(Sender: TObject);
var
  F: TfrmOptions;
  D: TOptionsData;
  Src: TUserColors;
begin
  F := TfrmOptions.Create(Self);
  try
    F.LoadFromData(CurrentOptions);
    F.OnApplyRequest := @OptionsApplyRequest;
    if (FDesign <> nil) and (FView.Sheet <> nil) then
      F.LoadColors(FView.Sheet.Options.Colors)
    else
      begin
        Src := TUserColors.Create;
        try
          F.LoadColors(Src);
        finally
          Src.Free;
        end;
      end;
    if (F.ShowModal = mrOK) and (F.ReadData(D) = '') then
      begin
        ApplyOptions(D);
        ApplyColors(F);
      end;
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoColors  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    TinyCAD's Options > Colors: shows the Colors dialog with the colors of the open design (the
    program's own colors when no design is open). OK applies them.
  =========================================================================== }
procedure TfrmMain.DoColors(Sender: TObject);
{var
  F: TfrmColors;
  Src: TUserColors;}
begin
  //depreciated
{  F := TfrmColors.Create(Self);
  try
    if (FDesign <> nil) and (FView.Sheet <> nil) then F.LoadColors(FView.Sheet.Options.Colors)
    else
    begin
      Src := TUserColors.Create;
      try
        F.LoadColors(Src);
      finally
        Src.Free;
      end;
    end;
    if F.ShowModal = mrOK then ApplyColors(F);
  finally
    F.Free;
  end;     }
end;

{ ===========================================================================
  TfrmMain.ApplyColors  (procedure)
  Parameters:
    F: TfrmOptions
  Notes:
    The open design takes all the colors of the dialog for every one of its sheets (TinyCAD
    changes the sheet showing; the sheets of a design should match), and the ten colors the
    dialog lists are kept as what new designs start with, but only those that differ from the
    factory colors (the others are forgotten, so a color put back to the factory one stops being
    an override), as TinyCAD's WriteRegistry does. The two colors the dialog does not list (net
    labels and the pins of power symbols) are carried through and not kept. As in TinyCAD this
    does not mark the design as changed; the view is redrawn.
  =========================================================================== }
procedure TfrmMain.ApplyColors(F: TfrmOptions);
var
  i, k, Id: Integer;
  Factory: TUserColors;
  Ids: TColorIds;
begin
  if FDesign <> nil then
    for i := 0 to FDesign.SheetCount - 1 do
      for Id := UC_WIRE to UC_NOTETEXT_TEXT do FDesign.Sheets[i].Options.Colors.SetColor(Id, F.ColorOf(Id));
  Factory := TUserColors.Create;
  try
    Factory.Init;
    Ids := TfrmOptions.ListedIds;
    for k := 0 to High(Ids) do
      if F.ColorOf(Ids[k]) = Factory.Get(Ids[k]) then
        UserColorOverride[Ids[k]] := -1
      else
        UserColorOverride[Ids[k]] := F.ColorOf(Ids[k]);
  finally
    Factory.Free;
  end;
  SaveSettings;
  if FView <> nil then
    FView.Invalidate;
end;

{ ===========================================================================
  TfrmMain.SetupAutoSave  (procedure)
  Parameters:  none
  Notes:
    Makes the timer of the automatic save as often as the settings say (minutes), or stops it
    when they say none.
  =========================================================================== }
procedure TfrmMain.SetupAutoSave;
begin
  if FAutoSaveTimer = nil then
  begin
    FAutoSaveTimer := TTimer.Create(Self);
    FAutoSaveTimer.Enabled := False;
    FAutoSaveTimer.OnTimer := @AutoSaveTick;
  end;
  FAutoSaveTimer.Enabled := False;
  if ProgramSettings.AutoSaveMinutes > 0 then
  begin
    FAutoSaveTimer.Interval := ProgramSettings.AutoSaveMinutes * 60 * 1000;
    FAutoSaveTimer.Enabled := True;
  end;
end;

{ ===========================================================================
  TfrmMain.AutoSaveTick  (procedure)
  Parameters:
    Sender: TObject - the timer
  Notes:
    The automatic save timer ran out: saves a copy of every named design (the timer is stopped
    while it does and started again after).
  =========================================================================== }
procedure TfrmMain.AutoSaveTick(Sender: TObject);
begin
  FAutoSaveTimer.Enabled := False;           // (stopped while it saves, as TinyCAD does)
  try
    AutoSaveAll;
  finally
    if ProgramSettings.AutoSaveMinutes > 0 then
      FAutoSaveTimer.Enabled := True;
  end;
end;

{ ===========================================================================
  TfrmMain.AutoSaveAll  (function)
  Parameters:  none
  Returns:
    Integer
  Notes:
    TinyCAD's CTinyCadMultiDoc::AutoSave for every open design: one that has a file name is
    written beside it as <name>.autosave (to <name>.autosave.new first, which then replaces the
    old copy, so a failure never leaves half a copy). The design itself is untouched: its file
    name, its unsaved-changes mark and the original file are as they were. A design that has
    never been saved has nowhere to go and is left out. A failure is not reported (it must not
    interrupt the work); the design is simply left out.
  =========================================================================== }
function TfrmMain.AutoSaveAll: Integer;
var
  i: Integer;
  Target, Tmp: String;
  FS: TFileStream;
begin
  Result := 0;
  if FDocs = nil then
    Exit;
  for i := 0 to FDocs.Count - 1 do
  begin
    Target := FDocs[i].FileName;
    if Target = '' then
      Continue;
    Tmp := Target + '.autosave.new';
    try
      FS := TFileStream.Create(Tmp, fmCreate);
      try
        FDocs[i].Design.SaveToStream(FS);
      finally
        FS.Free;
      end;
      if FileExists(Target + '.autosave') then
        DeleteFile(Target + '.autosave');
      if RenameFile(Tmp, Target + '.autosave') then
        Inc(Result)
      else
        DeleteFile(Tmp);
    except
      if FileExists(Tmp) then
        DeleteFile(Tmp);
    end;
  end;
end;

{ ===========================================================================
  TfrmMain.AutoSaveInfo  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    The automatic save as text, for tests: the minutes, whether the timer runs and its interval
    in milliseconds.
  =========================================================================== }
function TfrmMain.AutoSaveInfo: String;
begin
  Result := Format('minutes=%d timer=%d interval=%d', [ProgramSettings.AutoSaveMinutes, Ord(FAutoSaveTimer.Enabled), FAutoSaveTimer.Interval]);
end;

{ ===========================================================================
  TfrmMain.FindMessage  (procedure)
  Parameters:
    const Msg: String - the message
  Notes:
    Puts a message in the status bar.
  =========================================================================== }
procedure TfrmMain.FindMessage(const Msg: String);
begin
  sbMainBar.Panels[0].Text := Msg;
end;

{ ===========================================================================
  TfrmMain.SyncFindFromDialog  (procedure)
  Parameters:  none
  Notes:
    Takes what the dialog holds as what to look for: the text, the replacement, and the Match
    case and Whole words options.
  =========================================================================== }
procedure TfrmMain.SyncFindFromDialog;
begin
  FFind.Needle := ReplaceDlg.FindText;
  FFind.Replacement := ReplaceDlg.ReplaceText;
  FFind.Options := [];
  if frMatchCase in ReplaceDlg.Options then
    Include(FFind.Options, foMatchCase);
  if frWholeWord in ReplaceDlg.Options then
    Include(FFind.Options, foWholeWord);
end;

{ ===========================================================================
  TfrmMain.ShowFound  (procedure)
  Parameters:  none
  Notes:
    Shows the occurrence that was found: switches to its sheet as clicking that sheet's tab
    would, selects the object and scrolls it into sight.
  =========================================================================== }
procedure TfrmMain.ShowFound;
var
  H: TFindHit;
begin
  H := FFind.Current;
  if H.Sheet <> FView.SheetIndex then
  begin
    tcSheetTabs.TabIndex := H.Sheet;           // as clicking that sheet's tab
    SheetTabChange(tcSheetTabs);
  end;
  FView.SelectObject(H.Obj, False);
  FView.ShowObject(H.Obj);
end;

{ ===========================================================================
  TfrmMain.FindStep  (function)
  Parameters:
    Down: Boolean - True to search forwards, False for backwards
  Returns:
    Boolean - True if something was found
  Notes:
    Finds the next (or previous) occurrence of the text in the Find and Replace dialog, shows it
    (its sheet, selected and in sight) and reports in the status bar where it is, that the
    search wrapped round, or that the text cannot be found. A drawing tool is put away first, as
    TinyCAD does.
  =========================================================================== }
function TfrmMain.FindStep(Down: Boolean): Boolean;
var
  H: TFindHit;
begin
  Result := False;
  if (FDesign = nil) or (FFind.Needle = '') then
    Exit;
  FView.BeginTool(vtSelect);                  // (as TinyCAD does, a drawing tool is put away first)
  if FFind.FindNext(FDesign, Down, FView.SheetIndex) then
  begin
    ShowFound;
    H := FFind.Current;
    if FFind.Wrapped then
    begin
      if Down then
        FindMessage('Reached the end of the design: carried on from the start.')
      else
        FindMessage('Reached the start of the design: carried on from the end.');
    end
    else
      FindMessage('Found in ' + SlotName(H.Obj, H.Slot) + ': ' + StringReplace(SlotText(H.Obj, H.Slot), #10, ' ', [rfReplaceAll]));
    Result := True;
  end
  else
    FindMessage('Cannot find "' + FFind.Needle + '".');
end;

{ ===========================================================================
  TfrmMain.ReplaceDlgFind  (procedure)
  Parameters:
    Sender: TObject - the dialog
  Notes:
    Event handler of the dialog's Find Next button: takes what the dialog holds and finds the
    next occurrence in the direction it says.
  =========================================================================== }
procedure TfrmMain.ReplaceDlgFind(Sender: TObject);
begin
  SyncFindFromDialog;
  FindStep(frDown in ReplaceDlg.Options);
end;

{ ===========================================================================
  TfrmMain.ReplaceDlgReplace  (procedure)
  Parameters:
    Sender: TObject - the dialog
  Notes:
    Event handler of the dialog's Replace and Replace All buttons. Replace All changes every
    occurrence in the whole design as one undo step (Replace all) and says how many. Replace
    changes the occurrence found last, if there is one and it is still there, as one undo step
    (Replace), then finds the next.
  =========================================================================== }
procedure TfrmMain.ReplaceDlgReplace(Sender: TObject);
var
  N, Objs: Integer;
  Done: Boolean;
begin
  if FDesign = nil then
    Exit;
  SyncFindFromDialog;
  if FFind.Needle = '' then
    Exit;
  FView.BeginTool(vtSelect);
  if frReplaceAll in ReplaceDlg.Options then
  begin
    FView.BeginChange('Replace all');
    N := FFind.ReplaceAll(FDesign, Objs);
    FView.CommitChange(N > 0);
    if N = 0 then
      FindMessage('Cannot find "' + FFind.Needle + '".')
    else if N = 1 then
      FindMessage('Replaced 1 occurrence.')
    else
      FindMessage('Replaced ' + IntToStr(N) + ' occurrences in ' + IntToStr(Objs) + ' objects.');
  end
  else
  begin
    { Replace: the occurrence found last is replaced (if there is one and it is still there), then the next is found }
    Done := False;
    if FFind.HasCurrent then
    begin
      FView.BeginChange('Replace');
      Done := FFind.ReplaceCurrent(FDesign);
      if Done then
        FDesign.Sheets[FFind.Current.Sheet].UpdateLayout;
      FView.CommitChange(Done);
    end;
    FindStep(frDown in ReplaceDlg.Options);
  end;
end;

{ ===========================================================================
  TfrmMain.ReplaceDlgClose  (procedure)
  Parameters:
    Sender: TObject - the dialog
  Notes:
    Event handler: the Find and Replace dialog was closed.
  =========================================================================== }
procedure TfrmMain.ReplaceDlgClose(Sender: TObject);
begin
  FFindOpen := False;
end;

{ ===========================================================================
  TfrmMain.DoFindReplace  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler (Ctrl+F, Ctrl+H): opens the Find and Replace dialog (the ReplaceDlg component). The
    dialog's "Search entire file" box is hidden: a search always covers every sheet and wraps
    round.
  =========================================================================== }
procedure TfrmMain.DoFindReplace(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  if not FFindOpen then
  begin
    FFindOpen := True;
    { a search always covers every sheet and wraps round, so the dialog's "Search entire file" box has no meaning here }
    ReplaceDlg.Options := ReplaceDlg.Options + [frHideEntireScope];
    ReplaceDlg.Execute;
  end;
end;

{ ===========================================================================
  TfrmMain.DoFindNext  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler (F3): finds the next occurrence of the text last put in the dialog; if there is none
    yet the dialog is opened.
  =========================================================================== }
procedure TfrmMain.DoFindNext(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  if ReplaceDlg.FindText = '' then
  begin
    DoFindReplace(Sender);        // nothing to look for yet: ask
    Exit;
  end;
  SyncFindFromDialog;
  FindStep(True);
end;

{ ===========================================================================
  TfrmMain.DoFindPrevious  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler (Shift+F3): finds the previous occurrence of the text last put in the dialog; if
    there is none yet the dialog is opened.
  =========================================================================== }
procedure TfrmMain.DoFindPrevious(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  if ReplaceDlg.FindText = '' then
  begin
    DoFindReplace(Sender);
    Exit;
  end;
  SyncFindFromDialog;
  FindStep(False);
end;

{ ===========================================================================
  TfrmMain.FindInfoText  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    Where the last search stands, as text: the sheet shown, how many objects are selected, the
    place found (sheet, object, text, offset, length), whether the search wrapped, the selected
    object's class and the text found, and the status bar message (for tests).
  =========================================================================== }
function TfrmMain.FindInfoText: String;
var
  H: TFindHit;
  Cls, Txt: String;
begin
  Cls := '-';
  Txt := '';
  if (FView <> nil) and (FView.SelectedCount > 0) then
    Cls := FView.SelectedObject(0).ClassName;
  if FFind.HasCurrent then
  begin
    H := FFind.Current;
    Txt := StringReplace(SlotText(H.Obj, H.Slot), #10, '\n', [rfReplaceAll]);
    Result := Format('sheet=%d sel=%d hit=%d:%d:%d:%d:%d wrapped=%d class=%s text=%s msg=%s',
      [FView.SheetIndex, FView.SelectedCount, H.Sheet, H.ObjIndex, H.Slot, H.Offset, H.Len, Ord(FFind.Wrapped), Cls, Txt, sbMainBar.Panels[0].Text]);
  end
  else
    Result := Format('sheet=%d sel=%d hit=none wrapped=0 class=%s text= msg=%s', [FView.SheetIndex, FView.SelectedCount, Cls, sbMainBar.Panels[0].Text]);
end;

{ ===========================================================================
  TfrmMain.DoCloseDocument  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler (Window menu, Ctrl+W, ribbon, pop-up menu): closes the current document, asking
    about unsaved changes.
  =========================================================================== }
procedure TfrmMain.DoCloseDocument(Sender: TObject);
begin
  CloseDocument(FCurrent, True);
end;

{ ===========================================================================
  TfrmMain.DoCloseAllDocuments  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler: closes every document one by one, from the last, asking about unsaved changes; it
    stops if the user cancels.
  =========================================================================== }
procedure TfrmMain.DoCloseAllDocuments(Sender: TObject);
begin
  while FDocs.Count > 0 do
    if not CloseDocument(FDocs.Count - 1, True) then
      Exit;
end;

{ ===========================================================================
  TfrmMain.DoNextDocument  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler (Ctrl+Tab): shows the next document, going round to the first after the last.
  =========================================================================== }
procedure TfrmMain.DoNextDocument(Sender: TObject);
begin
  if FDocs.Count > 1 then
    ActivateDocument((FCurrent + 1) mod FDocs.Count);
end;

{ ===========================================================================
  TfrmMain.DoPrevDocument  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (Ctrl+Shift+Tab): shows the previous document, going round to the last from the
    first.
  =========================================================================== }
procedure TfrmMain.DoPrevDocument(Sender: TObject);
begin
  if FDocs.Count > 1 then
    ActivateDocument((FCurrent + FDocs.Count - 1) mod FDocs.Count);
end;

{ ===========================================================================
  TfrmMain.DoWindowItem  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler: a document entry of the Window menu was chosen, so show that document (its position
    is in the item's Tag).
  =========================================================================== }
procedure TfrmMain.DoWindowItem(Sender: TObject);
begin
  ActivateDocument((Sender as TMenuItem).Tag);
end;

{ ===========================================================================
  TfrmMain.IsSymbolDoc  (function)
  Parameters:  none
  Returns:
    Boolean - True if the current document is a library symbol being edited
  Notes:
    Tells a symbol being edited from a design.
  =========================================================================== }
function TfrmMain.IsSymbolDoc: Boolean;
begin
  Result := (CurDoc <> nil) and (CurDoc.Symbol <> nil);
end;

{ ===========================================================================
  TfrmMain.SheetTabCaption  (function)
  Parameters:
    Index: Integer - the sheet
  Returns:
    String - the text of its tab
  Notes:
    A sheet's name, or "Sheet N"; the sheets of a symbol with a drawing for each part are "Part
    A", "Part B" and so on.
  =========================================================================== }
function TfrmMain.SheetTabCaption(Index: Integer): String;
begin
  if IsSymbolDoc then
    Result := 'Part ' + Chr(Ord('A') + Index)
  else if FDesign.Sheets[Index].SheetName <> '' then
    Result := FDesign.Sheets[Index].SheetName
  else
    Result := 'Sheet ' + IntToStr(Index + 1);
end;

{ ===========================================================================
  TfrmMain.SymbolSheetsLocked  (function)
  Parameters:  none
  Returns:
    Boolean - True if the sheets cannot be changed (a symbol is being edited)
  Notes:
    The sheets of a symbol are its parts, changed with Parts per Package only; says so in the
    status bar.
  =========================================================================== }
function TfrmMain.SymbolSheetsLocked: Boolean;
begin
  Result := IsSymbolDoc;
  if Result then
    sbMainBar.Panels[0].Text := 'The sheets of a symbol are its parts: use Library > Parts per Package';
end;

{ ===========================================================================
  TfrmMain.RebuildSheetTabs  (procedure)
  Parameters:  none
  Notes:
    Rebuilds the sheet tabs from the sheets of the current document (a name, or "Sheet N"),
    followed by the + tab that adds a sheet, and selects the tab of the sheet being shown. The
    tabs are hidden while no document is open.
  =========================================================================== }
procedure TfrmMain.RebuildSheetTabs;
var
  i: Integer;
begin
  tcSheetTabs.Tabs.Clear;
  if FDesign <> nil then
  begin
    for i := 0 to FDesign.SheetCount - 1 do tcSheetTabs.Tabs.Add(SheetTabCaption(i));
    if not IsSymbolDoc then
      tcSheetTabs.Tabs.Add(ADD_SHEET_TAB);          // the last tab adds a sheet (a symbol has the sheets of its parts only)
    tcSheetTabs.TabIndex := Min(FView.SheetIndex, FDesign.SheetCount - 1);
  end;
  tcSheetTabs.Visible := (FDesign <> nil) and ((not IsSymbolDoc) or (FDesign.SheetCount > 1));
end;

{ ===========================================================================
  TfrmMain.UpdateFormTitle  (procedure)
  Parameters:
    NewTitle: string = '' - text to show instead of the file name; empty to work it out from the
       document
  Notes:
    Sets the window title: "Schematic - [file name]" (Untitled for an unsaved document, a * when
    modified), or just the application name when no document is open. A non-empty NewTitle is
    shown as given.
  =========================================================================== }
procedure TfrmMain.UpdateFormTitle(NewTitle: string = '');
var
  N: String;
begin
  if length(NewTitle) = 0 then
    begin
      if FDesign = nil then
        N := '' //'(no document)'
      else if IsSymbolDoc then
        N := CurDoc.DisplayName
      else if (FFileName = '') and (CurDoc.ConvertedFrom <> '') then
        N := CurDoc.DisplayName
      else if FFileName = '' then
        N := 'Untitled'
      else
        N := ExtractFileName(FFileName);
      if FModified then
        N := N + ' *';
      if length(n) > 0 then
        Caption := lAppName + ' - [' + N + ']'
      else
        Caption := lAppName;
    end
  else
    Caption := lAppName + ' - [' + NewTitle + ']';
end;

{ ===========================================================================
  TfrmMain.UpdatePaperStatus  (procedure)
  Parameters:  none
  Notes:
    Shows the current sheet's paper size in the status bar.
  =========================================================================== }
procedure TfrmMain.UpdatePaperStatus;
begin
  UpdateZoomDisplay;
  if FView.Sheet <> nil then
    sbMainBar.Panels[2].Text := DescribePage(FView.Sheet.Details.PageWidth, FView.Sheet.Details.PageHeight)
  else
    sbMainBar.Panels[2].Text := '';
end;

{ ===========================================================================
  TfrmMain.ConfirmCloseDocument  (function)
  Parameters:
    Index: Integer - position in the list of documents
  Returns:
    Boolean - True if it may be closed
  Notes:
    Asks whether to save a document before it is closed, when it has unsaved changes: Yes saves
    it (and the close goes on only if the save happened), No discards, Cancel stops. The
    document is brought to the front first so the user can see which one it is.
  =========================================================================== }
function TfrmMain.ConfirmCloseDocument(Index: Integer): Boolean;
var
  R: Integer;
begin
  Result := True;
  if (Index < 0) or (Index >= FDocs.Count) or (not FDocs[Index].Modified) then
    Exit;
  ActivateDocument(Index);        // so the user sees which document it is, and Save acts on it
  R := MessageDlg(lAppName, 'Save changes to ' + FDocs[Index].DisplayName + '?', mtConfirmation, [mbYes, mbNo, mbCancel], 0);
  case R of
    mrYes: begin DoSave(nil); Result := not FDocs[Index].Modified; end;
    mrNo: Result := True;
  else
    Result := False;
  end;
end;

{ ===========================================================================
  TfrmMain.OpenDesignFile  (procedure)
  Parameters:
    const FileName: String - path of the design
  Notes:
    Opens a design file as a new document. A file that is already open is just shown instead of
    being opened twice. Errors are raised.
  =========================================================================== }
procedure TfrmMain.OpenDesignFile(const FileName: String);
var
  D: TDesignFile;
  Doc: TDocument;
  Full, Msg: String;
  At: Integer;
begin
  Full := ExpandFileName(FileName);
  At := FDocs.IndexOfFile(Full);
  if At >= 0 then
  begin
    ActivateDocument(At);          // already open: just show it
    NoteFileUsed(Full);            // (and it moves to the top of the recent files)
    Exit;
  end;
  D := TDesignFile.Create;
  try
    D.AllowEmptySheets := True;
    LegacySymbolFinder := @frameLibraryPanel.FindSymbolByName;  // (the oldest binary files store symbols by name)
    D.LoadFromFile(Full);
    D.AssignIds;
  except
    D.Free;
    raise;
  end;
  if D.LoadedLegacy then
  begin
    { an old binary design is a conversion: it opens as a new, unsaved document that remembers where it came from, so that
      Save cannot write the new format over the original (Save As starts from the original's name with "(converted)") }
    Doc := AddDocument(D, '');
    Doc.ConvertedFrom := Full;
    Doc.Modified := True;
    UpdateDocTabs;
    Msg := 'Read the old binary design ' + ExtractFileName(Full) + ': use Save As to keep it in the current format';
    if D.LoadNote <> '' then
      Msg := Msg + '. ' + D.LoadNote;
    sbMainBar.Panels[0].Text := Msg;
    Exit;
  end;
  AddDocument(D, Full);
  NoteFileUsed(Full);
end;

{ ===========================================================================
  TfrmMain.NewDesignWith  (procedure)
  Parameters:
    const PaperName: String - name from the paper table
    Landscape: Boolean - orientation
  Notes:
    Creates a new document with a paper size without showing the dialog (used by scripts).
  =========================================================================== }
procedure TfrmMain.NewDesignWith(const PaperName: String; Landscape: Boolean);
var
  F: TfrmNewDoc;
  D: TDesignFile;
begin
  F := TfrmNewDoc.Create(Self);
  try
    F.SelectPaper(PaperName, Landscape);
    D := F.BuildDesign;
  finally
    F.Free;
  end;
  AddDocument(D, '');
end;

{ ===========================================================================
  TfrmMain.OpenLibraryFile  (procedure)
  Parameters:
    const FileName: String - path of the .TCLib
  Notes:
    Opens a symbol library in the library panel.
  =========================================================================== }
procedure TfrmMain.OpenLibraryFile(const FileName: String);
begin
  frameLibraryPanel.OpenLibrary(FileName);
end;

{ ===========================================================================
  TfrmMain.InsertLadderMm  (function)
  Parameters:
    X1: Double - left, mm
    Y1: Double - top, mm
    X2: Double - right, mm
    Y2: Double - bottom, mm
  Returns:
    TDrawLadder - the new ladder, or nil if no document is open
  Notes:
    Adds a ladder to the current sheet from a rectangle given in millimetres, as one undo step.
  =========================================================================== }
function TfrmMain.InsertLadderMm(X1, Y1, X2, Y2: Double): TDrawLadder;
begin
  Result := nil;
  if FView.Sheet = nil then
    Exit;
  FView.BeginChange('Add ladder');
  Result := TDrawLadder.Create(FView.Sheet.Options);
  Result.PointA := DPoint(Min(X1, X2) * UNITS_PER_MM, Min(Y1, Y2) * UNITS_PER_MM);
  Result.PointB := DPoint(Max(X1, X2) * UNITS_PER_MM, Max(Y1, Y2) * UNITS_PER_MM);
  Result.Id := FDesign.NextObjectId;
  FView.Sheet.Drawing.Add(Result);
  FView.CommitChange(True);
end;

{ ===========================================================================
  TfrmMain.PlaceLibraryRow  (procedure)
  Parameters:
    Row: Integer - row in the library list
    Xmm: Double - x position, mm
    Ymm: Double - y position, mm
  Notes:
    Selects a library row and places the symbol with a click at a position (used by scripts).
  =========================================================================== }
procedure TfrmMain.PlaceLibraryRow(Row: Integer; Xmm, Ymm: Double);
begin
  frameLibraryPanel.SelectRow(Row);
  frameLibraryPanel.PlaceSelected;
  FView.ClickAt(FView.DesignToScreen(DPoint(Xmm * UNITS_PER_MM, Ymm * UNITS_PER_MM)).x,
                FView.DesignToScreen(DPoint(Xmm * UNITS_PER_MM, Ymm * UNITS_PER_MM)).y, []);
end;

{ ------------------------------------------------------------------ handlers }

{ ===========================================================================
  TfrmMain.DoNew  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: shows the New Document dialog and opens the new design as an extra document;
    the others stay open.
  =========================================================================== }
procedure TfrmMain.DoNew(Sender: TObject);
var
  F: TfrmNewDoc;
begin
  F := TfrmNewDoc.Create(Self);
  try
    if (F.ShowModal = mrOK) then
    begin
      F.RememberChoice;
      AddDocument(F.BuildDesign, '');
    end;
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoOpen  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: lets the user pick one or more .dsn files and opens each as a document of its
    own (one that is already open is shown instead). A file that cannot be read is reported and
    the others still open.
  =========================================================================== }
procedure TfrmMain.DoOpen(Sender: TObject);
var
  i: Integer;
begin
  OpenDlg.Filter := 'TinyCAD designs (*.dsn)|*.dsn;*.DSN|All files|*.*';
  OpenDlg.Options := OpenDlg.Options + [ofAllowMultiSelect];      // several designs can be opened at once
  try
    if OpenDlg.Execute then
      for i := 0 to OpenDlg.Files.Count - 1 do
      try
        OpenDesignFile(OpenDlg.Files[i]);
      except
        on E: Exception do MessageDlg(lAppName, 'Cannot open ' + OpenDlg.Files[i] + ':'#10 + E.Message, mtError, [mbOK], 0);
      end;
  finally
    OpenDlg.Options := OpenDlg.Options - [ofAllowMultiSelect];
  end;
end;

{ ===========================================================================
  TfrmMain.DoSave  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: saves to the current file, or asks for a name if untitled.
  =========================================================================== }
procedure TfrmMain.DoSave(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  if IsSymbolDoc then begin DoStoreSymbol(Sender); Exit; end;       // a symbol is stored in its library
  if FFileName = '' then
    DoSaveAs(Sender)
  else
  try
    FDesign.SaveToFile(FFileName);
    FModified := False;
    UpdateFormTitle;
    NoteFileUsed(FFileName);
  except
    on E: Exception do MessageDlg(lAppName, 'Cannot save the file:'#10 + E.Message, mtError, [mbOK], 0);
  end;
end;

{ ===========================================================================
  Save All, and the designs that were open (additions: TinyCAD has neither; its own SaveAll is only the helper of the automatic save)
  =========================================================================== }

{ ===========================================================================
  TfrmMain.SaveAllDocuments  (function)
  Parameters:
    AskNames: Boolean - flag
    out Skipped: Integer - whole number (out: set by the call)
    out FailedNames: String - text (out: set by the call)
  Returns:
    Integer
  Notes:
    Saves every open design that has unsaved changes, to its own file, one after another; a
    design that cannot be written does not stop the others. The design that was showing is
    showing again afterwards. A design without changes is not written again.
  =========================================================================== }
function TfrmMain.SaveAllDocuments(AskNames: Boolean; out Skipped: Integer; out FailedNames: String): Integer;
var
  i, Keep: Integer;
  StoreMsg: String;
begin
  Result := 0;
  Skipped := 0;
  FailedNames := '';
  Keep := FCurrent;
  for i := 0 to FDocs.Count - 1 do
    if FDocs[i].Modified then
    begin
      if FDocs[i].Symbol <> nil then
      begin
        { a symbol is stored in its library, as it is (names and attributes as they are now) }
        if StoreSymbolDoc(FDocs[i], StoreMsg) then
          Inc(Result) else begin Inc(Skipped); FailedNames := FailedNames + FDocs[i].DisplayName + #10; end;
      end
      else if FDocs[i].FileName = '' then
      begin
        if AskNames then
        begin
          ActivateDocument(i);
          DoSaveAs(nil);
          if not FDocs[i].Modified then
            Inc(Result)
          else
            Inc(Skipped);
        end
        else
          Inc(Skipped);
      end
      else
        try
          FDocs[i].Design.SaveToFile(FDocs[i].FileName);
          FDocs[i].Modified := False;
          NoteFileUsed(FDocs[i].FileName);
          Inc(Result);
        except
          FailedNames := FailedNames + FDocs[i].FileName + #10;
        end;
    end;
  if (Keep >= 0) and (Keep < FDocs.Count) then
    ActivateDocument(Keep);
  UpdateDocTabs;
  UpdateFormTitle;
end;

{ ===========================================================================
  TfrmMain.DoSaveAll  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (File > Save All, Ctrl+Shift+S, the ribbon): saves every design that has unsaved
    changes. A design with no file name is asked for one; if some could not be written they are
    named in one message.
  =========================================================================== }
procedure TfrmMain.DoSaveAll(Sender: TObject);
var
  Skipped: Integer;
  Failed: String;
begin
  if FDocs.Count = 0 then
    Exit;
  SaveAllDocuments(True, Skipped, Failed);
  if Failed <> '' then
    MessageDlg(lAppName, 'These could not be saved:'#10 + Failed, mtError, [mbOK], 0);
end;

{ ===========================================================================
  TfrmMain.DoPartsList  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > Create Parts List): drops any drawing tool, shows the Save a Parts List
    dialog and, on Export, writes the list of the current design. The choices are remembered
    when Export is pressed, whether or not the file could be written.
  =========================================================================== }
procedure TfrmMain.DoPartsList(Sender: TObject);
var
  F: TfrmPartsList;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  FView.CancelTool;
  F := TfrmPartsList.Create(Self);
  try
    F.LoadFromSettings(GetFileName);
    if F.ShowModal <> mrOK then
      Exit;
    F.KeepInSettings;
    SaveSettings;
    WritePartsList(F.FileName, F.Options);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoNetList  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > Create PCB Net List): drops any drawing tool, checks the design rules
    (the Design Markers window opens when there are errors), shows the PCB Export dialog and, on
    Export, writes the netlist of the current design. The choices are remembered when Export is
    pressed, whether or not the file could be written.
  =========================================================================== }
procedure TfrmMain.DoNetList(Sender: TObject);
var
  F: TfrmNetlist;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F := BeginNetList;
  try
    if F.ShowModal <> mrOK then
      Exit;
    ExportNetList(F);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  AskFileToWrite  (function)
  Parameters:
    ADlg: TSaveDialog
    const ATitle: String - text
    const AFilter: String - text
    const ADefExt: String - text
    const AName: String - the name
  Returns:
    String
  Notes:
    TinyCAD's CFileDialog for a file to write (no question about replacing a file, as TinyCAD
    asks none here).
  =========================================================================== }
function AskFileToWrite(ADlg: TSaveDialog; const ATitle, AFilter, ADefExt, AName: String): String;
var
  OldFilter, OldTitle, OldExt, OldName: String;
  OldOptions: TOpenOptions;
begin
  Result := '';
  OldFilter := ADlg.Filter; OldTitle := ADlg.Title; OldExt := ADlg.DefaultExt;
  OldName := ADlg.FileName; OldOptions := ADlg.Options;
  try
    ADlg.Title := ATitle;
    ADlg.Filter := AFilter;
    ADlg.DefaultExt := ADefExt;
    ADlg.FileName := AName;
    ADlg.Options := ADlg.Options + [ofHideReadOnly] - [ofOverwritePrompt];
    if ADlg.Execute then
      Result := ADlg.FileName;
  finally
    ADlg.Filter := OldFilter; ADlg.Title := OldTitle; ADlg.DefaultExt := OldExt;
    ADlg.FileName := OldName; ADlg.Options := OldOptions;
  end;
end;

{ ===========================================================================
  SaveTextFile  (function)
  Parameters:
    const AFileName: String - the file
    const AText: String - what to put in it
  Returns:
    Boolean
  Notes:
    Writes a text to a file, replacing it; False if the file cannot be written.
  =========================================================================== }
function SaveTextFile(const AFileName, AText: String): Boolean;
var
  FS: TFileStream;
begin
  Result := False;
  try
    FS := TFileStream.Create(AFileName, fmCreate);
    try
      if AText <> '' then
        FS.WriteBuffer(AText[1], Length(AText));
    finally
      FS.Free;
    end;
    Result := True;
  except
    on E: Exception do Result := False;
  end;
end;

{ ===========================================================================
  TfrmMain.SpiceProposedName  (function)
  Parameters:  none
  Returns:
    String
  Notes:
    The name the Create Spice Net List dialog proposes: the design's name with .net, or
    output.net for a design with no dot in its name.
  =========================================================================== }
function TfrmMain.SpiceProposedName: String;
begin
  Result := SpiceDefaultFileName(GetFileName);
end;

{ ===========================================================================
  TfrmMain.VhdlProposedName  (function)
  Parameters:  none
  Returns:
    String
  Notes:
    The name the Create VHDL file dialog proposes: the design's name with .vhd, or output.vhd
    for a design with no dot in its name.
  =========================================================================== }
function TfrmMain.VhdlProposedName: String;
begin
  Result := VhdlDefaultFileName(GetFileName);
end;

{ ===========================================================================
  TfrmMain.DoSpiceNetList  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > Create Spice Net List): drops any drawing tool, checks the design rules,
    asks for the file and writes the SPICE netlist of the current design. TinyCAD opens the file
    in an editor afterwards (not done here).
  =========================================================================== }
procedure TfrmMain.DoSpiceNetList(Sender: TObject);
var
  Target: String;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  Target := AskFileToWrite(SaveDlg, 'Create Spice Net List', 'SPICE (*.net)|*.net|All files (*.*)|*.*', 'net', BeginSpice);
  if Target = '' then
    Exit;
  ExportSpice(Target);
end;

{ ===========================================================================
  TfrmMain.DoVhdlFile  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > Create VHDL file): as DoSpiceNetList, for the VHDL file (the check made
    first is VHDL's own set of design rules).
  =========================================================================== }
procedure TfrmMain.DoVhdlFile(Sender: TObject);
var
  Target: String;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  Target := AskFileToWrite(SaveDlg, 'Create VHDL file', 'VHDL (*.vhd)|*.vhd|All files (*.*)|*.*', 'vhd', BeginVhdl);
  if Target = '' then
    Exit;
  ExportVhdl(Target);
end;

{ ===========================================================================
  TfrmMain.ExportSpice  (function)
  Parameters:
    const AFileName: String - path of the file
  Returns:
    Boolean
  Notes:
    WriteSpiceFile: the netlist goes to the file and a list of the problems found to the file's
    name with .txt. A file that cannot be written gives a message and nothing else happens (the
    netlist file is opened first; the error file is only made after it). When problems were
    found a message says how many and where they are listed (TinyCAD opens the list in an
    editor).
  =========================================================================== }
function TfrmMain.ExportSpice(const AFileName: String): Boolean;
var
  Listing, ErrText, ErrFile: String;
  ErrCount: Integer;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  Listing := SpiceText(FDesign, GetFileName, SpiceStamp(Now), LineEnding, ErrText, ErrCount);
  if not SaveTextFile(AFileName, Listing) then
  begin
    ReportProblem('Cannot write the net list file.  Please try again with a different filename.');
    Exit;
  end;
  ErrFile := SpiceErrorFileName(AFileName);
  if not SaveTextFile(ErrFile, ErrText) then
  begin
    ReportProblem('Cannot write the net list file.  Please try again with a different filename.');
    Exit;
  end;
  if ErrCount > 0 then
  begin
    if ErrCount = 1 then
      ReportProblem('1 error was found while making the Spice net list.  It is listed in ' + ErrFile)
    else
      ReportProblem(IntToStr(ErrCount) + ' errors were found while making the Spice net list.  They are listed in ' + ErrFile);
  end;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.ExportVhdl  (function)
  Parameters:
    const AFileName: String - path of the file
  Returns:
    Boolean
  Notes:
    WriteVHDLFile. A file that cannot be written gives a message and nothing else happens.
  =========================================================================== }
function TfrmMain.ExportVhdl(const AFileName: String): Boolean;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if not SaveTextFile(AFileName, VhdlText(FDesign, AFileName, LineEnding)) then
  begin
    ReportProblem('Cannot write the net list file.  Please try again with a different filename.');
    Exit;
  end;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.BeginErcDialog  (function)
  Parameters:  none
  Returns:
    TfrmErcOptions - the dialog, filled with the choices kept; the caller shows it and frees it
  Notes:
    The start of Special > Check Design Rules (CTinyCadView::OnSpecialCheck): any drawing tool
    is put away and the dialog gets the checks that are on (the registry WORD "ERC").
  =========================================================================== }
function TfrmMain.BeginErcDialog: TfrmErcOptions;
begin
  FView.CancelTool;
  Result := TfrmErcOptions.Create(Self);
  Result.LoadFromSettings;
end;

{ ===========================================================================
  TfrmMain.FinishErcDialog  (function)
  Parameters:
    F: TfrmErcOptions - the dialog, after Check was pressed
    Vhdl: Boolean - True for the VHDL check
  Returns:
    Integer - the number of errors found
  Notes:
    What Check does: the choices are kept, then the check runs and its list is shown.
  =========================================================================== }
function TfrmMain.FinishErcDialog(F: TfrmErcOptions; Vhdl: Boolean): Integer;
begin
  F.KeepInSettings;
  SaveSettings;
  Result := RunCheck(Vhdl, True);
end;

{ ===========================================================================
  TfrmMain.DoCheckRules  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > Check Design Rules): shows the options and, on Check, runs the check.
  =========================================================================== }
procedure TfrmMain.DoCheckRules(Sender: TObject);
var
  F: TfrmErcOptions;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F := BeginErcDialog;
  try
    if F.ShowModal <> mrOK then
      Exit;
    FinishErcDialog(F, False);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoVhdlCheckRules  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > VHDL Check Design Rules): as DoCheckRules, for the VHDL check.
  =========================================================================== }
procedure TfrmMain.DoVhdlCheckRules(Sender: TObject);
var
  F: TfrmErcOptions;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F := BeginErcDialog;
  try
    if F.ShowModal <> mrOK then
      Exit;
    FinishErcDialog(F, True);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.RunCheck  (function)
  Parameters:
    Vhdl: Boolean - True for the VHDL check
    AlwaysShow: Boolean - True to show the list even when nothing was found
  Returns:
    Integer - the number of errors
  Notes:
    DoSpecialCheck / DoSpecialVHDLCheck of the current design: the markers of an earlier check
    are taken away, the check puts its markers on the sheets and the Design Markers window shows
    the lines when there are errors or AlwaysShow (then with the line "No errors were found").
    When nothing is to be shown an open window for this design is closed (TinyCAD would leave
    the earlier list there). The checks that are on are the ones kept in the settings.
  =========================================================================== }
function TfrmMain.RunCheck(Vhdl, AlwaysShow: Boolean): Integer;
var
  Msgs: TStringList;
  Doc: TDocument;
begin
  Result := 0;
  Doc := GetCurDoc;
  if (Doc = nil) or (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  FView.CancelTool;
  if (FErcDoc <> nil) and (FErcDoc <> Doc) then
    CloseErcWindow(True);
  FView.ClearSelection;                  // (the markers it may hold are about to be replaced)
  Msgs := TStringList.Create;
  try
    Result := RunErc(FDesign, ErcOptionsFromWord(Word(ProgramSettings.ErcWord)), Vhdl, AlwaysShow, Msgs);
    if (Result > 0) or AlwaysShow then
      ShowErcList(Doc, Msgs)
    else if FErcDoc = Doc then
      CloseErcWindow(False);
    FView.Invalidate;
  finally
    Msgs.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.ShowErcList  (procedure)
  Parameters:
    ADoc: TDocument - the document the markers are in
    Lines: TStrings - the lines of the result
  Notes:
    Opens the Design Markers window (or reuses it) with the lines (CDlgERCListBox::Open).
  =========================================================================== }
procedure TfrmMain.ShowErcList(ADoc: TDocument; Lines: TStrings);
begin
  if FErcForm = nil then
  begin
    FErcForm := TfrmErcList.Create(Self);
    FErcForm.PopupParent := Self;
    FErcForm.OnItemChosen := @ErcItemChosen;
    FErcForm.OnRecheck := @ErcRecheck;
    FErcForm.OnCloseRequest := @ErcCloseRequest;
    FErcForm.OnPcbNetlist := @ErcPcbNetlist;
    FErcForm.OnAnnotate := @ErcAnnotate;
    FErcForm.OnSpiceNetlist := @ErcSpiceNetlist;
  end;
  FErcForm.Fill(Lines);
  FErcDoc := ADoc;
  if not FErcForm.Visible then
  begin
    FErcForm.Left := Left + 217;
    FErcForm.Top := Top + 120;
    FErcForm.Show;
  end;
end;

{ ===========================================================================
  TfrmMain.CloseErcWindow  (procedure)
  Parameters:
    DoClear: Boolean - True to take the markers off the sheets
  Notes:
    Closes the Design Markers window (CDlgERCListBox::Close): the markers are taken off the
    document's sheets. Not cleared when the document is being closed.
  =========================================================================== }
procedure TfrmMain.CloseErcWindow(DoClear: Boolean);
var
  Doc: TDocument;
begin
  Doc := FErcDoc;
  FErcDoc := nil;
  if (Doc <> nil) and DoClear and (FDocs.IndexOf(Doc) >= 0) then
  begin
    Doc.View.ClearSelection;
    ClearErcMarkers(Doc.Design);
    Doc.View.Invalidate;
  end;
  if FErcForm <> nil then
  begin
    FErcForm.Fill(nil);
    FErcForm.Hide;
  end;
end;

{ ===========================================================================
  TfrmMain.ErcCloseRequest  (procedure)
  Parameters:
    Sender: TObject - the window
  Notes:
    The Close button or the window's close button.
  =========================================================================== }
procedure TfrmMain.ErcCloseRequest(Sender: TObject);
begin
  CloseErcWindow(True);
end;

{ ===========================================================================
  TfrmMain.ErcRecheck  (procedure)
  Parameters:
    Sender: TObject - the window
  Notes:
    The Re-check button: the markers are taken off and the plain check is run again, whichever
    check made the list (as TinyCAD does).
  =========================================================================== }
procedure TfrmMain.ErcRecheck(Sender: TObject);
var
  At: Integer;
begin
  if FErcDoc = nil then
    Exit;
  At := FDocs.IndexOf(FErcDoc);
  if At < 0 then
    Exit;
  if At <> FCurrent then
    ActivateDocument(At);
  RunCheck(False, True);
end;

{ ===========================================================================
  TfrmMain.BeginAnnotateDialog  (function)
  Parameters:  none
  Returns:
    TfrmAnnotate - the dialog, filled as it starts; the caller shows it and frees it
  Notes:
    The start of Special > Generate Symbol References (CTinyCadView::OnSpecialAnnotate): any
    drawing tool is put away and the dialog is filled with the choices of the last time.
  =========================================================================== }
function TfrmMain.BeginAnnotateDialog: TfrmAnnotate;
begin
  FView.CancelTool;
  Result := TfrmAnnotate.Create(Self);
  Result.SetSetup(FAnnotate);
end;

{ ===========================================================================
  TfrmMain.FinishAnnotateDialog  (function)
  Parameters:
    F: TfrmAnnotate - the dialog, after a button was pressed
    Res: TModalResult - the button: mrOK, mrYes (use the reference painter) or anything else
  Returns:
    Boolean - True if a symbol with no definition was met
  Notes:
    What the buttons do: Cancel changes nothing. The painter button keeps the choices and starts
    the reference painter at the start value. OK keeps the choices (and the two kept in the
    settings), numbers the symbols as one undo step and, when a symbol had no definition, says
    that some symbols could not be altered.
  =========================================================================== }
function TfrmMain.FinishAnnotateDialog(F: TfrmAnnotate; Res: TModalResult): Boolean;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if Res = mrYes then
  begin
    FAnnotate := F.GetSetup;
    FView.BeginRefPainter(FAnnotate.StartVal);
    Exit;
  end;
  if Res <> mrOK then
    Exit;
  FAnnotate := F.GetSetup;
  F.KeepInSettings;
  SaveSettings;
  FView.BeginChange('Generate symbol references');
  Result := RunAnnotate(FDesign, FView.SheetIndex, FAnnotate);
  FView.CommitChange(True);
  if Result then
    ReportProblem('Some symbols were missing from the libraries, and so could not be altered.');
end;

{ ===========================================================================
  TfrmMain.AnnotateScriptRun  (function)
  Parameters:
    Opts: TStrings - name=value answers: action (add, remove), which (all, unnum, match), match 
      (text), value (default, start), start (text typed in the start box, which chooses "Start
      at value" as typing does), all (0 or 1) and press (ok, painter, cancel)
  Returns:
    String - what the dialog showed when it started, the choices when the button was pressed,
    and what happened
  Notes:
    For tests: Special > Generate Symbol References answered the way a person does, without
    showing the dialog.
  =========================================================================== }
function TfrmMain.AnnotateScriptRun(Opts: TStrings): String;
var
  F: TfrmAnnotate;
  I: Integer;
  Key, Val, Press, Start: String;
  Res: TModalResult;
  Miss: Boolean;

  function Describe: String;
  var
    S: TAnnotateSetup;
  begin
    S := F.GetSetup;
    Result := Format('action=%s which=%s match=%s value=%s start=%s all=%d startbox=%s', [CHOOSE_ACTION[S.Action], CHOOSE_WHICH[S.Reference], S.MatchVal,
      CHOOSE_VALUE[S.Value], IntToStr(S.StartVal), Ord(S.AllSheets), F.edStart.Text]);
  end;

begin
  Result := '';
  F := BeginAnnotateDialog;
  try
    Press := 'ok';
    Start := Format('title=%s groups=%s|%s|%s|%s captions=%s|%s|%s|%s|%s|%s|%s|%s|%s buttons=%s|%s|%s', [F.Caption, F.gbAction.Caption, F.gbRefs.Caption, F.gbValue.Caption,
      F.gbPainter.Caption, F.rbAdd.Caption, F.rbRemove.Caption, F.rbAll.Caption, F.rbUnnum.Caption, F.rbMatch.Caption, F.cbAllSheets.Caption, F.rbDefault.Caption,
      F.rbStart.Caption, F.btnPainter.Caption, F.btnOK.Caption, F.btnCancel.Caption, F.btnPainter.Caption]) + ' ' + Describe;
    for I := 0 to Opts.Count - 1 do
    begin
      Key := LowerCase(Copy(Opts[I], 1, Pos('=', Opts[I]) - 1));
      Val := Copy(Opts[I], Pos('=', Opts[I]) + 1, MaxInt);
      if Key = 'action' then begin F.rbAdd.Checked := Val = 'add'; F.rbRemove.Checked := Val = 'remove'; end
      else if Key = 'which' then begin F.rbAll.Checked := Val = 'all'; F.rbUnnum.Checked := Val = 'unnum'; F.rbMatch.Checked := Val = 'match'; end
      else if Key = 'match' then
        F.edMatch.Text := Val
      else if Key = 'value' then begin F.rbDefault.Checked := Val = 'default'; F.rbStart.Checked := Val = 'start'; end
      else if (Key = 'start') or (Key = 'startbox') then
        F.edStart.Text := Val
      else if Key = 'all' then
        F.cbAllSheets.Checked := Val = '1'
      else if Key = 'press' then
        Press := LowerCase(Val)
      else
        Result := Result + 'unknown name: ' + Key + ' ';
    end;
    if Press = 'ok' then
      Res := mrOK else if Press = 'painter' then
      Res := mrYes
    else
      Res := mrCancel;
    Result := Result + 'start ' + Start + ' | pressed ' + Press + ' ' + Describe;
    Miss := FinishAnnotateDialog(F, Res);
    Result := Result + Format(' | done missing=%d type=%d allsheets=%d tool=%d refstart=%d', [Ord(Miss), ProgramSettings.AnnotateType, Ord(ProgramSettings.AnnotateAllSheets),
      Ord(FView.Tool), FView.RefPainterStart]);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.AnnotateRefsText  (function)
  Parameters:  none
  Returns:
    String - the symbols of every sheet
  Notes:
    For tests: each sheet's placed symbols as index:reference:part:x:y, separated by semicolons,
    the sheets by " | ".
  =========================================================================== }
function TfrmMain.AnnotateRefsText: String;
var
  I, J: Integer;
  M: TDrawMethod;
begin
  Result := '';
  if FDesign = nil then
    Exit;
  for I := 0 to FDesign.SheetCount - 1 do
  begin
    if I > 0 then
      Result := Result + ' | ';
    for J := 0 to FDesign.Sheets[I].Drawing.Count - 1 do
      if FDesign.Sheets[I].Drawing[J].GetType = xMethodEx3 then
      begin
        M := FDesign.Sheets[I].Drawing[J] as TDrawMethod;
        Result := Result + Format('%d:%s:%d:%.6g:%.6g;', [J, StringReplace(M.GetRef, ' ', '_', [rfReplaceAll]), M.Part, M.PointA.x, M.PointA.y], DefaultFormatSettings);
      end;
  end;
end;

{ ===========================================================================
  TfrmMain.DoAnnotate  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler (Special > Generate Symbol References): shows the dialog and does what the button
    pressed asks.
  =========================================================================== }
procedure TfrmMain.DoAnnotate(Sender: TObject);
var
  F: TfrmAnnotate;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if AnnotateScript <> nil then
  begin
    AnnotateReport := AnnotateScriptRun(AnnotateScript);
    Exit;
  end;
  F := BeginAnnotateDialog;
  try
    FinishAnnotateDialog(F, F.ShowModal);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.PrinterInstalled  (function)
  Parameters:  none
  Returns:
    Boolean - True if the system has a printer
  Notes:
    Whether there is a printer to print on.
  =========================================================================== }
function TfrmMain.PrinterInstalled: Boolean;
begin
  try
    Result := Printer.Printers.Count > 0;
  except
    Result := False;
  end;
end;

{ ===========================================================================
  TfrmMain.MakePrintSink  (function)
  Parameters:
    Portrait: Boolean - True for the tall way (the sheet's orientation)
  Returns:
    TPrintSink - where the pages go; the caller frees it
  Notes:
    The installed printer turned to the orientation, or an A4 page that is only a bitmap when
    there is no printer (or when a test has asked for bitmap pages).
  =========================================================================== }
function TfrmMain.MakePrintSink(Portrait: Boolean): TPrintSink;
begin
  if PrintSinkDir <> '' then
    Result := TVirtualSink.Create(Portrait, PrintTestDpi, PrintSinkDir)
  else if PrinterInstalled then
    Result := TPrinterSink.Create(Portrait)
  else
    Result := TVirtualSink.Create(Portrait);
end;

{ ===========================================================================
  TfrmMain.BeginPrintDialog  (function)
  Parameters:  none
  Returns:
    TfrmPrint - the dialog, filled as it starts; the caller shows it and frees it
  Notes:
    The start of File > Print (CTinyCadView::OnPreparePrinting and DoPreparePrinting): any
    drawing tool is put away, the printer's page is found for the way the sheet is turned, and
    the dialog gets the sheet's size, the scale and black and white of the settings, the current
    sheet, and every page once.
  =========================================================================== }
function TfrmMain.BeginPrintDialog: TfrmPrint;
var
  Sink: TPrintSink;
  Sheet: TDesignSheet;
  PName: String;
  Names: TStringList;
  PIdx: Integer;
begin
  FView.CancelTool;
  Sheet := FDesign.Sheets[FView.SheetIndex];
  Sink := MakePrintSink(SheetIsPortrait(Sheet));
  try
    Result := TfrmPrint.Create(Self);
    Result.OnPrinterSetup := @PrinterSetupInDialog;
    Result.OnPrinterPick := @PrinterPickedInDialog;
    Result.OnPaintPage := @PrintDialogPaintPage;
    if (PrintSinkDir <> '') or PrinterInstalled then
      PName := Sink.Name
    else
      PName := '';
    Result.SetPrint(Sink.Device, Sheet.Details.PageWidth, Sheet.Details.PageHeight, FDesign.SheetCount, PName, PName <> '', ProgramSettings.PrintScale,
      ProgramSettings.PrintBandW);
    Result.SetRange(0, 0, 1, False);
    Names := PrinterNames(PIdx);
    try
      Result.SetPrinters(Names, PIdx);
    finally
      Names.Free;
    end;
  finally
    Sink.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.PrinterNames  (function)
  Parameters:
    out AIndex: Integer - whole number (out: set by the call)
  Returns:
    TStringList
  Notes:
    What the Print dialog's printer drop down lists. Empty with no printer (or when the system
    cannot say).
  =========================================================================== }
function TfrmMain.PrinterNames(out AIndex: Integer): TStringList;
begin
  Result := TStringList.Create;
  AIndex := -1;
  try
    Result.Assign(Printer.Printers);
    if Result.Count > 0 then
      AIndex := Printer.PrinterIndex;
  except
    Result.Clear;
    AIndex := -1;
  end;
end;

{ ===========================================================================
  TfrmMain.PrinterPickedInDialog  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    Index: Integer - zero-based index
  Notes:
    Makes that printer the one in use and gives the dialog the page it prints on (the sheet
    showing decides the way the page is turned). A printer that cannot be chosen says why and
    leaves the dialog as it was.
  =========================================================================== }
procedure TfrmMain.PrinterPickedInDialog(Sender: TObject; Index: Integer);
var
  Sink: TPrintSink;
begin
  FPrinterPicked := Index;
  try
    if PrinterInstalled and (Index >= 0) and (Index < Printer.Printers.Count) then
      Printer.PrinterIndex := Index;
  except
    on E: Exception do
    begin
      ReportProblem('That printer cannot be used: ' + E.Message);
      Exit;
    end;
  end;
  Sink := MakePrintSink(SheetIsPortrait(FDesign.Sheets[FView.SheetIndex]));
  try
    (Sender as TfrmPrint).SetDevice(Sink.Device, Sink.Name);
  finally
    Sink.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.PrinterSetupInDialog  (function)
  Parameters:
    Sender: TObject - the component that raised the event
  Returns:
    Boolean
  Notes:
    The Properties button of the Print dialog. On Windows it opens the properties window of the
    printer chosen in the drop down directly (the driver's own: orientation, paper, quality...),
    so the printer need not be picked again; the window gives no OK/Cancel answer, so the page
    is always read again afterwards. Elsewhere it is the system's printer setup dialog (the one
    File > Print Setup... shows), which has no direct route to the properties. Then the page the
    printer now has is the one the dialog lays pages out on. With no printer it says so.
  =========================================================================== }
function TfrmMain.PrinterSetupInDialog(Sender: TObject): Boolean;
var
  F: TfrmPrint;
  Sink: TPrintSink;
  Names: TStringList;
  PIdx: Integer;
begin
  Result := False;
  F := Sender as TfrmPrint;
  if not PrinterInstalled then
  begin
    ReportProblem('No printer is installed.');
    Exit;
  end;
  {$IFDEF WINDOWS}
  if Printer is TWinPrinter then
  begin
    try
      if (FPrinterPicked >= 0) and (FPrinterPicked < Printer.Printers.Count) and (Printer.PrinterIndex <> FPrinterPicked) then
        Printer.PrinterIndex := FPrinterPicked;
      // the properties window comes up inside the Print dialog (see osver.PrinterCBTHook)
      BeginPrinterDlgPlacement(Rect(F.Left, F.Top, F.Left + F.Width, F.Top + F.Height), F.Handle);
      try
        TWinPrinter(Printer).AdvancedProperties;
      finally
        EndPrinterDlgPlacement;
      end;
    except
      on E: Exception do
      begin
        ReportProblem('The printer properties cannot be shown: ' + E.Message);
        Exit;
      end;
    end;
  end
  else
  {$ENDIF}
  if not dlgPrinterSetup.Execute then
    Exit;
  Sink := MakePrintSink(SheetIsPortrait(FDesign.Sheets[FView.SheetIndex]));       // (the printer may have another page now)
  try
    F.SetDevice(Sink.Device, Sink.Name);
  finally
    Sink.Free;
  end;
  Names := PrinterNames(PIdx);
  try
    F.SetPrinters(Names, PIdx);
  finally
    Names.Free;
  end;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.PrintDialogPaintPage  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    const L: TPrintLayout
    const Dev: TPrintDevice
    PageNo: Integer - whole number
    ACanvas: TCanvas - the canvas to draw on
    PxW: Integer - whole number
    PxH: Integer - whole number
    Black: Boolean - flag
    Factor: Double - number
  Notes:
    The quick preview of the Print dialog: the page drawn by the code that prints it
    (RenderPrintPage) for the sheet showing (the sheets of the design when all are printed).
  =========================================================================== }
procedure TfrmMain.PrintDialogPaintPage(Sender: TObject; const L: TPrintLayout; const Dev: TPrintDevice; PageNo: Integer; ACanvas: TCanvas; PxW, PxH: Integer;
  Black: Boolean; Factor: Double);
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  RenderPrintPage(FDesign, FView.SheetIndex, L, Dev, PageNo, ACanvas, PxW, PxH, Black, Factor);
end;

{ ===========================================================================
  TfrmMain.FinishPrintDialog  (function)
  Parameters:
    F: TfrmPrint - the dialog, after a button was pressed
    Res: TModalResult - the button
  Returns:
    Integer - the pages sent to the printer for one copy, or -1 when nothing was printed
  Notes:
    OK (when it is not dimmed) keeps the scale in the settings and prints the pages asked for on
    the printer (the printer is turned the way the sheet showing is; the layout is made from
    that sheet, as TinyCAD does). A print that fails says why. Cancel prints nothing.
  =========================================================================== }
function TfrmMain.FinishPrintDialog(F: TfrmPrint; Res: TModalResult): Integer;
var
  Sink: TPrintSink;
  Title: String;
begin
  Result := -1;
  if (Res <> mrOK) or (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if not F.btnOK.Enabled then
    Exit;          // (with no printer the OK button is dimmed and cannot be pressed)
  F.KeepInSettings;
  Title := ExtractFileName(FDesign.FileName);
  if Title = '' then
    Title := 'Untitled';
  Sink := MakePrintSink(SheetIsPortrait(FDesign.Sheets[FView.SheetIndex]));
  try
    try
      Result := RunPrintJob(FDesign, FView.SheetIndex, F.GetOptions, Sink, Title);
    except
      on E: Exception do
      begin
        ReportProblem('The design could not be printed: ' + E.Message);
        Result := -1;
      end;
    end;
  finally
    Sink.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.BeginExportImage  (function)
  Parameters:  none
  Returns:
    TfrmExportImage - the dialog, filled as it starts; the caller shows it and frees it
  Notes:
    The start of File > Export Image: any drawing tool is put away, then the dialog gets the
    remembered kind, scale and turn, the design's name for the file, and whether a selection or
    the whole sheet will be saved.
  =========================================================================== }
function TfrmMain.BeginExportImage: TfrmExportImage;
begin
  FView.CancelTool;
  Result := TfrmExportImage.Create(Self);
  Result.LoadFromSettings(GetFileName, FView.SelectedCount > 0);
end;

{ ===========================================================================
  TfrmMain.ExportImageFile  (function)
  Parameters:
    F: TfrmExportImage - the dialog, after Export
  Returns:
    Boolean - True when the file was written
  Notes:
    Keeps the dialog's choices (whether or not the file could be written) and saves the picture
    of the selected objects, or of the sheet showing when nothing is selected. A file that
    cannot be written gives a message and nothing else happens.
  =========================================================================== }
function TfrmMain.ExportImageFile(F: TfrmExportImage): Boolean;
var
  Sel: TList;
  I: Integer;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F.KeepInSettings;
  SaveSettings;
  Sel := TList.Create;
  try
    for I := 0 to FView.SelectedCount - 1 do Sel.Add(FView.SelectedObject(I));
    try
      ExportImage(FDesign, FView.SheetIndex, Sel, F.Kind, F.Scale, F.Rotate, F.FileName);
    except
      on E: Exception do
      begin
        ReportProblem('Cannot write the image file.  Please try again with a different filename.');
        Exit;
      end;
    end;
  finally
    Sel.Free;
  end;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.DoExportImage  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (File > Export Image...): shows the Export Image dialog and, on Export, saves the
    picture.
  =========================================================================== }
procedure TfrmMain.DoExportImage(Sender: TObject);
var
  F: TfrmExportImage;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  F := BeginExportImage;
  try
    if F.ShowModal <> mrOK then
      Exit;
    ExportImageFile(F);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoPrint  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (File > Print...): shows the Print dialog and prints what it asks for.
  =========================================================================== }
procedure TfrmMain.DoPrint(Sender: TObject);
var
  F: TfrmPrint;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if PrintScript <> nil then
  begin
    PrintReport := PrintScriptRun(PrintScript);
    Exit;
  end;
  F := BeginPrintDialog;
  try
    FinishPrintDialog(F, F.ShowModal);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.PrintScriptRun  (function)
  Parameters:
    Opts: TStrings - name=value answers: scale (text typed in the Scale box), bw (0 or 1), sheet
      s (current, all), fit (0 or 1), from, to, copies, collate (the pages and copies the
      system's Print dialog would give) and press (ok, cancel)
  Returns:
    String - what the dialog showed when it started, the choices when the button was pressed,
    and what happened
  Notes:
    For tests: File > Print answered the way a person does, without showing the dialog.
  =========================================================================== }
function TfrmMain.PrintScriptRun(Opts: TStrings): String;
var
  F: TfrmPrint;
  I, From, To_, Cop, Pages: Integer;
  Key, Val, Press, Start, Err: String;
  Coll: Boolean;
  O: TPrintOptions;
  RangeVal, PreviewFile, Printers: String;
  HaveRange: Boolean;
  Moves: TStringList;
  Names: TStringList;
  Bmp: TBitmap;
  Png: TPortableNetworkGraphic;
  K: Integer;

  function PageListOf(const A: TPageArray): String;
  var
    J: Integer;
  begin
    Result := '';
    for J := 0 to High(A) do
      Result := Result + IfThen(J > 0, ',', '') + IntToStr(A[J]);
  end;

  function Describe: String;
  begin
    O := F.GetOptions;
    Result := Format('printer=%s scale=%s bw=%d sheets=%s fit=%d edit=%d range=[%s] pages=[%s] ok=%d', [F.PrinterName, F.edScale.Text, Ord(F.cbBW.Checked),
      IfThen(O.AllSheets, 'all', 'current'), Ord(F.cbFit.Checked), Ord(F.edScale.Enabled), F.RangeText, F.PagesText, Ord(F.btnOK.Enabled)]);
    Result := Result + Format(' list=[%s] box=[%s] printers=[%s] sel=%d listenabled=%d setupenabled=%d picked=%d shown=%d pageof=[%s] slider=%d..%d@%d slideron=%d back=%d fwd=%d ' +
      'status=[%s]', [PageListOf(O.Pages), F.edPageRange.Text, StringReplace(F.cbPrinterList.Items.Text, LineEnding, '|', [rfReplaceAll]), F.cbPrinterList.ItemIndex,
      Ord(F.cbPrinterList.Enabled), Ord(F.btnPrinterSetup.Enabled), FPrinterPicked, F.ShownPage, F.PageOfText, F.tbPageSlider.Min, F.tbPageSlider.Max, F.tbPageSlider.Position,
      Ord(F.tbPageSlider.Enabled), Ord(F.btnPreviewBack.Enabled), Ord(F.btnPreviewFwd.Enabled), sbMainBar.Panels[0].Text]);
  end;

begin
  Result := '';
  if FDesign = nil then begin Result := 'ERROR no design is open'; Exit; end;
  Result := '';
  F := BeginPrintDialog;
  try
    Press := 'ok';
    From := 0; To_ := 0; Cop := 1; Coll := False;
    HaveRange := False; RangeVal := ''; PreviewFile := ''; Printers := '';
    Moves := TStringList.Create;
    FPrinterPicked := -1;
    Start := Format('title=%s groups=%s|%s|%s|%s captions=%s|%s|%s|%s|%s|%s buttons=%s|%s|%s sheetsenabled=%d ', [F.Caption, F.gbPrinter.Caption, F.gbSheets.Caption,
      F.gbPages.Caption, F.gbOptions.Caption, F.rbCurrent.Caption, F.rbAll.Caption, F.cbBW.Caption, F.lbScale.Caption, F.cbFit.Caption, F.btnPrinterSetup.Caption, F.cbPrinterList.Text,
      F.btnOK.Caption, F.btnCancel.Caption, Ord(F.rbAll.Enabled)]) + Describe;
    for I := 0 to Opts.Count - 1 do
    begin
      Key := LowerCase(Copy(Opts[I], 1, Pos('=', Opts[I]) - 1));
      Val := Copy(Opts[I], Pos('=', Opts[I]) + 1, MaxInt);
      if Key = 'scale' then
        F.edScale.Text := Val
      else if Key = 'bw' then
        F.cbBW.Checked := Val = '1'
      else if Key = 'sheets' then begin F.rbAll.Checked := Val = 'all'; F.rbCurrent.Checked := Val <> 'all'; end
      else if Key = 'fit' then
        F.cbFit.Checked := Val = '1'
      else if Key = 'from' then
        From := StrToIntDef(Val, 0)
      else if Key = 'to' then
        To_ := StrToIntDef(Val, 0)
      else if Key = 'copies' then
        Cop := StrToIntDef(Val, 1)
      else if Key = 'collate' then
        Coll := Val = '1'
      else if Key = 'range' then begin HaveRange := True; RangeVal := StringReplace(Val, '~', ' ', [rfReplaceAll]); end
      else if Key = 'printers' then
        Printers := Val
      else if Key = 'preview' then
        PreviewFile := Val
      else if (Key = 'printer') or (Key = 'radio') or (Key = 'setup') or (Key = 'page') or (Key = 'slider') or (Key = 'back') or (Key = 'fwd') then
        Moves.Add(Key + '=' + Val)
      else if Key = 'press' then
        Press := LowerCase(Val)
      else
        Result := Result + 'unknown name: ' + Key + ' ';
    end;
    F.SetRange(From, To_, Cop, Coll);
    if HaveRange then
    begin
      F.rbPagesRange.Checked := True;
      F.edPageRange.Text := RangeVal;
      F.PageRangeChanged(nil);
    end;
    if Printers <> '' then
    begin
      Names := TStringList.Create;
      try
        Names.Delimiter := '|';
        Names.StrictDelimiter := True;
        Names.DelimitedText := Printers;
        F.SetPrinters(Names, 0);
      finally
        Names.Free;
      end;
    end;
    for K := 0 to Moves.Count - 1 do
    begin
      Key := Copy(Moves[K], 1, Pos('=', Moves[K]) - 1);
      Val := Copy(Moves[K], Pos('=', Moves[K]) + 1, MaxInt);
      if Key = 'radio' then begin F.rbPagesRange.Checked := Val = 'range'; F.rbPagesAll.Checked := Val <> 'range'; F.PagesRadioClick(nil); end
      else if Key = 'printer' then begin F.cbPrinterList.ItemIndex := StrToIntDef(Val, 0); F.PrinterListChange(nil); end
      else if Key = 'setup' then
        F.btnPrinterSetup.Click
      else if Key = 'page' then
        F.ShowPage(StrToIntDef(Val, 1))
      else if Key = 'slider' then
        F.tbPageSlider.Position := StrToIntDef(Val, 1)
      else if Key = 'back' then
        F.btnPreviewBack.Click
      else if Key = 'fwd' then
        F.btnPreviewFwd.Click;
    end;
    Moves.Free;
    if PreviewFile <> '' then
    begin
      Bmp := TBitmap.Create;
      Png := TPortableNetworkGraphic.Create;
      try
        Bmp.SetSize(F.pbFastPreview.Width, F.pbFastPreview.Height);
        F.DrawPreview(Bmp.Canvas, Bmp.Width, Bmp.Height);
        Png.Assign(Bmp);
        Png.SaveToFile(PreviewFile);
      finally
        Png.Free;
        Bmp.Free;
      end;
    end;
    Err := F.ValidationError;
    Result := Result + 'start ' + Start + ' | pressed ' + Press + ' ' + Describe + ' err=[' + Err + ']';
    if (Press = 'ok') and (Err <> '') then
      Result := Result + ' | stays open'
    else
    begin
      Pages := FinishPrintDialog(F, IfThen(Press = 'ok', mrOK, mrCancel));
      Result := Result + Format(' | done printed=%d scalekept=%s bwkept=%d tool=%d', [Pages, FormatCG(ProgramSettings.PrintScale, 6, 0), Ord(ProgramSettings.PrintBandW),
        Ord(FView.Tool)]);
    end;
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.BeginPreview  (function)
  Parameters:  none
  Returns:
    TfrmPreview - the window, with its pages laid out; the caller shows it and frees it
  Notes:
    The start of File > Print Preview: any drawing tool is put away (OnPreparePrinting), and the
    pages are those of every sheet at the scale and black and white of the settings, on the
    printer's page (an A4 page with no printer).
  =========================================================================== }
function TfrmMain.BeginPreview: TfrmPreview;
var
  O: TPrintOptions;
begin
  FView.CancelTool;
  O := DefaultPrintOptions;
  O.Scale := ProgramSettings.PrintScale;
  O.BlackWhite := ProgramSettings.PrintBandW;
  O.AllSheets := True;
  Result := TfrmPreview.Create(Self);
  Result.SetPreview(FDesign, FView.SheetIndex, MakePrintSink(SheetIsPortrait(FDesign.Sheets[FView.SheetIndex])), O);
end;

{ ===========================================================================
  TfrmMain.DoPrintPreview  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (File > Print Preview): shows the preview; its Print button goes on to the Print
    dialog.
  =========================================================================== }
procedure TfrmMain.DoPrintPreview(Sender: TObject);
var
  F: TfrmPreview;
  Res: TModalResult;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if PreviewScript <> nil then
  begin
    PreviewReport := PreviewScriptRun(PreviewScript);
    Exit;
  end;
  F := BeginPreview;
  try
    Res := F.ShowModal;
  finally
    F.Free;
  end;
  if Res = mrYes then
    DoPrint(nil);
end;

{ ===========================================================================
  TfrmMain.PreviewScriptRun  (function)
  Parameters:
    Ops: TStrings - what is done, in order: next, prev, two, zoomin, zoomout, page=<n> (the page
       is drawn and kept as page_<n>.png in PrintSinkDir), info (nothing) and last press=close
      or press=print
  Returns:
    String - the window's state when it opened and after each action
  Notes:
    For tests: File > Print Preview worked like a person, without showing the window.
  =========================================================================== }
function TfrmMain.PreviewScriptRun(Ops: TStrings): String;
var
  F: TfrmPreview;
  I: Integer;
  Op, Arg: String;
  Res: TModalResult;
  B: TBitmap;
  PNG: TPortableNetworkGraphic;
begin
  Result := '';
  if FDesign = nil then begin Result := 'ERROR no design is open'; Exit; end;
  Result := '';
  Res := mrOK;
  F := BeginPreview;
  try
    Result := 'start ' + F.InfoText;
    for I := 0 to Ops.Count - 1 do
    begin
      Op := LowerCase(Ops[I]);
      Arg := '';
      if Pos('=', Op) > 0 then begin Arg := Copy(Op, Pos('=', Op) + 1, MaxInt); Op := Copy(Op, 1, Pos('=', Op) - 1); end;
      if Op = 'next' then
        F.NextPage
      else if Op = 'prev' then
        F.PrevPage
      else if Op = 'two' then
        F.ToggleTwoPage
      else if Op = 'zoomin' then
        F.ZoomIn
      else if Op = 'zoomout' then
        F.ZoomOut
      else if Op = 'page' then
      begin
        B := F.PageBitmap(StrToIntDef(Arg, 0));
        if (B <> nil) and (PrintSinkDir <> '') then
        begin
          ForceDirectories(PrintSinkDir);
          PNG := TPortableNetworkGraphic.Create;
          try
            PNG.Assign(B);
            PNG.SaveToFile(IncludeTrailingPathDelimiter(PrintSinkDir) + Format('preview_%s.png', [Arg]));
          finally
            PNG.Free;
          end;
        end;
        if B <> nil then
          Result := Result + Format(' | page %s %dx%d', [Arg, B.Width, B.Height])
        else
          Result := Result + Format(' | page %s none', [Arg]);
        Continue;
      end
      else if Op = 'press' then
      begin
        if Arg = 'print' then
          Res := mrYes
        else
          Res := mrOK;
        Result := Result + ' | press ' + Arg;
        Continue;
      end
      else if Op <> 'info' then
      begin
        Result := Result + ' | unknown: ' + Op;
        Continue;
      end;
      Result := Result + ' | ' + Op + ' ' + F.InfoText;
    end;
  finally
    F.Free;
  end;
  if Res = mrYes then
    DoPrint(nil);
end;

{ ===========================================================================
  TfrmMain.DoPrintSetup  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler (File > Print Setup...): the system's dialog for the printer and its settings (a
    TPrinterSetupDialog). With no printer it says so.
  =========================================================================== }
procedure TfrmMain.DoPrintSetup(Sender: TObject);
begin
  if not PrinterInstalled then
  begin
    ReportProblem('No printer is installed.');
    Exit;
  end;
  dlgPrinterSetup.Execute;
end;

{ ===========================================================================
  TfrmMain.PrinterPageFor  (function)
  Parameters:
    Choose: Boolean - True to show the printer's page setup dialog (a TPageSetupDialog) first
    out HorzMm: Integer - the printer's page width in whole millimetres
    out VertMm: Integer - and its height
  Returns:
    Boolean - True if there is a printer page to use
  Notes:
    What the Printer Paper and Printer Setup buttons of the Page Setup dialog ask for
    (CDlgPageSizeBox::SetPrinter). With no printer it says so and returns False; a cancelled
    dialog also returns False.
  =========================================================================== }
function TfrmMain.PrinterPageFor(Choose: Boolean; out HorzMm, VertMm: Integer): Boolean;
var
  Sink: TPrinterSink;
  P: Integer;
begin
  Result := False;
  HorzMm := 0;
  VertMm := 0;
  if PrinterPageScript <> '' then
  begin
    P := Pos('x', PrinterPageScript);
    if P > 0 then
    begin
      HorzMm := StrToIntDef(Copy(PrinterPageScript, 1, P - 1), 0);
      VertMm := StrToIntDef(Copy(PrinterPageScript, P + 1, MaxInt), 0);
      Result := (HorzMm > 0) and (VertMm > 0);
    end
    else
      ReportProblem('No printer is installed.');
    Exit;
  end;
  if not PrinterInstalled then
  begin
    ReportProblem('No printer is installed.');
    Exit;
  end;
  if Choose and (not dlgPageSetup.Execute) then
    Exit;
  Sink := TPrinterSink.Create(False);
  try
    HorzMm := Sink.Device.HorzMm;
    VertMm := Sink.Device.VertMm;
  finally
    Sink.Free;
  end;
  Result := (HorzMm > 0) and (VertMm > 0);
end;

{ ===========================================================================
  TfrmMain.ErcAnnotate  (procedure)
  Parameters:
    Sender: TObject - the window
  Notes:
    The Generate Symbol References button of the Design Markers window: the command of the
    Special menu, for the design the markers are in.
  =========================================================================== }
procedure TfrmMain.ErcAnnotate(Sender: TObject);
var
  At: Integer;
begin
  if FErcDoc = nil then
    Exit;
  At := FDocs.IndexOf(FErcDoc);
  if At < 0 then
    Exit;
  if At <> FCurrent then
    ActivateDocument(At);
  DoAnnotate(Sender);
end;

{ ===========================================================================
  TfrmMain.ErcPcbNetlist  (procedure)
  Parameters:
    Sender: TObject - the window
  Notes:
    The Generate PCB Netlist button: Special > Create PCB Net List for the design.
  =========================================================================== }
procedure TfrmMain.ErcPcbNetlist(Sender: TObject);
var
  At: Integer;
begin
  if FErcDoc = nil then
    Exit;
  At := FDocs.IndexOf(FErcDoc);
  if At < 0 then
    Exit;
  if At <> FCurrent then
    ActivateDocument(At);
  DoNetList(nil);
end;

{ ===========================================================================
  TfrmMain.ErcSpiceNetlist  (procedure)
  Parameters:
    Sender: TObject - the window
  Notes:
    The Generate SPICE Netlist button: Special > Create Spice Net List for the design.
  =========================================================================== }
procedure TfrmMain.ErcSpiceNetlist(Sender: TObject);
var
  At: Integer;
begin
  if FErcDoc = nil then
    Exit;
  At := FDocs.IndexOf(FErcDoc);
  if At < 0 then
    Exit;
  if At <> FCurrent then
    ActivateDocument(At);
  DoSpiceNetList(nil);
end;

{ ===========================================================================
  TfrmMain.pnlMainClick  (procedure)
  Parameters:
    Sender: TObject - the panel
  Notes:
    Handler for a click on the main panel; the user's design wired it but it does nothing yet.
  =========================================================================== }
procedure TfrmMain.pnlMainClick(Sender: TObject);
begin

end;

{ ===========================================================================
  TfrmMain.ErcItemChosen  (procedure)
  Parameters:
    Sender: TObject - the window
    Index: Integer - the line chosen
  Notes:
    CDlgERCListBox::OnClick: shows the marker with that number: the document and the sheet it is
    on, the sheet scrolled to put the marker in the middle (the zoom is the user's), the marker
    selected and brought to the front of the sheet's objects.
  =========================================================================== }
procedure TfrmMain.ErcItemChosen(Sender: TObject; Index: Integer);
var
  At, Si, Oi: Integer;
  Sh: TDesignSheet;
  Obj: TDrawingObject;
begin
  if FErcDoc = nil then
    Exit;
  At := FDocs.IndexOf(FErcDoc);
  if At < 0 then
    Exit;
  if At <> FCurrent then
    ActivateDocument(At);
  FView.BeginTool(vtSelect);                 // (any drawing tool is put away first)
  for Si := 0 to FDesign.SheetCount - 1 do
  begin
    Sh := FDesign.Sheets[Si];
    for Oi := 0 to Sh.Drawing.Count - 1 do
    begin
      Obj := Sh.Drawing[Oi];
      if (Obj.GetType = xError) and ((Obj as TDrawError).ErrorNumber = Index) then
      begin
        if Si <> FView.SheetIndex then
        begin
          tcSheetTabs.TabIndex := Si;        // as clicking that sheet's tab
          SheetTabChange(tcSheetTabs);
        end;
        FView.ClearSelection;
        Sh.Drawing.Move(Oi, Sh.Drawing.Count - 1);       // BringToFront: it must be on top to show as chosen
        FView.CenterOnPoint(Obj.PointA);
        FView.SelectObject(Obj, False);
        FView.Invalidate;
        Exit;
      end;
    end;
  end;
end;

{ ===========================================================================
  TfrmMain.BeginNetList  (function)
  Parameters:  none
  Returns:
    TfrmNetlist - the PCB Export dialog, filled as it starts; the caller shows it and frees it
  Notes:
    The start of Special > Create PCB Net List (CTinyCadView::OnSpecialNet): any drawing tool is
    put away, the design rules are checked (the list shows only when there are errors), then the
    dialog is made.
  =========================================================================== }
function TfrmMain.BeginNetList: TfrmNetlist;
begin
  FView.CancelTool;
  RunCheck(False, False);
  Result := TfrmNetlist.Create(Self);
  Result.LoadFromSettings(GetFileName);
end;

{ ===========================================================================
  TfrmMain.BeginSpice  (function)
  Parameters:  none
  Returns:
    String - the file name the Save dialog proposes
  Notes:
    The start of Special > Create Spice Net List: any drawing tool is put away and the design
    rules are checked, then the name to propose is worked out.
  =========================================================================== }
function TfrmMain.BeginSpice: String;
begin
  FView.CancelTool;
  RunCheck(False, False);
  Result := SpiceProposedName;
end;

{ ===========================================================================
  TfrmMain.BeginVhdl  (function)
  Parameters:  none
  Returns:
    String - the file name the Save dialog proposes
  Notes:
    The start of Special > Create VHDL file: any drawing tool is put away and the VHDL design
    rules are checked, then the name to propose is worked out.
  =========================================================================== }
function TfrmMain.BeginVhdl: String;
begin
  FView.CancelTool;
  RunCheck(True, False);
  Result := VhdlProposedName;
end;

{ ===========================================================================
  TfrmMain.ErcWindowOpen  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    Whether the Design Markers window is showing.
  =========================================================================== }
function TfrmMain.ErcWindowOpen: Boolean;
begin
  Result := (FErcForm <> nil) and FErcForm.Visible and (FErcDoc <> nil);
end;

{ ===========================================================================
  TfrmMain.ErcChoose  (procedure)
  Parameters:
    Index: Integer - the line
  Notes:
    For tests: chooses a line of the Design Markers window as a click does.
  =========================================================================== }
procedure TfrmMain.ErcChoose(Index: Integer);
begin
  if FErcForm <> nil then
    FErcForm.ChooseItem(Index);
end;

{ ===========================================================================
  TfrmMain.ErcPress  (procedure)
  Parameters:
    const AButton: String - close, recheck or annotate
  Notes:
    For tests: presses a button of the Design Markers window (a dimmed button does nothing).
  =========================================================================== }
procedure TfrmMain.ErcPress(const AButton: String);
var
  B: TButton;
begin
  if FErcForm = nil then
    Exit;
  if AButton = 'close' then
    B := FErcForm.btnClose
  else if AButton = 'recheck' then
    B := FErcForm.btnRecheck
  else if AButton = 'annotate' then
    B := FErcForm.btnAnnotate
  else
    Exit;
  if B.Enabled then
  begin
    if (AButton = 'annotate') and (AnnotateScript = nil) then
    begin
      { the command's dialog would wait for a person: it is answered with Cancel (annotatenext says otherwise) }
      AnnotateScript := TStringList.Create;
      try
        AnnotateScript.Add('press=cancel');
        B.Click;
      finally
        FreeAndNil(AnnotateScript);
      end;
    end
    else
      B.Click;
  end;
end;

{ ===========================================================================
  TfrmMain.ErcWindowText  (function)
  Parameters:  none
  Returns:
    String - the text
  Notes:
    For tests: the Design Markers window: open, the document it belongs to, the number of lines,
    the line selected, whether the symbol reference button is enabled, and the lines (separated
    by |).
  =========================================================================== }
function TfrmMain.ErcWindowText: String;
var
  i: Integer;
begin
  if FErcForm = nil then
    Exit('open=0 doc=-1 items=0 selected=-1 annotate=0 lines=');
  Result := Format('open=%d doc=%d items=%d selected=%d annotate=%d title=%s lines=', [Ord(ErcWindowOpen), FDocs.IndexOf(FErcDoc), FErcForm.ItemCount,
    FErcForm.Selected, Ord(FErcForm.btnAnnotate.Enabled), FErcForm.Caption]);
  for i := 0 to FErcForm.ItemCount - 1 do Result := Result + FErcForm.ItemText(i) + '|';
end;

{ ===========================================================================
  TfrmMain.ErcMarkersText  (function)
  Parameters:  none
  Returns:
    String
  Notes:
    For tests: the markers on the current design's sheets as sheet:number:x:y in mm (in the
    order the sheet holds them, the last is on top), then the sheet shown, how many objects are
    selected, the number of the marker if it is the one selected, where that marker is in the
    window and the window's size.
  =========================================================================== }
function TfrmMain.ErcMarkersText: String;
var
  Si, Oi, Sel: Integer;
  Obj: TDrawingObject;
  Sc: TPoint;
begin
  Result := '';
  if FDesign = nil then
    Exit;
  for Si := 0 to FDesign.SheetCount - 1 do
    for Oi := 0 to FDesign.Sheets[Si].Drawing.Count - 1 do
    begin
      Obj := FDesign.Sheets[Si].Drawing[Oi];
      if Obj.GetType = xError then
        Result := Result + Format('%d:%d:%s:%s;', [Si, (Obj as TDrawError).ErrorNumber, FormatG(Obj.PointA.x / 5), FormatG(Obj.PointA.y / 5)]);
    end;
  Sel := -1;
  Sc := Point(-1, -1);
  if (FView.SelectedCount = 1) and (FView.SelectedObject(0) is TDrawError) then
  begin
    Sel := (FView.SelectedObject(0) as TDrawError).ErrorNumber;
    Sc := FView.DesignToScreen(FView.SelectedObject(0).PointA);
  end;
  Result := Result + Format(' sheet=%d selected=%d selectedmarker=%d at=%d,%d size=%dx%d', [FView.SheetIndex, FView.SelectedCount, Sel, Sc.x, Sc.y, FView.ClientWidth, FView.ClientHeight]);
end;

{ ===========================================================================
  TfrmMain.ExportNetList  (function)
  Parameters:
    F: TfrmNetlist
  Returns:
    Boolean
  Notes:
    What Export does: the choices are kept (also when the file then cannot be written), then the
    file is written in the chosen format. Used by the menu and by the test script.
  =========================================================================== }
function TfrmMain.ExportNetList(F: TfrmNetlist): Boolean;
begin
  F.KeepInSettings;
  SaveSettings;
  Result := WriteNetList(F.FileName, F.Format);
end;

{ ===========================================================================
  TfrmMain.WriteNetList  (function)
  Parameters:
    const AFileName: String - path of the file
    AFormat: Integer - whole number
  Returns:
    Boolean
  Notes:
    Makes the netlist of the current design in a format and writes it with the platform's line
    ends. A file that cannot be written gives a message and nothing else happens. Making the
    netlist also stores the net numbers in the design's symbols (as hints, as TinyCAD does).
  =========================================================================== }
function TfrmMain.WriteNetList(const AFileName: String; AFormat: Integer): Boolean;
var
  FS: TFileStream;
  Listing: String;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  Listing := NetListText(AFormat, FDesign, GetFileName);
  try
    FS := TFileStream.Create(AFileName, fmCreate);
    try
      if Listing <> '' then
        FS.WriteBuffer(Listing[1], Length(Listing));
    finally
      FS.Free;
    end;
  except
    on E: Exception do
    begin
      ReportProblem('Cannot write the net list file.  Please try again with a different filename.');
      Exit;
    end;
  end;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.CurrentFileName  (function)
  Parameters:  none
  Returns:
    String
  Notes:
    The file name of the current design, empty when it has none (or none is open).
  =========================================================================== }
function TfrmMain.CurrentFileName: String;
begin
  Result := GetFileName;
end;

{ ===========================================================================
  TfrmMain.WritePartsList  (function)
  Parameters:
    const AFileName: String - path of the file
    const Opt: TBomOptions
  Returns:
    Boolean
  Notes:
    Makes the parts list of the current design (the sheet being shown, or all sheets) and writes
    it with the platform's line ends. A file that cannot be written gives TinyCAD's message and
    nothing else happens. When some symbol still has the reference it was defined with (such as
    "U?") the list is written but a warning says it will be inaccurate and to generate the
    symbol references. TinyCAD then opens the file in a text editor; this program does not.
  =========================================================================== }
function TfrmMain.WritePartsList(const AFileName: String; const Opt: TBomOptions): Boolean;
var
  B: TBomList;
  FS: TFileStream;
  Listing: String;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  B := TBomList.Create;
  try
    B.Generate(FDesign, FView.SheetIndex, Opt, GetFileName);
    Listing := B.WriteFor(Opt.FileType);
    try
      FS := TFileStream.Create(AFileName, fmCreate);
      try
        if Listing <> '' then
          FS.WriteBuffer(Listing[1], Length(Listing));
      finally
        FS.Free;
      end;
    except
      on E: Exception do
      begin
        ReportProblem('Cannot write the parts list file.  Please try again with a different filename.');
        Exit;
      end;
    end;
    Result := True;
    if B.MissingRef then
      ReportProblem('Some symbols do not have correct references, the parts list will be inaccurate.  Use Generate Symbol references.');
  finally
    B.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.SaveSession  (procedure)
  Parameters:  none
  Notes:
    Remembers which designs are open: the files of those that have one, in order, and which of
    them was showing, kept in the registry with the other settings. Done when the program is
    closed. When "open the designs that were open" is not turned on in Options nothing is
    remembered (and what was remembered is forgotten, so turning it on later does not bring back
    an old list).
  =========================================================================== }
procedure TfrmMain.SaveSession;
var
  i, n: Integer;
begin
  for i := 0 to SESSION_MAX - 1 do ProgramSettings.SessionFiles[i] := '';
  ProgramSettings.SessionActive := 0;
  if ProgramSettings.ReopenDesigns then
  begin
    n := 0;
    for i := 0 to FDocs.Count - 1 do
      if (FDocs[i].FileName <> '') and (n < SESSION_MAX) then
      begin
        ProgramSettings.SessionFiles[n] := FDocs[i].FileName;
        Inc(n);
        if i = FCurrent then
          ProgramSettings.SessionActive := n;
      end;
  end;
  SaveSettings;
end;

{ ===========================================================================
  TfrmMain.RestoreSession  (function)
  Parameters:  none
  Returns:
    Integer
  Notes:
    When "open the designs that were open" is on, opens again the designs remembered by
    SaveSession, in their order, and shows the one that was showing. A file that is no longer
    there or cannot be read is left out without a message (the others still open); a design that
    is already open is not opened twice.
  =========================================================================== }
function TfrmMain.RestoreSession: Integer;
var
  i, k: Integer;
  ActiveFile: String;
begin
  Result := 0;
  if not ProgramSettings.ReopenDesigns then
    Exit;
  ActiveFile := '';
  with ProgramSettings do
    if (SessionActive >= 1) and (SessionActive <= SESSION_MAX) then
      ActiveFile := SessionFiles[SessionActive - 1];
  for i := 0 to SESSION_MAX - 1 do
    if (ProgramSettings.SessionFiles[i] <> '') and FileExists(ProgramSettings.SessionFiles[i]) then
      try
        OpenDesignFile(ProgramSettings.SessionFiles[i]);
        Inc(Result);
      except
      end;
  if ActiveFile <> '' then
    for k := 0 to FDocs.Count - 1 do
      if SameFileName(FDocs[k].FileName, ActiveFile) then
      begin
        ActivateDocument(k);
        Break;
      end;
end;

{ ===========================================================================
  TfrmMain.DoSaveAs  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: asks for a file name and saves there.
  =========================================================================== }
procedure TfrmMain.DoSaveAs(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  if IsSymbolDoc then begin DoStoreSymbol(Sender); Exit; end;
  SaveDlg.Filter := 'TinyCAD designs (*.dsn)|*.dsn';
  SaveDlg.DefaultExt := 'dsn';
  if (GetCurDoc <> nil) and (GetCurDoc.ConvertedFrom <> '') then
  begin
    { a design read from an old binary file: offer a new name next to the original, never the original itself }
    SaveDlg.InitialDir := ExtractFilePath(GetCurDoc.ConvertedFrom);
    SaveDlg.FileName := ChangeFileExt(ExtractFileName(GetCurDoc.ConvertedFrom), '') + ' (converted).dsn';
  end;
  if SaveDlg.Execute then
  begin
    FFileName := SaveDlg.FileName;
    if GetCurDoc <> nil then
      GetCurDoc.ConvertedFrom := '';
    DoSave(Sender);
  end;
end;

{ ===========================================================================
  TfrmMain.LibrariesChanged  (procedure)
  Parameters:
    Sender: TObject - the library panel
  Notes:
    A library was opened or closed: the libraries in use are kept in the settings, in the order
    they were added, for the next run.
  =========================================================================== }
procedure TfrmMain.LibrariesChanged(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to LIBRARY_MAX - 1 do
    if i < frameLibraryPanel.LibCount then
      ProgramSettings.LibraryFiles[i] := frameLibraryPanel.LibFileName(i)
    else
      ProgramSettings.LibraryFiles[i] := '';
  SaveSettings;
end;

{ ===========================================================================
  TfrmMain.LibraryIsInUse  (function)
  Parameters:
    const FileName: String - path of the file
  Returns:
    Boolean - True when it is being edited
  Notes:
    TinyCAD's IsLibInUse: a library cannot be removed or cleaned up while an editing window has
    it: a symbol of it open in the symbol editor, or a file a test lists.
  =========================================================================== }
function TfrmMain.LibraryIsInUse(const FileName: String): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to FDocs.Count - 1 do
    if (FDocs[i].Symbol <> nil) and SameFileName(FDocs[i].SymbolLibFile, FileName) then
      Result := True;
  if TestLibInUse = nil then
    Exit;
  for i := 0 to TestLibInUse.Count - 1 do
    if SameFileName(TestLibInUse[i], FileName) then
      Result := True;
end;

{ ===========================================================================
  TfrmMain.RestoreLibraries  (function)
  Parameters:  none
  Returns:
    Integer - how many libraries are open afterwards
  Notes:
    Opens the libraries that were in use when the program was last closed (TinyCAD loads its
    "Libraries" at start). A file that is gone or cannot be read is left out, and drops off the
    saved list the next time the list changes.
  =========================================================================== }
function TfrmMain.RestoreLibraries: Integer;
var
  i: Integer;
  Files: array[0..LIBRARY_MAX - 1] of String;
begin
  for i := 0 to LIBRARY_MAX - 1 do Files[i] := ProgramSettings.LibraryFiles[i];
  frameLibraryPanel.OnChanged := nil;          // (the list is not saved for every one that is opened)
  try
    for i := 0 to LIBRARY_MAX - 1 do
      if (Files[i] <> '') and FileExists(Files[i]) then
        try
          frameLibraryPanel.OpenLibrary(Files[i]);
        except
          on E: Exception do ;                // (not a library any more: left out)
        end;
  finally
    frameLibraryPanel.OnChanged := @LibrariesChanged;
  end;
  Result := frameLibraryPanel.LibCount;
end;

{ ===========================================================================
  TfrmMain.BeginLibraries  (function)
  Parameters:  none
  Returns:
    TfrmLibraries - the dialog, listing the libraries in use; the caller shows it and frees it
  Notes:
    The start of Library > Libraries...: any drawing tool is put away. Problems the dialog
    reports are shown as the program shows its others (the status bar when run from a script).
  =========================================================================== }
function TfrmMain.BeginLibraries: TfrmLibraries;
begin
  FView.CancelTool;
  Result := TfrmLibraries.Create(Self);
  Result.OnInUse := @LibraryIsInUse;
  Result.OnProblem := @ReportProblem;
  Result.Attach(frameLibraryPanel);
end;

{ ===========================================================================
  TfrmMain.DoLibraries  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler (Library > Libraries...): shows the Library Setup dialog. Its changes are made
    as they are asked for, as in TinyCAD.
  =========================================================================== }
procedure TfrmMain.DoLibraries(Sender: TObject);
var
  F: TfrmLibraries;
begin
  F := BeginLibraries;
  try
    F.ShowModal;
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  The symbol editor (TinyCAD's CTinyCadMultiSymbolDoc and the Update Library dialog): a symbol of a library is opened as a document of its own, drawn with the usual
  shape tools and the pin and origin tools, and stored back in its library
  =========================================================================== }

{ ===========================================================================
  TfrmMain.SymbolDocIndex  (function)
  Parameters:
    const LibFile: String - text
    SymbolId: Int64 - the symbol's id in that library
  Returns:
    Integer - the position in the list of documents, -1 when it is not open
  Notes:
    Finds the document in which a symbol of a library is being edited.
  =========================================================================== }
function TfrmMain.SymbolDocIndex(const LibFile: String; SymbolId: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  if SymbolId < 0 then
    Exit;
  for i := 0 to FDocs.Count - 1 do
    if (FDocs[i].Symbol <> nil) and (FDocs[i].Symbol.SourceID = SymbolId) and SameFileName(FDocs[i].SymbolLibFile, LibFile) then
      Exit(i);
end;

{ ===========================================================================
  TfrmMain.StartSymbolDoc  (function)
  Parameters:
    Ed: TSymbolEditor - the symbol (owned by the document afterwards)
    const LibFile: String - text
  Returns:
    TDocument - the new document
  Notes:
    Makes the document for a symbol and shows it; the sheet is the symbol's drawing.
  =========================================================================== }
function TfrmMain.StartSymbolDoc(Ed: TSymbolEditor; const LibFile: String): TDocument;
var
  D: TDesignFile;
begin
  try
    D := Ed.MakeDesign;
  except
    Ed.Free;
    raise;
  end;
  Result := AddDocument(D, '');
  Result.Symbol := Ed;
  Result.SymbolLibFile := LibFile;
  UpdateDocTabs;
  UpdateFormTitle;
  RebuildSheetTabs;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.OpenSymbolDoc  (function)
  Parameters:
    LibIndex: Integer - which open library
    SetIndex: Integer - which symbol of it
  Returns:
    TDocument - the document, nil when it cannot be opened
  Notes:
    Edit symbol: opens the symbol for drawing as a document of its own. A symbol that is already
    being edited is just shown.
  =========================================================================== }
function TfrmMain.OpenSymbolDoc(LibIndex, SetIndex: Integer): TDocument;
var
  Lib: TSymbolLibrary;
  Ed: TSymbolEditor;
  At: Integer;
begin
  Result := nil;
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) then
    Exit;
  At := SymbolDocIndex(Lib.FileName, Lib.Sets[SetIndex].SymbolID);
  if At >= 0 then
  begin
    ActivateDocument(At);
    Exit(FDocs[At]);
  end;
  Ed := TSymbolEditor.Create(Lib);
  try
    Ed.OpenSet(Lib.Sets[SetIndex]);
  except
    on E: Exception do
    begin
      Ed.Free;
      ReportProblem('Cannot open the symbol:' + LineEnding + E.Message);
      Exit;
    end;
  end;
  Result := StartSymbolDoc(Ed, Lib.FileName);
end;

{ ===========================================================================
  TfrmMain.NewSymbolDoc  (function)
  Parameters:
    LibIndex: Integer - which open library
  Returns:
    TDocument - the document, nil when there is no such library
  Notes:
    New symbol: an empty symbol with one part, no name yet (the Update Library dialog asks for
    it when the symbol is stored) and the reference prefix U?.
  =========================================================================== }
function TfrmMain.NewSymbolDoc(LibIndex: Integer): TDocument;
var
  Lib: TSymbolLibrary;
  Ed: TSymbolEditor;
begin
  Result := nil;
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  Ed := TSymbolEditor.Create(Lib);
  Ed.NewSymbol('', 'U?', '', 1, False);
  Result := StartSymbolDoc(Ed, Lib.FileName);
end;

{ ===========================================================================
  TfrmMain.StoreSymbolDoc  (function)
  Parameters:
    Doc: TDocument - the document of a symbol
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean - True if the symbol was stored
  Notes:
    Store in library: the drawing the view made goes into the symbol, the symbol is checked
    (errors stop it: no name, a repeated name, a pin of a part that is not there, two pins on
    one spot; warnings do not), and it is stored in its library in place of the symbol it came
    from. The library list shows it again and the document has no unsaved changes.
  =========================================================================== }
function TfrmMain.StoreSymbolDoc(Doc: TDocument; out Msg: String): Boolean;
var
  Issues: TSymbolIssues;
  i, Li: Integer;
  Id: Int64;
begin
  Result := False;
  Msg := '';
  if (Doc = nil) or (Doc.Symbol = nil) then
    Exit;
  Doc.Symbol.TakeDesign(Doc.Design);
  Issues := Doc.Symbol.Validate;
  for i := 0 to High(Issues) do
    if Issues[i].Severity = 0 then
    begin
      if Msg <> '' then
        Msg := Msg + LineEnding;
      Msg := Msg + Issues[i].Text;
    end;
  if Msg <> '' then
  begin
    Msg := 'The symbol cannot be stored:' + LineEnding + Msg;
    Exit;
  end;
  try
    Id := Doc.Symbol.Save;
  except
    on E: Exception do
    begin
      Msg := 'Cannot store the symbol:' + LineEnding + E.Message;
      Exit;
    end;
  end;
  for i := 0 to High(Issues) do
  begin
    if Msg <> '' then
      Msg := Msg + '; ';
    Msg := Msg + Issues[i].Text;
  end;
  if Msg <> '' then
    Msg := 'Symbol stored. Warnings: ' + Msg
  else
    Msg := 'Symbol stored';
  Doc.Modified := False;
  Li := frameLibraryPanel.IndexOfFile(Doc.SymbolLibFile);
  frameLibraryPanel.Reload;
  if Li >= 0 then
    frameLibraryPanel.SelectSymbolId(Li, Id);
  UpdateDocTabs;
  UpdateFormTitle;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.DeleteLibrarySymbol  (function)
  Parameters:
    LibIndex: Integer - which open library
    SetIndex: Integer - which symbol
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean - True if it was deleted
  Notes:
    Delete symbol: removes the symbol with its names and fields from the library file. A symbol
    that is being edited is not deleted.
  =========================================================================== }
function TfrmMain.DeleteLibrarySymbol(LibIndex, SetIndex: Integer; out Msg: String): Boolean;
var
  Lib: TSymbolLibrary;
  Ed: TSymbolEditor;
begin
  Result := False;
  Msg := '';
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) then
    Exit;
  if SymbolDocIndex(Lib.FileName, Lib.Sets[SetIndex].SymbolID) >= 0 then
  begin
    Msg := 'This symbol is being edited. Close it before deleting it.';
    Exit;
  end;
  Ed := TSymbolEditor.Create(Lib);
  try
    try
      Ed.OpenSet(Lib.Sets[SetIndex]);
      Ed.DeleteFromLibrary;
      Result := True;
    except
      on E: Exception do Msg := 'Cannot delete the symbol:' + LineEnding + E.Message;
    end;
  finally
    Ed.Free;
  end;
  frameLibraryPanel.Reload;
end;

{ ===========================================================================
  TfrmMain.ExportLibrarySymbols  (function)
  Parameters:
    LibIndex: Integer - whole number
    SetIndex: Integer - whole number
    const AFileName: String - path of the file
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean
  Notes:
    File > Export all symbols (CLibraryDoc::OnFileExportlibrary) and the context command Export
    symbol of TinyCAD's library window. The file is the XML library file of TinyCAD (ULibXML).
  =========================================================================== }
function TfrmMain.ExportLibrarySymbols(LibIndex, SetIndex: Integer; const AFileName: String; out Msg: String): Boolean;
var
  Lib: TSymbolLibrary;
  Id: Int64;
  N: Integer;
begin
  Result := False;
  Msg := '';
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
  begin
    Msg := 'There is no such library.';
    Exit;
  end;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  for N := 0 to frameLibraryPanel.LibCount - 1 do
    if SameFileName(ExpandFileName(AFileName), ExpandFileName(frameLibraryPanel.LibAt(N).FileName)) then
    begin
      Msg := 'Cannot export over the library file ' + ExtractFileName(AFileName) + ' itself. Choose another name.';
      Exit;
    end;
  Id := -1;
  if SetIndex >= 0 then
  begin
    if SetIndex >= Lib.SetCount then
      Exit;
    Id := Lib.Sets[SetIndex].SymbolID;
  end;
  try
    N := ExportLibraryXML(Lib, AFileName, Id);
    Result := True;
    if N = 1 then
      Msg := '1 symbol written to ' + ExtractFileName(AFileName)
    else
      Msg := IntToStr(N) + ' symbols written to ' + ExtractFileName(AFileName);
  except
    on E: Exception do Msg := 'Cannot export the symbols:' + LineEnding + E.Message;
  end;
end;

{ ===========================================================================
  TfrmMain.ImportLibrarySymbols  (function)
  Parameters:
    LibIndex: Integer - whole number
    const AFileName: String - path of the file
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean
  Notes:
    File > Import symbols (CLibraryDoc::OnFileImportlibrary). The symbols are added to the
    library (importing a file twice adds them twice, as in TinyCAD). Refused while a symbol of
    the library is being edited: the library is read again afterwards, which the editor's symbol
    could not survive.
  =========================================================================== }
function TfrmMain.ImportLibrarySymbols(LibIndex: Integer; const AFileName: String; out Msg: String): Boolean;
var
  Lib: TSymbolLibrary;
  N: Integer;
begin
  Result := False;
  Msg := '';
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
  begin
    Msg := 'There is no such library.';
    Exit;
  end;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if LibraryIsInUse(Lib.FileName) then
  begin
    Msg := 'A symbol of this library is being edited. Close or store it first.';
    Exit;
  end;
  N := 0;
  try
    try
      N := ImportLibraryXML(Lib, AFileName);
      Result := True;
      if N = 1 then
        Msg := '1 symbol added to ' + LibraryName(Lib.FileName)
      else
        Msg := IntToStr(N) + ' symbols added to ' + LibraryName(Lib.FileName);
    except
      on E: Exception do Msg := 'Cannot import the symbols:' + LineEnding + E.Message;
    end;
  finally
    frameLibraryPanel.Reload;      { (symbols stored before a problem stay stored) }
  end;
end;

{ ===========================================================================
  TfrmMain.ExportLibraryDialog  (procedure)
  Parameters:
    ALibIndex: Integer - whole number
    ASetIndex: Integer - whole number
  Notes:
    Asks for the XML file (it starts as the name of the library, or of the symbol, with .xml:
    CFileDialog in TinyCAD) and writes it; the result or the problem is shown in the status bar
    or a message.
  =========================================================================== }
procedure TfrmMain.ExportLibraryDialog(ALibIndex, ASetIndex: Integer);
var
  Msg, Base: String;
  Lib: TSymbolLibrary;
begin
  if (ALibIndex < 0) or (ALibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(ALibIndex);
  Base := LibraryName(Lib.FileName);
  if (ASetIndex >= 0) and (ASetIndex < Lib.SetCount) and (Lib.Sets[ASetIndex].RecordCount > 0) then
    Base := Lib.Sets[ASetIndex].Records[0].Name;
  SaveDlg.Filter := 'XML Library file (*.xml)|*.xml|All files|*.*';
  SaveDlg.DefaultExt := 'xml';
  SaveDlg.FileName := ExportFileName(Base);
  SaveDlg.Options := SaveDlg.Options + [ofOverwritePrompt];
  if not SaveDlg.Execute then
    Exit;
  if ExportLibrarySymbols(ALibIndex, ASetIndex, SaveDlg.FileName, Msg) then
    sbMainBar.Panels[0].Text := Msg
  else
    ReportProblem(Msg);
end;

{ ===========================================================================
  TfrmMain.ImportLibraryDialog  (procedure)
  Parameters:
    ALibIndex: Integer - whole number
  Notes:
    Asks for the XML file and adds its symbols to the library; the result or the problem is
    shown.
  =========================================================================== }
procedure TfrmMain.ImportLibraryDialog(ALibIndex: Integer);
var
  Msg: String;
begin
  if (ALibIndex < 0) or (ALibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  OpenDlg.Filter := 'XML Library file (*.xml)|*.xml|All files|*.*';
  if not OpenDlg.Execute then
    Exit;
  if ImportLibrarySymbols(ALibIndex, OpenDlg.FileName, Msg) then
    sbMainBar.Panels[0].Text := Msg
  else
    ReportProblem(Msg);
end;

{ ===========================================================================
  TfrmMain.DuplicateLibrarySymbol  (function)
  Parameters:
    LibIndex: Integer - which open library
    SetIndex: Integer - which symbol
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean - True if it was done
  Notes:
    Duplicate symbol: stores a copy of the symbol in the same library, its names followed by "
    copy" so that the two can be told apart; the copy is selected.
  =========================================================================== }
function TfrmMain.DuplicateLibrarySymbol(LibIndex, SetIndex: Integer; out Msg: String): Boolean;
var
  Lib: TSymbolLibrary;
  Ed: TSymbolEditor;
  i: Integer;
  Id: Int64;
begin
  Result := False;
  Msg := '';
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) then
    Exit;
  Ed := TSymbolEditor.Create(Lib);
  try
    try
      Ed.OpenSet(Lib.Sets[SetIndex]);
      for i := 0 to Ed.LibrarySet.RecordCount - 1 do
        Ed.LibrarySet.Records[i].Name := Ed.LibrarySet.Records[i].Name + ' copy';
      Id := Ed.CopyTo(Lib);
      Result := True;
    except
      on E: Exception do Msg := 'Cannot duplicate the symbol:' + LineEnding + E.Message;
    end;
  finally
    Ed.Free;
  end;
  frameLibraryPanel.Reload;
  if Result then
    frameLibraryPanel.SelectSymbolId(LibIndex, Id);
end;

{ ===========================================================================
  TfrmMain.CopyLibrarySymbol  (function)
  Parameters:
    LibIndex: Integer - the library the symbol is in
    SetIndex: Integer - which symbol
    TargetIndex: Integer - the library to copy it to
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean - True if it was done
  Notes:
    Copy to: stores a copy of the symbol, with its names and fields, in another open library.
  =========================================================================== }
function TfrmMain.CopyLibrarySymbol(LibIndex, SetIndex, TargetIndex: Integer; out Msg: String): Boolean;
var
  Lib: TSymbolLibrary;
  Ed: TSymbolEditor;
begin
  Result := False;
  Msg := '';
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) or (TargetIndex < 0) or (TargetIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) then
    Exit;
  Ed := TSymbolEditor.Create(Lib);
  try
    try
      Ed.OpenSet(Lib.Sets[SetIndex]);
      Ed.CopyTo(frameLibraryPanel.LibAt(TargetIndex));
      Result := True;
    except
      on E: Exception do Msg := 'Cannot copy the symbol:' + LineEnding + E.Message;
    end;
  finally
    Ed.Free;
  end;
  frameLibraryPanel.Reload;
end;

{ ===========================================================================
  TfrmMain.BeginSymbolProps  (function)
  Parameters:  none
  Returns:
    TfrmSymbolProps - the dialog filled from the symbol being edited, nil when the current
    document is not a symbol; the caller shows it and frees it
  Notes:
    The start of Library > Symbol Properties and of storing a symbol (TinyCAD's Update Library
    dialog).
  =========================================================================== }
function TfrmMain.BeginSymbolProps: TfrmSymbolProps;
begin
  Result := nil;
  if (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  Result := TfrmSymbolProps.Create(Self);
  Result.Load(CurDoc.Symbol, LibraryName(CurDoc.SymbolLibFile));
end;

{ ===========================================================================
  TfrmMain.EndSymbolProps  (procedure)
  Parameters:
    F: TfrmSymbolProps - the dialog
    Accept: Boolean - True for OK
  Notes:
    OK puts the edited names, description, attributes and orientation into the symbol, which
    then has unsaved changes. Cancel changes nothing. The caller frees the dialog.
  =========================================================================== }
procedure TfrmMain.EndSymbolProps(F: TfrmSymbolProps; Accept: Boolean);
var
  S: TLibrarySymbolSet;
begin
  if (not Accept) or (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  S := F.Edited;
  try
    CurDoc.Symbol.ReplaceSet(S);
  finally
    S.Free;
  end;
  CurDoc.Modified := True;
  UpdateDocTabs;
  UpdateFormTitle;
end;

{ ===========================================================================
  TfrmMain.BeginLibraryProps  (function)
  Parameters:
    LibIndex: Integer - whole number
    SetIndex: Integer - whole number
    out Ed: TSymbolEditor - out: set by the call
  Returns:
    TfrmSymbolProps
  Notes:
    The start of Symbol properties in the library list. No editor tab is made.
  =========================================================================== }
function TfrmMain.BeginLibraryProps(LibIndex, SetIndex: Integer; out Ed: TSymbolEditor): TfrmSymbolProps;
var
  Lib: TSymbolLibrary;
begin
  Result := nil;
  Ed := nil;
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) then
    Exit;
  Ed := TSymbolEditor.Create(Lib);
  try
    Ed.OpenSet(Lib.Sets[SetIndex]);
  except
    FreeAndNil(Ed);
    raise;
  end;
  Result := TfrmSymbolProps.Create(Self);
  Result.Load(Ed, LibraryName(Lib.FileName));
end;

{ ===========================================================================
  TfrmMain.EndLibraryProps  (function)
  Parameters:
    F: TfrmSymbolProps
    Ed: TSymbolEditor
    Accept: Boolean - flag
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean
  Notes:
    OK puts the dialog's names, description, attributes and orientation into the symbol, checks
    it as Store in Library does and stores it in its library under the same number, then the
    list is read again with the symbol still chosen. The drawing is untouched.
  =========================================================================== }
function TfrmMain.EndLibraryProps(F: TfrmSymbolProps; Ed: TSymbolEditor; Accept: Boolean; out Msg: String): Boolean;
var
  S: TLibrarySymbolSet;
  Issues: TSymbolIssues;
  i, Li: Integer;
  Id: Int64;
begin
  Result := False;
  Msg := '';
  if (not Accept) or (Ed = nil) then
    Exit;
  S := F.Edited;
  try
    Ed.ReplaceSet(S);
  finally
    S.Free;
  end;
  Issues := Ed.Validate;
  for i := 0 to High(Issues) do
    if Issues[i].Severity = 0 then
    begin
      if Msg <> '' then
        Msg := Msg + LineEnding;
      Msg := Msg + Issues[i].Text;
    end;
  if Msg <> '' then
  begin
    Msg := 'The symbol cannot be stored:' + LineEnding + Msg;
    Exit;
  end;
  try
    Id := Ed.Save;
  except
    on E: Exception do
    begin
      Msg := 'Cannot store the symbol:' + LineEnding + E.Message;
      Exit;
    end;
  end;
  for i := 0 to High(Issues) do
  begin
    if Msg <> '' then
      Msg := Msg + '; ';
    Msg := Msg + Issues[i].Text;
  end;
  if Msg <> '' then
    Msg := 'Symbol stored. Warnings: ' + Msg
  else
    Msg := 'Symbol stored';
  Li := frameLibraryPanel.IndexOfFile(Ed.StoreLibrary.FileName);
  frameLibraryPanel.Reload;
  if Li >= 0 then
    frameLibraryPanel.SelectSymbolId(Li, Id);
  Result := True;
end;

{ ===========================================================================
  TfrmMain.LibrarySymbolProps  (procedure)
  Parameters:
    LibIndex: Integer - whole number
    SetIndex: Integer - whole number
  Notes:
    Symbol properties on a symbol chosen in the library list: only the dialog is shown, and OK
    stores the change in the library. Problems are shown and the dialog is not asked again. A
    symbol that is already open in an editor tab is a different matter, the tab holds the
    current copy: that tab is brought forward and the dialog changes the tab's symbol (unsaved
    until it is stored), so the library and the tab cannot disagree.
  =========================================================================== }
procedure TfrmMain.LibrarySymbolProps(LibIndex, SetIndex: Integer);
var
  Lib: TSymbolLibrary;
  Ed: TSymbolEditor;
  F: TfrmSymbolProps;
  At: Integer;
  Msg: String;
begin
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
    Exit;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) then
    Exit;
  At := SymbolDocIndex(Lib.FileName, Lib.Sets[SetIndex].SymbolID);
  if At >= 0 then
  begin
    ActivateDocument(At);
    DoSymbolProps(nil);
    Exit;
  end;
  try
    F := BeginLibraryProps(LibIndex, SetIndex, Ed);
  except
    on E: Exception do
    begin
      ReportProblem('Cannot open the symbol:' + LineEnding + E.Message);
      Exit;
    end;
  end;
  if F = nil then
    Exit;
  try
    if EndLibraryProps(F, Ed, F.ShowModal = mrOK, Msg) then
      sbMainBar.Panels[0].Text := Msg
    else if Msg <> '' then
      ReportProblem(Msg);
  finally
    F.Free;
    Ed.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.BeginSymbolParts  (function)
  Parameters:  none
  Returns:
    TfrmSymbolParts - the dialog filled from the symbol, nil when the current document is not a
    symbol; the caller shows it and frees it
  Notes:
    The start of Library > Parts per Package.
  =========================================================================== }
function TfrmMain.BeginSymbolParts: TfrmSymbolParts;
begin
  Result := nil;
  if (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  Result := TfrmSymbolParts.Create(Self);
  Result.Load(CurDoc.Symbol.PartCount, CurDoc.Design.Heterogeneous);
end;

{ ===========================================================================
  TfrmMain.EndSymbolParts  (procedure)
  Parameters:
    F: TfrmSymbolParts - the dialog
    Accept: Boolean - True for OK
  Notes:
    OK sets the number of parts and the kind of symbol. The kind is changed while the symbol has
    one part (before the count when it grows, after it when it shrinks to one). A symbol with a
    drawing for each part gains or loses sheets; a shared drawing loses the pins of the parts
    that are gone. The view starts again on the changed design (its undo history is cleared).
  =========================================================================== }
procedure TfrmMain.EndSymbolParts(F: TfrmSymbolParts; Accept: Boolean);
var
  Ed: TSymbolEditor;
  D: TDesignFile;
  Did: Boolean;
begin
  if (not Accept) or (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  Ed := CurDoc.Symbol;
  D := CurDoc.Design;
  Did := False;
  if (F.Hetero <> D.Heterogeneous) and (Ed.PartCount = 1) then
    Did := Ed.ApplyHeterogeneous(D, F.Hetero) or Did;
  if F.Parts <> Ed.PartCount then
  begin
    Ed.ApplyPartCount(D, F.Parts);
    Did := True;
  end;
  if (F.Hetero <> D.Heterogeneous) and (Ed.PartCount = 1) then
    Did := Ed.ApplyHeterogeneous(D, F.Hetero) or Did;
  if (not Did) and (F.Hetero = D.Heterogeneous) then
    Exit;
  CurDoc.Modified := True;
  FView.SetDesign(D, Min(FView.SheetIndex, D.SheetCount - 1));
  RebuildSheetTabs;
  UpdateDocTabs;
  UpdateFormTitle;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.SymbolPartText  (function)
  Parameters:  none
  Returns:
    String - for the status bar
  Notes:
    "Part B of 3" for the part being drawn; empty when the symbol is not being edited or has one
    part.
  =========================================================================== }
function TfrmMain.SymbolPartText: String;
var
  P: Integer;
begin
  Result := '';
  if (CurDoc = nil) or (CurDoc.Symbol = nil) or (CurDoc.Symbol.PartCount < 2) then
    Exit;
  if CurDoc.Design.Heterogeneous then
    P := FView.SheetIndex
  else
    P := CurDoc.Design.EditPart;
  Result := Format('Part %s of %d', [Chr(Ord('A') + P), CurDoc.Symbol.PartCount]);
end;

{ ===========================================================================
  TfrmMain.ShowSymbolPart  (procedure)
  Parameters:
    Part: Integer - the part, 0-based (kept within the symbol's parts)
  Notes:
    Chooses the part drawn: a symbol with a drawing for each part shows that part's sheet; a
    shared drawing shows only the pins of that part, and new pins belong to it.
  =========================================================================== }
procedure TfrmMain.ShowSymbolPart(Part: Integer);
var
  D: TDesignFile;
begin
  if (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  D := CurDoc.Design;
  Part := Max(0, Min(CurDoc.Symbol.PartCount - 1, Part));
  FView.CancelTool;
  if D.Heterogeneous then
  begin
    FView.SetSheetIndex(Part);
    QueueSheetTabRefresh;
    RebuildSheetTabs;
  end
  else
  begin
    D.EditPart := Part;
    D.Sheets[0].Options.EditPart := Part;
    FView.ClearSelection;
    FView.Invalidate;
  end;
  sbMainBar.Panels[0].Text := SymbolPartText;
end;

{ ===========================================================================
  TfrmMain.DoSymbolPart  (procedure)
  Parameters:
    Sender: TObject - the menu item (Tag -1 for the previous part, 1 for the next)
  Notes:
    Library > Previous Part / Next Part.
  =========================================================================== }
procedure TfrmMain.DoSymbolPart(Sender: TObject);
var
  Cur: Integer;
begin
  if (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  if CurDoc.Design.Heterogeneous then
    Cur := FView.SheetIndex
  else
    Cur := CurDoc.Design.EditPart;
  ShowSymbolPart(Cur + (Sender as TComponent).Tag);
end;

{ ===========================================================================
  TfrmMain.DoSymbolCommand  (procedure)
  Parameters:
    Sender: TObject - the library panel
    Cmd: TSymbolCommand - the command chosen in its pop-up menu or the Library menu
  Notes:
    New symbol, Edit symbol, Delete symbol (after asking), Duplicate symbol and Symbol
    properties (the symbol is opened for editing and the dialog shown) on the symbol chosen in
    the library list.
  =========================================================================== }
procedure TfrmMain.DoSymbolCommand(Sender: TObject; Cmd: TSymbolCommand);
var
  Li, Si: Integer;
  Msg: String;
begin
  Li := frameLibraryPanel.SelectedLibIndex;
  Si := frameLibraryPanel.SelectedSetIndex;
  case Cmd of
    scNew: NewSymbolDoc(Li);
    scEdit: OpenSymbolDoc(Li, Si);
    scDelete:
      if (Li >= 0) and (Si >= 0) and
         (MessageDlg(lAppName, 'Delete this symbol from its library?', mtConfirmation, [mbYes, mbNo], 0) = mrYes) then
        if not DeleteLibrarySymbol(Li, Si, Msg) then
          ReportProblem(Msg);
    scDuplicate:
      if not DuplicateLibrarySymbol(Li, Si, Msg) then
        ReportProblem(Msg);
    scProperties:
      LibrarySymbolProps(Li, Si);
    scExportSymbol: ExportLibraryDialog(Li, Si);
    scExportLibrary: ExportLibraryDialog(Li, -1);
    scImport: ImportLibraryDialog(Li);
  end;
end;

{ ===========================================================================
  TfrmMain.DoSymbolCopyTo  (procedure)
  Parameters:
    Sender: TObject - the library panel
    TargetIndex: Integer - the library chosen
  Notes:
    Copy to: the symbol chosen in the list is copied to another open library.
  =========================================================================== }
procedure TfrmMain.DoSymbolCopyTo(Sender: TObject; TargetIndex: Integer);
var
  Msg: String;
begin
  if not CopyLibrarySymbol(frameLibraryPanel.SelectedLibIndex, frameLibraryPanel.SelectedSetIndex, TargetIndex, Msg) then
    if Msg <> '' then
      ReportProblem(Msg);
end;

{ ===========================================================================
  TfrmMain.LibraryQueryClose  (procedure)
  Parameters:
    Sender: TObject - the library panel
    const FileName: String - path of the file
    var Allow: Boolean - flag (in/out: changed by the call)
  Notes:
    A library cannot be closed while one of its symbols is being edited.
  =========================================================================== }
procedure TfrmMain.LibraryQueryClose(Sender: TObject; const FileName: String; var Allow: Boolean);
begin
  if LibraryIsInUse(FileName) then
  begin
    Allow := False;
    ReportProblem('A symbol of this library is being edited. Close or store it first.');
  end;
end;

{ ===========================================================================
  TfrmMain.DoSymbolMenuCommand  (procedure)
  Parameters:
    Sender: TObject - the Library menu item (its Tag is the TSymbolCommand)
  Notes:
    The symbol commands of the Library menu act on the symbol chosen in the library list, as the
    list's pop-up menu does.
  =========================================================================== }
procedure TfrmMain.DoSymbolMenuCommand(Sender: TObject);
begin
  frameLibraryPanel.Command(TSymbolCommand((Sender as TComponent).Tag));
end;

{ ===========================================================================
  TfrmMain.DoStoreSymbol  (procedure)
  Parameters:
    Sender: TObject - the menu item or Save
  Notes:
    Store in library (and File > Save of a symbol): the Update Library dialog is shown first
    (names, description, attributes); OK stores the symbol. Problems are shown.
  =========================================================================== }
procedure TfrmMain.DoStoreSymbol(Sender: TObject);
var
  F: TfrmSymbolProps;
  Msg: String;
begin
  if (CurDoc = nil) or (CurDoc.Symbol = nil) then
    Exit;
  F := BeginSymbolProps;
  try
    if F.ShowModal <> mrOK then
      Exit;
    EndSymbolProps(F, True);
  finally
    F.Free;
  end;
  if StoreSymbolDoc(CurDoc, Msg) then
    sbMainBar.Panels[0].Text := Msg
  else
    ReportProblem(Msg);
end;

{ ===========================================================================
  TfrmMain.DoSymbolProps  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Library > Symbol Properties...: shows the dialog for the symbol being edited.
  =========================================================================== }
procedure TfrmMain.DoSymbolProps(Sender: TObject);
var
  F: TfrmSymbolProps;
begin
  F := BeginSymbolProps;
  if F = nil then
    Exit;
  try
    EndSymbolProps(F, F.ShowModal = mrOK);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoSymbolParts  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Library > Parts per Package...: shows the dialog for the symbol being edited.
  =========================================================================== }
procedure TfrmMain.DoSymbolParts(Sender: TObject);
var
  F: TfrmSymbolParts;
begin
  F := BeginSymbolParts;
  if F = nil then
    Exit;
  try
    EndSymbolParts(F, F.ShowModal = mrOK);
  finally
    F.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.BuildSymbolMenu  (procedure)
  Parameters:  none
  Notes:
    Adds the symbol editor's commands to the Library menu: the symbol commands of the library
    list, the Pin and Origin tools, and for the symbol being edited its properties, parts and
    Store in library.
  =========================================================================== }
procedure TfrmMain.BuildSymbolMenu;

  function Add(const ACaption, AHint: String; AHandler: TNotifyEvent; ATag: Integer = 0): TMenuItem;
  begin
    Result := TMenuItem.Create(Self);
    Result.Caption := ACaption;
    Result.Hint := AHint;
    Result.OnClick := AHandler;
    Result.Tag := ATag;
    mLIbrary.Add(Result);
  end;

  function Sep: TMenuItem;
  begin
    Result := Add('-', '', nil);
  end;

  procedure ToolItem(var Item: TMenuItem; const ACaption, AHint: String; ATool: TViewTool);
  begin
    Item := Add(ACaption, AHint, @DoToolMenu, Ord(ATool));
    Item.GroupIndex := 2;
    Item.AutoCheck := False;
    Item.RadioItem := True;
    FToolMenus[ATool] := Item;
  end;

begin
  sepSymbol1 := Sep;
  miSymNew := Add('&New Symbol...', 'Draw a new symbol for the library chosen in the library list', @DoSymbolMenuCommand, Ord(scNew));
  miSymEdit := Add('&Edit Symbol', 'Open the symbol chosen in the library list for drawing', @DoSymbolMenuCommand, Ord(scEdit));
  miSymDuplicate := Add('D&uplicate Symbol', 'Store a copy of the chosen symbol in its library', @DoSymbolMenuCommand, Ord(scDuplicate));
  miSymDelete := Add('&Delete Symbol', 'Delete the chosen symbol from its library', @DoSymbolMenuCommand, Ord(scDelete));
  miSymCommandProps := Add('Symbol &Properties of Chosen...', 'Change the names, description and attributes of the chosen symbol', @DoSymbolMenuCommand, Ord(scProperties));
  sepSymbol3 := Sep;
  miSymExport := Add('E&xport Symbol...', 'Write the symbol chosen in the library list to an XML file', @DoSymbolMenuCommand, Ord(scExportSymbol));
  miSymExportLib := Add('Export &all Symbols...', 'Write every symbol of the library chosen in the library list to an XML file', @DoSymbolMenuCommand, Ord(scExportLibrary));
  miSymImport := Add('&Import Symbols...', 'Add the symbols of an XML file to the library chosen in the library list', @DoSymbolMenuCommand, Ord(scImport));
  sepSymbol2 := Sep;
  ToolItem(miSymPin, 'Pi&n', 'Place pins on the symbol being edited', vtPin);
  ToolItem(miSymOrigin, 'Or&igin', 'Set the origin of the symbol being edited, the point it is placed by', vtOrigin);
  miSymProps := Add('Symbol Pro&perties...', 'Names, description and attributes of the symbol being edited', @DoSymbolProps);
  miSymParts := Add('Parts per Pac&kage...', 'The number of parts of the symbol being edited, and whether each has its own drawing', @DoSymbolParts);
  miSymPrevPart := Add('Pre&vious Part', 'Draw the previous part of the symbol', @DoSymbolPart, -1);
  miSymNextPart := Add('Next Pa&rt', 'Draw the next part of the symbol', @DoSymbolPart, 1);
  miSymStore := Add('&Store in Library', 'Store the symbol being edited in its library', @DoStoreSymbol);
end;

{ ===========================================================================
  TfrmMain.LibraryMenuOpen  (procedure)
  Parameters:
    Sender: TObject - the Library menu
  Notes:
    The Library menu is opening: its symbol commands are brought up to date.
  =========================================================================== }
procedure TfrmMain.LibraryMenuOpen(Sender: TObject);
begin
  UpdateSymbolMenu;
end;

{ ===========================================================================
  TfrmMain.UpdateSymbolMenu  (procedure)
  Parameters:  none
  Notes:
    Enables the symbol commands that can be used now: the library list's commands as the list's
    pop-up menu does, the others only while a symbol is the current document.
  =========================================================================== }
procedure TfrmMain.UpdateSymbolMenu;
var
  Sym: Boolean;
begin
  if miSymNew = nil then
    Exit;
  Sym := (CurDoc <> nil) and (CurDoc.Symbol <> nil);
  miSymNew.Enabled := frameLibraryPanel.CommandEnabled(scNew);
  miSymEdit.Enabled := frameLibraryPanel.CommandEnabled(scEdit);
  miSymDuplicate.Enabled := frameLibraryPanel.CommandEnabled(scDuplicate);
  miSymDelete.Enabled := frameLibraryPanel.CommandEnabled(scDelete);
  miSymCommandProps.Enabled := frameLibraryPanel.CommandEnabled(scProperties);
  miSymExport.Enabled := frameLibraryPanel.CommandEnabled(scExportSymbol);
  miSymExportLib.Enabled := frameLibraryPanel.CommandEnabled(scExportLibrary);
  miSymImport.Enabled := frameLibraryPanel.CommandEnabled(scImport);
  miSymPin.Enabled := Sym or ((FView <> nil) and (FView.Sheet <> nil) and FView.Sheet.IsHierarchicalSymbol);
  miDrawPin.Visible := miSymPin.Enabled;      { (the Draw tab's Pin button is there only where a pin can be placed) }
  miSymOrigin.Enabled := Sym;
  miSymProps.Enabled := Sym;
  miSymParts.Enabled := Sym;
  miSymStore.Enabled := Sym;
  miSymPrevPart.Enabled := Sym and (CurDoc.Symbol.PartCount > 1);
  miSymNextPart.Enabled := miSymPrevPart.Enabled;
end;

{ ===========================================================================
  TfrmMain.DoOpenLibrary  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: lets the user pick a .TCLib library and opens it in the library panel.
  =========================================================================== }
procedure TfrmMain.DoOpenLibrary(Sender: TObject);
var
  i: Integer;
begin
  OpenDlg.Filter := 'Symbol libraries (*.TCLib)|*.TCLib;*.tclib|All files|*.*';
  OpenDlg.Options := OpenDlg.Options + [ofAllowMultiSelect];      // several libraries can be opened at once
  try
    if OpenDlg.Execute then
      for i := 0 to OpenDlg.Files.Count - 1 do
        OpenLibraryFile(OpenDlg.Files[i]);
  except
    on E: Exception do
      MessageDlg(lAppName, 'Cannot open the library:'#10 + E.Message +
        '', mtError, [mbOK], 0);
  end;
  OpenDlg.Options := OpenDlg.Options - [ofAllowMultiSelect];
end;

{ ===========================================================================
  TfrmMain.DoFileExit  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: closes the window (asking about unsaved changes).
  =========================================================================== }
procedure TfrmMain.DoFileExit(Sender: TObject);
begin
  Close;
end;

{ ===========================================================================
  TfrmMain.DoDelete  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Menu handler: deletes the selected objects.
  =========================================================================== }
procedure TfrmMain.DoDelete(Sender: TObject);
begin
  { Del pressed in a text box: the menu's shortcut gets the key before the box does, so the box's editing is done here }
  if FDelKeyInEdit and (ActiveControl <> nil) then
  begin
    FDelKeyInEdit := False;
    if (ActiveControl is TEdit) and (TEdit(ActiveControl).Text = '') and (TEdit(ActiveControl).Tag >= 0) and (TEdit(ActiveControl).Tag <= High(FProps)) and
       (FProps[TEdit(ActiveControl).Tag].Def.Name = 'text') then
    begin
      { the empty text box of a selected text, label or power symbol: Del deletes the object }
      if (FView <> nil) and (FView.SelectedCount = 1) then
        FView.DeleteSelection;
    end
    else
      EditDeleteForward(ActiveControl);
    Exit;
  end;
  FView.DeleteSelection;
end;

{ ===========================================================================
  TfrmMain.EditDeleteForward  (function)
  Parameters:
    AControl: TWinControl
  Returns:
    Boolean
  Notes:
    What Del does in a text box: removes the selected text, or the character to the right of the
    caret (Backspace removes the one to the left; that key is not a shortcut, so the box does it
    itself). Counts characters, not bytes, so accented letters and the like go whole. A box that
    cannot be typed in (read only, or a list-only combo box) is left alone.
  =========================================================================== }
function TfrmMain.EditDeleteForward(AControl: TWinControl): Boolean;
begin
  Result := True;
  if AControl is TCustomEdit then
    with TCustomEdit(AControl) do
    begin
      if ReadOnly then
        Exit;
      if SelLength > 0 then
        SelText := ''
      else if SelStart < UTF8Length(Text) then
      begin
        SelLength := 1;
        SelText := '';
      end;
    end
  else if AControl is TCustomMemo then
    with TCustomMemo(AControl) do
    begin
      if ReadOnly then
        Exit;
      if SelLength > 0 then
        SelText := ''
      else if SelStart < UTF8Length(Text) then
      begin
        SelLength := 1;
        SelText := '';
      end;
    end
  else if (AControl is TCustomComboBox) and (TCustomComboBox(AControl).Style in [csDropDown, csSimple, csOwnerDrawFixed, csOwnerDrawVariable]) and
          (TCustomComboBox(AControl).Style <> csDropDownList) then
    with TCustomComboBox(AControl) do
    begin
      if SelLength > 0 then
        SelText := ''
      else if SelStart < UTF8Length(Text) then
      begin
        SelLength := 1;
        SelText := '';
      end;
    end
  else
    Result := False;
end;

{ ===========================================================================
  TfrmMain.FormKeyUp  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    var Key: Word - key code (in/out: changed by the call)
    Shift: TShiftState - modifier keys held down
  Notes:
    Ends the "Del pressed in a text box" mark set by FormKeyDown, so a Del that no menu took
    cannot affect a later Delete command.
  =========================================================================== }
procedure TfrmMain.FormKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_DELETE then
    FDelKeyInEdit := False;
end;

{ ===========================================================================
  TfrmMain.DoSelectAll  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Menu handler: selects everything on the sheet.
  =========================================================================== }
procedure TfrmMain.DoSelectAll(Sender: TObject);
begin
  FView.SelectAll;
end;

{ ===========================================================================
  TfrmMain.ColorButtonClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    OnClick of the color buttons of the property panels, which runs just before the button shows
    its color dialog: on Windows the dialog is then put at the left edge of the button with its
    top at the button's bottom (osver.BeginColorDlgPlacement). Elsewhere nothing is done. Color
    dialogs that come from a menu are not touched.
  =========================================================================== }
procedure TfrmMain.ColorButtonClick(Sender: TObject);
{$IFDEF WINDOWS}
var
  B: TControl;
  P: TPoint;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  B := Sender as TControl;
  P := B.ClientToScreen(Point(0, 0));
  BeginColorDlgPlacement(Rect(P.X, P.Y, P.X + B.Width, P.Y + B.Height), Handle);
  {$ENDIF}
end;

{ ===========================================================================
  TfrmMain.DoSelectAllAlike  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Menu handler (the sheet's pop-up menu): selects every object of the same kind as the
    selected ones (what the right click chose), instead of everything on the sheet.
  =========================================================================== }
procedure TfrmMain.DoSelectAllAlike(Sender: TObject);
begin
  FView.SelectAllAlike;
end;

{ ===========================================================================
  TfrmMain.DoUndo  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: undoes the last action.
  =========================================================================== }
procedure TfrmMain.DoUndo(Sender: TObject);
begin
  FView.DoUndo;
end;

{ ===========================================================================
  TfrmMain.DoRedo  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: redoes the last undone action.
  =========================================================================== }
procedure TfrmMain.DoRedo(Sender: TObject);
begin
  FView.DoRedo;
end;

{ ===========================================================================
  TfrmMain.DoCut  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: copies the selection to the clipboard and deletes it.
  =========================================================================== }
procedure TfrmMain.DoCut(Sender: TObject);
begin
  FView.CutSelection;
end;

{ ===========================================================================
  TfrmMain.DoCopy  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: copies the selection to the clipboard in TinyCAD's format.
  =========================================================================== }
procedure TfrmMain.DoCopy(Sender: TObject);
begin
  FView.CopyToClipboard;
end;

{ ===========================================================================
  TfrmMain.DoPaste  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: pastes what is on the clipboard (from this program or from TinyCAD); the pasted
    objects follow the mouse until a click drops them.
  =========================================================================== }
procedure TfrmMain.DoPaste(Sender: TObject);
begin
  FView.PasteFromClipboard;
end;

{ ===========================================================================
  TfrmMain.DoDuplicate  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: copies and pastes the selection in one step.
  =========================================================================== }
procedure TfrmMain.DoDuplicate(Sender: TObject);
begin
  FView.DuplicateSelection;
end;

{ ===========================================================================
  TfrmMain.DoRotateLeft  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: rotates the selection left.
  =========================================================================== }
procedure TfrmMain.DoRotateLeft(Sender: TObject);
begin
  FView.RotateSelection(2);
end;

{ ===========================================================================
  TfrmMain.DoRotateRight  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: rotates the selection right.
  =========================================================================== }
procedure TfrmMain.DoRotateRight(Sender: TObject);
begin
  FView.RotateSelection(3);
end;

{ ===========================================================================
  TfrmMain.DoFlip  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: flips the selection left to right.
  =========================================================================== }
procedure TfrmMain.DoFlip(Sender: TObject);
begin
  FView.RotateSelection(4);
end;

{ ===========================================================================
  TfrmMain.DoBringToFront  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: draws the selection on top of everything else.
  =========================================================================== }
procedure TfrmMain.DoBringToFront(Sender: TObject);
begin
  FView.BringToFront;
end;

{ ===========================================================================
  TfrmMain.DoSendToBack  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: draws the selection underneath everything else.
  =========================================================================== }
procedure TfrmMain.DoSendToBack(Sender: TObject);
begin
  FView.SendToBack;
end;

{ ===========================================================================
  TfrmMain.pnlLeftClick  (procedure)
  Parameters:
    Sender: TObject - the panel
  Notes:
    Click handler of the left panel; nothing to do.
  =========================================================================== }
procedure TfrmMain.pnlLeftClick(Sender: TObject);
begin

end;

{ ===========================================================================
  TfrmMain.DoToolButton  (procedure)
  Parameters:
    Sender: TObject - the tool button
  Notes:
    Ribbon handler: starts the drawing tool whose number is in the button's Tag (or returns to
    select).
  =========================================================================== }
procedure TfrmMain.DoToolButton(Sender: TObject);
var
  T: TViewTool;
begin
  T := TViewTool((Sender as TComponent).Tag);      // a speed button or a menu item whose Tag is the tool
  if FView.Sheet = nil then
  begin
    ShowMessage('Create or open a document first.');
    Exit;
  end;
  if T = vtSelect then
    FView.CancelTool
  else
    FView.BeginTool(T);
  UpdateRibbonState;      // (a click on a pressed button lifts it; it is pressed again if it is the tool)
end;

{ ===========================================================================
  TfrmMain.DoToolMenu  (procedure)
  Parameters:
    Sender: TObject - the tool button
  Notes:
    Ribbon handler: starts the drawing tool whose number is in the button's Tag (or returns to
    select).
  =========================================================================== }
procedure TfrmMain.DoToolMenu(Sender: TObject);
var
  T: TViewTool;
begin
  T := TViewTool((Sender as TComponent).Tag);      // a speed button or a menu item whose Tag is the tool
  if FView.Sheet = nil then
  begin
    ShowMessage('Create or open a document first.');
    Exit;
  end;
  if T = vtSelect then
    FView.CancelTool
  else
    FView.BeginTool(T);      // (the Insert menu's checks follow the tool: UpdateRibbonState)
end;

{ ===========================================================================
  TfrmMain.DoPlaceSymbol  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: starts placing the symbol selected in the library panel, opening a library first if
    none is open.
  =========================================================================== }
procedure TfrmMain.DoPlaceSymbol(Sender: TObject);
begin
  if frameLibraryPanel.Lib = nil then
    DoOpenLibrary(Sender);
  if frameLibraryPanel.Lib <> nil then
    frameLibraryPanel.PlaceSelected;
end;

{ ===========================================================================
  TfrmMain.DoAddSheet  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: adds a sheet with the same paper, border, title block and grid as the current one,
    as one undo step, and shows it.
  =========================================================================== }
procedure TfrmMain.DoAddSheet(Sender: TObject);
var
  S, Src: TDesignSheet;
begin
  if FDesign = nil then
    Exit;
  if SymbolSheetsLocked then
    Exit;
  Src := FView.Sheet;
  FView.BeginChange('Add sheet');
  S := FDesign.AddSheet;
  if Src <> nil then
  begin
    S.Details.PageWidth := Src.Details.PageWidth;
    S.Details.PageHeight := Src.Details.PageHeight;
    S.Details.AutoSheets := Src.Details.AutoSheets;
    S.Details.ShowBorder := Src.Details.ShowBorder;
    S.Details.BorderMargin := Src.Details.BorderMargin;
    S.Details.Title := Src.Details.Title;
    S.Details.Org := Src.Details.Org;
    S.Details.DocNo := Src.Details.DocNo;
    S.Snap.Grid := Src.Snap.Grid;
    S.Snap.GridSnap := Src.Snap.GridSnap;
  end;
  FView.CommitChange(True);
  RebuildSheetTabs;
  tcSheetTabs.TabIndex := FDesign.SheetCount - 1;
  FView.SetSheetIndex(FDesign.SheetCount - 1);
  QueueSheetTabRefresh;
end;

{ ===========================================================================
  TfrmMain.HierarchyMenuOpen  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The menu is opening: the hierarchical commands are enabled as TinyCAD does - inserting a
    design needs a sheet that is not the hierarchical symbol itself, adding the symbol sheet
    needs a design that does not have one, and the commands on a placed design need one
    selected.
  =========================================================================== }
procedure TfrmMain.HierarchyMenuOpen(Sender: TObject);
var
  Sheet: TDesignSheet;
  Have, Sel: Boolean;
begin
  Sheet := nil;
  if FView <> nil then
    Sheet := FView.Sheet;
  Have := (FDesign <> nil) and (Sheet <> nil) and (not IsSymbolDoc);
  Sel := Have and (SelectedHierarchical <> nil);
  mInsertDesign.Enabled := Have and (not Sheet.IsHierarchicalSymbol);
  mAddHierSymbol.Enabled := Have and (not FDesign.HasHierarchicalSheet);
  mAddHierSheet.Enabled := mAddHierSymbol.Enabled;
  mReloadHier.Enabled := Sel;
  mChangeHier.Enabled := Sel;
  mOpenHier.Enabled := Sel;
end;

{ ===========================================================================
  TfrmMain.ChooseDesignFile  (function)
  Parameters:
    const ATitle: String - text
  Returns:
    String
  Notes:
    The Open dialog set to design files (TinyCAD's "TinyCAD file (*.dsn)" and all files); its
    settings are put back afterwards so Open is not affected.
  =========================================================================== }
function TfrmMain.ChooseDesignFile(const ATitle: String): String;
var
  OldFilter, OldTitle, OldName: String;
  OldOptions: TOpenOptions;
begin
  Result := '';
  OldFilter := OpenDlg.Filter; OldTitle := OpenDlg.Title; OldName := OpenDlg.FileName; OldOptions := OpenDlg.Options;
  try
    OpenDlg.Title := ATitle;
    OpenDlg.Filter := 'TinyCAD file (*.dsn)|*.dsn|All files (*.*)|*.*';
    OpenDlg.FileName := '';
    OpenDlg.Options := OpenDlg.Options - [ofAllowMultiSelect];
    if OpenDlg.Execute then
      Result := OpenDlg.FileName;
  finally
    OpenDlg.Filter := OldFilter; OpenDlg.Title := OldTitle; OpenDlg.FileName := OldName; OpenDlg.Options := OldOptions;
  end;
end;

{ ===========================================================================
  TfrmMain.InsertDesign  (function)
  Parameters:
    const AFileName: String - path of the file
  Returns:
    Boolean
  Notes:
    OnSelectHierarchical: puts any drawing tool away, reads the design (its hierarchical symbol
    sheet) and, when that works, makes the symbol the thing that follows the mouse until it is
    clicked. A design that cannot be read is reported and nothing is placed. Not offered on the
    hierarchical symbol sheet or while a library symbol is being edited.
  =========================================================================== }
function TfrmMain.InsertDesign(const AFileName: String): Boolean;
var
  H: TDrawHierarchicalSymbol;
begin
  Result := False;
  if (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  if IsSymbolDoc or FView.Sheet.Options.EditLibrary then begin sbMainBar.Panels[0].Text := 'Other designs cannot be placed while a library symbol is being edited'; Exit; end;
  if FView.Sheet.IsHierarchicalSymbol then begin sbMainBar.Panels[0].Text := 'A design cannot be placed on the hierarchical symbol sheet'; Exit; end;
  FView.BeginTool(vtSelect);
  H := TDrawHierarchicalSymbol.Create(FView.Sheet.Options);
  if not H.Load(ExpandFileName(AFileName)) then
  begin
    ReportProblem(H.LoadError);
    H.Free;
    Exit;
  end;
  H.NewRotation;
  FView.BeginPlace(H);
  Result := True;
end;

{ ===========================================================================
  TfrmMain.DoInsertDesign  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: Special > Insert another design as symbol...: asks for the design, then places it.
  =========================================================================== }
procedure TfrmMain.DoInsertDesign(Sender: TObject);
var
  F: String;
begin
  if (FDesign = nil) or (FView.Sheet = nil) then begin ShowMessage('Create or open a document first.'); Exit; end;
  F := ChooseDesignFile('Insert another design as symbol');
  if F <> '' then
    InsertDesign(F);
end;

{ ===========================================================================
  TfrmMain.AddHierarchicalSymbol  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    OnContextAddhierarchicalsymbol: puts any drawing tool away and adds the hierarchical symbol
    sheet in front of the others, with the paper and title block of the sheet being shown, as
    one undo step, and shows it. The design can have only one.
  =========================================================================== }
function TfrmMain.AddHierarchicalSymbol: Boolean;
var
  S, Src: TDesignSheet;
begin
  Result := False;
  if FDesign = nil then
    Exit;
  if SymbolSheetsLocked then
    Exit;
  if FDesign.HasHierarchicalSheet then begin sbMainBar.Panels[0].Text := 'This design already has a hierarchical symbol'; Exit; end;
  Src := FView.Sheet;
  FView.BeginTool(vtSelect);
  FView.BeginChange('Add hierarchical symbol');
  S := FDesign.AddHierarchicalSheet;
  if Src <> nil then
  begin
    S.Details.PageWidth := Src.Details.PageWidth;
    S.Details.PageHeight := Src.Details.PageHeight;
    S.Details.AutoSheets := Src.Details.AutoSheets;
    S.Details.ShowBorder := Src.Details.ShowBorder;
    S.Details.BorderMargin := Src.Details.BorderMargin;
    S.Details.Title := Src.Details.Title;
    S.Details.Org := Src.Details.Org;
    S.Details.DocNo := Src.Details.DocNo;
    S.Snap.Grid := Src.Snap.Grid;
    S.Snap.GridSnap := Src.Snap.GridSnap;
  end;
  FView.CommitChange(True);
  RebuildSheetTabs;
  tcSheetTabs.TabIndex := 0;
  FView.SetSheetIndex(0);
  QueueSheetTabRefresh;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.DoAddHierarchicalSymbol  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: Special > Add hierarchical symbol, and the same command in the Sheet menu.
  =========================================================================== }
procedure TfrmMain.DoAddHierarchicalSymbol(Sender: TObject);
begin
  AddHierarchicalSymbol;
end;

{ ===========================================================================
  TfrmMain.SelectedHierarchical  (function)
  Parameters:  none
  Returns:
    TDrawHierarchicalSymbol
  Notes:
    What the commands on a placed design act on.
  =========================================================================== }
function TfrmMain.SelectedHierarchical: TDrawHierarchicalSymbol;
begin
  Result := nil;
  if (FView <> nil) and (FView.SelectedCount = 1) and (FView.SelectedObject(0) is TDrawHierarchicalSymbol) then
    Result := FView.SelectedObject(0) as TDrawHierarchicalSymbol;
end;

{ ===========================================================================
  TfrmMain.ReloadSelectedDesign  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    ID_CONTEXT_RELOADSYMBOLFROMDESIGN: forgets what was read from the selected placed design and
    reads its file again, so changes made to that design show. Not an edit of this design, so
    not an undo step. A design that can no longer be read is reported and drawn as the plain
    box.
  =========================================================================== }
function TfrmMain.ReloadSelectedDesign: Boolean;
var
  H: TDrawHierarchicalSymbol;
begin
  Result := False;
  H := SelectedHierarchical;
  if H = nil then
    Exit;
  Result := H.Load(H.FileName);
  if not Result then
    ReportProblem(H.LoadError);
  H.UpdateLayout;
  FView.Invalidate;
end;

{ ===========================================================================
  TfrmMain.ChangeSelectedDesign  (function)
  Parameters:
    const AFileName: String - path of the file
  Returns:
    Boolean
  Notes:
    The Design... button of TinyCAD's symbol panel: the selected placed design is given another
    design file, as one undo step. If the file cannot be read the symbol keeps the one it had
    (and the reason is reported). The labels are laid out again for the new size (the C++ leaves
    them).
  =========================================================================== }
function TfrmMain.ChangeSelectedDesign(const AFileName: String): Boolean;
var
  H, Test: TDrawHierarchicalSymbol;
  Old: String;
begin
  Result := False;
  H := SelectedHierarchical;
  if H = nil then
    Exit;
  Test := TDrawHierarchicalSymbol.Create(FView.Sheet.Options);
  try
    if not Test.Load(ExpandFileName(AFileName)) then
    begin
      ReportProblem(Test.LoadError);
      Exit;
    end;
  finally
    Test.Free;
  end;
  Old := H.FileName;
  FView.BeginChange('Change design');
  Result := H.Load(ExpandFileName(AFileName));
  if Result then
    H.NewRotation
  else
    H.Load(Old);
  FView.CommitChange(Result);
  FView.Invalidate;
end;

{ ===========================================================================
  TfrmMain.OpenSelectedDesign  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    ID_CONTEXT_OPENDESIGN: opens the selected placed design's file as a document (a file that is
    already open is shown).
  =========================================================================== }
function TfrmMain.OpenSelectedDesign: Boolean;
var
  H: TDrawHierarchicalSymbol;
begin
  Result := False;
  H := SelectedHierarchical;
  if H = nil then
    Exit;
  if not FileExists(H.FileName) then begin ReportProblem('File not found: ' + H.FileName); Exit; end;
  try
    OpenDesignFile(H.FileName);
    Result := True;
  except
    on E: Exception do ReportProblem('Cannot open ' + H.FileName + ':' + LineEnding + E.Message);
  end;
end;

{ ===========================================================================
  TfrmMain.DoReloadHierSymbol  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: Special > Reload symbol from design.
  =========================================================================== }
procedure TfrmMain.DoReloadHierSymbol(Sender: TObject);
begin
  ReloadSelectedDesign;
end;

{ ===========================================================================
  TfrmMain.DoChangeHierDesign  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: Special > Change design of symbol...: asks for the design.
  =========================================================================== }
procedure TfrmMain.DoChangeHierDesign(Sender: TObject);
var
  F: String;
begin
  if SelectedHierarchical = nil then
    Exit;
  F := ChooseDesignFile('Choose the design of the symbol');
  if F <> '' then
    ChangeSelectedDesign(F);
end;

{ ===========================================================================
  TfrmMain.DoOpenHierDesign  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler: Special > Open design of symbol.
  =========================================================================== }
procedure TfrmMain.DoOpenHierDesign(Sender: TObject);
begin
  OpenSelectedDesign;
end;

{ ===========================================================================
  TfrmMain.DoProperties  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: properties are on the ribbon now, so bring the Properties tab forward.
  =========================================================================== }
procedure TfrmMain.DoProperties(Sender: TObject);
begin
  { the properties are on the View ribbon }
  ShowRibbonTab(PROPS_TAB);
end;

{ ===========================================================================
  TfrmMain.DoInsertLadder  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: starts the ladder rails tool.
  =========================================================================== }
procedure TfrmMain.DoInsertLadder(Sender: TObject);
begin
  if FView.Sheet = nil then begin ShowMessage('Create or open a document first.'); Exit; end;
  FView.BeginTool(vtLadder);
end;

{ ===========================================================================
  TfrmMain.DoRemoveSheet  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Menu handler: removes the current sheet after asking, with an undo available.
  =========================================================================== }
procedure TfrmMain.DoRemoveSheet(Sender: TObject);
begin
  if SymbolSheetsLocked then
    Exit;
  RemoveCurrentSheet(True);
end;

{ ===========================================================================
  TfrmMain.DoRenameSheet  (procedure)
  Parameters:
    Sender: TObject - the button, menu item or tab
  Notes:
    Handler (also a double click on a sheet tab): asks for a new name for the current sheet.
  =========================================================================== }
procedure TfrmMain.DoRenameSheet(Sender: TObject);
var
  Cur: String;
begin
  if SymbolSheetsLocked then
    Exit;
  if (FDesign = nil) or (tcSheetTabs.TabIndex < 0) or (tcSheetTabs.TabIndex >= FDesign.SheetCount) then
    Exit;      // (not the "+" tab)
  Cur := tcSheetTabs.Tabs[tcSheetTabs.TabIndex];
  if InputQuery('Rename sheet', 'Name of the sheet:', Cur) then
    RenameCurrentSheet(Cur);
end;

{ ===========================================================================
  TfrmMain.DoMoveSheetLeft  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: moves the current sheet one place to the left.
  =========================================================================== }
procedure TfrmMain.DoMoveSheetLeft(Sender: TObject);
begin
  if SymbolSheetsLocked then
    Exit;
  MoveCurrentSheet(-1);
end;

{ ===========================================================================
  TfrmMain.DoMoveSheetRight  (procedure)
  Parameters:
    Sender: TObject - the button or menu item
  Notes:
    Handler: moves the current sheet one place to the right.
  =========================================================================== }
procedure TfrmMain.DoMoveSheetRight(Sender: TObject);
begin
  if SymbolSheetsLocked then
    Exit;
  MoveCurrentSheet(1);
end;

{ ===========================================================================
  TfrmMain.RemoveCurrentSheet  (function)
  Parameters:
    Confirm: Boolean - True to ask first (and to explain when it cannot be done)
  Returns:
    Boolean - True if a sheet was removed
  Notes:
    Removes the sheet being shown, with everything on it, as one undo step, and shows the sheet
    that took its place. A design keeps at least one sheet.
  =========================================================================== }
function TfrmMain.RemoveCurrentSheet(Confirm: Boolean): Boolean;
var
  Idx, NewIdx: Integer;
begin
  Result := False;
  if FDesign = nil then
    Exit;
  if FDesign.SheetCount <= 1 then
  begin
    if Confirm then
      ShowMessage('A design needs at least one sheet.');
    Exit;
  end;
  Idx := FView.SheetIndex;
  if Confirm and (MessageDlg('Remove "' + tcSheetTabs.Tabs[Idx] + '" and everything on it?' + LineEnding +
      'You can undo this.', mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
  FView.BeginChange('Remove sheet');
  Result := FDesign.RemoveSheet(Idx);
  NewIdx := Min(Idx, FDesign.SheetCount - 1);
  FView.SetSheetIndex(NewIdx);
  QueueSheetTabRefresh;
  FView.CommitChange(Result);
  RebuildSheetTabs;
end;

{ ===========================================================================
  TfrmMain.RenameCurrentSheet  (procedure)
  Parameters:
    const NewName: String - the new name
  Notes:
    Gives the sheet being shown a name (an empty name goes back to "Sheet N") as one undo step.
  =========================================================================== }
procedure TfrmMain.RenameCurrentSheet(const NewName: String);
var
  Idx: Integer;
begin
  if FDesign = nil then
    Exit;
  Idx := FView.SheetIndex;
  if FDesign.Sheets[Idx].IsHierarchicalSymbol then
    Exit;       // (its name is fixed, as TinyCAD's is)
  if FDesign.Sheets[Idx].SheetName = Trim(NewName) then
    Exit;
  FView.BeginChange('Rename sheet');
  FDesign.Sheets[Idx].SheetName := Trim(NewName);
  FView.CommitChange(True);
  RebuildSheetTabs;
end;

{ ===========================================================================
  TfrmMain.MoveCurrentSheet  (procedure)
  Parameters:
    Delta: Integer - -1 for one place left, 1 for one place right
  Notes:
    Moves the sheet being shown among the others, keeping it shown, as one undo step. Moving
    past either end does nothing.
  =========================================================================== }
procedure TfrmMain.MoveCurrentSheet(Delta: Integer);
var
  Idx, NewIdx: Integer;
begin
  if FDesign = nil then
    Exit;
  Idx := FView.SheetIndex;
  NewIdx := Idx + Delta;
  if (NewIdx < 0) or (NewIdx >= FDesign.SheetCount) then
    Exit;
  FView.BeginChange('Move sheet');
  FDesign.MoveSheet(Idx, NewIdx);
  FView.SetSheetIndex(NewIdx);
  QueueSheetTabRefresh;
  FView.CommitChange(True);
  RebuildSheetTabs;
end;

{ ===========================================================================
  TfrmMain.SheetTabsAreRight  (function)
  Parameters:  none
  Returns:
    Boolean
  Notes:
    Whether the sheet tabs show exactly the design's sheets (count, names and the one being
    shown).
  =========================================================================== }
function TfrmMain.SheetTabsAreRight: Boolean;
begin
  Result := SheetTabsMatch;
end;

{ ===========================================================================
  TfrmMain.SheetTabsMatch  (function)
  Parameters:  none
  Returns:
    Boolean - True if they agree
  Notes:
    Whether the sheet tabs show exactly the design's sheets (count, names and the one being
    shown).
  =========================================================================== }
function TfrmMain.SheetTabsMatch: Boolean;
var
  i, Extra: Integer;
begin
  Result := False;
  if FDesign = nil then
    Exit;
  if IsSymbolDoc then
    Extra := 0
  else
    Extra := 1;
  if tcSheetTabs.Tabs.Count <> FDesign.SheetCount + Extra then
    Exit;          // the sheets and the "+" tab
  if (Extra = 1) and (tcSheetTabs.Tabs[FDesign.SheetCount] <> ADD_SHEET_TAB) then
    Exit;
  for i := 0 to FDesign.SheetCount - 1 do
    if tcSheetTabs.Tabs[i] <> SheetTabCaption(i) then
      Exit;
  Result := tcSheetTabs.TabIndex = FView.SheetIndex;
end;

{ ===========================================================================
  TfrmMain.mAboutClick  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: same as DoAbout.
  =========================================================================== }
procedure TfrmMain.mAboutClick(Sender: TObject);
begin
  DoAbout(Sender);
end;

{ ===========================================================================
  TfrmMain.FormCreate  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    OnCreate handler: sets the caption, makes the window big enough for the ribbon if the
    designed size is smaller, then builds the run-time controls (layout and ribbon) and starts
    with no document.
  =========================================================================== }
procedure TfrmMain.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  FPrinterPicked := -1;
  OpenDlg := frmSharedControls.OpenDlg;            // the shared dialogs and image lists (the form file no longer holds them)
  SaveDlg := frmSharedControls.SaveDlg;
  PrintDlg := frmSharedControls.PrintDlg;
  dlgPrinterSetup := frmSharedControls.dlgPrinterSetup;
  dlgPageSetup := frmSharedControls.dlgPageSetup;
  ReplaceDlg := frmSharedControls.ReplaceDlg;
  ilSpeedBtn := frmSharedControls.ilSpeedBtn;
  ilTinyIcons := frmSharedControls.ilTinyIcons;
  ilListBoxImages := frmSharedControls.ilListBoxImages;
  for i := 0 to ComponentCount - 1 do              // the buttons' pictures (a form file cannot name an image list of another form)
    if (Components[i] is TSpeedButton) and (TSpeedButton(Components[i]).Images = nil) then
      TSpeedButton(Components[i]).Images := ilSpeedBtn;
  PrintTestDpi := 100;
  FAnnotate := AnnotateDefaults;
  FFind := TFindSession.Create;
  { the find panel is made here and not by the form file: an inline frame in the .lfm is only kept by the designer while it knows the
    frame's unit, and a form file without it would leave the field nil. It sits in the left panel beside the library panel. }
  if frameFindPanel = nil then
  begin
    frameFindPanel := TfrFindPanel.Create(Self);
    frameFindPanel.Name := 'frameFindPanel';
    frameFindPanel.Parent := pnlLeft;
    frameFindPanel.Align := alClient;
    frameFindPanel.Visible := False;
  end;
  Caption := lAppName;
  if Width < 1200 then
    Width := 1360;      // the ribbon needs room; a bigger designed size is kept
  if Height < 700 then
    Height := 820;
  Position := poScreenCenter;
  KeyPreview := True;
  OnKeyUp := @FormKeyUp;
//  OnKeyDown := @FormKeyDown;
//  OnCloseQuery := @FormCloseQuery;
  FDocs := TDocumentList.Create;
  FCurrent := -1;
  BuildLayout;
  BuildRibbon;
  { the counts, last row and border margin of the details panel are applied when Enter is pressed or the box is left }
  edSheetDetailsCols.OnExit := @DetailsFieldExit;
  edSheetDetailsRows.OnExit := @DetailsFieldExit;
  edSheetDetailsMargin.OnExit := @DetailsFieldExit;
  edSheetDetailsCols.OnKeyPress := @DetailsFieldKeyPress;
  edSheetDetailsRows.OnKeyPress := @DetailsFieldKeyPress;
  edSheetDetailsMargin.OnKeyPress := @DetailsFieldKeyPress;
  ShowNoDocument;
  pnlLeft.BevelOuter := bvNone;
  pnlMain.BevelOuter := bvNone;
  pnlLeft.Caption := '';
  pnlMain.Caption := '';
  // ribbon setup
  FRibbonTabs := TRibbonTabStrip.Create(Self, pbRibbonDisplay, FRibbon);
  FRibbonTabs.OnChoose := @ChooseRibbonTab;
  FRibbon.ShowTabs := False;
  pbRibbonDisplay.Font.Name := 'Segoe UI';
  pbRibbonDisplay.Font.Size := 11;
  sbViewGridShow.Down := mShowGrid.Checked;
  { the Find and Replace dialog is the ReplaceDlg component: its buttons call these }
  ReplaceDlg.OnFind := @ReplaceDlgFind;
  ReplaceDlg.OnReplace := @ReplaceDlgReplace;
  ReplaceDlg.OnClose := @ReplaceDlgClose;
  frameFindPanel.UseCloseIcon(ilTinyIcons, 0);        // the red X of the image list closes the find
  frameFindPanel.OnFindRequest := @FindPanelFind;
  frameFindPanel.OnResultSelected := @FindPanelResultSelected;
  frameFindPanel.OnCloseRequest := @FindPanelClose;
  FRecentItems := TList.Create;
  LoadSettings;              // the settings kept in the registry: the recently used files and the options
  UseSettingsAsDefaults;     // new designs start with the saved options
  Application.OnHint := @AppHint;                             // menu and control hints go to the status bar
  ApplyTheme(ProgramSettings.DarkMode);                       // the light or dark theme as it was left
  ShowPositionBar(ProgramSettings.ShowPosition, False);       // the Position bar as it was left
  ShowViewRulers(ProgramSettings.ShowViewRulers, False);      // the rulers as they were left
  SetupAutoSave;
  RebuildRecentMenu;
  OnShow := @FormShow;       // the window and its splitters are put as they were left once the window is shown (the form is scaled to the screen before that)
end;

{ ===========================================================================
  TfrmMain.DoTheme  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Menu handler: switches between the light and dark ribbon theme and changes the menu item's
    caption to offer the other one.
  =========================================================================== }
procedure TfrmMain.DoTheme(Sender: TObject);
begin
  ApplyTheme(FTheme = themeLight);       // light: change to dark; dark: change to light
  ProgramSettings.DarkMode := FTheme = themeDark;
  SaveSettings;
end;

{ ===========================================================================
  TfrmMain.ApplyTheme  (procedure)
  Parameters:
    Dark: Boolean - flag
  Notes:
    Sets the ribbon theme and makes the Theme menu item offer the other one. It does not change
    the saved setting (DoTheme and the settings do that).
  =========================================================================== }
procedure TfrmMain.ApplyTheme(Dark: Boolean);
begin
  if Dark then
  begin
    mTheme.Caption := 'Light Mode';
    Theme := themeDark;
  end
  else
  begin
    mTheme.Caption := 'Dark Mode';
    Theme := themeLight;
  end;
end;

{ ===========================================================================
  TfrmMain.AppHint  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Application.OnHint handler: the hint of the menu item under the cursor (or of a control that
    shows one) goes into the first panel of the status bar; when there is none the panel says
    Ready. A menu item's hint is the text after any | in its Hint property, as the LCL gives it.
  =========================================================================== }
procedure TfrmMain.AppHint(Sender: TObject);
begin
  if Application.Hint <> '' then
    sbMainBar.Panels[0].Text := Application.Hint
  else
    sbMainBar.Panels[0].Text := 'Ready';
end;

{ ===========================================================================
  TfrmMain.FormActivate  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Setup controls etc.
  =========================================================================== }
procedure TfrmMain.FormActivate(Sender: TObject);
begin
  if not FActivated then
  begin
    FActivated := True;
    FRibbon.ActivePageIndex := 0;     // regardless of where it's left in design time, set to the first sheet (the first time only)
  end;
  { the centre and spacer panels have placeholder text in the form file; nothing is shown in them yet }
  if sbMainBar.Panels.Count > 5 then
    sbMainBar.Panels.Items[5].Text := '';
  if sbMainBar.Panels.Count > 3 then
    sbMainBar.Panels.Items[3].Text := '';
end;

{ ===========================================================================
  TfrmMain.DoGridSizeUp  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Handler (grid size up button): sets the grid to the next larger of the preset sizes than it
    has now, going back to the smallest after the largest. It works from the grid actually in
    use, so it also works from a custom size and after changing document.
  =========================================================================== }
procedure TfrmMain.DoGridSizeUp(Sender: TObject);
var
  i, NextIdx: Integer;
  Mm: Double;
begin
  { the sizes are the first items of the menu (a separator and Custom... follow them). Go to the next
    larger size than the grid has now, which also works from a custom size or after changing document;
    after the largest, go back to the smallest. }
  Mm := FView.GridMm;
  NextIdx := 0;
  for i := 0 to Length(GridSizeMM) - 1 do
    if GridSizeMM[i] / 1000 > Mm + 0.0005 then
    begin
      NextIdx := i;
      Break;
    end;
  DoGridSize(FGridMenu.Items[NextIdx]);
end;

{ ===========================================================================
  TfrmMain.DoDesignDetailsExtended  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Handler of the Extended info box of the ribbon: shows or hides the extended information of
    the title block (the revision table beside it and the notes and reference cell above it) on
    the current sheet, as one undo step.
  =========================================================================== }
procedure TfrmMain.DoDesignDetailsExtended(Sender: TObject);
begin
  if FUpdatingRibbon then
    Exit;
  ApplySheetDetail(sdExtended);
end;

{ ===========================================================================
  TfrmMain.DoDesignDetailsBorder  (procedure)
  Parameters:
    Sender: TObject - the check box
  Notes:
    Handler of the Border box on the ribbon: enables or disables the margin and writes the
    setting to the current sheet.
  =========================================================================== }
procedure TfrmMain.DoDesignDetailsBorder(Sender: TObject);
begin
  if FUpdatingRibbon then
    Exit;
  edSheetDetailsMargin.Enabled := cbSheetDetailsBorder.Checked;
  ApplySheetDetail(sdBorder);
end;

{ ===========================================================================
  TfrmMain.DoDesignDetailsRuler  (procedure)
  Parameters:
    Sender: TObject - the check box
  Notes:
    Handler of the Show rulers box on the ribbon: enables or disables the counts and writes the
    setting to the current sheet.
  =========================================================================== }
procedure TfrmMain.DoDesignDetailsRuler(Sender: TObject);
begin
  if FUpdatingRibbon then
    Exit;
  edSheetDetailsCols.Enabled := cbSheetDetailsShowRuler.Checked;
  edSheetDetailsRows.Enabled := cbSheetDetailsShowRuler.Checked;
  ApplySheetDetail(sdRulers);
end;

{ ===========================================================================
  TfrmMain.FormResize  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    OnResize handler: gives the three status-bar panels their share of the window width
    (StatusBarScale in consts).
  =========================================================================== }
procedure TfrmMain.FormResize(Sender: TObject);

  procedure SetPanelWidth(fPanel: TStatusPanel; fWidth: integer);
  var i, tWidth: integer;
  begin
    if fWidth = -1 then
      begin
        tWidth := 0;
        for i := 0 to TStatusBar(fPanel.Collection.Owner).Panels.Count - 1 do
          begin
            if not (TStatusBar(fPanel.Collection.Owner).Panels.Items[i] = fPanel) then
              inc(tWidth, TStatusBar(fPanel.Collection.Owner).Panels.Items[i].Width);
          end;
        fPanel.Width := TStatusBar(fPanel.Collection.Owner).Width - tWidth;
      end
    else
      fPanel.Width := fWidth;
  end;

begin
  try
    { (a panel the form does not have is skipped, so an older form file does not stop the resize) }
    if sbMainBar.Panels.Count > 0 then
      SetPanelWidth(sbMainBar.Panels.Items[0], StatusBarWidth[0]);
    if sbMainBar.Panels.Count > 1 then
      SetPanelWidth(sbMainBar.Panels.Items[1], StatusBarWidth[1]);
    if sbMainBar.Panels.Count > 2 then
      SetPanelWidth(sbMainBar.Panels.Items[2], StatusBarWidth[2]);
    if sbMainBar.Panels.Count > 4 then
      SetPanelWidth(sbMainBar.Panels.Items[4], StatusBarWidth[4]);
    if sbMainBar.Panels.Count > 5 then
      SetPanelWidth(sbMainBar.Panels.Items[5], StatusBarWidth[5]);
    if sbMainBar.Panels.Count > 3 then
      SetPanelWidth(sbMainBar.Panels.Items[3], StatusBarWidth[3]);  // do this one last, it's sized to what's left.

{    sbMainBar.Panels.Items[0].Width := round(Self.Width * (StatusBarScale[0] / 100));
    sbMainBar.Panels.Items[1].Width := round(Self.Width * (StatusBarScale[1] / 100));
    sbMainBar.Panels.Items[2].Width := round(Self.Width * (StatusBarScale[2] / 100));
    sbMainBar.Panels.Items[3].Width := round(Self.Width * (StatusBarScale[3] / 100));
    sbMainBar.Panels.Items[4].Width := round(Self.Width * (StatusBarScale[4] / 100));}
  except
    raise;  // something is badly broken
  end;
end;

{ ===========================================================================
  TfrmMain.DoZoomIn  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: zooms in by 25%.
  =========================================================================== }
procedure TfrmMain.DoZoomIn(Sender: TObject);  begin FView.ZoomBy(1.25); end;

{ ===========================================================================
  TfrmMain.DoZoomOut  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: zooms out by 20%.
  =========================================================================== }
procedure TfrmMain.DoZoomOut(Sender: TObject); begin FView.ZoomBy(0.8); end;

{ ===========================================================================
  TfrmMain.DoZoomFit  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: shows the whole page.
  =========================================================================== }
procedure TfrmMain.DoZoomFit(Sender: TObject); begin FView.ZoomFit; end;

{ ===========================================================================
  TfrmMain.DoZoom100  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: actual size.
  =========================================================================== }
procedure TfrmMain.DoZoom100(Sender: TObject); begin FView.ZoomActual; end;

{ ===========================================================================
  TfrmMain.DoToggleGrid  (procedure)
  Parameters:
    Sender: TObject - the menu item or button
  Notes:
    Handler: shows or hides the grid dots and ticks the menu item.
  =========================================================================== }
procedure TfrmMain.DoToggleGrid(Sender: TObject);
begin
  FView.ShowGrid := not FView.ShowGrid;
  mShowGrid.Checked := FView.ShowGrid;
  sbViewGridShow.Down := mShowGrid.Checked;
  FView.Invalidate;
  UpdatePositionBar;
end;

{ ===========================================================================
  TfrmMain.DoToggleSnap  (procedure)
  Parameters:
    Sender: TObject - the snap button
  Notes:
    Ribbon handler: turns snapping to the grid on or off.
  =========================================================================== }
procedure TfrmMain.DoToggleSnap(Sender: TObject);
begin
  FView.SnapEnabled := not FView.SnapEnabled;
  sbViewGridSnapTo.Down := FView.SnapEnabled;
  UpdatePositionBar;
  if FView.SnapEnabled then
    sbMainBar.Panels[0].Text := 'Snap to grid: on'
  else
    sbMainBar.Panels[0].Text := 'Snap to grid: off';
end;

{ ===========================================================================
  TfrmMain.DoGridButton  (procedure)
  Parameters:
    Sender: TObject - the grid button
  Notes:
    Ribbon handler: pops up the grid-size menu under the button with the current size ticked.
  =========================================================================== }
procedure TfrmMain.DoGridButton(Sender: TObject);
var
  P: TPoint;
  i: Integer;
begin
  for i := 0 to FGridMenu.Items.Count - 2 do
    FGridMenu.Items[i].Checked := Abs(FGridMenu.Items[i].Tag / 100 - FView.GridMm) < 0.001;
  P := sbViewGridSize.ClientToScreen(Point(0, sbViewGridSize.Height));
  FGridMenu.PopUp(P.x, P.y);
end;

{ ===========================================================================
  TfrmMain.DoGridSize  (procedure)
  Parameters:
    Sender: TObject - the chosen menu item
  Notes:
    Grid-size menu handler: applies the size held in the menu item's Tag (hundredths of a
    millimetre).
  =========================================================================== }
procedure TfrmMain.DoGridSize(Sender: TObject);
begin
  FView.GridMm := (Sender as TMenuItem).Tag / 100;
  (Sender as TMenuItem).Checked := true;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.DoGridCustom  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Grid-size menu handler: asks for a custom grid size in millimetres (0.05 to 100).
  =========================================================================== }
procedure TfrmMain.DoGridCustom(Sender: TObject);
var
  S: String;
  V: Double;
  Fs: TFormatSettings;
  FormInput: TfrmNumInput;
begin
  Fs := DefaultFormatSettings;
  Fs.DecimalSeparator := '.';
  S := FloatToStr(FView.GridMm, Fs);
  FormInput := TfrmNumInput.Create(Self, [fcbOK, fcbCancel], 0.05, 100, 'Enter a new grid size:');
  try
    FormInput.edInput.Text := S;      // start from the grid size now in use
    if FormInput.ShowModal = mrOK then
{  if InputQuery('Grid size', 'Grid size in millimetres:', S) then}
{      if TryStrToFloat(StringReplace(Trim(S), ',', '.', []), V, Fs) and (V > 0.05) and (V <= 100) then}
      begin
//        v := StrToFloat(FormInput.FInput, Fs);
        FView.GridMm := StrToFloat(FormInput.FInput, Fs);  // should be checked in the dialog for format
        UpdateRibbonState;
      end;
  finally
    FormInput.Free;
  end;
end;

{ ===========================================================================
  TfrmMain.DoAbout  (procedure)
  Parameters:
    Sender: TObject - the menu item
  Notes:
    Handler: shows the About message.
  =========================================================================== }
procedure TfrmMain.DoAbout(Sender: TObject);
var
  form: TfrmAbout;
begin
  form := TfrmAbout.Create(Self);
  try
    form.ShowModal;
  finally
    form.Free;
  end;
{  ShowMessage(APP_NAME + ' - an electrical schematic editor'#10#10 +
    'Based on TinyCAD by Matt Pyne (LGPL 2.1 or later), ported to Free Pascal / Lazarus.');}
end;

{ ------------------------------------------------------------------ view and panel events }

{ ===========================================================================
  TfrmMain.DescribeSelection  (function)
  Parameters:  none
  Returns:
    String - the description, empty when nothing is selected
  Notes:
    A short description of the selection for the status bar and ribbon (the kind of object, or
    "N objects").
  =========================================================================== }
function TfrmMain.DescribeSelection: String;
var
  O: TDrawingObject;
  N: String;
begin
  if Assigned(FView) then
    case FView.SelectedCount of
      0: Result := '';
      1:
        begin
          O := FView.SelectedObject(0);
          if O is TDrawLadder then
            N := 'Ladder rails'
          else if O is TDrawRungGrid then
            N := 'Rung numbers'
          else if O is TDrawMethod then
            N := 'Symbol ' + (O as TDrawMethod).GetRef
          else if O is TDrawLine then
          begin
            if O.GetType = xWire then
              N := 'Wire'
            else if O.GetType = xBus then
              N := 'Bus'
            else
              N := 'Line';
          end
          else if O is TDrawPower then
            N := 'Power symbol'
          else if O is TDrawBusSlash then
            N := 'Bus slash'
          else if O is TDrawNoConnect then
            N := 'No connect'
          else if O is TDrawPin then
            N := 'Pin'
          else if O is TDrawMetaFile then
            N := 'Picture'
          else if O is TDrawText then
            N := 'Text'
          else if O is TDrawLabel then
            N := 'Wire label'
          else if O is TDrawPolygon then
            N := 'Polygon / arc'
          else if O is TDrawSquare then
            N := 'Rectangle / circle'
          else if O is TDrawNoteText then
            N := 'Note'
          else if O is TDrawCloud then
            N := 'Cloud'
          else if O is TDrawMeasure then
            N := 'Measure'
          else if O is TDrawRuler then
            N := 'Ruler'
          else if O is TDrawRefText then
            N := 'Linked text'
          else if O is TDrawJunction then
            N := 'Junction'
          else if O is TDrawError then
            N := 'Design marker'
          else
            N := O.ClassName;
          Result := N;
        end;
    else
      Result := IntToStr(FView.SelectedCount) + ' objects (changes apply to all)';
    end;
end;

{ ===========================================================================
  TfrmMain.ViewSelection  (procedure)
  Parameters:
    Sender: TObject - the view
  Notes:
    View event: the selection changed. Updates the status bar, rebuilds the property editors,
    and brings the Properties tab forward when the select tool is active.
  =========================================================================== }
procedure TfrmMain.ViewSelection(Sender: TObject);
begin
  if FDestroying then
    Exit;      { (freeing the documents makes each view let go of its design, which reports an empty selection) }
  sbMainBar.Panels[1].Text := DescribeSelection;
  { a marker picked on the sheet is the line chosen in the Design Markers window (CDrawError::BeginEdit) }
  if (FErcForm <> nil) and (FErcDoc <> nil) and (FErcDoc = GetCurDoc) and (FView.SelectedCount = 1) and (FView.SelectedObject(0) is TDrawError) then
    FErcForm.SetSelect((FView.SelectedObject(0) as TDrawError).ErrorNumber);
  RebuildProps;
  { one text object (text, wire label or note) selected: its text box takes the focus with the whole text selected }
  if (FView.SelectedCount = 1) and (FView.Tool = vtSelect) and
     ((FView.SelectedObject(0) is TDrawText) or (FView.SelectedObject(0) is TDrawLabel) or (FView.SelectedObject(0) is TDrawNoteText)) then
  begin
    ShowRibbonTab(PROPS_TAB);
    FocusTextEditor;
  end;
  { selecting something brings its properties forward, unless a drawing tool is in use; the tab that was showing is remembered, and comes back
    when nothing is selected any more (if the person has not moved to another tab meanwhile) }
  if (FView.SelectedCount > 0) and (FView.Tool = vtSelect) then
  begin
    if not SameText(RibbonTabTitle, PROPS_TAB) then
    begin
      FTabBeforeProps := RibbonTabTitle;
      ShowRibbonTab(PROPS_TAB);
    end;
  end
  else if FView.SelectedCount = 0 then
  begin
    if (FTabBeforeProps <> '') and SameText(RibbonTabTitle, PROPS_TAB) then
      ShowRibbonTab(FTabBeforeProps);
    FTabBeforeProps := '';
  end;
end;

{ ===========================================================================
  TfrmMain.ViewStatus  (procedure)
  Parameters:
    Sender: TObject - the view
    const Msg: String - the message
  Notes:
    View event: shows a message in the first status panel.
  =========================================================================== }
procedure TfrmMain.ViewStatus(Sender: TObject; const Msg: String);
begin
  sbMainBar.Panels[0].Text := Msg;
end;

{ ===========================================================================
  TfrmMain.ViewModified  (procedure)
  Parameters:
    Sender: TObject - the view
  Notes:
    View event: a design changed. Marks the document that owns the view as modified, updates its
    tab, and (for the current document) the title and property values.
  =========================================================================== }
procedure TfrmMain.ViewModified(Sender: TObject);
var
  At: Integer;
begin
  At := FDocs.IndexOfView(Sender);       // the document whose view raised it
  if At < 0 then
    Exit;
  FDocs[At].Modified := True;
  UpdateDocTabs;
  if At = FCurrent then
  begin
    UpdateFormTitle;
    ShowPropValues;
  end;
end;

{ ===========================================================================
  TfrmMain.ViewToolChanged  (procedure)
  Parameters:
    Sender: TObject - the view
  Notes:
    View event: the active tool changed, so refresh the pressed tool button.
  =========================================================================== }
procedure TfrmMain.ViewToolChanged(Sender: TObject);
begin
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.ViewUndoChanged  (procedure)
  Parameters:
    Sender: TObject - the view
  Notes:
    View event: undo state changed. An undo or redo can add, remove or reorder sheets, so the
    sheet tabs are rebuilt when they no longer match, and the undo and redo buttons are
    refreshed.
  =========================================================================== }
procedure TfrmMain.ViewUndoChanged(Sender: TObject);
begin
  if (FDesign <> nil) and (not SheetTabsMatch) then
    RebuildSheetTabs;     // an undo or redo may have added or removed a sheet
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.FocusTextEditor  (procedure)
  Parameters:  none
  Notes:
    Puts the focus in the text box of the Properties panel or frame (the editor of the "text" property)
    with all of its text selected, so typing replaces the text. Does nothing when the frame has
    no such box showing or the window cannot take the focus yet.
  =========================================================================== }
procedure TfrmMain.FocusTextEditor;
var
  i: Integer;
begin
  for i := 0 to High(FProps) do
    if (FProps[i].Def.Name = 'text') and (FProps[i].Control is TEdit) and (FProps[i].Control.Visible) then
    begin
      try
        (FProps[i].Control as TEdit).SetFocus;
        (FProps[i].Control as TEdit).SelectAll;
      except
        // (not focusable before the window is shown)
      end;
      Exit;
    end;
  { the editor of a property frame (the label, text and note frames) }
  for i := 0 to High(FPropBind) do
    if (FPropBind[i].Def.Name = 'text') and (FPropBind[i].Control is TEdit) and FPropBind[i].Control.Visible then
    begin
      try
        (FPropBind[i].Control as TEdit).SetFocus;
        (FPropBind[i].Control as TEdit).SelectAll;
      except
        // (not focusable before the window is shown)
      end;
      Exit;
    end;
end;

{ ===========================================================================
  TfrmMain.PropEditKeyDown  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    var Key: Word - key code (in/out: changed by the call)
    Shift: TShiftState - modifier keys held down
  Notes:
    Key handling of the text box of a single selected text, label or power symbol. Del works on
    the text in the box (the usual editing of a box) as long as there is text in it; pressing
    Del when the box is empty deletes the selected object instead.
  =========================================================================== }
procedure TfrmMain.PropEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  I: Integer;
begin
  if (Key <> VK_DELETE) or (Shift <> []) then
    Exit;
  I := (Sender as TControl).Tag;
  if (I < 0) or (I > High(FProps)) or (FProps[I].Def.Name <> 'text') then
    Exit;
  if (Sender as TEdit).Text <> '' then
    Exit;
  if (FView <> nil) and (FView.SelectedCount = 1) then
  begin
    Key := 0;
    FView.DeleteSelection;
  end;
end;

{ ===========================================================================
  TfrmMain.ViewPlaced  (procedure)
  Parameters:
    Sender: TObject - the view
    Obj: TDrawingObject - the new object
  Notes:
    View event: an object was created. One-shot tools return to select; a new label brings the
    Properties tab forward and focuses its text box.
  =========================================================================== }
procedure TfrmMain.ViewPlaced(Sender: TObject; Obj: TDrawingObject);
begin
  { shapes are one-shot: back to the select tool, with the new object selected and its properties showing }
  if FView.Tool in [vtPolygon, vtRect, vtCircle, vtArc, vtNote, vtCloud, vtMeasure, vtLadder, vtRulerH, vtRulerV, vtXRefLine, vtXRefContacts] then
    FView.CancelTool;
  { a text placed with the Text tool: the tool's text box shows the next one }
  if ((Obj is TDrawText) and (FView.Tool = vtText)) or ((Obj is TDrawLabel) and (FView.Tool = vtLabel)) then
  begin
    ShowToolPropValues;
    Application.QueueAsyncCall(@FocusToolTextAsync, 0);       // (ready to type the next one, once what follows the placement has refreshed the boxes)
  end;
end;

{ ===========================================================================
  TfrmMain.SheetTabChange  (procedure)
  Parameters:
    Sender: TObject - the tab control
  Notes:
    Event handler: another sheet tab was chosen, so show that sheet. The last tab, "+", instead
    keeps the current sheet shown and adds a new one. Nothing is done when the tab chosen is the
    sheet already shown (the tabs were only rebuilt).
  =========================================================================== }
procedure TfrmMain.SheetTabChange(Sender: TObject);
begin
  if FDesign = nil then
    Exit;
  if tcSheetTabs.TabIndex >= FDesign.SheetCount then
  begin
    { the "+" tab was chosen: keep showing the current sheet and add a new one }
    tcSheetTabs.TabIndex := FView.SheetIndex;
    Application.QueueAsyncCall(@AddSheetFromTab, 0);
    Exit;
  end;
  if tcSheetTabs.TabIndex = FView.SheetIndex then
    Exit;      // already showing it (the tabs were just rebuilt)
  FView.SetSheetIndex(tcSheetTabs.TabIndex);
  QueueSheetTabRefresh;      // the tabs are made again, so the blue triangle is asked for again (see SheetTabImage)
  UpdatePaperStatus;
  UpdateRibbonState;
end;

{ ===========================================================================
  TfrmMain.MakeSheetTabMarks  (procedure)
  Parameters:  none
  Notes:
    The pictures a sheet tab can carry are in frmSharedControls.ilSheetTabs, made at design
    time, 14 x 14: number 0 is the arrow of the sheet the view is on (drawn in the designer, so
    it can be changed there) and number 1 a picture with nothing in it for the other tabs, so no
    tab changes width when the sheet changes. A missing number 1 is made here (transparent
    colour fuchsia, with one almost invisible pixel, because a picture that holds nothing but
    the transparent colour came out black); a missing arrow is made as a blue triangle. Gives
    the tabs the list.
  =========================================================================== }
procedure TfrmMain.MakeSheetTabMarks;
var
  L: TImageList;
  B: TBitmap;
  k: Integer;
begin
  L := frmSharedControls.ilSheetTabs;
  for k := L.Count to 0 do      { only the arrow is needed: the other tabs have no picture }
  begin
    B := TBitmap.Create;
    try
      B.SetSize(14, 14);
      B.Canvas.Brush.Color := clFuchsia;      { the transparent colour: the brush fills the picture, the pen would not }
      B.Canvas.Pen.Color := clFuchsia;
      B.Canvas.FillRect(0, 0, 14, 14);
      if k = 0 then
      begin
        B.Canvas.Brush.Color := TColor($D77800);      { blue (RGB 0, 120, 215) }
        B.Canvas.Pen.Color := TColor($D77800);
        B.Canvas.Polygon([Point(2, 1), Point(12, 7), Point(2, 13)]);
      end
      else
        B.Canvas.Pixels[0, 0] := TColor($F0F0F0);      { one almost invisible pixel: a picture that is only the transparent colour is not made transparent }
      L.AddMasked(B, clFuchsia);
    finally
      B.Free;
    end;
  end;
  tcSheetTabs.Images := L;
end;

{ ===========================================================================
  TfrmMain.SheetTabImage  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    TabIndex: Integer - whole number
    var ImageIndex: Integer - whole number (in/out: changed by the call)
  Notes:
    The tab of the sheet the view is on carries the arrow (0), every other tab none (-1: a tab
    without a picture takes no room for one, so only the current tab is wider). The tab control
    (Windows) asks for this only when it makes the tab, never again, and the sheet being shown
    is the view's: so the tabs are made again after a change of sheet (QueueSheetTabRefresh).
    The tabs cannot be drawn in another colour or in bold one by one (the tab control is the
    system's own), so this is what shows the current sheet.
  =========================================================================== }
procedure TfrmMain.SheetTabImage(Sender: TObject; TabIndex: Integer; var ImageIndex: Integer);
begin
  if (FDesign <> nil) and (TabIndex >= FDesign.SheetCount) then
    ImageIndex := -1
  else if (FView <> nil) and (TabIndex = FView.SheetIndex) then
    ImageIndex := 0
  else
    ImageIndex := -1;      { no picture at all, so the tab takes no room for one }
end;

{ ===========================================================================
  TfrmMain.QueueSheetTabRefresh  (procedure)
  Parameters:  none
  Notes:
    Has the sheet tabs made again (RefreshSheetTabs) once the event that is running has
    finished, so the arrow is on the tab of the sheet now shown. Asking twice before it happens
    is one rebuild.
  =========================================================================== }
procedure TfrmMain.QueueSheetTabRefresh;
begin
  if FTabRefreshQueued then
    Exit;
  FTabRefreshQueued := True;
  Application.QueueAsyncCall(@RefreshSheetTabs, 0);
end;

{ ===========================================================================
  TfrmMain.RefreshSheetTabs  (procedure)
  Parameters:
    Data: PtrInt
  Notes:
    TODO: describe.
  =========================================================================== }
procedure TfrmMain.RefreshSheetTabs(Data: PtrInt);
begin
  FTabRefreshQueued := False;
  if (FDesign <> nil) and (FView <> nil) then
    RebuildSheetTabs;
end;

{ ===========================================================================
  TfrmMain.tcSheetTabsMouseDown  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    Button: TMouseButton - which mouse button
    Shift: TShiftState - modifier keys held down
    X: Integer - horizontal position or value
    Y: Integer - vertical position or value
  Notes:
    A right click on a sheet's tab first makes that sheet the current one, so the commands of
    the pop-up menu (pmSheetTabs, made at design time) act on the sheet that was clicked. The
    "+" tab and the empty space beside the tabs leave the current sheet as it is.
  =========================================================================== }
procedure TfrmMain.tcSheetTabsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbRight then
    SheetTabRightClick(tcSheetTabs.IndexOfTabAt(X, Y));
end;

{ ===========================================================================
  TfrmMain.SheetTabRightClick  (procedure)
  Parameters:
    Index: Integer - zero-based index
  Notes:
    Makes the sheet of that tab the current one; not the "+" tab, nothing, or a tab already
    current.
  =========================================================================== }
procedure TfrmMain.SheetTabRightClick(Index: Integer);
begin
  if (FDesign <> nil) and (Index >= 0) and (Index < FDesign.SheetCount) and (Index <> tcSheetTabs.TabIndex) then
  begin
    tcSheetTabs.TabIndex := Index;
    SheetTabChange(tcSheetTabs);
  end;
end;

{ ===========================================================================
  TfrmMain.pmSheetTabsPopup  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The sheet tabs' menu is opening: the sheets of a symbol are its parts, so nothing changes
    them here; Delete needs a second sheet, Move Sheet left / right a neighbour on that side,
    and Add hierarchical symbol is enabled as in the Sheet menu.
  =========================================================================== }
procedure TfrmMain.pmSheetTabsPopup(Sender: TObject);
var
  Ok: Boolean;
  n, i: Integer;
begin
  Ok := (FDesign <> nil) and (not IsSymbolDoc);
  n := 0;
  if FDesign <> nil then
    n := FDesign.SheetCount;
  i := tcSheetTabs.TabIndex;
  pmTabInsert.Enabled := Ok;
  pmTabDelete.Enabled := Ok and (n > 1);
  pmTabRename.Enabled := Ok and (i >= 0) and (i < n);
  pmTabMoveLeft.Enabled := Ok and (i > 0);
  pmTabMoveRight.Enabled := Ok and (i >= 0) and (i < n - 1);
  HierarchyMenuOpen(Sender);
  pmTabHier.Enabled := mAddHierSymbol.Enabled;
end;

{ ===========================================================================
  TfrmMain.AddSheetFromTab  (procedure)
  Parameters:
    Data: PtrInt - unused
  Notes:
    Adds a sheet (queued from the sheet tabs' change event, because the tabs are rebuilt by
    adding one) when the + tab was chosen.
  =========================================================================== }
procedure TfrmMain.AddSheetFromTab(Data: PtrInt);
begin
  DoAddSheet(nil);
end;

{ ===========================================================================
  TfrmMain.RibbonTabsPaint  (procedure)
  Parameters:
    Sender: TObject - the paint box
  Notes:
    Paints the ribbon tab strip: the header color as background, each page caption as a tab, the
    active tab highlighted and the one under the mouse in the hover color, all from the current
    theme.
  =========================================================================== }
procedure TfrmMain.RibbonTabsPaint(Sender: TObject);
begin
  FRibbonTabs.Paint;
end;

{ ===========================================================================
  TfrmMain.RibbonTabsMouseMove  (procedure)
  Parameters:
    Sender: TObject - the paint box
    Shift: TShiftState - modifier keys
    X: Integer - x in the strip
    Y: Integer - y in the strip
  Notes:
    Remembers which tab the mouse is over and repaints the strip when that changes.
  =========================================================================== }
procedure TfrmMain.RibbonTabsMouseMove(Sender: TObject; Shift: TShiftState; X,
  Y: Integer);
begin
  FRibbonTabs.MouseMove(X, Y);
end;

{ ===========================================================================
  TfrmMain.RibbonTabsMouseLeave  (procedure)
  Parameters:
    Sender: TObject - the paint box
  Notes:
    The mouse left the tab strip: no tab is hot any more.
  =========================================================================== }
procedure TfrmMain.RibbonTabsMouseLeave(Sender: TObject);
begin
  FRibbonTabs.MouseLeave;
end;

{ ===========================================================================
  TfrmMain.RibbonTabsMouseDown  (procedure)
  Parameters:
    Sender: TObject - the paint box
    Button: TMouseButton - which button
    Shift: TShiftState - modifier keys
    X: Integer - x in the strip
    Y: Integer - y in the strip
  Notes:
    A left click on a tab makes that ribbon page the active one.
  =========================================================================== }
procedure TfrmMain.RibbonTabsMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FRibbonTabs.MouseDown(Button, X, Y);
end;

{ ===========================================================================
  TfrmMain.ChooseRibbonTab  (procedure)
  Parameters:
    const ATitle: String - text
  Notes:
    What a click on a ribbon tab does (scripts use it too): brings that page forward. Choosing a
    tab other than Properties by hand ends the automatic switch of ViewSelection, so deselecting
    does not move the ribbon from where the person put it.
  =========================================================================== }
procedure TfrmMain.ChooseRibbonTab(const ATitle: String);
begin
  if not SameText(ATitle, PROPS_TAB) then
    FTabBeforeProps := '';
  ShowRibbonTab(ATitle);
end;

{ ===========================================================================
  TfrmMain.RibbonPageChange  (procedure)
  Parameters:
    Sender: TObject - the page control
  Notes:
    The active ribbon page changed, so repaint the tab strip to highlight it.
  =========================================================================== }
procedure TfrmMain.RibbonPageChange(Sender: TObject);
begin
  pbRibbonDisplay.Invalidate;
end;

{ ===========================================================================
  TfrmMain.BuildContextMenu  (function)
  Parameters:
    const P: TDPoint - a point, in design units
  Returns:
    TPopupMenu
  Notes:
    TinyCAD's pop-up menu of the sheet. The commands of every object are the items of pmSheet in
    the designer (captions, keys, order); what depends on the object chosen is made here and
    comes first and a separator follows it - Add handle, Delete handle, Free line, Arc in, Arc
    out and Curve for a polygon (they act on the side nearest to P), Make horizontal and Make
    vertical for a line, wire or bus (the end nearer the click stays), Reload symbol from design
    and Open design for a placed design, Replace Symbol... for a placed symbol - then Undo,
    Redo, Z-Order, Cut, Copy, Paste, Duplicate, Select All, Select All Alike, Delete, Rotate
    Left, Rotate Right, Flip, Zoom In and Zoom Out, with the keys that do the same (the menu
    only shows them). Differences from TinyCAD: the keys are those this program already uses
    (Duplicate is Ctrl+U, Rotate Left Ctrl+L, Rotate Right Ctrl+R); the commands that need a
    selection are dimmed without one.
  =========================================================================== }
function TfrmMain.BuildContextMenu(const P: TDPoint): TPopupMenu;
  procedure AddAt(const ACaption: String; AHandler: TNotifyEvent; ATag: Integer);
  var
    Item: TMenuItem;
  begin
    Item := TMenuItem.Create(pmSheet);
    Item.Caption := ACaption;
    if ACaption <> '-' then
    begin
      Item.OnClick := AHandler;
      Item.Tag := ATag;
    end;
    pmSheet.Items.Insert(FContextExtra.Count, Item);
    FContextExtra.Add(Item);
  end;
var
  Sel, Any: Boolean;
  Sym: TDrawMethod;
  i: Integer;
begin
  FContextPoint := P;
  if FContextExtra = nil then
    FContextExtra := TList.Create;
  for i := FContextExtra.Count - 1 downto 0 do
    TMenuItem(FContextExtra[i]).Free;
  FContextExtra.Clear;
  { what depends on the object (these are made here: they are there only for that kind of object) }
  if FView.PolygonAt(P) then
  begin
    AddAt('Add handle', @ContextPolyClick, Ord(paAddHandle));
    AddAt('Delete handle', @ContextPolyClick, Ord(paDeleteHandle));
    AddAt('-', nil, 0);
    AddAt('Free line', @ContextPolyClick, Ord(paFreeLine));
    AddAt('Arc in', @ContextPolyClick, Ord(paArcIn));
    AddAt('Arc out', @ContextPolyClick, Ord(paArcOut));
    AddAt('Curve', @ContextPolyClick, Ord(paCurve));
    AddAt('-', nil, 0);
  end;
  if FView.SelectedLine <> nil then
  begin
    AddAt('Make horizontal', @ContextLineClick, 0);
    AddAt('Make vertical', @ContextLineClick, 1);
    AddAt('-', nil, 0);
  end;
  if SelectedHierarchical <> nil then
  begin
    AddAt('Reload symbol from design', @DoReloadHierSymbol, 0);
    AddAt('Open design', @DoOpenHierDesign, 0);
    AddAt('-', nil, 0);
  end;
  Sym := FView.SelectedSymbol;
  if (Sym <> nil) and (not IsSymbolDoc) and (SelectedHierarchical = nil) then
  begin
    AddAt('Replace Symbol...', @DoReplaceSymbol, 0);
    AddAt('-', nil, 0);
  end;
  { the commands of every object are the items of pmSheet; here only what can be done now is set }
  Sel := FView.SelectedCount > 0;
  Any := (FView.Sheet <> nil) and (FView.Sheet.Drawing.Count > 0);
  pmSheetUndo.Enabled := (FView.Undo <> nil) and FView.Undo.CanUndo;
  pmSheetRedo.Enabled := (FView.Undo <> nil) and FView.Undo.CanRedo;
  pmSheetZOrder.Enabled := Sel;
  pmSheetBringFront.Enabled := Sel;
  pmSheetSendBack.Enabled := Sel;
  AlignMenuOpen;
  pmSheetCut.Enabled := Sel;
  pmSheetCopy.Enabled := Sel;
  pmSheetPaste.Enabled := FView.ClipboardHasDrawing;
  pmSheetDuplicate.Enabled := Sel;
  pmSheetSelectAll.Enabled := Any;
  pmSheetSelectAllAlike.Enabled := Sel;
  pmSheetDelete.Enabled := Sel;
  pmSheetRotateLeft.Enabled := Sel;
  pmSheetRotateRight.Enabled := Sel;
  pmSheetFlip.Enabled := Sel;
  pmSheetZoomIn.Enabled := FView.Sheet <> nil;
  pmSheetZoomOut.Enabled := FView.Sheet <> nil;
  Result := pmSheet;
end;

{ ===========================================================================
  TfrmMain.ContextMenuNow  (function)
  Parameters:  none
  Returns:
    TPopupMenu
  Notes:
    For tests: the menu whose items a script lists and chooses.
  =========================================================================== }
function TfrmMain.ContextMenuNow: TPopupMenu;
begin
  Result := pmSheet;
end;

{ ===========================================================================
  TfrmMain.ViewContext  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
    X: Integer - horizontal position or value
    Y: Integer - vertical position or value
    const P: TDPoint - a point, in design units
  Notes:
    View event: a right click on the sheet with nothing being drawn. The object under it has
    been chosen; shows the menu of BuildContextMenu there.
  =========================================================================== }
procedure TfrmMain.ViewContext(Sender: TObject; X, Y: Integer; const P: TDPoint);
var
  Scr: TPoint;
begin
  if FView.Sheet = nil then
    Exit;
  BuildContextMenu(P);
  Scr := FView.ClientToScreen(Point(X, Y));
  pmSheet.PopUp(Scr.x, Scr.y);
end;

{ ===========================================================================
  TfrmMain.ContextPolyClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Menu handler: does a polygon command (handle or kind of side) at the point where the menu
    was opened, on the side nearest to it.
  =========================================================================== }
procedure TfrmMain.ContextPolyClick(Sender: TObject);
begin
  FView.PolygonAction(TPolyAction((Sender as TMenuItem).Tag), FContextPoint);
end;

{ ===========================================================================
  TfrmMain.ContextLineClick  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Menu handler: straightens the chosen line, wire or bus about the point where the menu was
    opened.
  =========================================================================== }
procedure TfrmMain.ContextLineClick(Sender: TObject);
begin
  FView.LineMakeStraight((Sender as TMenuItem).Tag = 1, FContextPoint);
end;

{ ===========================================================================
  TfrmMain.ReplaceSymbolWith  (function)
  Parameters:
    LibIndex: Integer - whole number
    SetIndex: Integer - whole number
    RecIndex: Integer - whole number
    KeepFields: Boolean - flag
    out Msg: String - the message (out: set by the call)
  Returns:
    Boolean
  Notes:
    Replace Symbol: the symbol chosen on the sheet is swapped for the one in the library, as one
    undo step, with the first pin where it was (TDrawMethod.ReplaceSymbol). The name becomes the
    new symbol's; a reference with no number yet takes the new symbol's letters, a numbered one
    stays; the other fields stay as they were when KeepFields is True.
  =========================================================================== }
function TfrmMain.ReplaceSymbolWith(LibIndex, SetIndex, RecIndex: Integer; KeepFields: Boolean; out Msg: String): Boolean;
var
  Lib: TSymbolLibrary;
  Sym: TDesignFileSymbol;
  M: TDrawMethod;
  OldId, NewId: Integer;
begin
  Result := False;
  Msg := '';
  M := FView.SelectedSymbol;
  if M = nil then
  begin
    Msg := 'Choose one symbol on the sheet first.';
    Exit;
  end;
  if (LibIndex < 0) or (LibIndex >= frameLibraryPanel.LibCount) then
  begin
    Msg := 'Choose the new symbol in the library list first.';
    Exit;
  end;
  Lib := frameLibraryPanel.LibAt(LibIndex);
  if (SetIndex < 0) or (SetIndex >= Lib.SetCount) or (RecIndex < 0) or (RecIndex >= Lib.Sets[SetIndex].RecordCount) then
  begin
    Msg := 'Choose the new symbol in the library list first.';
    Exit;
  end;
  Sym := Lib.GetDesignSymbol(FView.Sheet, Lib.Sets[SetIndex], RecIndex);
  if Sym = nil then
  begin
    Msg := 'That symbol could not be loaded.';
    Exit;
  end;
  FView.BeginChange('Replace symbol');
  OldId := M.SymbolId;
  NewId := FView.Sheet.Options.AddSymbol(Sym);
  M.ReplaceSymbol(OldId, NewId, KeepFields);
  { the name is the new symbol's, and a reference that has no number yet (U?) takes the new symbol's letters; a numbered one (R5) is kept }
  M.Fields[FIELD_NAME].Value := Lib.Sets[SetIndex].Records[RecIndex].Name;
  if Pos('?', M.GetRef) > 0 then
    M.Fields[FIELD_REF].Value := Lib.Sets[SetIndex].Records[RecIndex].Reference;
  M.UpdateLayout;
  FView.CommitChange(True);
  Msg := 'Replaced with ' + Lib.Sets[SetIndex].Records[RecIndex].Name;
  Result := True;
end;

{ ===========================================================================
  TfrmMain.DoReplaceSymbol  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Menu handler of Replace Symbol...: the new symbol is the one chosen in the library list; the
    person is asked whether the field values of the old symbol are kept (Yes) or the new
    symbol's own are used (No).
  =========================================================================== }
procedure TfrmMain.DoReplaceSymbol(Sender: TObject);
var
  Li, Si, Ri, Ans: Integer;
  Msg, NewName: String;
begin
  Li := frameLibraryPanel.SelectedLibIndex;
  Si := frameLibraryPanel.SelectedSetIndex;
  Ri := frameLibraryPanel.SelectedRecIndex;
  if (Li < 0) or (Si < 0) or (Ri < 0) then
  begin
    ShowMessage('Choose the new symbol in the library list, then use Replace Symbol again.');
    Exit;
  end;
  NewName := frameLibraryPanel.LibAt(Li).Sets[Si].Records[Ri].Name;
  Ans := MessageDlg('Replace Symbol', 'Replace the symbol with ' + NewName + '?' + LineEnding + LineEnding +
    'Yes keeps the field values of the old symbol, No uses those of the new one.', mtConfirmation, [mbYes, mbNo, mbCancel], 0);
  if Ans = mrCancel then
    Exit;
  if not ReplaceSymbolWith(Li, Si, Ri, Ans = mrYes, Msg) then
    ShowMessage(Msg)
  else
    sbMainBar.Panels[0].Text := Msg;
end;

{ ===========================================================================
  TfrmMain.LibPlace  (procedure)
  Parameters:
    Sender: TObject - the panel
    Lib: TSymbolLibrary - the library
    SetIndex: Integer - which set in it
    RecIndex: Integer - which record in the set
  Notes:
    Library panel event: starts placing the chosen symbol on the current sheet.
  =========================================================================== }
procedure TfrmMain.LibPlace(Sender: TObject; Lib: TSymbolLibrary; SetIndex, RecIndex: Integer);
var
  Sym: TDesignFileSymbol;
  Id: Integer;
  M: TDrawMethod;
begin
  if FView.Sheet = nil then begin ShowMessage('Create or open a document first.'); Exit; end;
  if FView.Sheet.Options.EditLibrary then begin sbMainBar.Panels[0].Text := 'Other symbols cannot be placed while a library symbol is being edited'; Exit; end;
  Sym := Lib.GetDesignSymbol(FView.Sheet, Lib.Sets[SetIndex], RecIndex);
  if Sym = nil then begin ShowMessage('That symbol could not be loaded.'); Exit; end;
  Id := FView.Sheet.Options.AddSymbol(Sym);
  M := TDrawMethod.CreateFromSymbol(FView.Sheet.Options, Id, 0);
  FView.BeginPlace(M);
end;

{ ===========================================================================
  TfrmMain.UpdateRibbonFromView  (procedure)
  Parameters:  none
  Notes:
    Shows the current sheet's settings in the details panel of the ribbon: Show rulers, the
    number of columns, the last row letter, Border and its margin (the counts only enabled with
    rulers on, the margin only with a border), and the Snap button. With no document open the
    panel is empty and disabled. Setting a control here does not write back to the sheet.
  =========================================================================== }
procedure TfrmMain.UpdateRibbonFromView;
var
  Dot: TFormatSettings;
  D: TDetails;
  Have: Boolean;
begin
  Dot := DefaultFormatSettings;
  Dot.DecimalSeparator := '.';
  Have := (FDesign <> nil) and (FView.Sheet <> nil);
  FUpdatingRibbon := True;       // (setting a check box in code fires its OnClick: that must not write back to the sheet)
  try
    cbSheetDetailsShowRuler.Enabled := Have;
    cbSheetDetailsBorder.Enabled := Have;
    cbSheetDetailsExtended.Enabled := Have;
    if not Have then
    begin
      cbSheetDetailsExtended.Checked := False;
      cbSheetDetailsShowRuler.Checked := False;
      cbSheetDetailsBorder.Checked := False;
      edSheetDetailsCols.Text := '';
      edSheetDetailsRows.Text := '';
      edSheetDetailsMargin.Text := '';
      edSheetDetailsCols.Enabled := False;
      edSheetDetailsRows.Enabled := False;
      edSheetDetailsMargin.Enabled := False;
      sbViewGridSnapTo.Down := False;
      Exit;
    end;
    D := FView.Sheet.Details;
    sbViewGridSnapTo.Down := (FView.Sheet.Snap.GridSnap = 1);
    cbSheetDetailsShowRuler.Checked := D.HasRulers;
    edSheetDetailsCols.Text := IntToStr(D.HorizRulerSize);
    if (D.VertRulerSize >= 1) and (D.VertRulerSize <= 26) then
      edSheetDetailsRows.Text := Chr(Ord('A') + D.VertRulerSize - 1)
    else
      edSheetDetailsRows.Text := '';
    cbSheetDetailsBorder.Checked := D.ShowBorder;
    cbSheetDetailsExtended.Checked := D.ExtendedInfo;
    edSheetDetailsMargin.Text := FormatFloat('0.##', D.BorderMargin / UNITS_PER_MM, Dot);
    { the counts only matter with rulers on, the margin only with a border }
    edSheetDetailsCols.Enabled := D.HasRulers;
    edSheetDetailsRows.Enabled := D.HasRulers;
    edSheetDetailsMargin.Enabled := D.ShowBorder;
  finally
    FUpdatingRibbon := False;
  end;
end;

{ ===========================================================================
  TfrmMain.DetailFor  (function)
  Parameters:
    Sender: TObject - the control
  Returns:
    TSheetDetail - the setting
  Notes:
    Which setting of the details panel a control stands for (the Show rulers box, the columns,
    rows or margin entry, or the Border box).
  =========================================================================== }
function TfrmMain.DetailFor(Sender: TObject): TSheetDetail;
begin
  if Sender = edSheetDetailsCols then
    Result := sdCols
  else if Sender = edSheetDetailsRows then
    Result := sdRows
  else if Sender = edSheetDetailsMargin then
    Result := sdMargin
  else if Sender = cbSheetDetailsBorder then
    Result := sdBorder
  else if Sender = cbSheetDetailsExtended then
    Result := sdExtended
  else
    Result := sdRulers;
end;

{ one setting of the details panel is written to the current sheet, as one undo step, by the same rules as the
  Page frame page of the Design Details dialog; an entry that is refused is put back as the sheet has it }

{ ===========================================================================
  TfrmMain.ApplySheetDetail  (procedure)
  Parameters:
    What: TSheetDetail - which setting to apply
  Notes:
    Writes one setting of the details panel (Show rulers, columns, rows, Border or margin) to
    the current sheet as one undo step, by the same rules as the Page frame page of the Design
    Details dialog: a column count must be 1 to 26, the last row a letter A to Z, the margin a
    number of millimetres that fits the page. An entry that is refused leaves a message in the
    status bar and is put back as the sheet has it.
  =========================================================================== }
procedure TfrmMain.ApplySheetDetail(What: TSheetDetail);
var
  D: TDetails;
  DidChange: Boolean;
  H, V: Integer;
  M: Double;
  S: String;
  Dot: TFormatSettings;
begin
  if FUpdatingRibbon or (FDesign = nil) or (FView.Sheet = nil) then
    Exit;
  Dot := DefaultFormatSettings;
  Dot.DecimalSeparator := '.';
  D := FView.Sheet.Details;
  DidChange := False;
  case What of
    sdRulers: FView.BeginChange('Rulers');
    sdCols: FView.BeginChange('Ruler columns');
    sdRows: FView.BeginChange('Ruler rows');
    sdBorder: FView.BeginChange('Border');
    sdMargin: FView.BeginChange('Border margin');
    sdExtended: FView.BeginChange('Extended information');
  end;
  case What of
    sdExtended:
      if D.ExtendedInfo <> cbSheetDetailsExtended.Checked then
      begin
        D.ExtendedInfo := cbSheetDetailsExtended.Checked;
        DidChange := True;
      end;
    sdRulers:
      if D.HasRulers <> cbSheetDetailsShowRuler.Checked then
      begin
        D.HasRulers := cbSheetDetailsShowRuler.Checked;
        DidChange := True;
      end;
    sdCols:
      begin
        H := StrToIntDef(Trim(edSheetDetailsCols.Text), 0);
        if (H >= 1) and (H <= 26) then
        begin
          if H <> D.HorizRulerSize then
          begin
            D.HorizRulerSize := H;
            DidChange := True;
          end;
        end
        else
          sbMainBar.Panels[0].Text := 'The number of columns must be from 1 to 26.';
      end;
    sdRows:
      begin
        V := 0;
        S := Trim(edSheetDetailsRows.Text);
        if S <> '' then
          V := Ord(UpCase(S[1])) - Ord('A') + 1;
        if (V >= 1) and (V <= 26) then
        begin
          if V <> D.VertRulerSize then
          begin
            D.VertRulerSize := V;
            DidChange := True;
          end;
        end
        else
          sbMainBar.Panels[0].Text := 'The last row must be a letter from A to Z.';
      end;
    sdBorder:
      if D.ShowBorder <> cbSheetDetailsBorder.Checked then
      begin
        D.ShowBorder := cbSheetDetailsBorder.Checked;
        DidChange := True;
      end;
    sdMargin:
      begin
        S := StringReplace(Trim(edSheetDetailsMargin.Text), ',', '.', []);
        if TryStrToFloat(S, M, Dot) and (M >= 0) and (M * UNITS_PER_MM * 2 < Min(D.PageWidth, D.PageHeight)) then
        begin
          if Abs(D.BorderMargin - M * UNITS_PER_MM) > 1e-9 then
          begin
            D.BorderMargin := M * UNITS_PER_MM;
            DidChange := True;
          end;
        end
        else
          sbMainBar.Panels[0].Text := 'The border margin must be a number of millimetres that fits the page.';
      end;
  end;
  FView.CommitChange(DidChange);
  UpdateRibbonFromView;       // show what the sheet has now (which puts back an entry that was refused)
end;

{ ===========================================================================
  TfrmMain.DetailsFieldExit  (procedure)
  Parameters:
    Sender: TObject - the box
  Notes:
    Event handler: leaving a box of the details panel applies what was typed in it.
  =========================================================================== }
procedure TfrmMain.DetailsFieldExit(Sender: TObject);
begin
  ApplySheetDetail(DetailFor(Sender));       // leaving a box applies what was typed
end;

{ ===========================================================================
  TfrmMain.DetailsFieldKeyPress  (procedure)
  Parameters:
    Sender: TObject - the entry
    var Key: Char - the key typed (set to 0 when handled)
  Notes:
    Event handler for the entries of the details panel: Enter applies what was typed; Esc puts
    back what the sheet has.
  =========================================================================== }
procedure TfrmMain.DetailsFieldKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    ApplySheetDetail(DetailFor(Sender));
  end
  else if Key = #27 then
  begin
    Key := #0;
    UpdateRibbonFromView;                    // Esc: back to what the sheet has
  end;
end;

{ ===========================================================================
  TfrmMain.RibbonPaintCount  (function)
  Parameters:  none
  Returns:
    Integer - the count
  Notes:
    How many times the ribbon's tab strip has been painted (for tests, to check it is repainted
    when a tab is chosen from code).
  =========================================================================== }
function TfrmMain.RibbonPaintCount: Integer;
begin
  Result := FRibbonTabs.Paints;
end;

{ ===========================================================================
  TfrmMain.FormShow  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Event handler: the first time the window is shown the layout kept in the registry is applied
    (ApplyLayout). It is not done in FormCreate because the form is scaled to the screen's
    resolution after that, which would change the pixels saved.
  =========================================================================== }
procedure TfrmMain.FormShow(Sender: TObject);
begin
  OnShow := nil;
  ApplyLayout;
end;

{ ===========================================================================
  TfrmMain.RememberLayout  (procedure)
  Parameters:  none
  Notes:
    Puts into ProgramSettings where the main window is (its restored place and size when it is
    maximized or minimized, and whether it is maximized) and the places of the two splitters:
    the width of the library panel and the height of the symbol preview in it. SaveSettings then
    keeps them in the registry.
  =========================================================================== }
procedure TfrmMain.RememberLayout;
begin
  with ProgramSettings do
  begin
    WinMaximized := WindowState = wsMaximized;
    if WindowState = wsNormal then
    begin
      WinLeft := Left;
      WinTop := Top;
      WinWidth := Width;
      WinHeight := Height;
    end
    else
    begin
      WinLeft := RestoredLeft;
      WinTop := RestoredTop;
      WinWidth := RestoredWidth;
      WinHeight := RestoredHeight;
    end;
    SplitLeftWidth := pnlLeft.Width;
    SplitPreviewHeight := frameLibraryPanel.pbPreview.Height;
  end;
end;

{ ===========================================================================
  TfrmMain.ApplyLayout  (procedure)
  Parameters:  none
  Notes:
    Puts the main window and the two splitters where they were left (ProgramSettings, read by
    LoadSettings). The window goes where it was only when its title bar is on a screen now
    (FitSavedWindow), otherwise it keeps the designed place and the saved size; it is maximized
    when it was. The splitters are kept to a sensible range: the library panel 100 pixels or
    more and 300 less than the window's width, the preview 40 pixels or more and 100 less than
    the panel's height. Nothing is changed when no layout was saved.
  =========================================================================== }
procedure TfrmMain.ApplyLayout;
var
  Works: array of TRect;
  Fit: TRect;
  i: Integer;
begin
  with ProgramSettings do
  begin
    if (WinWidth > 0) and (WinHeight > 0) then
    begin
      SetLength(Works, Screen.MonitorCount);
      for i := 0 to Screen.MonitorCount - 1 do
        Works[i] := Screen.Monitors[i].WorkareaRect;
      if FitSavedWindow(Rect(WinLeft, WinTop, WinLeft + WinWidth, WinTop + WinHeight), Works, 800, 500, Fit) then
      begin
        Position := poDesigned;
        SetBounds(Fit.Left, Fit.Top, Fit.Right - Fit.Left, Fit.Bottom - Fit.Top);
      end
      else
        SetBounds(Left, Top, Fit.Right - Fit.Left, Fit.Bottom - Fit.Top);
      if WinMaximized then
        WindowState := wsMaximized;
    end;
    if SplitLeftWidth > 0 then
      pnlLeft.Width := Max(100, Min(SplitLeftWidth, Max(100, ClientWidth - 300)));
    if SplitPreviewHeight > 0 then
      frameLibraryPanel.pbPreview.Height := Max(40, Min(SplitPreviewHeight, Max(40, pnlLeft.Height - 100)));
  end;
end;

{ ===========================================================================
  TfrmMain.FormCloseQuery  (procedure)
  Parameters:
    Sender: TObject - the form
    var CanClose: Boolean - set False to cancel the close
  Notes:
    Event handler: asks about the unsaved changes of every document before the program closes;
    the close is cancelled if the user cancels for any of them.
  =========================================================================== }
procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  i: Integer;
begin
  CanClose := True;
  for i := FDocs.Count - 1 downto 0 do
    if not ConfirmCloseDocument(i) then
    begin
      CanClose := False;
      Exit;
    end;
  SaveSession;                // (the program is going: remember which designs were open)
  RememberLayout;             // ... where the window and its splitters are
  ProgramSettings.DarkMode := FTheme = themeDark;
  SaveSettings;               // ... and the theme
end;

{ ===========================================================================
  TfrmMain.ViewZoomChanged  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    View event: the zoom changed; the percentage shown is brought up to date.
  =========================================================================== }
procedure TfrmMain.ViewZoomChanged(Sender: TObject);
begin
  UpdateZoomDisplay;
end;

{ ===========================================================================
  TfrmMain.UpdateZoomDisplay  (procedure)
  Parameters:  none
  Notes:
    Shows the zoom in per cent (100% is one pixel to a design unit) in the position bar's
    lbZoomPct and in the last status-bar panel; both are empty while no sheet is shown.
  =========================================================================== }
procedure TfrmMain.UpdateZoomDisplay;
var
  T: String;
begin
  if (FView <> nil) and (FView.Sheet <> nil) then
    T := IntToStr(FView.ZoomPercent) + '%'
  else
    T := '';
  lbZoomPct.Caption := T;
  sbMainBar.Panels[4].Text := T;
end;

{ ===========================================================================
  TfrmMain.DoTestPropRibbon  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Menu item "Property Ribbon Test...": shows every Properties frame side by side in a form
    (FPropTester) so a frame can be looked at while it is designed.
  =========================================================================== }
procedure TfrmMain.DoTestPropRibbon(Sender: TObject);
var
  frm: TfrmPropertyTester;
begin
  frm := TfrmPropertyTester.Create(Self);
  try
    frm.ShowModal;
  finally
    frm.Free;
  end;
end;

end.
