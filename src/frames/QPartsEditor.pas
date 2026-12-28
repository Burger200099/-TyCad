// SPDX-License-Identifier: LGPL-2.1-or-later
{ The parts library editor (Phase B of the parts database): one open parts file shown as a tab of the document strip next to the designs and symbols. This
  version edits the library's own details (name, description, author) and the list of generic parts: Add, Properties (name, reference letters, description,
  status), Duplicate and Delete. Every change is written to the file at once (one transaction each, Revision and Modified stamped), so there is nothing to save.
  The frame owns its own connection to the file; OnChanged tells the owner when the list in the library panel must be read again.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QPartsEditor;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Types, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, CheckLst,
  ComCtrls, Menus, Buttons, UPartsDb, Fpartedit, Fclassedit, Ffieldedit,
  Fratingedit, Fobjectedit, Fswitching, Fpartwizard, UPartPresets,
  UStarterParts, Fproductedit, Fvalueedit, Fsymbolinfo, Fprogress, UGlyph,
  UPartPreview, Fdxfimport, UModel3D, UMesh3D, FSharedCtls, Fmodelpick, CSplitButton;

type
  TPartsCommand = (
    pcAdd, pcAddStarter, pcProperties, pcDuplicate, pcDelete,
    pcAddClass, pcClassProperties, pcDeleteClass, pcAddField, pcFieldProperties,
    pcDeleteField, pcAddObject, pcObjectProperties, pcDeleteObject, pcAddRating,
    pcRatingProperties, pcDeleteRating, pcSymNew, pcSymEdit, pcSymImport,
    pcSymProps, pcSymDefault, pcSymDelete, pcEditValue, pcClearValue,
    pcAddProduct, pcDuplicateProduct, pcProductProperties, pcDeleteProduct, pcSuggestProduct,
    pcPreferProduct, pcAddProdRating, pcProdRatingProperties, pcDeleteProdRating, pcImportProducts,
    pcExportProducts);

  TPartSymbolEvent = procedure(Sender: TObject; PartID, SymbolID: Int64) of object;
  { a footprint of a product to draw in the symbol editor (OutlineID 0: a new one called AName) }
  TFootprintEditEvent = procedure(Sender: TObject; ProductID, OutlineID: Int64; const AName: String) of object;

  { TfrPartsEditor }

  TfrPartsEditor = class(TFrame)
    btnMdFit: TButton;
    btnMdFront: TButton;
    btnMdIso: TButton;
    btnMdPlace: TButton;
    btnMdRight: TButton;
    btnMdTClear: TButton;
    btnMdTop: TButton;
    cbMdNext: TCheckBox;
    cbMdShaded: TCheckBox;
    cbMdSnap: TCheckBox;
    edMdTX: TEdit;
    edMdTY: TEdit;
    edMdTZ: TEdit;
    lbMdTX: TLabel;
    lbMdTY: TLabel;
    lbMdTZ: TLabel;
    lvMdTerminals: TListView;
    pbModel: TPaintBox;
    pcMdSide: TPageControl;
    pnlMdPlace: TPanel;
    pnlMdView: TPanel;
    pnlMdViewTools: TPanel;
    sbShowHideInfoPanel: TSpeedButton;
    splMdView: TSplitter;
    tsMdDetails: TTabSheet;
    tsMdTerms: TTabSheet;
    btnMdAdd: TSplitButton;
    pmMdAdd: TPopupMenu;
    miMdAddFile: TMenuItem;
    miMdLink: TMenuItem;
    miMdCopy: TMenuItem;
    btnMdDelete: TButton;
    btnMdMeasure: TButton;
    btnMdReplace: TButton;
    btnMdSave: TButton;
    cbMdFormat: TComboBox;
    cbMdMounting: TComboBox;
    cbMdPart: TComboBox;
    cbMdUnits: TComboBox;
    edMdDepth: TEdit;
    edMdHeight: TEdit;
    edMdWidth: TEdit;
    lbMdFile: TLabel;
    lbMdFormat: TLabel;
    lbMdInfo: TLabel;
    lbMdMm: TLabel;
    lbMdMounting: TLabel;
    lbMdOrigin: TLabel;
    lbMdPart: TLabel;
    lbMdSize: TLabel;
    lbMdUnits: TLabel;
    lvModels: TListView;
    mmMdOrigin: TMemo;
    pnlMdProps: TPanel;
    pnlMdTools: TPanel;
    tsModel: TTabSheet;
    btnFpClear: TButton;
    btnFpPlace: TButton;
    cbFpNext: TCheckBox;
    cbFpSnap: TCheckBox;
    edFpX: TEdit;
    edFpY: TEdit;
    lbFpPos: TLabel;
    lbFpMount: TLabel;
    cbFpMount: TComboBox;
    lbProdFormFactor: TLabel;
    cbProdFormFactor: TComboBox;
    lbProdMounting: TLabel;
    clbProdMounting: TCheckListBox;
    lbProdBasesCap: TLabel;
    lstProdBases: TListBox;
    btnProdBaseAdd: TButton;
    btnProdBaseRemove: TButton;
    tsProdMounting: TTabSheet;
    lbProdMountNote: TLabel;
    lbFpX: TLabel;
    lbFpY: TLabel;
    lvFpTerminals: TListView;
    pnlFpLeft: TPanel;
    pnlFpPlace: TPanel;
    splFpTerm: TSplitter;
    btnFpDelete: TButton;
    btnFpEdit: TButton;
    btnFpNew: TButton;
    btnFpImport: TButton;
    btnFpRename: TButton;
    btnFpReplace: TButton;
    cbFpPart: TComboBox;
    lbFpInfo: TLabel;
    lbFpPart: TLabel;
    lvFootprints: TListView;
    pbFootprint: TPaintBox;
    pnlFpTools: TPanel;
    splFootprint: TSplitter;
    tsFootprint: TTabSheet;
    btnAdd: TButton;
    btnDelete: TButton;
    btnDuplicate: TButton;
    btnEdit: TButton;
    btnClassAdd: TButton;
    btnValClear: TButton;
    btnValEdit: TButton;
    lvValues: TListView;
    miValClear: TMenuItem;
    miValEdit: TMenuItem;
    pmValues: TPopupMenu;
    pnlValTools: TPanel;
    tsValues: TTabSheet;
    btnSymDefault: TButton;
    btnSymDelete: TButton;
    pmSymbols: TPopupMenu;
    miSymbolNew: TMenuItem;
    miSymbolEdit: TMenuItem;
    miSymbolImport: TMenuItem;
    miSymbolDelete: TMenuItem;
    Separator1: TMenuItem;
    miSymbolDefault: TMenuItem;
    miSymbolProperties: TMenuItem;
    Separator2: TMenuItem;
    miSymbolCopy: TMenuItem;
    miSymbolPaste: TMenuItem;
    btnSymEdit: TButton;
    btnSymImport: TButton;
    btnSymNew: TButton;
    btnSymProps: TButton;
    lvSymbols: TListView;
    pnlSymTools: TPanel;
    tsSymbols: TTabSheet;
    btnProdAdd: TButton;
    btnProdDuplicate: TButton;
    btnProdDelete: TButton;
    pcProduct: TPageControl;
    tsProdProps: TTabSheet;
    tsProdRatings: TTabSheet;
    pnlProdFields: TPanel;
    lbProdManufacturer: TLabel;
    edProdManufacturer: TEdit;
    lbProdMPN: TLabel;
    edProdMPN: TEdit;
    lbProdSeries: TLabel;
    edProdSeries: TEdit;
    lbProdClass: TLabel;
    cbProdClass: TComboBox;
    lbProdStatus: TLabel;
    cbProdStatus: TComboBox;
    lbProdDescription: TLabel;
    edProdDescription: TEdit;
    btnProdApply: TButton;
    btnProdRevert: TButton;
    lbProdMode: TLabel;
    gbProdParts: TGroupBox;
    pnlProdPartTools: TPanel;
    lbProdFit: TLabel;
    lvProdLinks: TListView;
    pnlProdLinkTools: TPanel;
    btnProdUnlink: TButton;
    btnProdPreferred: TButton;
    btnProdRatAdd: TButton;
    btnProdRatDelete: TButton;
    btnProdRatEdit: TButton;
    btnProdSuggest: TButton;
    cbProdPart: TComboBox;
    lblProdPart: TLabel;
    lvProdRatings: TListView;
    lvProducts: TListView;
    miProdAdd: TMenuItem;
    miProdDuplicate: TMenuItem;
    miProdDelete: TMenuItem;
    miProdEdit: TMenuItem;
    miProdRatAdd: TMenuItem;
    miProdRatDelete: TMenuItem;
    miProdRatEdit: TMenuItem;
    pmProdRatings: TPopupMenu;
    pmProducts: TPopupMenu;
    pnlProdRatTools: TPanel;
    pnlProdTools: TPanel;
    splProducts: TSplitter;
    tsProducts: TTabSheet;
    cbAdvanced: TCheckBox;
    btnObjAdd: TButton;
    btnObjDelete: TButton;
    btnObjEdit: TButton;
    btnObjSwitch: TButton;
    miObjAdd: TMenuItem;
    miObjSwitch: TMenuItem;
    miObjDelete: TMenuItem;
    miObjEdit: TMenuItem;
    pmObjects: TPopupMenu;
    pnlObjTools: TPanel;
    tsObjects: TTabSheet;
    tvObjects: TTreeView;
    btnRatAdd: TButton;
    btnRatDelete: TButton;
    btnRatEdit: TButton;
    lvRatings: TListView;
    miRatAdd: TMenuItem;
    miRatDelete: TMenuItem;
    miRatEdit: TMenuItem;
    pmRatings: TPopupMenu;
    pnlRatTools: TPanel;
    tsRatings: TTabSheet;
    btnClassDelete: TButton;
    btnClassEncl: TButton;
    btnClassProps: TButton;
    btnFieldAdd: TButton;
    btnFieldDelete: TButton;
    btnFieldEdit: TButton;
    btnLibApply: TButton;
    edLibAuthor: TEdit;
    edLibDesc: TEdit;
    edLibName: TEdit;
    lblLibAuthor: TLabel;
    lblLibDesc: TLabel;
    lblLibFile: TLabel;
    lblLibName: TLabel;
    lblClassInfo: TLabel;
    lvFields: TListView;
    lvParts: TListView;
    miClassAdd: TMenuItem;
    miClassDelete: TMenuItem;
    miClassEncl: TMenuItem;
    miClassProps: TMenuItem;
    miFieldAdd: TMenuItem;
    miFieldDelete: TMenuItem;
    miFieldEdit: TMenuItem;
    pcEditor: TPageControl;
    pcPart: TPageControl;
    splParts: TSplitter;
    pmClasses: TPopupMenu;
    pmFields: TPopupMenu;
    pnlClassInfo: TPanel;
    pnlClassRight: TPanel;
    pnlClassTools: TPanel;
    splClasses: TSplitter;
    tsClasses: TTabSheet;
    tsParts: TTabSheet;
    tvClasses: TTreeView;
    miPartAdd: TMenuItem;
    miPartDelete: TMenuItem;
    miPartDuplicate: TMenuItem;
    miPartEdit: TMenuItem;
    pmParts: TPopupMenu;
    pnlInfo: TPanel;
    pnlTools: TPanel;
    procedure AddClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure DuplicateClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure LibApplyClick(Sender: TObject);
    procedure PartsDblClick(Sender: TObject);
    procedure PartsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure PageChange(Sender: TObject);
    procedure ResizeInfoPanel(Sender: TObject);
    procedure ValEditClick(Sender: TObject);
    procedure ValClearClick(Sender: TObject);
    procedure ValSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure SymSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure SymNewClick(Sender: TObject);
    procedure SymEditClick(Sender: TObject);
    procedure SymImportClick(Sender: TObject);
    procedure SymPropsClick(Sender: TObject);
    procedure SymDefaultClick(Sender: TObject);
    procedure SymPopup(Sender: TObject);
    procedure SymColumnClick(Sender: TObject; Column: TListColumn);
    procedure SymKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SymCopyClick(Sender: TObject);
    procedure SymPasteClick(Sender: TObject);
    procedure SymDeleteClick(Sender: TObject);
    procedure ProdAddClick(Sender: TObject);
    procedure ProdDuplicateClick(Sender: TObject);
    procedure ProdEditClick(Sender: TObject);
    procedure ProdDeleteClick(Sender: TObject);
    procedure ProdSuggestClick(Sender: TObject);
    procedure ProdPreferredClick(Sender: TObject);
    procedure ProdSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ProdPartChange(Sender: TObject);
    procedure ProdRatAddClick(Sender: TObject);
    procedure ProdRatEditClick(Sender: TObject);
    procedure ProdRatDeleteClick(Sender: TObject);
    procedure ProdRatSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ObjAddClick(Sender: TObject);
    procedure AdvancedChange(Sender: TObject);
    procedure ObjSwitchClick(Sender: TObject);
    procedure SwitchChanged(Sender: TObject);
    procedure ObjEditClick(Sender: TObject);
    procedure ObjDeleteClick(Sender: TObject);
    procedure ObjDblClick(Sender: TObject);
    procedure ObjChange(Sender: TObject; Node: TTreeNode);
    procedure RatAddClick(Sender: TObject);
    procedure RatEditClick(Sender: TObject);
    procedure RatDeleteClick(Sender: TObject);
    procedure RatDblClick(Sender: TObject);
    procedure RatSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ClassAddClick(Sender: TObject);
    procedure ClassPropsClick(Sender: TObject);
    procedure ClassDeleteClick(Sender: TObject);
    procedure ClassEnclClick(Sender: TObject);
    procedure FieldAddClick(Sender: TObject);
    procedure FieldEditClick(Sender: TObject);
    procedure FieldDeleteClick(Sender: TObject);
    procedure ClassTreeChange(Sender: TObject; Node: TTreeNode);
    procedure ClassTreeDblClick(Sender: TObject);
    procedure FieldDblClick(Sender: TObject);
    procedure FieldCustomDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure FieldSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure FpDeleteClick(Sender: TObject);
    procedure FpEditClick(Sender: TObject);
    procedure FpNewClick(Sender: TObject);
    procedure FpImportClick(Sender: TObject);
    procedure FpKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FpPaint(Sender: TObject);
    procedure FpPartChange(Sender: TObject);
    procedure FpRenameClick(Sender: TObject);
    procedure FpReplaceClick(Sender: TObject);
    procedure FpSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure FpTermKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure MdPartChange(Sender: TObject);
    procedure ProdFieldChange(Sender: TObject);
    procedure ProdBaseAddClick(Sender: TObject);
    procedure ProdBaseRemoveClick(Sender: TObject);
    procedure ProdBaseSelect(Sender: TObject);
    procedure ProdMountingCheck(Sender: TObject);
    procedure ProdFormFactorChange(Sender: TObject);
    procedure FpMountChange(Sender: TObject);
    procedure ProdApplyClick(Sender: TObject);
    procedure ProdRevertClick(Sender: TObject);
    procedure ProdLinkSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ProdUnlinkClick(Sender: TObject);
    procedure MdViewPaint(Sender: TObject);
    procedure MdViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure MdViewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure MdViewMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure MdViewMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure MdViewClick(Sender: TObject);
    procedure MdFitClick(Sender: TObject);
    procedure MdShadedChange(Sender: TObject);
    procedure MdTermSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure MdTermKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure MdPlaceKey(Sender: TObject; var Key: Char);
    procedure MdPlaceClick(Sender: TObject);
    procedure MdTClearClick(Sender: TObject);
    procedure MdSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure MdKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure MdFieldDone(Sender: TObject);
    procedure MdFieldKey(Sender: TObject; var Key: Char);
    procedure MdAddClick(Sender: TObject);
    procedure MdLinkClick(Sender: TObject);
    procedure MdCopyClick(Sender: TObject);
    procedure MdReplaceClick(Sender: TObject);
    procedure MdSaveClick(Sender: TObject);
    procedure MdDeleteClick(Sender: TObject);
    procedure MdMeasureClick(Sender: TObject);
    procedure FpTermSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure FpPlaceKey(Sender: TObject; var Key: Char);
    procedure FpPlaceClick(Sender: TObject);
    procedure FpClearClick(Sender: TObject);
    procedure FpMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure FpMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
  private
    FQuiet: Boolean;         // no information boxes (scripts)
    FFields: TFieldInfoArray;      // the fields shown in lvFields (row Data = index)
    FValues: TValueRowArray;       // the field rows shown in lvValues (row Data = index)
    FProducts: TProductRowArray;    // the products shown in lvProducts (row Data = index)
    FProdFit: TProductInfoArray;    // their verdicts for the part chosen in cbProdPart
    FProdRatings: TPartRatingArray; // the ratings of the chosen product (row Data = index)
    FObjects: TObjectRefArray;     // the child objects shown in tvObjects (node Data = index)
    FRatings: TPartRatingArray;    // the requirements shown in lvRatings (row Data = index)
    FLib: TPartsLibrary;           // this editor's own connection to the file (owned)
    FFpProducts: TProductInfoArray; // B9c: the products in cbFpProduct (item index = index)
    FFootprints: TOutlineInfoArray; // their footprints shown in lvFootprints (row Data = index)
    FFpProductID: Int64;           // the product chosen in cbFpProduct (kept while another part is shown, when it is one of its products too)
    FFpPreview: TSymbolPreview;    // the chosen footprint's drawing
    FFpTerms: TObjectRefArray;     // B9c2: the chosen part's terminals in lvFpTerminals (row Data = index)
    FFpPlaces: TOutlineTerminalArray; // where they are on the chosen footprint (any part's objects; mm from its top left)
    FFpTermID: Int64;              // the terminal chosen (kept while the list is made again)
    FFpSnapX, FFpSnapY: array of Double; // the centres of the circles of the chosen footprint's drawing (mm)
    FFpFilling: Boolean;
    FMdProducts: TProductInfoArray; // B9d: the products in cbMdProduct (the chosen one is FFpProductID, shared with the Footprint page)
    FModels: TModelInfoArray;      // the chosen product's models in lvModels (row Data = index)
    FMdFilling: Boolean;
    FMdNote: String;               // said under the page after a model is added or measured (how its size was found)
    FMesh: TMesh3D;                // B9d2: the chosen model read as a mesh (mm)
    FModelView: TModelView;        // how it is looked at
    FMeshModelID: Int64;           // the model FMesh is of
    FMeshUnits: String;            // and the units it was read in
    FMdTerms: TObjectRefArray;     // the chosen part's terminals in lvMdTerminals
    FMdPlaces: TModelTerminalArray; // where they are on the chosen model
    FMdTermID: Int64;              // the terminal chosen
    FMdDragButton: TMouseButton;
    FMdDownAt, FMdLastAt: TPoint;
    FMdDragged: Boolean;
    FMdReload: Boolean;            // the chosen model's file changed: read it again
    FMeshProg: TfrmProgress;       // J53: shown when reading a model takes a while (with Cancel)
    FMeshStart: QWord;             // when the reading began (GetTickCount64)
    FMeshLoading: Boolean;
    FMdShownID: Int64;             // the model the Details boxes show (ShowModelFields): what they change, even when the list has lost its selection
    FMdSaving: Boolean;            // a box's value is being stored (a box left meanwhile, as the view is read again, does not store again)
    FProdPartID: Int64;            // J58: the part of the Products page (its Part box): fit, Suggest / Preferred, the terminals placed on footprints and models
    FProdClassParts: array of Int64; // J58: the parts of the chosen product's class, as listed in cbProdPart, cbFpPart and cbMdPart
    FProdLinkParts: array of Int64;  // J58: the parts in lvProdLinks (row Data = index)
    FProdMode: Integer;            // J58: 0 the chosen product's properties; 1 a new product being filled in; 2 a copy of FProdDupSource being filled in
    FProdDupSource: Int64;
    FProdDirty: Boolean;           // the property boxes were changed (Apply / Revert)
    FProdFilling: Boolean;         // the boxes are being filled (no change events)
    FMountIDs: array of Int64;     // J70: the MountingType of each row of clbProdMounting
    FFormIDs: array of Int64;      // ... the FormFactor of each item of cbProdFormFactor (the first: none, 0)
    FProdBases: TProductBaseInfoArray;   // ... the bases of the chosen product (lstProdBases)
    FFpMountIDs: array of Int64;   // ... the base of each item of cbFpMount (the first: the product alone, 0)
    FFpMountFilling: Boolean;
    FProdListFilling: Boolean;     // lvProducts is being filled (a selection made then is not the user's)
    FProdClassIDs: array of Int64; // the classes in cbProdClass         // a model is being read (the view is not painted, the model is not read again)
    FOnChanged: TNotifyEvent;
    FNoConfirm: Boolean;          // the scripts' tests: deletes without asking
    FSymbols: TSymbolRowArray;     // the symbols shown in lvSymbols (row Data = index)
    FSymSortCol: Integer;          // the column the symbols list is sorted by + 1, 0 = the order of the file (SymbolID)
    FSymSortDesc: Boolean;         // ... turned round
    FOnEditSymbol: TPartSymbolEvent;
    FOnImportSymbol: TPartSymbolEvent;
    FOnEditFootprint: TFootprintEditEvent;
    FLastError: String;
    procedure Changed;
    procedure ShowError(const Msg: String);
    procedure UpdateButtons;
    procedure UpdateClassButtons;
    procedure UpdateValButtons;
    procedure FillValParts(WantID: Int64);
    procedure FillSymParts(WantID: Int64);
    procedure FillSymbols(WantID: Int64);
    procedure UpdateSymButtons;
    procedure FillValues(SelectIndex: Integer);
    procedure FillMountChoices;
    procedure FillProdMounting(ProductID: Int64);
    function ChosenMountings: TInt64DynArray;
    function ChosenFormFactor: Int64;
    procedure FillFpMount;
    procedure UpdateProdButtons;
    procedure FillProdParts(WantID: Int64);
    procedure FillProducts(SelectID: Int64);
    procedure FillProdRatings(SelectID: Int64);
    function ProductIndexOfID(ProductID: Int64): Integer;
    function ProdRatingIndexOfID(RatingID: Int64): Integer;
    function FitText(const P: TProductRow): String;
    procedure UpdateObjButtons;
    procedure FillObjParts(WantID: Int64);
    procedure FillObjects(SelectID: Int64);
    function ObjectIndexOfID(ObjectID: Int64): Integer;
    procedure UpdateRatButtons;
    procedure FillRatParts(WantID: Int64);
    procedure FillRatings(SelectID: Int64);
    function RatingIndexOfID(RatingID: Int64): Integer;
    procedure FillFields;
    function ClassPath(ClassID: Int64): String;
  private
    procedure LoadModelMesh;
    procedure CmdMdFrom(ALink: Boolean);
    procedure MeshProgress(Percent: Integer; var Cancel: Boolean);
    function DefaultProductIndex(PartID: Int64; const Prods: TProductInfoArray): Integer;
    procedure ProductChosen(APickPart: Boolean);
    procedure SetProdClassBox(ClassID: Int64);
    procedure ShowProdProps(AFocus: TWinControl);
    procedure FillProdFields;
    procedure FillProdClasses;
    procedure FillProdClassParts;
    procedure FillProdLinks;
    procedure UpdateProdFitColumns;
    function ProdFieldClassID: Int64;
    function FitTextFor(PartID, ProductID: Int64): String;
    function MdMarks: TModelMarkArray;
    procedure ShowModelFields;
    function ReadModelFile(const AFile: String; out AData: String): Boolean;
    function MeasureNote(const Ex: TModelExtent; const AFormat: String): String;
    function AskModelFile(out AFile: String; out AEmbed: Boolean): Boolean;
    procedure FindFpSnaps(const Xml: String);
    procedure UpdateFpButtons;
    procedure ShowFpPreview;
    function DxfDialog(const AFile, AName: String; out AXml, AOutName: String; out W, H: Double): Boolean;
  public
    destructor Destroy; override;
    { opens the file for editing (EPartsError when it cannot be used) and shows its details and parts }
    procedure LoadFile(const AFileName: String);
    { shows the library's details and parts again; the part with that PartID (0 for none) is chosen }
    procedure Refresh(SelectPartID: Int64);
    { the commands (the Parts menu and the buttons). Add / Properties ask in the dialog, Duplicate asks for the name, Delete asks to confirm }
    function CanExecutePart(Command: TPartsCommand): Boolean;
    procedure ExecutePart(Command: TPartsCommand);
    procedure CmdAdd;
    { Parts > Add Starter Parts...: after asking, adds the common electrical parts the library does not have (UStarterParts) }
    procedure CmdAddStarter;
    procedure CmdAddClassic;
    function AddPresetPart(const APreset: TPartPreset; const P: TPresetParams; const AName, ARef, ADesc: String; AClassID: Int64): Boolean;
    procedure CmdProperties;
    procedure CmdDuplicate;
    procedure CmdDelete;
    { the same without any question, as the dialogs and the scripts use them: False (LastError says why) when the library refused }
    function AddPart(const AName: String; AClassID: Int64; const ARef, ADesc: String): Boolean;
    function ChangePart(PartID: Int64; const AName, ARef, ADesc, AStatus: String): Boolean;
    function CopyPart(PartID: Int64; const NewName: String): Boolean;
    function RemovePart(PartID: Int64): Boolean;
    function ApplyLibraryInfo(const AName, ADesc, AAuthor: String): Boolean;
    { the PartID of the chosen row, 0 for none }
    function SelectedPartID: Int64;
    function CanChangeSelected: Boolean;
    { the classes page: the tree of part classes and the fields of the chosen class. Add / Properties ask in the dialogs, Delete asks to confirm }
    procedure RefreshClasses(SelectClassID: Int64);
    procedure CmdAddClass;
    procedure CmdClassProperties;
    procedure CmdDeleteClass;
    { Enclosure Classes: adds the enclosure classes that are missing (TPartsLibrary.AddEnclosureClasses), chooses Enclosure and says what was done;
      True when something was added }
    function CmdEnclosureClasses: Boolean;
    { no information boxes (a script runs the commands) }
    property Quiet: Boolean read FQuiet write FQuiet;
    procedure CmdAddField;
    procedure CmdFieldProperties;
    procedure CmdDeleteField;
    { the same without any question (False and LastError when the library refused) }
    function AddClass(const AName: String; AParentID: Int64; AAbstract: Boolean; const ADesc: String): Boolean;
    function ChangeClass(ClassID: Int64; const AName: String; AParentID: Int64; AAbstract: Boolean; const ADesc: String): Boolean;
    function RemoveClass(ClassID: Int64): Boolean;
    function AddField(ClassID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADesc: String): Boolean;
    function ChangeField(FieldID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADesc: String): Boolean;
    function RemoveField(FieldID: Int64): Boolean;
    { the ClassID of the chosen tree node (0 for none); the FieldID of the chosen field row (0 for none) and whether the chosen class declares it itself }
    function SelectedClassID: Int64;
    function SelectedFieldID: Int64;
    function SelectedFieldIsOwn: Boolean;
    { 'parts' or 'classes': the page shown }
    function PageName: String;
    function OnPartsPage: Boolean;
    procedure SelectPartByID(Id: Int64);
    function SelectedPartName: String;
    procedure ShowPage(const AName: String);
    { C3: the Products page, judging the products against this part }
    procedure ShowProductsOf(PartID: Int64);
    { the Requirements page: the ratings the chosen part must have. Add / Properties ask in the dialog, Delete asks to confirm }
    procedure CmdEditValue;
    procedure CmdClearValue;
    { the value edit without any question (False and LastError when the library refused); see TPartsLibrary.SetFieldValue }
    function SetValue(ObjectID, FieldID: Int64; const AValue: String): Boolean;
    function CurrentValPartID: Int64;
    function SelectedValueRow: Integer;
    function ValueRowObject(Row: Integer): Int64;
    function ValueRowField(Row: Integer): Int64;
    function ValueRowAt(Row: Integer): TValueRow;
    procedure CmdAddProduct;
    { Parts > Import Products from CSV... / Export Products to CSV... (Products page); the file versions are what the script and the commands use }
    function ImportProductsFile(const AFile: String; out Msg: String): Boolean;
    function ExportProductsFile(const AFile: String; out Msg: String): Boolean;
    procedure CmdImportProducts;
    procedure CmdExportProducts;
    procedure CmdProductProperties;
    { Duplicate Product...: the Add Product dialog filled in from the chosen product; OK makes the new product with copies of its ratings, footprints,
      3D models, documents, approvals and options }
    procedure CmdDuplicateProduct;
    { the same without the dialog (the script): False with LastError }
    function DuplicateProductRow(SourceID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Boolean;
    procedure CmdDeleteProduct;
    procedure CmdSuggestProduct;
    procedure CmdPreferProduct;
    procedure CmdAddProdRating;
    procedure CmdProdRatingProperties;
    procedure CmdDeleteProdRating;
    { the product edits without any question (False and LastError when the library refused); see TPartsLibrary.AddProduct and AddProductRating }
    function AddProductRow(ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Boolean;
    function ChangeProductRow(ProductID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Boolean;
    function RemoveProductRow(ProductID: Int64): Boolean;
    function SuggestProductFor(ProductID: Int64; State: Integer): Boolean;
    function AddProdRatingRow(ProductID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
    function ChangeProdRatingRow(RatingID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
    function RemoveProdRatingRow(RatingID: Int64): Boolean;
    { the part the fit is shown for (0 for none), the chosen product and the chosen product rating (0 for none) }
    function CurrentProdPartID: Int64;
    function SelectedProductID: Int64;
    function SelectedProdRatingID: Int64;
    function ProductIDOfRow(Row: Integer): Int64;
    function ProdRatingIDOfRow(Row: Integer): Int64;
    procedure CmdAddObject;
    procedure CmdObjectProperties;
    procedure CmdDeleteObject;
    { the child object edits without any question (False and LastError when the library refused); see TPartsLibrary.AddObject }
    function AddChildObject(PartID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer): Boolean;
    function ChangeChildObject(ObjectID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer): Boolean;
    function RemoveChildObject(ObjectID: Int64): Boolean;
    { the part whose objects are shown (0 for none) and the chosen object (0 for none) }
    function CurrentObjPartID: Int64;
    function SelectedObjectID: Int64;
    function ObjectIDOfNode(Node: TTreeNode): Int64;
    procedure CmdAddRating;
    procedure CmdRatingProperties;
    procedure CmdDeleteRating;
    { the same without any question (False and LastError when the library refused); see TPartsLibrary.AddRating }
    function AddRequirement(PartID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
    function ChangeRequirement(RatingID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
    function RemoveRequirement(RatingID: Int64): Boolean;
    { the part whose requirements are shown (0 for none) and the chosen requirement's RatingID (0 for none) }
    function CurrentRatPartID: Int64;
    function SelectedRatingID: Int64;
    function RatingIDOfRow(Row: Integer): Int64;
    property Lib: TPartsLibrary read FLib;
    { the product chosen on the Footprint and 3D Model pages (0 none) }
    property MdProductID: Int64 read FFpProductID;
    { J58: the Products page (any of its tabs) is the one shown }
    function OnProductsPage: Boolean;
    { J58: the part of the Products page (fit, suggestions, terminals on footprints and models); FollowPart also chooses that part's default product }
    procedure SetProdPart(PartID: Int64);
    procedure FollowPart(PartID: Int64);
    function ProdPartName: String;
    { J58: the products of the class of the Products page's part (as the old product boxes of the Footprint and 3D Model pages listed them) and the
      choice of one of them }
    function PartProducts: TProductInfoArray;
    function PartProductIndex: Integer;
    procedure SelectPartProduct(Index: Integer);
    { J58: what the Properties boxes hold now (mode: 0 edit, 1 new, 2 copy) }
    property ProdMode: Integer read FProdMode;
    { J58: Apply on the Properties page: the product changed, a new one or a copy made; False with LastError }
    function ApplyProduct: Boolean;
    property LastError: String read FLastError;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    { Symbols page. The editor of the drawing is the main form's (the symbol editor document), so New / Edit / Import ask it through these events; the form hands the
      result back with StoreSymbolDrawing / AddSymbolDrawing. }
    property OnEditSymbol: TPartSymbolEvent read FOnEditSymbol write FOnEditSymbol;
    property OnImportSymbol: TPartSymbolEvent read FOnImportSymbol write FOnImportSymbol;
    function CurrentSymPartID: Int64;
    function SelectedSymbolRow: Integer;
    { Copy and Paste of part symbols, kept apart from the system clipboard: CopySymbol keeps the chosen symbol (standard, purpose, name, drawing) in the editor's own store,
      shared by every parts editor, so it can be pasted into another part or another parts library; PasteSymbol adds it to the chosen part. False with LastError when not done. }
    function SymbolsPageShown: Boolean;
    { shows the library again after a change made to it from outside the editor (Parts > Change Default Standard) and tells the owner (OnChanged) }
    procedure ReloadAll;
    { the Del key: True when it was for the symbols list (it has the focus, or the Symbols page shows and the list is the one in front) and the chosen symbol was offered for
      deletion (Delete's question); the main window's Edit > Delete shortcut gets the key first and asks this }
    function DeleteKeyForSymbols(AFocused: TWinControl): Boolean;
    property NoConfirm: Boolean read FNoConfirm write FNoConfirm;
    function CopySymbol: Boolean;
    function PasteSymbol: Boolean;
    class function HasCopiedSymbol: Boolean;
    class function CopiedSymbolName: String;
    function SelectedSymbolID: Int64;
    function SymbolIDOfRow(Row: Integer): Int64;
    function SymbolRowAt(Row: Integer): TSymbolRow;
    function AddSymbolDrawing(PartID: Int64; const AStandard, APurpose, AName, ABlob: String; out NewID: Int64): Boolean;
    function StoreSymbolDrawing(SymbolID: Int64; const ABlob: String): Boolean;
    function ChangeSymbolInfo(SymbolID: Int64; const AStandard, APurpose, AName: String): Boolean;
    { SymbolID draws ObjectID of its part (0 = the whole device); False with LastError when refused }
    function ChangeSymbolShows(SymbolID, ObjectID: Int64): Boolean;
    function MakeDefaultSymbol(SymbolID: Int64): Boolean;
    function RemoveSymbol(SymbolID: Int64): Boolean;
    procedure CmdSymNew;
    procedure CmdSymEdit;
    { B11: take back / do again the last edit of the library (Edit > Undo / Redo while this tab is shown); the lists are shown again and OnChanged fires }
    { B13: merges another parts file into this library (see TPartsLibrary.MergeFrom); False with Msg when it could not be merged. Apply = False only previews }
    function MergeFile(const AFile: String; Apply: Boolean; out R: TMergeResult; out Msg: String): Boolean;
    procedure CmdUndo;
    procedure CmdRedo;
    procedure CmdSymImport;
    { the symbol's properties; FocusName: the Name box has the focus (F2 in the list) }
    procedure CmdSymProps(FocusName: Boolean = False);
    procedure CmdSymDefault;
    procedure CmdSymDelete;
    function AskSymbolDelete(const AName: String): Boolean;
    { the library changed behind the frame's back (a symbol stored by the symbol editor): read the lists again }
    procedure ReloadAfterSymbolStore(PartID: Int64);
    { ---- B9c: the Footprint page (the footprints of a product of the chosen part, TPartsLibrary.Outlines) ---- }
    { the products of the chosen part's class in the product box (the one chosen before stays chosen when it is there, else the first), then their footprints;
      WantOutlineID the footprint to choose (0 keeps the chosen one) }
    procedure FillFootprints(WantOutlineID: Int64);
    { chooses a product in the box; False when the part has no such product }
    function SelectFpProduct(ProductID: Int64): Boolean;
    function FpProductID: Int64;
    function SelectedFootprintRow: Integer;
    function SelectedFootprintID: Int64;
    function FootprintRowAt(Row: Integer): TOutlineInfo;
    { the edits without any question: False with LastError when the library refused (one undo step each) }
    function AddFootprint(const AName, AXml: String; AWidthMm, AHeightMm: Double): Boolean;
    function ReplaceFootprint(OutlineID: Int64; const AXml: String; AWidthMm, AHeightMm: Double): Boolean;
    function RenameFootprint(OutlineID: Int64; const AName: String): Boolean;
    function RemoveFootprint(OutlineID: Int64): Boolean;
    { Import DXF... / Replace... / Rename... / Delete with their questions }
    procedure CmdFpImport;
    { New... asks for the name and Edit opens the chosen footprint, both in the symbol editor (OnEditFootprint) }
    procedure CmdFpNew;
    procedure CmdFpEdit;
    { a footprint was stored by the symbol editor: the page shows it (chosen) and OnChanged fires }
    procedure ReloadAfterFootprintStore(OutlineID: Int64);
    property OnEditFootprint: TFootprintEditEvent read FOnEditFootprint write FOnEditFootprint;
    procedure CmdFpReplace;
    procedure CmdFpRename;
    procedure CmdFpDelete;
    { the Footprint page is the one shown }
    function FootprintPageShown: Boolean;
    { the chosen footprint's drawing is in the preview }
    function FootprintPreviewShown: Boolean;
    { ---- B9c2: terminals on the footprint ---- }
    { the chosen part's terminals with their places on the chosen footprint; WantObjectID the one to choose (0 keeps the chosen one, else the first) }
    procedure FillFpTerminals(WantObjectID: Int64);
    function SelectedFpTermRow: Integer;
    { the ObjectID of a row of the terminal list (0 out of range) }
    function FootprintTermID(Row: Integer): Int64;
    { the place of a terminal on the chosen footprint: False when it is not placed }
    function FpTermPlace(ObjectID: Int64; out Xmm, Ymm: Double): Boolean;
    { places a terminal on the chosen footprint (mm from its top left, kept on it; one undo step); with Then the next one ticked the next terminal not placed
      is chosen. False with LastError }
    function PlaceFpTerminal(ObjectID: Int64; Xmm, Ymm: Double): Boolean;
    function ClearFpTerminal(ObjectID: Int64): Boolean;
    { a click on the footprint at a pixel of the preview: the chosen terminal is placed there (at a circle's centre near it with Snap to circles) }
    function PlaceFpAtPixel(X, Y: Integer): Boolean;
    { where a place of the footprint is in the preview; False before it is drawn }
    function FpPixelOfMm(Xmm, Ymm: Double; out P: TPoint): Boolean;
    { the circles found in the chosen footprint's drawing (snap points) }
    function FpSnapCount: Integer;
    { ---- B9d: the 3D Model page (the models of a product, TPartsLibrary.Models) ---- }
    { the products (the one of the Footprint page stays chosen), the chosen one's models; WantModelID the one to choose (0 the chosen one, -1 the first) }
    procedure FillModels(WantModelID: Int64);
    function SelectedModelRow: Integer;
    function SelectedModelID: Int64;
    function ModelRowAt(Row: Integer): TModelInfo;
    function ModelPageShown: Boolean;
    { the edits without questions: False with LastError; each one undo step }
    function AddModelFile(const AFile: String; AEmbed: Boolean): Boolean;
    { J57: a model of the chosen product from another product's model (ALink: its file used, one copy kept; else a copy); False with LastError }
    function AddModelFrom(ASourceModelID: Int64; ALink: Boolean): Boolean;
    function ReplaceModelWith(const AFile: String; AEmbed: Boolean): Boolean;
    function SetModelField(const AField, AValue: String): Boolean;
    function MeasureModel: Boolean;
    function SaveModelTo(const AFile: String): Boolean;
    function RemoveModel(ModelID: Int64): Boolean;
    { Add Model... / Replace File... / Save File As... / Delete with their dialogs }
    procedure CmdMdAdd;
    procedure CmdMdReplace;
    procedure CmdMdSave;
    procedure CmdMdDelete;
    { ---- B9d2: the 3D view and the terminals on the model ---- }
    procedure FillMdTerminals(WantObjectID: Int64);
    function SelectedMdTermRow: Integer;
    function MdTermID(Row: Integer): Int64;
    function MdTermPlace(ObjectID: Int64; out T: TModelTerminal): Boolean;
    { a terminal placed on the chosen model (mm, the model's axes) facing N; one undo step; False with LastError }
    function PlaceMdTerminal(ObjectID: Int64; X, Y, Z, NX, NY, NZ: Double): Boolean;
    function ClearMdTerminal(ObjectID: Int64): Boolean;
    { a click on the view: the chosen terminal placed on the model there }
    function PlaceMdAtPixel(X, Y: Integer): Boolean;
    { where a point of the model is in the view }
    function MdPixelOf(X, Y, Z: Double; out P: TPoint): Boolean;
    { front, top, right, iso or fit }
    procedure SetModelViewName(const AName: String);
    function ModelViewState: String;
    { the view as a .png (what pbModel shows, at its size) }
    function SaveModelView(const AFile: String): Boolean;
  end;

implementation


uses UStrings, consts, UAppSettings, LCLType, StrUtils, Math, FileUtil, Fprodpick;

type
  { a part symbol kept by Copy for Paste (TfrPartsEditor.CopySymbol) }
  TCopiedSymbol = record
    Valid: Boolean;
    Standard, Purpose, Name: String;
    Drawing: String;               // the symbol's drawing as stored in the parts file
    FromFile: String;              // where it came from (for the messages only)
    FromPart: Int64;
  end;

var
  CopiedSymbol: TCopiedSymbol;     // one store for every parts editor: a symbol copied in one library can be pasted in another

{$R *.lfm}

{ ===========================================================================
  TfrPartsEditor.Destroy  (destructor)
  Notes:
    Closes the file.
  =========================================================================== }
destructor TfrPartsEditor.Destroy;
begin
  FreeAndNil(FFpPreview);
  FreeAndNil(FModelView);
  FreeAndNil(FMesh);
  FLib.Free;
  inherited Destroy;
end;

{ ===========================================================================
  TfrPartsEditor.LoadFile  (procedure)
  Parameters:
    const AFileName: String - the parts file
  Notes:
    Opens the file (upgrading an older one as the library panel does) and shows it. Raises EPartsError when the file cannot be used.
  =========================================================================== }
procedure TfrPartsEditor.LoadFile(const AFileName: String);
var
  New: TPartsLibrary;
begin
  New := TPartsLibrary.Create;
  try
    New.OpenForEdit(AFileName);
  except
    New.Free;
    raise;
  end;
  FLib.Free;
  FLib := New;
  Refresh(0);
end;

{ ===========================================================================
  TfrPartsEditor.Refresh  (procedure)
  Parameters:
    SelectPartID: Int64 - the part to choose afterwards, 0 for none
  Notes:
    Fills the library details and the list of parts from the library (columns: name, class, reference letters, status, revision, modified, description).
  =========================================================================== }
procedure TfrPartsEditor.Refresh(SelectPartID: Int64);
var
  i: Integer;
  It: TListItem;
begin
  lvParts.Items.BeginUpdate;
  try
    lvParts.Items.Clear;
    if FLib <> nil then
    begin
      edLibName.Text := FLib.LibraryName;
      edLibDesc.Text := FLib.LibraryDescription;
      edLibAuthor.Text := FLib.LibraryAuthor;
      lblLibFile.Caption := Format(rsGUID, [FLib.FileName, FLib.LibraryUID]);
      for i := 0 to FLib.PartCount - 1 do
      begin
        It := lvParts.Items.Add;
        It.Caption := FLib.Parts[i].Name;
        It.SubItems.Add(FLib.Parts[i].ClassName);
        It.SubItems.Add(FLib.Parts[i].RefPrefix);
        It.SubItems.Add(FLib.Parts[i].Status);
        It.SubItems.Add(FLib.Parts[i].Revision);
        It.SubItems.Add(FLib.Parts[i].Modified);
        It.SubItems.Add(FLib.Parts[i].Description);
        It.Data := Pointer(PtrInt(FLib.Parts[i].ID));
        if FLib.Parts[i].ID = SelectPartID then
          It.Selected := True;
      end;
    end;
  finally
    lvParts.Items.EndUpdate;
  end;
  UpdateButtons;
  RefreshClasses(SelectedClassID);
  FillObjParts(0);
  FillRatParts(0);
  FillProdParts(0);
  FillValParts(0);
  FillSymParts(0);
  FillFootprints(0);
  FillModels(0);
end;

{ ===========================================================================
  TfrPartsEditor.CmdUndo / CmdRedo  (procedures)
  Notes:
    B11. Undo / redo of the library's edits (TPartsLibrary.Undo); the part chosen stays chosen when it is still there. A refusal is shown.
  =========================================================================== }
procedure TfrPartsEditor.CmdUndo;
var
  Keep: Int64;
begin
  if (FLib = nil) or not FLib.CanUndo then
    Exit;
  Keep := SelectedPartID;
  try
    FLib.Undo;
  except
    on E: EPartsError do
    begin
      ShowError(E.Message);
      Exit;
    end;
  end;
  Refresh(Keep);
  Changed;
end;

procedure TfrPartsEditor.CmdRedo;
var
  Keep: Int64;
begin
  if (FLib = nil) or not FLib.CanRedo then
    Exit;
  Keep := SelectedPartID;
  try
    FLib.Redo;
  except
    on E: EPartsError do
    begin
      ShowError(E.Message);
      Exit;
    end;
  end;
  Refresh(Keep);
  Changed;
end;

{ ===========================================================================
  TfrPartsEditor.UpdateButtons  (procedure)
  Notes:
    Enables Properties, Duplicate and Delete (and the pop-up menu's) only while a part is chosen.
  =========================================================================== }
procedure TfrPartsEditor.UpdateButtons;
var
  Have: Boolean;
begin
  Have := SelectedPartID <> 0;
  btnEdit.Enabled := Have;
  btnDuplicate.Enabled := Have;
  btnDelete.Enabled := Have;
  miPartEdit.Enabled := Have;
  miPartDuplicate.Enabled := Have;
  miPartDelete.Enabled := Have;
end;

function TfrPartsEditor.SelectedPartID: Int64;
begin
  Result := 0;
  if lvParts.Selected <> nil then
    Result := PtrInt(lvParts.Selected.Data);
end;

function TfrPartsEditor.CanChangeSelected: Boolean;
begin
  Result := (FLib <> nil) and (SelectedPartID <> 0);
end;

procedure TfrPartsEditor.Changed;
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TfrPartsEditor.ShowError(const Msg: String);
begin
  MessageDlg(rsPartsLibrary, Msg, mtError, [mbOK], 0);
end;

{ ===========================================================================
  TfrPartsEditor.AddPart  (function)
  Parameters:
    const AName: String - the name
    AClassID: Int64 - the class
    const ARef, ADesc: String - reference letters and description
  Returns:
    Boolean - True when the part was added (and is now the chosen row)
  Notes:
    Adds the part to the library without asking anything; on a refusal LastError holds the reason.
  =========================================================================== }
function TfrPartsEditor.AddPart(const AName: String; AClassID: Int64; const ARef, ADesc: String): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.AddPart(AName, AClassID, ARef, ADesc);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(Id);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.ChangePart  (function)
  Parameters:
    PartID: Int64 - the part
    const AName, ARef, ADesc, AStatus: String - the new details
  Returns:
    Boolean - True when it was changed
  Notes:
    Changes the details of a part (Revision up by one, Modified stamped); LastError holds the reason when the library refused.
  =========================================================================== }
function TfrPartsEditor.ChangePart(PartID: Int64; const AName, ARef, ADesc, AStatus: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.UpdatePart(PartID, AName, ARef, ADesc, AStatus);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(PartID);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CopyPart  (function)
  Parameters:
    PartID: Int64 - the part to copy
    const NewName: String - the copy's name
  Returns:
    Boolean - True when the copy was made (it becomes the chosen row)
  Notes:
    Duplicates the part and everything of it; LastError holds the reason when the library refused.
  =========================================================================== }
function TfrPartsEditor.CopyPart(PartID: Int64; const NewName: String): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.DuplicatePart(PartID, NewName);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(Id);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.RemovePart  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    Boolean - True when it was deleted
  Notes:
    Deletes the part without asking; LastError holds the reason when the library refused.
  =========================================================================== }
function TfrPartsEditor.RemovePart(PartID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.DeletePart(PartID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(0);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.ApplyLibraryInfo  (function)
  Parameters:
    const AName, ADesc, AAuthor: String - the library's details
  Returns:
    Boolean - True when they were written
  Notes:
    Writes the library name, description and author; LastError holds the reason when the library refused (an empty name).
  =========================================================================== }
function TfrPartsEditor.ApplyLibraryInfo(const AName, ADesc, AAuthor: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.SetLibraryInfo(AName, ADesc, AAuthor);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.AddPresetPart  (function)
  Parameters:
    const APreset: TPartPreset - the kind of part chosen in the wizard
    const P: TPresetParams - its counts
    const AName, ARef, ADesc: String - name, reference letters, description
    AClassID: Int64 - the class (only used by the preset that has none)
  Returns:
    Boolean - True when the part and its objects were made (and the part is now the chosen row)
  Notes:
    UPartPresets.BuildPresetPart without asking anything; when something is refused the part is not left behind and LastError holds the reason.
  =========================================================================== }
function TfrPartsEditor.AddPresetPart(const APreset: TPartPreset; const P: TPresetParams; const AName, ARef, ADesc: String; AClassID: Int64): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := BuildPresetPart(FLib, APreset, P, AName, ARef, ADesc, AClassID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(Id);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CanExecutePart  (function)
  Parameters:
    Command: TPartsCommand - Parts library operation to check
  Notes:
    Return whether the active editor page and its selection allow the requested parts command.
  =========================================================================== }
function TfrPartsEditor.CanExecutePart(Command: TPartsCommand): Boolean;
begin
  case Command of
    pcAdd, pcAddStarter: Result := OnPartsPage;
    pcProperties, pcDuplicate, pcDelete: Result := OnPartsPage and CanChangeSelected;
    pcAddClass: Result := PageName = 'classes';
    pcClassProperties, pcDeleteClass, pcAddField:
      Result := (PageName = 'classes') and (SelectedClassID <> 0);
    pcFieldProperties, pcDeleteField: Result := (PageName = 'classes') and SelectedFieldIsOwn;
    pcAddObject: Result := (PageName = 'objects') and (CurrentObjPartID <> 0);
    pcObjectProperties, pcDeleteObject: Result := (PageName = 'objects') and (SelectedObjectID <> 0);
    pcAddRating: Result := (PageName = 'requirements') and (CurrentRatPartID <> 0);
    pcRatingProperties, pcDeleteRating: Result := (PageName = 'requirements') and (SelectedRatingID <> 0);
    pcEditValue: Result := (PageName = 'values') and (SelectedValueRow >= 0);
    pcClearValue: Result := (PageName = 'values') and btnValClear.Enabled;
    pcAddProduct, pcImportProducts, pcExportProducts: Result := OnProductsPage;
    pcProductProperties, pcDuplicateProduct, pcDeleteProduct, pcAddProdRating:
      Result := OnProductsPage and (SelectedProductID <> 0);
    pcSuggestProduct, pcPreferProduct: Result := OnProductsPage and btnProdSuggest.Enabled;
    pcProdRatingProperties, pcDeleteProdRating: Result := OnProductsPage and (SelectedProdRatingID <> 0);
    pcSymNew: Result := (PageName = 'symbols') and btnSymNew.Enabled;
    pcSymEdit: Result := (PageName = 'symbols') and btnSymEdit.Enabled;
    pcSymImport: Result := (PageName = 'symbols') and btnSymImport.Enabled;
    pcSymProps: Result := (PageName = 'symbols') and btnSymProps.Enabled;
    pcSymDefault: Result := (PageName = 'symbols') and btnSymDefault.Enabled;
    pcSymDelete: Result := (PageName = 'symbols') and btnSymDelete.Enabled;
  else
    Result := False;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.ExecutePart  (procedure)
  Parameters:
    Command: TPartsCommand - Parts library operation requested by the action
  Notes:
    Recheck availability and dispatch the requested operation to the appropriate parts editor command.
  =========================================================================== }
procedure TfrPartsEditor.ExecutePart(Command: TPartsCommand);
begin
  if not CanExecutePart(Command) then Exit;
  case Command of
    pcAdd: CmdAdd;
    pcAddStarter: CmdAddStarter;
    pcProperties: CmdProperties;
    pcDuplicate: CmdDuplicate;
    pcDelete: CmdDelete;
    pcAddClass: CmdAddClass;
    pcClassProperties: CmdClassProperties;
    pcDeleteClass: CmdDeleteClass;
    pcAddField: CmdAddField;
    pcFieldProperties: CmdFieldProperties;
    pcDeleteField: CmdDeleteField;
    pcAddObject: CmdAddObject;
    pcObjectProperties: CmdObjectProperties;
    pcDeleteObject: CmdDeleteObject;
    pcAddRating: CmdAddRating;
    pcRatingProperties: CmdRatingProperties;
    pcDeleteRating: CmdDeleteRating;
    pcSymNew: CmdSymNew;
    pcSymEdit: CmdSymEdit;
    pcSymImport: CmdSymImport;
    pcSymProps: CmdSymProps;
    pcSymDefault: CmdSymDefault;
    pcSymDelete: CmdSymDelete;
    pcEditValue: CmdEditValue;
    pcClearValue: CmdClearValue;
    pcAddProduct: CmdAddProduct;
    pcDuplicateProduct: CmdDuplicateProduct;
    pcProductProperties: CmdProductProperties;
    pcDeleteProduct: CmdDeleteProduct;
    pcSuggestProduct: CmdSuggestProduct;
    pcPreferProduct: CmdPreferProduct;
    pcAddProdRating: CmdAddProdRating;
    pcProdRatingProperties: CmdProdRatingProperties;
    pcDeleteProdRating: CmdDeleteProdRating;
    pcImportProducts: CmdImportProducts;
    pcExportProducts: CmdExportProducts;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdAdd  (procedure)
  Notes:
    Parts > Add Part...: the wizard (Fpartwizard): a kind of part from the presets, the entries that kind needs, OK makes the part with its coil, poles and contacts. A refusal is
    explained and the wizard opens again with the entries.
  =========================================================================== }
procedure TfrPartsEditor.CmdAdd;
var
  Dlg: TfrmPartWizard;
begin
  if FLib = nil then
    Exit;
  Dlg := TfrmPartWizard.Create(Self);
  try
    Dlg.Setup(FLib);
    while Dlg.ShowModal = mrOK do
    begin
      if AddPresetPart(Dlg.Preset, Dlg.Params, Dlg.PartName, Dlg.RefPrefix, Dlg.Description, Dlg.ClassID) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddStarter  (procedure)
  Notes:
    Parts > Add Starter Parts...: asks, then UStarterParts.AddStarterParts makes the parts (and the classes they need) that the library does not have; the list is read again and
    the person is told how many were added.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddStarter;
var
  R: TStarterResult;
  Msg: String;
  Prog: TfrmProgress;
begin
  if FLib = nil then
    Exit;
  if MessageDlg(rsAddStarterParts, rsAddStarterPartsAsk, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  Prog := TfrmProgress.Create(Self);
  try
    Prog.Caption := rsAddStarterParts;
    Prog.Show;
    Prog.SetProgress(0);
    try
      R := AddStarterParts(FLib, @Prog.SetProgress);
    finally
      Prog.Free;
    end;
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      ShowError(FLastError);
      Refresh(0);
      Changed;
      Exit;
    end;
  end;
  Refresh(0);
  Changed;
  Msg := Format(rsStarterPartsAdded, [R.Added, R.Existing]);
  if R.Classes > 0 then
    Msg := Msg + Format(rsStarterClassesAdded, [R.Classes]);
  MessageDlg(rsAddStarterParts, Msg, mtInformation, [mbOK], 0);
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddClassic  (procedure)
  Notes:
    The Part dialog for a new part (name, class, letters, status, description), without objects; OK adds it, a refusal is explained and the dialog opens again with the entries.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddClassic;
var
  Dlg: TfrmPartEdit;
begin
  if FLib = nil then
    Exit;
  Dlg := TfrmPartEdit.Create(Self);
  try
    Dlg.Setup(FLib, -1);
    while Dlg.ShowModal = mrOK do
    begin
      if AddPart(Dlg.PartName, Dlg.ClassID, Dlg.RefPrefix, Dlg.Description) then
      begin
        { (the status of a new part is 'active'; another status is set right away) }
        if (Dlg.Status <> 'active') and (SelectedPartID <> 0) then
          ChangePart(SelectedPartID, Dlg.PartName, Dlg.RefPrefix, Dlg.Description, Dlg.Status);
        Break;
      end;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdProperties  (procedure)
  Notes:
    Parts > Part Properties...: the Part dialog for the chosen part (class fixed); OK writes the changes.
  =========================================================================== }
procedure TfrPartsEditor.CmdProperties;
var
  Dlg: TfrmPartEdit;
  Id: Int64;
begin
  Id := SelectedPartID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  Dlg := TfrmPartEdit.Create(Self);
  try
    Dlg.Setup(FLib, FLib.PartIndexOfID(Id));
    while Dlg.ShowModal = mrOK do
    begin
      if ChangePart(Id, Dlg.PartName, Dlg.RefPrefix, Dlg.Description, Dlg.Status) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdDuplicate  (procedure)
  Notes:
    Parts > Duplicate Part: asks for the copy's name (the old name and " copy" to start with) and copies the chosen part.
  =========================================================================== }
procedure TfrPartsEditor.CmdDuplicate;
var
  Id: Int64;
  NewName: String;
begin
  Id := SelectedPartID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  NewName := Format(rsCopy, [FLib.Parts[FLib.PartIndexOfID(Id)].Name]);
  while InputQuery(rsDuplicatePart, rsNameOfTheCopy, NewName) do
  begin
    if CopyPart(Id, NewName) then
      Break;
    ShowError(FLastError);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdDelete  (procedure)
  Notes:
    Parts > Delete Part: asks to confirm (saying how many products are listed as suitable for it, which lose that suggestion; the products stay) and deletes the
    chosen part. Designs that have placed the part keep their own copy.
  =========================================================================== }
procedure TfrPartsEditor.CmdDelete;
var
  Id: Int64;
  Msg: String;
  N: Integer;
begin
  Id := SelectedPartID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  N := FLib.SuggestionCount(Id);
  Msg := Format(rsDeleteThePartWithIts, [FLib.Parts[FLib.PartIndexOfID(Id)].Name]);
  if N > 0 then
    Msg := Format(rsProductSAreListedAs, [Msg, N]);
  Msg := Format(rsDesignsThatHavePlacedThe, [Msg]);
  if MessageDlg(rsDeletePart, Msg, mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemovePart(Id) then
      ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.ClassPath  (function)
  Parameters:
    ClassID: Int64 - a class
  Returns:
    String - its name with those of its parents, root first, joined with " > "
  =========================================================================== }
function TfrPartsEditor.ClassPath(ClassID: Int64): String;
var
  i, G: Integer;
begin
  Result := '';
  G := 0;
  while (ClassID <> 0) and (G < 100) do
  begin
    i := FLib.ClassIndexOfID(ClassID);
    if i < 0 then
      Break;
    if Result = '' then
      Result := FLib.Classes[i].Name
    else
      Result := FLib.Classes[i].Name + ' > ' + Result;
    ClassID := FLib.Classes[i].ParentID;
    Inc(G);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.RefreshClasses  (procedure)
  Parameters:
    SelectClassID: Int64 - the class to choose afterwards (0 = the first root)
  Notes:
    Builds the tree of the part classes (children sorted by name, everything expanded; an abstract class is shown in brackets) and the field list of the
    chosen class.
  =========================================================================== }
procedure TfrPartsEditor.RefreshClasses(SelectClassID: Int64);
  procedure AddChildren(Parent: TTreeNode; ParentID: Int64);
  var
    i: Integer;
    L: TStringList;
    N: TTreeNode;
    Cap: String;
  begin
    L := TStringList.Create;
    try
      for i := 0 to FLib.ClassCount - 1 do
        if FLib.Classes[i].ParentID = ParentID then
          L.AddObject(FLib.Classes[i].Name, TObject(PtrInt(FLib.Classes[i].ID)));
      L.Sort;
      for i := 0 to L.Count - 1 do
      begin
        Cap := L[i];
        if FLib.Classes[FLib.ClassIndexOfID(PtrInt(L.Objects[i]))].Abstract then
          Cap := '(' + Cap + ')';
        N := tvClasses.Items.AddChildObject(Parent, Cap, L.Objects[i]);
        AddChildren(N, PtrInt(L.Objects[i]));
      end;
    finally
      L.Free;
    end;
  end;
var
  i: Integer;
begin
  tvClasses.Items.BeginUpdate;
  try
    tvClasses.Items.Clear;
    if FLib <> nil then
    begin
      AddChildren(nil, 0);
      tvClasses.FullExpand;
      for i := 0 to tvClasses.Items.Count - 1 do
        if PtrInt(tvClasses.Items[i].Data) = SelectClassID then
          tvClasses.Selected := tvClasses.Items[i];
      if (tvClasses.Selected = nil) and (tvClasses.Items.Count > 0) then
        tvClasses.Selected := tvClasses.Items[0];
    end;
  finally
    tvClasses.Items.EndUpdate;
  end;
  FillFields;
end;

{ ===========================================================================
  TfrPartsEditor.FillFields  (procedure)
  Notes:
    Shows the fields of the chosen class (inherited ones first, in grey; "Declared by" names the class that owns each) and, above, what the class is: its
    path, whether abstract and how many parts and products it has.
  =========================================================================== }
procedure TfrPartsEditor.FillFields;
var
  i, Idx: Integer;
  It: TListItem;
  Id: Int64;
  Info: String;
begin
  lvFields.Items.BeginUpdate;
  try
    lvFields.Items.Clear;
    SetLength(FFields, 0);
    Id := SelectedClassID;
    if (FLib <> nil) and (Id <> 0) then
    begin
      FFields := FLib.ClassFieldList(Id);
      for i := 0 to High(FFields) do
      begin
        It := lvFields.Items.Add;
        It.Caption := FFields[i].Name;
        It.SubItems.Add(FFields[i].FieldType);
        It.SubItems.Add(FFields[i].Unit_);
        if FFields[i].Required then
          It.SubItems.Add(rsYes2)
        else
          It.SubItems.Add('');
        It.SubItems.Add(FFields[i].DeclaredBy);
        if FFields[i].EnumValues <> '' then
          It.SubItems.Add('{' + FFields[i].EnumValues + '} ' + FFields[i].Description)
        else
          It.SubItems.Add(FFields[i].Description);
        It.Data := Pointer(PtrInt(i));
      end;
      Idx := FLib.ClassIndexOfID(Id);
      Info := ClassPath(Id);
      if FLib.Classes[Idx].Abstract then
        Info := Format(rsAbstract, [Info]);
      Info := Format(rsPartSProductS, [Info, FLib.ClassPartCount(Id), FLib.ClassProductCount(Id)]);
      lblClassInfo.Caption := Info;
    end
    else
      lblClassInfo.Caption := ' ';
  finally
    lvFields.Items.EndUpdate;
  end;
  UpdateClassButtons;
end;

{ ===========================================================================
  TfrPartsEditor.UpdateClassButtons  (procedure)
  Notes:
    Class Properties and Delete Class need a chosen class; Add Field too; Field Properties and Delete Field only while a field the class declares itself is
    chosen (the inherited ones are changed on the class that owns them).
  =========================================================================== }
procedure TfrPartsEditor.UpdateClassButtons;
var
  HaveC, HaveF: Boolean;
begin
  HaveC := SelectedClassID <> 0;
  HaveF := SelectedFieldIsOwn;
  btnClassProps.Enabled := HaveC;
  btnClassDelete.Enabled := HaveC;
  btnFieldAdd.Enabled := HaveC;
  btnFieldEdit.Enabled := HaveF;
  btnFieldDelete.Enabled := HaveF;
  miClassProps.Enabled := HaveC;
  miClassDelete.Enabled := HaveC;
  miFieldAdd.Enabled := HaveC;
  miFieldEdit.Enabled := HaveF;
  miFieldDelete.Enabled := HaveF;
end;

function TfrPartsEditor.SelectedClassID: Int64;
begin
  Result := 0;
  if tvClasses.Selected <> nil then
    Result := PtrInt(tvClasses.Selected.Data);
end;

function TfrPartsEditor.SelectedFieldID: Int64;
begin
  Result := 0;
  if (lvFields.Selected <> nil) and (PtrInt(lvFields.Selected.Data) <= High(FFields)) then
    Result := FFields[PtrInt(lvFields.Selected.Data)].ID;
end;

function TfrPartsEditor.SelectedFieldIsOwn: Boolean;
begin
  Result := (lvFields.Selected <> nil) and (PtrInt(lvFields.Selected.Data) <= High(FFields)) and (not FFields[PtrInt(lvFields.Selected.Data)].FromParent);
end;

function TfrPartsEditor.PageName: String;
begin
  if pcEditor.ActivePage = tsClasses then
    Result := 'classes'
  else if (pcEditor.ActivePage = tsProducts) and (pcProduct.ActivePage = tsFootprint) then
    Result := 'footprint'
  else if (pcEditor.ActivePage = tsProducts) and (pcProduct.ActivePage = tsModel) then
    Result := 'model'
  else if pcEditor.ActivePage = tsProducts then
    Result := 'products'
  else if pcPart.ActivePage = tsObjects then
    Result := 'objects'
  else if pcPart.ActivePage = tsSymbols then
    Result := 'symbols'
  else if pcPart.ActivePage = tsValues then
    Result := 'values'
  else
    Result := 'requirements';
end;

{ the Advanced box: the Classes and Products pages are shown when it is ticked and hidden (back to the Parts page when one of them is open) when it is not }
procedure TfrPartsEditor.AdvancedChange(Sender: TObject);
begin
  if (not cbAdvanced.Checked) and (pcEditor.ActivePage = tsClasses) then
  begin
    pcEditor.ActivePage := tsParts;
    PageChange(nil);
  end;
  { (J58: the Products page, with the footprints and 3D models, is always shown) }
  tsClasses.TabVisible := cbAdvanced.Checked;
end;

procedure TfrPartsEditor.ShowPage(const AName: String);
begin
  if (AName = 'classes') and (not cbAdvanced.Checked) then
    cbAdvanced.Checked := True;
  if AName = 'classes' then
    pcEditor.ActivePage := tsClasses
  else if (AName = 'products') or (AName = 'ratings') or (AName = 'footprint') or (AName = 'model') then
  begin
    { (J58: the footprints and 3D models are tabs of the Products page) }
    pcEditor.ActivePage := tsProducts;
    if AName = 'footprint' then
      pcProduct.ActivePage := tsFootprint
    else if AName = 'model' then
      pcProduct.ActivePage := tsModel
    else if AName = 'ratings' then
      pcProduct.ActivePage := tsProdRatings
    else
      pcProduct.ActivePage := tsProdProps;
  end
  else
  begin
    pcEditor.ActivePage := tsParts;
    if AName = 'objects' then
      pcPart.ActivePage := tsObjects
    else if AName = 'symbols' then
      pcPart.ActivePage := tsSymbols
    else if AName = 'values' then
      pcPart.ActivePage := tsValues
    else if AName = 'requirements' then
      pcPart.ActivePage := tsRatings;
  end;
  PageChange(nil);
end;

procedure TfrPartsEditor.PageChange(Sender: TObject);
begin
  { (the products of a class may have been changed on the Products page) }
  { (the product chosen is shared by the two pages) }
  if FootprintPageShown then
    FillFootprints(0)
  else if ModelPageShown then
    FillModels(0);
  Changed;      // (the Parts menu items depend on the page)
end;

procedure TfrPartsEditor.ResizeInfoPanel(Sender: TObject);

procedure SetVisible(FVisible: boolean);
begin
  lblLibName.Visible := FVisible;
  edLibName.Visible := FVisible;
  lblLibAuthor.Visible := FVisible;
  edLibAuthor.Visible := FVisible;
  btnLibApply.Visible := FVisible;
end;

begin
  if sbShowHideInfoPanel.Down then
    begin
      sbShowHideInfoPanel.ImageIndex := IMG_DOWNSHOWARROW;
      SetVisible(false);
      lblLibFile.Tag := lblLibFile.Top;
      lblLibFile.Top := lblLibName.Top;
      pnlInfo.Height := Scale96toForm(36);
    end
  else
    begin
      sbShowHideInfoPanel.ImageIndex := IMG_UPHIDEARROW;
      SetVisible(true);
      lblLibFile.Top := lblLibFile.Tag;
      pnlInfo.Height := Scale96toForm(96);
    end;
end;

{ ===========================================================================
  TfrPartsEditor.AddClass / ChangeClass / RemoveClass / AddField / ChangeField / RemoveField  (functions)
  Returns:
    Boolean - True when the library accepted the change
  Notes:
    The class and field edits without any question. The tree and fields are shown again and OnChanged fires; on a refusal LastError holds the reason and the
    file is unchanged.
  =========================================================================== }
function TfrPartsEditor.AddClass(const AName: String; AParentID: Int64; AAbstract: Boolean; const ADesc: String): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.AddClass(AName, AParentID, AAbstract, ADesc);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  RefreshClasses(Id);
  Changed;
  Result := True;
end;

function TfrPartsEditor.ChangeClass(ClassID: Int64; const AName: String; AParentID: Int64; AAbstract: Boolean; const ADesc: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.UpdateClass(ClassID, AName, AParentID, AAbstract, ADesc);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  RefreshClasses(ClassID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.RemoveClass(ClassID: Int64): Boolean;
var
  Par: Int64;
  i: Integer;
begin
  Result := False;
  FLastError := '';
  Par := 0;
  i := FLib.ClassIndexOfID(ClassID);
  if i >= 0 then
    Par := FLib.Classes[i].ParentID;
  try
    FLib.DeleteClass(ClassID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  RefreshClasses(Par);
  Changed;
  Result := True;
end;

function TfrPartsEditor.AddField(ClassID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADesc: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.AddField(ClassID, AName, AType, AUnit, AEnum, ARequired, ADesc);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  RefreshClasses(ClassID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.ChangeField(FieldID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADesc: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.UpdateField(FieldID, AName, AType, AUnit, AEnum, ARequired, ADesc);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  RefreshClasses(SelectedClassID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.RemoveField(FieldID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.DeleteField(FieldID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  RefreshClasses(SelectedClassID);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddClass  (procedure)
  Notes:
    Parts > Add Class...: the Class dialog for a new class, starting under the chosen one; a refusal is explained and the dialog opens again.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddClass;
var
  Dlg: TfrmClassEdit;
begin
  if FLib = nil then
    Exit;
  Dlg := TfrmClassEdit.Create(Self);
  try
    Dlg.Setup(FLib, 0, SelectedClassID);
    while Dlg.ShowModal = mrOK do
    begin
      if AddClass(Dlg.edName.Text, Dlg.ParentID, Dlg.chAbstract.Checked, Dlg.edDescription.Text) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdClassProperties  (procedure)
  Notes:
    Parts > Class Properties...: the Class dialog for the chosen class (name, parent, abstract, description).
  =========================================================================== }
procedure TfrPartsEditor.CmdClassProperties;
var
  Dlg: TfrmClassEdit;
  Id: Int64;
begin
  Id := SelectedClassID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  Dlg := TfrmClassEdit.Create(Self);
  try
    Dlg.Setup(FLib, Id, 0);
    while Dlg.ShowModal = mrOK do
    begin
      if ChangeClass(Id, Dlg.edName.Text, Dlg.ParentID, Dlg.chAbstract.Checked, Dlg.edDescription.Text) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdDeleteClass  (procedure)
  Notes:
    Parts > Delete Class: asks to confirm (naming the fields that go with it) and deletes the chosen class; the library refuses while it has subclasses,
    parts or products.
  =========================================================================== }
procedure TfrPartsEditor.CmdDeleteClass;
var
  Id: Int64;
  Msg: String;
  N, i: Integer;
  F: TFieldInfoArray;
begin
  Id := SelectedClassID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  F := FLib.ClassFieldList(Id);
  N := 0;
  for i := 0 to High(F) do
    if not F[i].FromParent then
      Inc(N);
  Msg := Format(rsDeleteTheClass, [FLib.Classes[FLib.ClassIndexOfID(Id)].Name]);
  if N > 0 then
    Msg := Format(rsAndItsFieldS, [Msg, N]);
  Msg := Format(rsThisCannotBeUndone, [Msg]);
  if MessageDlg(rsDeleteClass, Msg, mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemoveClass(Id) then
      ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddField  (procedure)
  Notes:
    Parts > Add Field...: the Field dialog for a new field of the chosen class.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddField;
var
  Dlg: TfrmFieldEdit;
  Blank: TFieldInfo;
  Id: Int64;
begin
  Id := SelectedClassID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  Dlg := TfrmFieldEdit.Create(Self);
  try
    Blank := Default(TFieldInfo);
    Dlg.Setup(Blank, True);
    while Dlg.ShowModal = mrOK do
    begin
      if AddField(Id, Dlg.FieldName, Dlg.FieldType, Dlg.FieldUnit, Dlg.FieldEnum, Dlg.FieldRequired, Dlg.FieldDescription) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdFieldProperties  (procedure)
  Notes:
    Parts > Field Properties...: the Field dialog for the chosen field (only a field the chosen class declares itself).
  =========================================================================== }
procedure TfrPartsEditor.CmdFieldProperties;
var
  Dlg: TfrmFieldEdit;
  F: TFieldInfo;
begin
  if (FLib = nil) or (not SelectedFieldIsOwn) then
    Exit;
  F := FFields[PtrInt(lvFields.Selected.Data)];
  Dlg := TfrmFieldEdit.Create(Self);
  try
    Dlg.Setup(F, False);
    while Dlg.ShowModal = mrOK do
    begin
      if ChangeField(F.ID, Dlg.FieldName, Dlg.FieldType, Dlg.FieldUnit, Dlg.FieldEnum, Dlg.FieldRequired, Dlg.FieldDescription) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdDeleteField  (procedure)
  Notes:
    Parts > Delete Field: asks to confirm and deletes the chosen own field; the library refuses while a part has a value for it.
  =========================================================================== }
procedure TfrPartsEditor.CmdDeleteField;
var
  F: TFieldInfo;
begin
  if (FLib = nil) or (not SelectedFieldIsOwn) then
    Exit;
  F := FFields[PtrInt(lvFields.Selected.Data)];
  if MessageDlg(rsDeleteField, Format(rsDeleteTheFieldFromThe, [F.Name, F.DeclaredBy]),
    mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemoveField(F.ID) then
      ShowError(FLastError);
end;

procedure TfrPartsEditor.ClassAddClick(Sender: TObject);
begin
  CmdAddClass;
end;

procedure TfrPartsEditor.ClassEnclClick(Sender: TObject);
begin
  CmdEnclosureClasses;
end;

{ ===========================================================================
  TfrPartsEditor.CmdEnclosureClasses  (function)
  Returns:
    Boolean - True when classes or fields were added
  Notes:
    A refusal (a read-only file ...) is shown; when all was there already a note says so.
  =========================================================================== }
function TfrPartsEditor.CmdEnclosureClasses: Boolean;
var
  Id: Int64;
  i: Integer;
begin
  Result := False;
  FLastError := '';
  if FLib <> nil then
  begin
    try
      Result := FLib.AddEnclosureClasses;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
    if FLastError <> '' then
      ShowError(FLastError)
    else
    begin
      Id := 0;
      for i := 0 to FLib.ClassCount - 1 do
        if SameText(FLib.Classes[i].Name, 'Enclosure') then
          Id := FLib.Classes[i].ID;
      Refresh(SelectedPartID);
      RefreshClasses(Id);
      if Result then
        Changed
      else if not FQuiet then
        MessageDlg(rsPartsLibrary, rsEnclClassesThere, mtInformation, [mbOK], 0);
    end;
  end;
end;

procedure TfrPartsEditor.ClassPropsClick(Sender: TObject);
begin
  CmdClassProperties;
end;

procedure TfrPartsEditor.ClassDeleteClick(Sender: TObject);
begin
  CmdDeleteClass;
end;

procedure TfrPartsEditor.FieldAddClick(Sender: TObject);
begin
  CmdAddField;
end;

procedure TfrPartsEditor.FieldEditClick(Sender: TObject);
begin
  CmdFieldProperties;
end;

procedure TfrPartsEditor.FieldDeleteClick(Sender: TObject);
begin
  CmdDeleteField;
end;

procedure TfrPartsEditor.ClassTreeChange(Sender: TObject; Node: TTreeNode);
begin
  if FLib <> nil then
    FillFields;
end;

procedure TfrPartsEditor.ClassTreeDblClick(Sender: TObject);
begin
  CmdClassProperties;
end;

procedure TfrPartsEditor.FieldDblClick(Sender: TObject);
begin
  CmdFieldProperties;
end;

{ the fields inherited from a parent class are drawn grey (they are changed on the class that declares them) }
procedure TfrPartsEditor.FieldCustomDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if (Item <> nil) and (PtrInt(Item.Data) <= High(FFields)) and FFields[PtrInt(Item.Data)].FromParent then
    Sender.Canvas.Font.Color := clGrayText
  else
    Sender.Canvas.Font.Color := clWindowText;
  DefaultDraw := True;
end;

procedure TfrPartsEditor.FieldSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateClassButtons;
end;

{ ===========================================================================
  TfrPartsEditor.FillRatParts  (procedure)
  Parameters:
    WantID: Int64 - the part to show (0 = keep the one shown, else the part chosen on the Parts page, else the first)
  Notes:
    Fills the part box of the Requirements page with every part ("name (class)") and shows its requirements.
  =========================================================================== }
procedure TfrPartsEditor.FillRatParts(WantID: Int64);
begin
  if (WantID <> 0) and (WantID <> SelectedPartID) then
    SelectPartByID(WantID);
  FillRatings(0);
end;

function TfrPartsEditor.CurrentRatPartID: Int64;
begin
  Result := SelectedPartID;      { the part chosen in the list on the left }
end;

{ ===========================================================================
  TfrPartsEditor.FillRatings  (procedure)
  Parameters:
    SelectID: Int64 - the requirement to choose afterwards (0 = none)
  Notes:
    Shows the requirements of the part chosen in the box: what they apply to, quantity, minimum, typical, maximum, unit and condition.
  =========================================================================== }
procedure TfrPartsEditor.FillRatings(SelectID: Int64);
var
  i: Integer;
  It: TListItem;
begin
  lvRatings.Items.BeginUpdate;
  try
    lvRatings.Items.Clear;
    SetLength(FRatings, 0);
    if (FLib <> nil) and (CurrentRatPartID <> 0) then
    begin
      FRatings := FLib.Ratings(CurrentRatPartID);
      for i := 0 to High(FRatings) do
      begin
        It := lvRatings.Items.Add;
        if FRatings[i].ObjectName = '' then
          It.Caption := rsTheWholePart
        else
          It.Caption := FRatings[i].ObjectName;
        It.SubItems.Add(FRatings[i].Quantity);
        if FRatings[i].HasMin then
          It.SubItems.Add(FormatRatingNumber(FRatings[i].Min))
        else
          It.SubItems.Add('');
        if FRatings[i].HasTyp then
          It.SubItems.Add(FormatRatingNumber(FRatings[i].Typ))
        else
          It.SubItems.Add('');
        if FRatings[i].HasMax then
          It.SubItems.Add(FormatRatingNumber(FRatings[i].Max))
        else
          It.SubItems.Add('');
        It.SubItems.Add(FRatings[i].Unit_);
        It.SubItems.Add(FRatings[i].Condition);
        It.Data := Pointer(PtrInt(i));
        if FRatings[i].ID = SelectID then
          It.Selected := True;
      end;
    end;
  finally
    lvRatings.Items.EndUpdate;
  end;
  UpdateRatButtons;
end;

procedure TfrPartsEditor.UpdateRatButtons;
var
  Part, Row: Boolean;
begin
  Part := CurrentRatPartID <> 0;
  Row := SelectedRatingID <> 0;
  btnRatAdd.Enabled := Part;
  btnRatEdit.Enabled := Row;
  btnRatDelete.Enabled := Row;
  miRatAdd.Enabled := Part;
  miRatEdit.Enabled := Row;
  miRatDelete.Enabled := Row;
end;

function TfrPartsEditor.SelectedRatingID: Int64;
begin
  Result := 0;
  if (lvRatings.Selected <> nil) and (PtrInt(lvRatings.Selected.Data) <= High(FRatings)) then
    Result := FRatings[PtrInt(lvRatings.Selected.Data)].ID;
end;

function TfrPartsEditor.RatingIDOfRow(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row < lvRatings.Items.Count) and (PtrInt(lvRatings.Items[Row].Data) <= High(FRatings)) then
    Result := FRatings[PtrInt(lvRatings.Items[Row].Data)].ID;
end;

function TfrPartsEditor.RatingIndexOfID(RatingID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FRatings) do
    if FRatings[i].ID = RatingID then
      Result := i;
end;

{ ===========================================================================
  TfrPartsEditor.AddRequirement / ChangeRequirement / RemoveRequirement  (functions)
  Returns:
    Boolean - True when the library accepted the change
  Notes:
    The requirement edits without any question (see TPartsLibrary.AddRating for the rules and the parameters). The list is shown again and OnChanged fires; on a
    refusal LastError holds the reason and the file is unchanged. The part list is read again too: the part's revision and modified stamp changed.
  =========================================================================== }
function TfrPartsEditor.AddRequirement(PartID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.AddRating(PartID, ObjectID, AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillRatParts(PartID);
  FillRatings(Id);
  Changed;
  Result := True;
end;

function TfrPartsEditor.ChangeRequirement(RatingID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
var
  PartID: Int64;
begin
  Result := False;
  FLastError := '';
  PartID := CurrentRatPartID;
  try
    FLib.UpdateRating(RatingID, ObjectID, AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillRatParts(PartID);
  FillRatings(RatingID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.RemoveRequirement(RatingID: Int64): Boolean;
var
  PartID: Int64;
begin
  Result := False;
  FLastError := '';
  PartID := CurrentRatPartID;
  try
    FLib.DeleteRating(RatingID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillRatParts(PartID);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddRating  (procedure)
  Notes:
    Parts > Add Requirement...: the Requirement dialog for a new requirement of the part shown; a refusal is explained and the dialog opens again with the entries.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddRating;
var
  Dlg: TfrmRatingEdit;
  Blank: TPartRating;
  HMin, HTyp, HMax: Boolean;
  VMin, VTyp, VMax: Double;
  PartID: Int64;
begin
  PartID := CurrentRatPartID;
  if (FLib = nil) or (PartID = 0) then
    Exit;
  Dlg := TfrmRatingEdit.Create(Self);
  try
    Blank := Default(TPartRating);
    Dlg.Setup(FLib, PartID, Blank, 0);
    while Dlg.ShowModal = mrOK do
    begin
      Dlg.Values(HMin, HTyp, HMax, VMin, VTyp, VMax);
      if AddRequirement(PartID, Dlg.ObjectID, Dlg.Quantity, '', Dlg.edCondition.Text, HMin, HTyp, HMax, VMin, VTyp, VMax) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdRatingProperties  (procedure)
  Notes:
    Parts > Requirement Properties...: the Requirement dialog for the chosen requirement.
  =========================================================================== }
procedure TfrPartsEditor.CmdRatingProperties;
var
  Dlg: TfrmRatingEdit;
  R: TPartRating;
  HMin, HTyp, HMax: Boolean;
  VMin, VTyp, VMax: Double;
  Idx: Integer;
begin
  Idx := RatingIndexOfID(SelectedRatingID);
  if (FLib = nil) or (Idx < 0) then
    Exit;
  R := FRatings[Idx];
  Dlg := TfrmRatingEdit.Create(Self);
  try
    Dlg.Setup(FLib, CurrentRatPartID, R, 0);
    while Dlg.ShowModal = mrOK do
    begin
      Dlg.Values(HMin, HTyp, HMax, VMin, VTyp, VMax);
      if ChangeRequirement(R.ID, Dlg.ObjectID, Dlg.Quantity, '', Dlg.edCondition.Text, HMin, HTyp, HMax, VMin, VTyp, VMax) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdDeleteRating  (procedure)
  Notes:
    Parts > Delete Requirement: asks to confirm and deletes the chosen requirement.
  =========================================================================== }
procedure TfrPartsEditor.CmdDeleteRating;
var
  Idx: Integer;
begin
  Idx := RatingIndexOfID(SelectedRatingID);
  if (FLib = nil) or (Idx < 0) then
    Exit;
  if MessageDlg(rsDeleteRequirement, Format(rsDeleteTheRequirementForThis, [FRatings[Idx].Quantity, FRatings[Idx].Condition]), mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemoveRequirement(FRatings[Idx].ID) then
      ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.FillObjParts  (procedure)
  Parameters:
    WantID: Int64 - the part to show; 0 keeps the one shown now
  Notes:
    Lists the parts in the Objects page's part box (name and class) and shows the objects of the wanted one (else the first).
  =========================================================================== }
procedure TfrPartsEditor.FillObjParts(WantID: Int64);
begin
  if (WantID <> 0) and (WantID <> SelectedPartID) then
    SelectPartByID(WantID);
  FillObjects(0);
end;

function TfrPartsEditor.CurrentObjPartID: Int64;
begin
  Result := SelectedPartID;      { the part chosen in the list on the left }
end;

{ ===========================================================================
  TfrPartsEditor.FillObjects  (procedure)
  Parameters:
    SelectID: Int64 - the object to choose afterwards (0 = none)
  Notes:
    Shows the part's child objects as a tree (an object inside another hangs below it), each as "name [designator] - kind", in the part's order; all open.
  =========================================================================== }
procedure TfrPartsEditor.FillObjects(SelectID: Int64);
var
  i: Integer;
  Nodes: array of TTreeNode;
  Chosen: TTreeNode;
  procedure AddBelow(ParentObj: Int64; ParentNode: TTreeNode);
  var
    k: Integer;
    Txt: String;
  begin
    for k := 0 to High(FObjects) do
      if (Nodes[k] = nil) and (FObjects[k].ParentID = ParentObj) then
      begin
        Txt := FObjects[k].Name;
        if FObjects[k].Designator <> '' then
          Txt := Txt + ' [' + FObjects[k].Designator + ']';
        Txt := Txt + ' - ' + FObjects[k].Kind;
        Nodes[k] := tvObjects.Items.AddChild(ParentNode, Txt);
        Nodes[k].Data := Pointer(PtrInt(k));
        if FObjects[k].ID = SelectID then
          Chosen := Nodes[k];
        AddBelow(FObjects[k].ID, Nodes[k]);
      end;
  end;
begin
  Chosen := nil;
  tvObjects.Items.BeginUpdate;
  try
    tvObjects.Items.Clear;
    SetLength(FObjects, 0);
    if (FLib <> nil) and (CurrentObjPartID <> 0) then
    begin
      FObjects := FLib.PartObjects(CurrentObjPartID);
      SetLength(Nodes, Length(FObjects));
      // (the tree is built from the top: each object's children in the part's order, wherever they stand in the list)
      for i := 0 to High(FObjects) do
        Nodes[i] := nil;
      AddBelow(0, nil);
      for i := 0 to High(FObjects) do
        if (Nodes[i] = nil) and (ObjectIndexOfID(FObjects[i].ParentID) < 0) then
          AddBelow(FObjects[i].ParentID, nil);      // (an object whose parent is missing hangs at the top)
      tvObjects.FullExpand;
    end;
  finally
    tvObjects.Items.EndUpdate;
  end;
  if Chosen <> nil then
    tvObjects.Selected := Chosen;
  UpdateObjButtons;
end;

function TfrPartsEditor.ObjectIndexOfID(ObjectID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FObjects) do
    if FObjects[i].ID = ObjectID then
      Exit(i);
end;

function TfrPartsEditor.ObjectIDOfNode(Node: TTreeNode): Int64;
begin
  Result := 0;
  if (Node <> nil) and (PtrInt(Node.Data) <= High(FObjects)) then
    Result := FObjects[PtrInt(Node.Data)].ID;
end;

function TfrPartsEditor.SelectedObjectID: Int64;
begin
  Result := 0;
  if (tvObjects.Selected <> nil) and (PtrInt(tvObjects.Selected.Data) <= High(FObjects)) then
    Result := FObjects[PtrInt(tvObjects.Selected.Data)].ID;
end;

procedure TfrPartsEditor.UpdateObjButtons;
var
  CanAdd, Row: Boolean;
begin
  CanAdd := (FLib <> nil) and (CurrentObjPartID <> 0) and (Length(FLib.ObjectKinds(CurrentObjPartID)) > 0);
  Row := SelectedObjectID <> 0;
  btnObjAdd.Enabled := CanAdd;
  btnObjEdit.Enabled := Row;
  btnObjDelete.Enabled := Row;
  miObjAdd.Enabled := CanAdd;
  btnObjSwitch.Enabled := (FLib <> nil) and (CurrentObjPartID <> 0);
  miObjSwitch.Enabled := btnObjSwitch.Enabled;
  miObjEdit.Enabled := Row;
  miObjDelete.Enabled := Row;
end;

{ ===========================================================================
  TfrPartsEditor.AddChildObject / ChangeChildObject / RemoveChildObject  (functions)
  Returns:
    Boolean - True when the library accepted the change
  Notes:
    The child object edits without any question (see TPartsLibrary.AddObject for the rules and the parameters). The tree is shown again and OnChanged fires; on a
    refusal LastError holds the reason and the file is unchanged. The part list is read again too: the part's revision and modified stamp changed.
  =========================================================================== }
function TfrPartsEditor.AddChildObject(PartID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.AddObject(PartID, ParentID, KindID, AName, ADesignator, ADescription, ASort);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillObjParts(PartID);
  FillObjects(Id);
  Changed;
  Result := True;
end;

function TfrPartsEditor.ChangeChildObject(ObjectID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer): Boolean;
var
  PartID: Int64;
begin
  Result := False;
  FLastError := '';
  PartID := CurrentObjPartID;
  try
    FLib.UpdateObject(ObjectID, ParentID, KindID, AName, ADesignator, ADescription, ASort);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillObjParts(PartID);
  FillObjects(ObjectID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.RemoveChildObject(ObjectID: Int64): Boolean;
var
  PartID: Int64;
begin
  Result := False;
  FLastError := '';
  PartID := CurrentObjPartID;
  try
    FLib.DeleteObject(ObjectID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillObjParts(PartID);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddObject  (procedure)
  Notes:
    Parts > Add Object...: the Object dialog for a new child object of the part shown, starting inside the object chosen in the tree; a refusal is explained and
    the dialog opens again with the entries.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddObject;
var
  Dlg: TfrmObjectEdit;
  PartID: Int64;
begin
  PartID := CurrentObjPartID;
  if (FLib = nil) or (PartID = 0) then
    Exit;
  Dlg := TfrmObjectEdit.Create(Self);
  try
    Dlg.Setup(FLib, PartID, 0, SelectedObjectID);
    while Dlg.ShowModal = mrOK do
    begin
      if AddChildObject(PartID, Dlg.ParentID, Dlg.KindID, Dlg.edName.Text, Dlg.edDesignator.Text, Dlg.edDescription.Text, Dlg.SortValue) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdObjectProperties  (procedure)
  Notes:
    Parts > Object Properties...: the Object dialog for the chosen object.
  =========================================================================== }
procedure TfrPartsEditor.CmdObjectProperties;
var
  Dlg: TfrmObjectEdit;
  Id: Int64;
begin
  Id := SelectedObjectID;
  if (FLib = nil) or (Id = 0) then
    Exit;
  Dlg := TfrmObjectEdit.Create(Self);
  try
    Dlg.Setup(FLib, CurrentObjPartID, Id, 0);
    while Dlg.ShowModal = mrOK do
    begin
      if ChangeChildObject(Id, Dlg.ParentID, Dlg.KindID, Dlg.edName.Text, Dlg.edDesignator.Text, Dlg.edDescription.Text, Dlg.SortValue) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdDeleteObject  (procedure)
  Notes:
    Parts > Delete Object: asks to confirm (saying how many objects inside go with it) and deletes the chosen object.
  =========================================================================== }
procedure TfrPartsEditor.CmdDeleteObject;
var
  Idx, Inner: Integer;
  Msg: String;
begin
  Idx := ObjectIndexOfID(SelectedObjectID);
  if (FLib = nil) or (Idx < 0) then
    Exit;
  Inner := FLib.ObjectSubtreeCount(FObjects[Idx].ID);
  Msg := Format(rsDeleteTheObject, [FObjects[Idx].Name]);
  if Inner > 0 then
    Msg := Format(rsTheObjectSInsideIt, [Msg, Inner]);
  Msg := Format(rsItsRequirementsAndValuesGo, [Msg]);
  if MessageDlg(rsDeleteObject, Msg, mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemoveChildObject(FObjects[Idx].ID) then
      ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.FillProdParts  (procedure)
  Parameters:
    WantID: Int64 - the part to judge the products against; 0 keeps the one shown now
  Notes:
    J58: the part of the Products page (FProdPartID) becomes the wanted one; the class box and the products (with their verdicts for that part) are
    shown again.
  =========================================================================== }
procedure TfrPartsEditor.FillProdParts(WantID: Int64);
begin
  { (J58: the part is the Products page's own (its Part box); the list of products and the chosen product's pages follow) }
  if WantID <> 0 then
    FProdPartID := WantID;
  FillProdClasses;
  FillProducts(0);
end;

function TfrPartsEditor.CurrentProdPartID: Int64;
begin
  Result := 0;
  if (FLib <> nil) and (FProdPartID <> 0) and (FLib.PartIndexOfID(FProdPartID) >= 0) then
    Result := FProdPartID;
end;
{ ===========================================================================
  TfrPartsEditor.FitText  (function)
  Parameters:
    const P: TProductRow - a product
  Returns:
    String - how the product fits the part in the part box: '' with no part, '(other class)', 'no requirements', 'fits', 'fits, oversized' or 'does not fit: 2 undersized, 1 missing'
  Notes:
    The verdict is the library's (ProductFitSummary), read when the list was filled.
  =========================================================================== }
function TfrPartsEditor.FitText(const P: TProductRow): String;
var
  i: Integer;

  procedure Add(N: Integer; const What: String);
  begin
    if N > 0 then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + IntToStr(N) + ' ' + What;
    end;
  end;
begin
  Result := '';
  if CurrentProdPartID = 0 then
    Exit;
  for i := 0 to High(FProdFit) do
    if FProdFit[i].ID = P.ID then
    begin
      if FProdFit[i].Verdict = 'fits' then
        Result := rsFits2
      else if FProdFit[i].Verdict = 'fits_oversized' then
        Result := rsFitsOversized2
      else if FProdFit[i].Verdict = 'no_requirements' then
        Result := rsNoRequirements2
      else
      begin
        Add(FProdFit[i].Undersized, rsUndersized2);
        Add(FProdFit[i].Missing, rsMissing2);
        Add(FProdFit[i].Mismatch, rsMismatch);
        Result := Format(rsDoesNotFit2, [Result]);
      end;
      Exit;
    end;
  Result := rsOtherClass;
end;

{ ===========================================================================
  TfrPartsEditor.FillProducts  (procedure)
  Parameters:
    SelectID: Int64 - the product to choose afterwards; 0 keeps the one chosen now
  Notes:
    Shows every product of the library (manufacturer, model number, series, class, status, revision, fit for the part in the part box, suggestion, description).
  =========================================================================== }
procedure TfrPartsEditor.FillProducts(SelectID: Int64);
var
  i, S: Integer;
  It, Chosen: TListItem;
  Sug: String;
begin
  Chosen := nil;
  if SelectID = 0 then
    SelectID := SelectedProductID;
  FProdListFilling := True;
  lvProducts.Items.BeginUpdate;
  try
    lvProducts.Items.Clear;
    SetLength(FProducts, 0);
    SetLength(FProdFit, 0);
    if FLib <> nil then
    begin
      FProducts := FLib.ProductRows;
      if CurrentProdPartID <> 0 then
        FProdFit := FLib.Products(CurrentProdPartID);
      for i := 0 to High(FProducts) do
      begin
        It := lvProducts.Items.Add;
        It.Caption := FProducts[i].Manufacturer;
        It.SubItems.Add(FProducts[i].MPN);
        It.SubItems.Add(FProducts[i].Series);
        It.SubItems.Add(FProducts[i].ClassName);
        It.SubItems.Add(FProducts[i].Status);
        It.SubItems.Add(FProducts[i].Revision);
        It.SubItems.Add(FitText(FProducts[i]));
        Sug := '';
        if CurrentProdPartID <> 0 then
        begin
          S := FLib.SuggestionState(CurrentProdPartID, FProducts[i].ID);
          if S = 0 then
            Sug := 'suggested'
          else if S = 1 then
            Sug := 'preferred';
        end;
        It.SubItems.Add(Sug);
        It.SubItems.Add(FProducts[i].Description);
        It.Data := Pointer(PtrInt(i));
        if FProducts[i].ID = SelectID then
          Chosen := It;
      end;
    end;
  finally
    lvProducts.Items.EndUpdate;
  end;
  if Chosen <> nil then
    lvProducts.Selected := Chosen;
  FProdListFilling := False;
  ProductChosen(False);
end;

function TfrPartsEditor.ProductIndexOfID(ProductID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FProducts) do
    if FProducts[i].ID = ProductID then
      Exit(i);
end;

function TfrPartsEditor.SelectedProductID: Int64;
begin
  Result := 0;
  if (lvProducts.Selected <> nil) and (PtrInt(lvProducts.Selected.Data) <= High(FProducts)) then
    Result := FProducts[PtrInt(lvProducts.Selected.Data)].ID;
end;

function TfrPartsEditor.ProductIDOfRow(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row < lvProducts.Items.Count) and (PtrInt(lvProducts.Items[Row].Data) <= High(FProducts)) then
    Result := FProducts[PtrInt(lvProducts.Items[Row].Data)].ID;
end;

{ ===========================================================================
  TfrPartsEditor.FillProdRatings  (procedure)
  Parameters:
    SelectID: Int64 - the rating to choose afterwards; 0 keeps the one chosen now
  Notes:
    Shows what the chosen product is rated for (applies to, quantity, min, typ, max, unit, condition).
  =========================================================================== }
procedure TfrPartsEditor.FillProdRatings(SelectID: Int64);
var
  i: Integer;
  It, Chosen: TListItem;

  function Num(Has: Boolean; V: Double): String;
  begin
    if Has then
      Result := FormatRatingNumber(V)
    else
      Result := '';
  end;
begin
  Chosen := nil;
  if SelectID = 0 then
    SelectID := SelectedProdRatingID;
  lvProdRatings.Items.BeginUpdate;
  try
    lvProdRatings.Items.Clear;
    SetLength(FProdRatings, 0);
    if (FLib <> nil) and (SelectedProductID <> 0) then
    begin
      FProdRatings := FLib.ProductRatings(SelectedProductID);
      for i := 0 to High(FProdRatings) do
      begin
        It := lvProdRatings.Items.Add;
        if FProdRatings[i].ObjectName = '' then
          It.Caption := rsTheWholeProduct
        else
          It.Caption := FProdRatings[i].ObjectName;
        It.SubItems.Add(FProdRatings[i].Quantity);
        It.SubItems.Add(Num(FProdRatings[i].HasMin, FProdRatings[i].Min));
        It.SubItems.Add(Num(FProdRatings[i].HasTyp, FProdRatings[i].Typ));
        It.SubItems.Add(Num(FProdRatings[i].HasMax, FProdRatings[i].Max));
        It.SubItems.Add(FProdRatings[i].Unit_);
        It.SubItems.Add(FProdRatings[i].Condition);
        It.Data := Pointer(PtrInt(i));
        if FProdRatings[i].ID = SelectID then
          Chosen := It;
      end;
    end;
  finally
    lvProdRatings.Items.EndUpdate;
  end;
  if Chosen <> nil then
    lvProdRatings.Selected := Chosen;
  UpdateProdButtons;
end;

function TfrPartsEditor.ProdRatingIndexOfID(RatingID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FProdRatings) do
    if FProdRatings[i].ID = RatingID then
      Exit(i);
end;

function TfrPartsEditor.SelectedProdRatingID: Int64;
begin
  Result := 0;
  if (lvProdRatings.Selected <> nil) and (PtrInt(lvProdRatings.Selected.Data) <= High(FProdRatings)) then
    Result := FProdRatings[PtrInt(lvProdRatings.Selected.Data)].ID;
end;

function TfrPartsEditor.ProdRatingIDOfRow(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row < lvProdRatings.Items.Count) and (PtrInt(lvProdRatings.Items[Row].Data) <= High(FProdRatings)) then
    Result := FProdRatings[PtrInt(lvProdRatings.Items[Row].Data)].ID;
end;

{ ===========================================================================
  TfrPartsEditor.UpdateProdButtons  (procedure)
  Notes:
    Enables the product buttons (and the pop-up menus') that can be used now: Add with the library open, the others with a product (and a rating) chosen; the two
    suggestion buttons need a part in the part box and a product of its class; their captions say what the next click does.
  =========================================================================== }
procedure TfrPartsEditor.UpdateProdButtons;
var
  Prod, Rat, Sug: Boolean;
  Pi, S: Integer;
begin
  Prod := SelectedProductID <> 0;
  Rat := SelectedProdRatingID <> 0;
  Sug := False;
  S := -1;
  Pi := ProductIndexOfID(SelectedProductID);
  if (FLib <> nil) and Prod and (CurrentProdPartID <> 0) and (Pi >= 0) and (FLib.PartIndexOfID(CurrentProdPartID) >= 0) then
  begin
    Sug := FLib.Parts[FLib.PartIndexOfID(CurrentProdPartID)].ClassID = FProducts[Pi].ClassID;
    S := FLib.SuggestionState(CurrentProdPartID, SelectedProductID);
  end;
  btnProdAdd.Enabled := FLib <> nil;
  btnProdDelete.Enabled := Prod;
  { (J58: the property boxes: a product chosen, or a new one / a copy being filled in) }
  { (a new product being filled in: Apply reads Add; Revert and the mode line are hidden) }
  if FProdMode = 1 then
    btnProdApply.Caption := rsButtonAdd
  else
    btnProdApply.Caption := rsButtonApply;
  btnProdRevert.Visible := FProdMode <> 1;
  lbProdMode.Visible := FProdMode <> 1;
  btnProdApply.Enabled := FProdDirty or (FProdMode <> 0);
  btnProdRevert.Enabled := btnProdApply.Enabled;
  pnlProdFields.Enabled := Prod or (FProdMode <> 0);
  btnProdUnlink.Enabled := Prod and (lvProdLinks.Selected <> nil);
  cbProdPart.Enabled := Prod and (Length(FProdClassParts) > 0);
  btnProdDuplicate.Enabled := Prod;
  btnProdSuggest.Enabled := Sug;
  btnProdPreferred.Enabled := Sug;
  if S >= 0 then
    btnProdSuggest.Caption := rsRemoveSuggestion
  else
    btnProdSuggest.Caption := rsSuggestForPart;
  if S = 1 then
    btnProdPreferred.Caption := rsNotPreferred
  else
    btnProdPreferred.Caption := rsPreferredForPart;
  btnProdBaseAdd.Enabled := Prod and (FProdMode = 0) and (FLib <> nil) and (FLib.SchemaVersion >= 5);
  btnProdBaseRemove.Enabled := btnProdBaseAdd.Enabled and (lstProdBases.ItemIndex >= 0);
  clbProdMounting.Enabled := Prod and (FProdMode = 0) and (clbProdMounting.Items.Count > 0);
  cbProdFormFactor.Enabled := Prod and (FProdMode = 0) and (cbProdFormFactor.Items.Count > 1);
  btnProdRatAdd.Enabled := Prod;
  btnProdRatEdit.Enabled := Rat;
  btnProdRatDelete.Enabled := Rat;
  miProdAdd.Enabled := FLib <> nil;
  miProdEdit.Enabled := Prod;
  miProdDelete.Enabled := Prod;
  miProdDuplicate.Enabled := Prod;
  miProdRatAdd.Enabled := Prod;
  miProdRatEdit.Enabled := Rat;
  miProdRatDelete.Enabled := Rat;
end;

{ ===========================================================================
  TfrPartsEditor.AddProductRow / ChangeProductRow / RemoveProductRow / SuggestProductFor  (functions)
  Returns:
    Boolean - True when the library accepted the change
  Notes:
    The product edits without any question (see TPartsLibrary.AddProduct, UpdateProduct, DeleteProduct, SetSuggestion). The lists are shown again and OnChanged fires;
    on a refusal LastError holds the reason and the file is unchanged.
  =========================================================================== }
function TfrPartsEditor.AddProductRow(ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.AddProduct(ClassID, AManufacturer, AMPN, ASeries, ADescription, AStatus);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillProducts(Id);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.DuplicateProductRow  (function)
  Parameters:
    SourceID: Int64 - the product copied; the others the new product's details
  Returns:
    Boolean - True when made (it is chosen); False with LastError (the library's refusal: a manufacturer and model number already there ...)
  =========================================================================== }
function TfrPartsEditor.DuplicateProductRow(SourceID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  Id := 0;
  try
    FLib.NextUndoName := rsDuplicateProduct;
    Id := FLib.DuplicateProduct(SourceID, ClassID, AManufacturer, AMPN, ASeries, ADescription, AStatus);
    Result := True;
  except
    on E: EPartsError do
      FLastError := E.Message;
  end;
  if Result then
  begin
    Refresh(SelectedPartID);
    FillProducts(Id);
    Changed;
  end;
end;

function TfrPartsEditor.ChangeProductRow(ProductID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.UpdateProduct(ProductID, ClassID, AManufacturer, AMPN, ASeries, ADescription, AStatus);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillProducts(ProductID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.RemoveProductRow(ProductID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.DeleteProduct(ProductID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.SuggestProductFor(ProductID: Int64; State: Integer): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.SetSuggestion(CurrentProdPartID, ProductID, State);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  FillProducts(ProductID);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.AddProdRatingRow / ChangeProdRatingRow / RemoveProdRatingRow  (functions)
  Returns:
    Boolean - True when the library accepted the change
  Notes:
    The product rating edits without any question (see TPartsLibrary.AddProductRating). The product's revision changes, so the product list is shown again too.
  =========================================================================== }
function TfrPartsEditor.AddProdRatingRow(ProductID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  try
    Id := FLib.AddProductRating(ProductID, AAppliesTo, AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  FillProducts(ProductID);
  FillProdRatings(Id);
  Changed;
  Result := True;
end;

function TfrPartsEditor.ChangeProdRatingRow(RatingID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Boolean;
var
  Pid: Int64;
begin
  Result := False;
  FLastError := '';
  Pid := SelectedProductID;
  try
    FLib.UpdateProductRating(RatingID, AAppliesTo, AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  FillProducts(Pid);
  FillProdRatings(RatingID);
  Changed;
  Result := True;
end;

function TfrPartsEditor.RemoveProdRatingRow(RatingID: Int64): Boolean;
var
  Pid: Int64;
begin
  Result := False;
  FLastError := '';
  Pid := SelectedProductID;
  try
    FLib.DeleteProductRating(RatingID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  FillProducts(Pid);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddProduct / CmdDuplicateProduct / CmdProductProperties / CmdDeleteProduct  (procedures)
  Notes:
    Parts > Add Product..., Duplicate Product..., Product Properties..., Delete Product: the Product dialog (a refusal is explained and the dialog opens again with the entries); delete
    asks to confirm and says what goes with the product.
  =========================================================================== }
procedure TfrPartsEditor.CmdAddProduct;
var
  Pi: Integer;
  Dflt: Int64;
begin
  if FLib = nil then
    Exit;     // (no library)
  { (J58: the Properties page is emptied for the new product; Apply makes it) }
  Dflt := 0;
  Pi := ProductIndexOfID(SelectedProductID);
  if Pi >= 0 then
    Dflt := FProducts[Pi].ClassID
  else if CurrentProdPartID <> 0 then
    Dflt := FLib.Parts[FLib.PartIndexOfID(CurrentProdPartID)].ClassID;
  FProdMode := 1;
  FProdDirty := False;
  FProdFilling := True;
  try
    edProdManufacturer.Text := '';
    edProdMPN.Text := '';
    edProdSeries.Text := '';
    edProdDescription.Text := '';
    cbProdStatus.ItemIndex := 0;
    SetProdClassBox(Dflt);
    lvProdLinks.Items.Clear;
    FillProdMounting(0);
  finally
    FProdFilling := False;
  end;
  lbProdMode.Caption := rsProdModeNew;
  ShowProdProps(edProdManufacturer);
end;

procedure TfrPartsEditor.CmdDuplicateProduct;
begin
  if (FLib <> nil) and (SelectedProductID <> 0) then
  begin
    { (J58: filled in from the chosen product; Apply makes the copy with its ratings, footprints, 3D models ...) }
    FProdDupSource := SelectedProductID;
    FProdMode := 0;
    FillProdFields;
    FProdMode := 2;
    FProdDirty := False;
    lbProdMode.Caption := rsProdModeCopy;
    ShowProdProps(edProdMPN);
  end;
end;

procedure TfrPartsEditor.CmdProductProperties;
begin
  if (FLib <> nil) and (SelectedProductID <> 0) then
    ShowProdProps(edProdManufacturer);
end;

{ ===========================================================================
  TfrPartsEditor.ShowProdProps  (procedure)
  Parameters:
    AFocus: TWinControl - the box to type in first
  Notes:
    J58: the Products page with its Properties tab shown (the boxes may be filled in now).
  =========================================================================== }
procedure TfrPartsEditor.ShowProdProps(AFocus: TWinControl);
begin
  pcEditor.ActivePage := tsProducts;
  pcProduct.ActivePage := tsProdProps;
  UpdateProdButtons;
  if AFocus.CanFocus and Showing then
    AFocus.SetFocus;
  Changed;
end;

{ ===========================================================================
  TfrPartsEditor.ApplyProduct  (function)
  Returns:
    Boolean - True when what the Properties boxes hold was taken: the product changed, a new product made, or the copy made (it is chosen); False with
    LastError (no manufacturer, no model number, the pair taken ...)
  =========================================================================== }
function TfrPartsEditor.ApplyProduct: Boolean;
var
  Mode: Integer;
begin
  Result := False;
  FLastError := '';
  Mode := FProdMode;
  if Trim(edProdManufacturer.Text) = '' then
    FLastError := rsTheProductNeedsAManufacturer
  else if Trim(edProdMPN.Text) = '' then
    FLastError := rsTheProductNeedsAModel
  else if ProdFieldClassID = 0 then
    FLastError := rsTheLibraryHasNoClass
  else
  begin
    FProdMode := 0;
    if Mode = 1 then
      Result := AddProductRow(ProdFieldClassID, edProdManufacturer.Text, edProdMPN.Text, edProdSeries.Text, edProdDescription.Text, cbProdStatus.Text)
    else if Mode = 2 then
      Result := DuplicateProductRow(FProdDupSource, ProdFieldClassID, edProdManufacturer.Text, edProdMPN.Text, edProdSeries.Text, edProdDescription.Text, cbProdStatus.Text)
    else if SelectedProductID <> 0 then
      Result := ChangeProductRow(SelectedProductID, ProdFieldClassID, edProdManufacturer.Text, edProdMPN.Text, edProdSeries.Text, edProdDescription.Text, cbProdStatus.Text);
    if not Result then
      FProdMode := Mode;     // (what was typed stays, to be put right)
  end;
  if Result then
  begin
    FProdDirty := False;
    lbProdMode.Caption := '';
  end;
  UpdateProdButtons;
end;

procedure TfrPartsEditor.ProdApplyClick(Sender: TObject);
begin
  if not ApplyProduct then
    ShowError(FLastError);
end;

{ Revert: the boxes show the chosen product again (a new product or a copy is not made) }
procedure TfrPartsEditor.ProdRevertClick(Sender: TObject);
begin
  FProdMode := 0;
  FProdDirty := False;
  lbProdMode.Caption := '';
  FillProdFields;
  UpdateProdButtons;
end;

{ a property box changed by the user: Apply and Revert can be used }
procedure TfrPartsEditor.ProdFieldChange(Sender: TObject);
begin
  if not FProdFilling then
  begin
    FProdDirty := True;
    UpdateProdButtons;
  end;
end;

procedure TfrPartsEditor.CmdDeleteProduct;
var
  Pi: Integer;
begin
  Pi := ProductIndexOfID(SelectedProductID);
  if (FLib = nil) or (Pi < 0) then
    Exit;
  if MessageDlg(rsDeleteProduct, Format(rsDeleteWithItsRatingsSuggestions, [FProducts[Pi].Manufacturer, FProducts[Pi].MPN]),
    mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemoveProductRow(FProducts[Pi].ID) then
      ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.CmdSuggestProduct / CmdPreferProduct  (procedures)
  Notes:
    The chosen product is suggested for the part in the part box (or the suggestion removed); Preferred makes it the part's preferred product (or a plain suggestion again).
  =========================================================================== }
procedure TfrPartsEditor.CmdSuggestProduct;
var
  S: Integer;
begin
  if (FLib = nil) or (SelectedProductID = 0) or (CurrentProdPartID = 0) then
    Exit;
  S := FLib.SuggestionState(CurrentProdPartID, SelectedProductID);
  if S >= 0 then
    S := -1
  else
    S := 0;
  if not SuggestProductFor(SelectedProductID, S) then
    ShowError(FLastError);
end;

procedure TfrPartsEditor.CmdPreferProduct;
var
  S: Integer;
begin
  if (FLib = nil) or (SelectedProductID = 0) or (CurrentProdPartID = 0) then
    Exit;
  if FLib.SuggestionState(CurrentProdPartID, SelectedProductID) = 1 then
    S := 0
  else
    S := 1;
  if not SuggestProductFor(SelectedProductID, S) then
    ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.CmdAddProdRating / CmdProdRatingProperties / CmdDeleteProdRating  (procedures)
  Notes:
    Parts > Add Product Rating..., Product Rating Properties..., Delete Product Rating: the Rating dialog in its product form (applies to the whole product, a kind
    or an object name).
  =========================================================================== }
procedure TfrPartsEditor.CmdAddProdRating;
var
  Dlg: TfrmRatingEdit;
  HMin, HTyp, HMax: Boolean;
  VMin, VTyp, VMax: Double;
  Pid: Int64;
begin
  Pid := SelectedProductID;
  if (FLib = nil) or (Pid = 0) then
    Exit;
  Dlg := TfrmRatingEdit.Create(Self);
  try
    Dlg.SetupProduct(FLib, Pid, Default(TPartRating));
    while Dlg.ShowModal = mrOK do
    begin
      Dlg.Values(HMin, HTyp, HMax, VMin, VTyp, VMax);
      if AddProdRatingRow(Pid, Dlg.AppliesTo, Dlg.Quantity, '', Dlg.edCondition.Text, HMin, HTyp, HMax, VMin, VTyp, VMax) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.CmdProdRatingProperties;
var
  Dlg: TfrmRatingEdit;
  R: TPartRating;
  HMin, HTyp, HMax: Boolean;
  VMin, VTyp, VMax: Double;
  Idx: Integer;
begin
  Idx := ProdRatingIndexOfID(SelectedProdRatingID);
  if (FLib = nil) or (Idx < 0) then
    Exit;
  R := FProdRatings[Idx];
  Dlg := TfrmRatingEdit.Create(Self);
  try
    Dlg.SetupProduct(FLib, SelectedProductID, R);
    while Dlg.ShowModal = mrOK do
    begin
      Dlg.Values(HMin, HTyp, HMax, VMin, VTyp, VMax);
      if ChangeProdRatingRow(R.ID, Dlg.AppliesTo, Dlg.Quantity, '', Dlg.edCondition.Text, HMin, HTyp, HMax, VMin, VTyp, VMax) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.CmdDeleteProdRating;
var
  Idx: Integer;
begin
  Idx := ProdRatingIndexOfID(SelectedProdRatingID);
  if (FLib = nil) or (Idx < 0) then
    Exit;
  if MessageDlg(rsDeleteRating, Format(rsDeleteTheRatingForOf, [FProdRatings[Idx].Quantity, FProdRatings[Idx].Condition]), mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    if not RemoveProdRatingRow(FProdRatings[Idx].ID) then
      ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.FillValParts  (procedure)
  Parameters:
    WantID: Int64 - the part to show; 0 keeps the one shown now
  Notes:
    Lists the parts in the Values page's part box (name and class) and shows the field values of the wanted one (else the first).
  =========================================================================== }
procedure TfrPartsEditor.FillValParts(WantID: Int64);
begin
  if (WantID <> 0) and (WantID <> SelectedPartID) then
    SelectPartByID(WantID);
  FillValues(-1);
end;

function TfrPartsEditor.CurrentValPartID: Int64;
begin
  Result := SelectedPartID;      { the part chosen in the list on the left }
end;

{ ===========================================================================
  TfrPartsEditor.FillValues  (procedure)
  Parameters:
    SelectIndex: Integer - the row to choose afterwards; -1 keeps the row chosen now (by object and field)
  Notes:
    Shows every field the part can hold a value for: the fields of its class (applies to "(the part)") and the fields of each child object's kind, with the stored value
    (empty when none; required fields without a value say so in the Required column).
  =========================================================================== }
procedure TfrPartsEditor.FillValues(SelectIndex: Integer);
var
  i, Keep: Integer;
  It, Chosen: TListItem;
  KeepObj, KeepFld: Int64;
begin
  Chosen := nil;
  KeepObj := -1;
  KeepFld := -1;
  Keep := SelectedValueRow;
  if (SelectIndex < 0) and (Keep >= 0) then
  begin
    KeepObj := FValues[Keep].ObjectID;
    KeepFld := FValues[Keep].FieldID;
  end;
  lvValues.Items.BeginUpdate;
  try
    lvValues.Items.Clear;
    SetLength(FValues, 0);
    if (FLib <> nil) and (CurrentValPartID <> 0) then
    begin
      FValues := FLib.FieldValues(CurrentValPartID);
      for i := 0 to High(FValues) do
      begin
        It := lvValues.Items.Add;
        if FValues[i].ObjectID = 0 then
          It.Caption := rsThePart
        else
          It.Caption := FValues[i].ObjectName;
        It.SubItems.Add(FValues[i].FieldName);
        It.SubItems.Add(FValues[i].FieldType);
        It.SubItems.Add(FValues[i].Unit_);
        It.SubItems.Add(FValues[i].ValueText);
        if FValues[i].Required and (not FValues[i].HasValue) then
          It.SubItems.Add(rsRequiredMissing)
        else if FValues[i].Required then
          It.SubItems.Add(rsRequired2)
        else
          It.SubItems.Add('');
        It.SubItems.Add(FValues[i].DeclaredBy);
        It.Data := Pointer(PtrInt(i));
        if (i = SelectIndex) or ((FValues[i].ObjectID = KeepObj) and (FValues[i].FieldID = KeepFld)) then
          Chosen := It;
      end;
    end;
  finally
    lvValues.Items.EndUpdate;
  end;
  if Chosen <> nil then
    lvValues.Selected := Chosen;
  UpdateValButtons;
end;

function TfrPartsEditor.SelectedValueRow: Integer;
begin
  Result := -1;
  if (lvValues.Selected <> nil) and (PtrInt(lvValues.Selected.Data) <= High(FValues)) then
    Result := PtrInt(lvValues.Selected.Data);
end;

function TfrPartsEditor.ValueRowObject(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row <= High(FValues)) then
    Result := FValues[Row].ObjectID;
end;

function TfrPartsEditor.ValueRowField(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row <= High(FValues)) then
    Result := FValues[Row].FieldID;
end;

function TfrPartsEditor.ValueRowAt(Row: Integer): TValueRow;
begin
  Result := Default(TValueRow);
  if (Row >= 0) and (Row <= High(FValues)) then
    Result := FValues[Row];
end;

procedure TfrPartsEditor.UpdateValButtons;
var
  Row: Integer;
begin
  Row := SelectedValueRow;
  btnValEdit.Enabled := Row >= 0;
  btnValClear.Enabled := (Row >= 0) and FValues[Row].HasValue;
  miValEdit.Enabled := btnValEdit.Enabled;
  miValClear.Enabled := btnValClear.Enabled;
end;

{ ===========================================================================
  TfrPartsEditor.SetValue  (function)
  Parameters:
    ObjectID: Int64 - 0 for a field of the part, else the child object
    FieldID: Int64 - the field
    const AValue: String - the value as typed; empty removes it
  Returns:
    Boolean - True when the library accepted it
  Notes:
    The value edit without any question (see TPartsLibrary.SetFieldValue). The list is shown again, the part list too (the part's revision changed), and OnChanged fires;
    on a refusal LastError holds the reason and the file is unchanged.
  =========================================================================== }
function TfrPartsEditor.SetValue(ObjectID, FieldID: Int64; const AValue: String): Boolean;
var
  PartID: Int64;
  i: Integer;
begin
  Result := False;
  FLastError := '';
  PartID := CurrentValPartID;
  try
    FLib.SetFieldValue(PartID, ObjectID, FieldID, AValue);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  FillValParts(PartID);
  for i := 0 to High(FValues) do
    if (FValues[i].ObjectID = ObjectID) and (FValues[i].FieldID = FieldID) then
      FillValues(i);
  Changed;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CmdEditValue / CmdClearValue  (procedures)
  Notes:
    Parts > Set Field Value...: the Field Value dialog for the chosen row (a refusal is explained and the dialog opens again); Clear Field Value removes the stored value.
  =========================================================================== }
procedure TfrPartsEditor.CmdEditValue;
var
  Dlg: TfrmValueEdit;
  Row: Integer;
begin
  Row := SelectedValueRow;
  if (FLib = nil) or (Row < 0) then
    Exit;
  Dlg := TfrmValueEdit.Create(Self);
  try
    Dlg.Setup(FValues[Row]);
    while Dlg.ShowModal = mrOK do
    begin
      if SetValue(FValues[Row].ObjectID, FValues[Row].FieldID, Dlg.ValueText) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.CmdClearValue;
var
  Row: Integer;
begin
  Row := SelectedValueRow;
  if (FLib = nil) or (Row < 0) or (not FValues[Row].HasValue) then
    Exit;
  if not SetValue(FValues[Row].ObjectID, FValues[Row].FieldID, '') then
    ShowError(FLastError);
end;

procedure TfrPartsEditor.ValEditClick(Sender: TObject);
begin
  CmdEditValue;
end;

procedure TfrPartsEditor.ValClearClick(Sender: TObject);
begin
  CmdClearValue;
end;

procedure TfrPartsEditor.ValSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateValButtons;
end;

{ ===========================================================================
  TfrPartsEditor.FillSymParts  (procedure)
  Parameters:
    WantID: Int64 - the part to show; 0 keeps the one shown now
  Notes:
    Lists the parts in the Symbols page's part box and shows the symbols of the wanted one (else the first).
  =========================================================================== }
procedure TfrPartsEditor.FillSymParts(WantID: Int64);
begin
  if (WantID <> 0) and (WantID <> SelectedPartID) then
    SelectPartByID(WantID);
  FillSymbols(0);
end;

function TfrPartsEditor.CurrentSymPartID: Int64;
begin
  Result := SelectedPartID;      { the part chosen in the list on the left }
end;

{ ===========================================================================
  TfrPartsEditor.FillSymbols  (procedure)
  Parameters:
    WantID: Int64 - the symbol to choose afterwards; 0 keeps the one chosen now
  =========================================================================== }
procedure TfrPartsEditor.FillSymbols(WantID: Int64);
var
  i, j, k: Integer;
  It, Chosen: TListItem;
  Order: TInt64Array;

  { the text of a column of a row, for sorting (Size as a number, Default first) }
  function Key(Row, Col: Integer): String;
  begin
    case Col of
      0: Result := FSymbols[Row].Name;
      1: Result := FSymbols[Row].Standard;
      2: Result := FSymbols[Row].Purpose;
      3: Result := Chr(Ord('1') - Ord(FSymbols[Row].IsDefault));
      4: Result := Format('%.12d', [FSymbols[Row].Bytes]);
      5: Result := FSymbols[Row].ShowsName;
    else
      Result := '';
    end;
  end;

  { the rows in the order shown: by the chosen column (rows that are equal stay in the file's order), else in the file's order }
  function SymbolOrder: TInt64Array;
  var
    a, b, c: Integer;
    t: Int64;
    Before: Boolean;
  begin
    SetLength(Result, Length(FSymbols));
    for a := 0 to High(Result) do
      Result[a] := a;
    if FSymSortCol <= 0 then
      Exit;
    { insertion sort: stable, and a part has few symbols }
    for a := 1 to High(Result) do
    begin
      t := Result[a];
      b := a - 1;
      while b >= 0 do
      begin
        c := CompareText(Key(Result[b], FSymSortCol - 1), Key(t, FSymSortCol - 1));
        if FSymSortDesc then
          Before := c < 0
        else
          Before := c > 0;
        if not Before then
          Break;
        Result[b + 1] := Result[b];
        Dec(b);
      end;
      Result[b + 1] := t;
    end;
  end;

begin
  Chosen := nil;
  if WantID = 0 then
    WantID := SelectedSymbolID;
  lvSymbols.Items.BeginUpdate;
  try
    lvSymbols.Items.Clear;
    SetLength(FSymbols, 0);
    if (FLib <> nil) and (CurrentSymPartID <> 0) then
    begin
      FSymbols := FLib.SymbolRows(CurrentSymPartID);
      Order := SymbolOrder;
      for j := 0 to High(Order) do
      begin
        i := Order[j];
        It := lvSymbols.Items.Add;
        It.Caption := FSymbols[i].Name;
        It.SubItems.Add(FSymbols[i].Standard);
        It.SubItems.Add(FSymbols[i].Purpose);
        if FSymbols[i].IsDefault then
          It.SubItems.Add(rsDefault)
        else
          It.SubItems.Add('');
        It.SubItems.Add(IntToStr(FSymbols[i].Bytes));
        It.SubItems.Add(FSymbols[i].ShowsName);
        It.Data := Pointer(PtrInt(i));
        if FSymbols[i].ID = WantID then
          Chosen := It;
      end;
    end;
  finally
    lvSymbols.Items.EndUpdate;
  end;
  if Chosen <> nil then
    lvSymbols.Selected := Chosen;
  for k := 0 to lvSymbols.Columns.Count - 1 do
    if k = FSymSortCol - 1 then
    begin
      if FSymSortDesc then
        lvSymbols.Columns[k].SortIndicator := siDescending
      else
        lvSymbols.Columns[k].SortIndicator := siAscending;
    end
    else
      lvSymbols.Columns[k].SortIndicator := siNone;
  UpdateSymButtons;
end;

{ ===========================================================================
  TfrPartsEditor.SymColumnClick  (procedure)
  Parameters:
    Sender: TObject - the symbols list
    Column: TListColumn - the heading clicked
  Notes:
    Sorts the symbols list by that column; the same heading again turns the order round, a third time goes back to the file's order. Only the view is sorted: each row keeps
    its symbol (row Data), so the buttons, the menu, Copy / Paste and Del act on the symbol chosen as before. The chosen symbol stays chosen.
  =========================================================================== }
procedure TfrPartsEditor.SymColumnClick(Sender: TObject; Column: TListColumn);
begin
  if FSymSortCol <> Column.Index + 1 then
  begin
    FSymSortCol := Column.Index + 1;
    FSymSortDesc := False;
  end
  else if not FSymSortDesc then
    FSymSortDesc := True
  else
    FSymSortCol := 0;
  FillSymbols(0);
end;

function TfrPartsEditor.SelectedSymbolRow: Integer;
begin
  Result := -1;
  if (lvSymbols.Selected <> nil) and (PtrInt(lvSymbols.Selected.Data) <= High(FSymbols)) then
    Result := PtrInt(lvSymbols.Selected.Data);
end;

function TfrPartsEditor.SymbolIDOfRow(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row <= High(FSymbols)) then
    Result := FSymbols[Row].ID;
end;

function TfrPartsEditor.SelectedSymbolID: Int64;
begin
  Result := SymbolIDOfRow(SelectedSymbolRow);
end;

function TfrPartsEditor.SymbolRowAt(Row: Integer): TSymbolRow;
begin
  Result := Default(TSymbolRow);
  if (Row >= 0) and (Row <= High(FSymbols)) then
    Result := FSymbols[Row];
end;

{ ===========================================================================
  TfrPartsEditor.ReloadAll  (procedure)
  Notes:
    The part list and the chosen part's pages are shown again (the same part stays chosen), and OnChanged fires.
  =========================================================================== }
procedure TfrPartsEditor.ReloadAll;
begin
  Refresh(SelectedPartID);
  FillSymbols(0);
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

{ ===========================================================================
  TfrPartsEditor.AskSymbolDelete  (function)
  Parameters:
    const AName: String - the symbol's name
  Returns:
    Boolean - True for Yes (delete)
  Notes:
    The question before a part symbol is deleted (Delete button, pop-up menu, Del key), with a "Don't warn me again" box under the text. Ticked, the question is not asked
    again (AppSettings.SymDeleteNoWarn, kept in the settings), whichever button was pressed.
  =========================================================================== }
function TfrPartsEditor.AskSymbolDelete(const AName: String): Boolean;
var
  TD: TTaskDialog;
begin
  TD := TTaskDialog.Create(Self);
  try
    TD.Caption := rsDeleteSymbol;
    TD.Title := rsDeleteSymbol;
    TD.Text := Format(rsDeleteTheSymbolWithIts, [AName]);
    TD.MainIcon := tdiQuestion;
    TD.CommonButtons := [tcbYes, tcbNo];
    TD.DefaultButton := tcbNo;
    TD.VerificationText := rsDontWarnMeAgain;
    Result := TD.Execute and (TD.ModalResult = mrYes);
    if tfVerificationFlagChecked in TD.Flags then
    begin
      AppSettings.SymDeleteNoWarn := True;
      AppSettings.Save;
    end;
  finally
    TD.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.DeleteKeyForSymbols  (function)
  Parameters:
    AFocused: TWinControl - the control that has the keyboard focus
  Returns:
    Boolean - True when the key was taken for the symbols list
  Notes:
    Del in the symbols list deletes the chosen symbol, asking first as the Delete button does. Only when the list has the focus: Del elsewhere in the editor is left alone.
  =========================================================================== }
function TfrPartsEditor.DeleteKeyForSymbols(AFocused: TWinControl): Boolean;
begin
  Result := (AFocused = lvSymbols) and SymbolsPageShown;
  if Result then
    CmdSymDelete;
end;

{ ===========================================================================
  TfrPartsEditor.SymbolsPageShown  (function)
  Returns:
    Boolean - True when the Parts page shows the Symbols page of a part (where Copy and Paste act on part symbols)
  =========================================================================== }
function TfrPartsEditor.SymbolsPageShown: Boolean;
begin
  Result := (pcEditor.ActivePage = tsParts) and (pcPart.ActivePage = tsSymbols);
end;

{ ===========================================================================
  TfrPartsEditor.HasCopiedSymbol / CopiedSymbolName  (class functions)
  Returns:
    Boolean - a symbol was copied; String - its name ('' when none)
  =========================================================================== }
class function TfrPartsEditor.HasCopiedSymbol: Boolean;
begin
  Result := CopiedSymbol.Valid;
end;

class function TfrPartsEditor.CopiedSymbolName: String;
begin
  if CopiedSymbol.Valid then
    Result := CopiedSymbol.Name
  else
    Result := '';
end;

{ ===========================================================================
  TfrPartsEditor.CopySymbol  (function)
  Returns:
    Boolean - True when the chosen symbol was copied
  Notes:
    Copy on the Symbols page: the chosen symbol's standard, purpose, name and drawing are kept in the editors' own store (not the system clipboard), replacing what was kept
    before. What the symbol shows (a pole, a coil ...) belongs to its part and is not copied. Nothing chosen: False, with the reason in LastError.
  =========================================================================== }
function TfrPartsEditor.CopySymbol: Boolean;
var
  Row: Integer;
  R: TSymbolRow;
begin
  Result := False;
  FLastError := '';
  Row := SelectedSymbolRow;
  if (FLib = nil) or (Row < 0) or (Row > High(FSymbols)) then
  begin
    FLastError := rsChooseSymbolToCopy;
    Exit;
  end;
  R := FSymbols[Row];
  CopiedSymbol.Drawing := FLib.SymbolDrawing(R.ID);
  if CopiedSymbol.Drawing = '' then
  begin
    FLastError := rsSymbolHasNoDrawing;
    Exit;
  end;
  CopiedSymbol.Standard := R.Standard;
  CopiedSymbol.Purpose := R.Purpose;
  CopiedSymbol.Name := R.Name;
  CopiedSymbol.FromFile := FLib.FileName;
  CopiedSymbol.FromPart := CurrentSymPartID;
  CopiedSymbol.Valid := True;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.PasteSymbol  (function)
  Returns:
    Boolean - True when the copied symbol was added to the chosen part
  Notes:
    Paste on the Symbols page: the symbol kept by Copy becomes a new symbol of the part chosen on the left, with the same standard, purpose and drawing (one undo step, as any
    added symbol). When the part has a symbol of that name already, " (copy)" is added (then " (copy 2)" ...). The part's default follows the rules of an added symbol (the first
    schematic symbol becomes the default). The new symbol is chosen afterwards. Nothing copied or no part chosen: False, with the reason in LastError.
  =========================================================================== }
function TfrPartsEditor.PasteSymbol: Boolean;
var
  PartID, NewID: Int64;
  Nm: String;
  n: Integer;
  function Taken(const AName: String): Boolean;
  var
    j: Integer;
  begin
    Result := False;
    for j := 0 to High(FSymbols) do
      if SameText(FSymbols[j].Name, AName) then
        Exit(True);
  end;
begin
  Result := False;
  FLastError := '';
  if not CopiedSymbol.Valid then
  begin
    FLastError := rsNoSymbolCopied;
    Exit;
  end;
  PartID := CurrentSymPartID;
  if (FLib = nil) or (PartID = 0) then
  begin
    FLastError := rsChoosePartToPaste;
    Exit;
  end;
  Nm := CopiedSymbol.Name;
  if Taken(Nm) then
  begin
    n := 1;
    repeat
      if n = 1 then
        Nm := CopiedSymbol.Name + rsSymbolCopySuffix
      else
        Nm := CopiedSymbol.Name + Format(rsSymbolCopySuffixN, [n]);
      Inc(n);
    until not Taken(Nm);
  end;
  Result := AddSymbolDrawing(PartID, CopiedSymbol.Standard, CopiedSymbol.Purpose, Nm, CopiedSymbol.Drawing, NewID);
end;

{ ===========================================================================
  TfrPartsEditor.SymCopyClick / SymPasteClick  (procedures)
  Parameters:
    Sender: TObject - the Copy or Paste item of the Symbols list's pop-up menu
  Notes:
    The same as Copy and Paste of the Edit menu on the Symbols page; a refusal is shown.
  =========================================================================== }
procedure TfrPartsEditor.SymCopyClick(Sender: TObject);
begin
  if not CopySymbol then
    MessageDlg(rsPartsLibrary, FLastError, mtInformation, [mbOK], 0);
end;

procedure TfrPartsEditor.SymPasteClick(Sender: TObject);
begin
  if not PasteSymbol then
    MessageDlg(rsPartsLibrary, FLastError, mtInformation, [mbOK], 0);
end;

{ ===========================================================================
  TfrPartsEditor.SymPopup  (procedure)
  Parameters:
    Sender: TObject - the pop-up menu of the Symbols list
  Notes:
    The menu mirrors the buttons above the list: each item is dimmed when its button is, and Default is ticked when the chosen symbol is the part's default; Copy needs a
    chosen symbol and Paste a copied symbol and a chosen part.
  =========================================================================== }
procedure TfrPartsEditor.SymPopup(Sender: TObject);
var
  Row: Integer;
begin
  UpdateSymButtons;
  miSymbolNew.Enabled := btnSymNew.Enabled;
  miSymbolEdit.Enabled := btnSymEdit.Enabled;
  miSymbolImport.Enabled := btnSymImport.Enabled;
  miSymbolDelete.Enabled := btnSymDelete.Enabled;
  miSymbolProperties.Enabled := btnSymProps.Enabled;
  Row := SelectedSymbolRow;
  miSymbolCopy.Enabled := Row >= 0;
  miSymbolPaste.Enabled := CopiedSymbol.Valid and (CurrentSymPartID <> 0);
  miSymbolDefault.Checked := (Row >= 0) and (Row <= High(FSymbols)) and FSymbols[Row].IsDefault;
  miSymbolDefault.Enabled := btnSymDefault.Enabled;
end;

procedure TfrPartsEditor.UpdateSymButtons;
var
  Row: Integer;
  HasPart: Boolean;
begin
  Row := SelectedSymbolRow;
  HasPart := CurrentSymPartID <> 0;
  btnSymNew.Enabled := HasPart and Assigned(FOnEditSymbol);
  btnSymImport.Enabled := HasPart and Assigned(FOnImportSymbol);
  btnSymEdit.Enabled := (Row >= 0) and Assigned(FOnEditSymbol);
  btnSymProps.Enabled := Row >= 0;
  btnSymDefault.Enabled := (Row >= 0) and (FSymbols[Row].Purpose = 'schematic') and (not FSymbols[Row].IsDefault);
  btnSymDelete.Enabled := Row >= 0;
end;

{ ===========================================================================
  TfrPartsEditor.AddSymbolDrawing / StoreSymbolDrawing / ChangeSymbolInfo / MakeDefaultSymbol / RemoveSymbol  (functions)
  Returns:
    Boolean - True when the library accepted the change
  Notes:
    The symbol edits without any question (see TPartsLibrary.AddSymbol, UpdateSymbolDrawing, UpdateSymbolInfo, SetDefaultSymbol, DeleteSymbol). The lists are shown again
    (the part list too, the revision changed) and OnChanged fires; on a refusal LastError holds the reason and the file is unchanged.
  =========================================================================== }
function TfrPartsEditor.AddSymbolDrawing(PartID: Int64; const AStandard, APurpose, AName, ABlob: String; out NewID: Int64): Boolean;
begin
  Result := False;
  NewID := 0;
  FLastError := '';
  try
    NewID := FLib.AddSymbol(PartID, AStandard, APurpose, AName, ABlob);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  ReloadAfterSymbolStore(PartID);
  FillSymbols(NewID);
  Result := True;
end;

function TfrPartsEditor.StoreSymbolDrawing(SymbolID: Int64; const ABlob: String): Boolean;
var
  PartID: Int64;
begin
  Result := False;
  FLastError := '';
  PartID := FLib.SymbolPartID(SymbolID);
  try
    FLib.UpdateSymbolDrawing(SymbolID, ABlob);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  ReloadAfterSymbolStore(PartID);
  FillSymbols(SymbolID);
  Result := True;
end;

function TfrPartsEditor.ChangeSymbolInfo(SymbolID: Int64; const AStandard, APurpose, AName: String): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.UpdateSymbolInfo(SymbolID, AStandard, APurpose, AName);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  ReloadAfterSymbolStore(CurrentSymPartID);
  FillSymbols(SymbolID);
  Result := True;
end;

function TfrPartsEditor.ChangeSymbolShows(SymbolID, ObjectID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.SetSymbolShows(SymbolID, ObjectID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  ReloadAfterSymbolStore(CurrentSymPartID);
  FillSymbols(SymbolID);
  Result := True;
end;

function TfrPartsEditor.MakeDefaultSymbol(SymbolID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.SetDefaultSymbol(CurrentSymPartID, SymbolID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  ReloadAfterSymbolStore(CurrentSymPartID);
  FillSymbols(SymbolID);
  Result := True;
end;

function TfrPartsEditor.RemoveSymbol(SymbolID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.DeleteSymbol(SymbolID);
  except
    on E: EPartsError do
    begin
      FLastError := E.Message;
      Exit;
    end;
  end;
  ReloadAfterSymbolStore(CurrentSymPartID);
  FillSymbols(0);
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.ReloadAfterSymbolStore  (procedure)
  Parameters:
    PartID: Int64 - the part whose symbols changed
  Notes:
    Shows the part list, every part box and the symbol list again (the part's revision changed) and tells the owner. Used by the edits above and by the symbol editor
    document when it stores a symbol into the file.
  =========================================================================== }
procedure TfrPartsEditor.ReloadAfterSymbolStore(PartID: Int64);
var
  Keep: Int64;
begin
  Keep := SelectedSymbolID;
  if PartID <> 0 then
    RegenerateGlyphs(FLib, PartID);      // (the part's default symbol may be another one now)
  Refresh(SelectedPartID);
  if PartID <> 0 then
    FillSymParts(PartID)
  else
    FillSymParts(0);
  FillSymbols(Keep);
  Changed;
end;

{ ===========================================================================
  TfrPartsEditor.CmdSymNew / CmdSymEdit / CmdSymImport  (procedures)
  Notes:
    Parts > New Part Symbol / Edit Part Symbol / Import Symbol from Library Panel: handed to the main form (OnEditSymbol with symbol 0 is "draw a new one"; OnImportSymbol
    takes the symbol chosen in the library panel).
  =========================================================================== }
procedure TfrPartsEditor.CmdSymNew;
begin
  if (CurrentSymPartID <> 0) and Assigned(FOnEditSymbol) then
    FOnEditSymbol(Self, CurrentSymPartID, 0);
end;

procedure TfrPartsEditor.CmdSymEdit;
begin
  if (SelectedSymbolID <> 0) and Assigned(FOnEditSymbol) then
    FOnEditSymbol(Self, CurrentSymPartID, SelectedSymbolID);
end;

procedure TfrPartsEditor.CmdSymImport;
begin
  if (CurrentSymPartID <> 0) and Assigned(FOnImportSymbol) then
    FOnImportSymbol(Self, CurrentSymPartID, 0);
end;

{ ===========================================================================
  TfrPartsEditor.CmdSymProps / CmdSymDefault / CmdSymDelete  (procedures)
  Notes:
    Parts > Part Symbol Properties..., Make Default Symbol, Delete Part Symbol. A refusal of the properties is explained and the dialog opens again; deleting asks first.
  =========================================================================== }
procedure TfrPartsEditor.CmdSymProps(FocusName: Boolean);
var
  Dlg: TfrmSymbolInfo;
  Row: Integer;
begin
  Row := SelectedSymbolRow;
  if (FLib = nil) or (Row < 0) then
    Exit;
  Dlg := TfrmSymbolInfo.Create(Self);
  try
    Dlg.SetupShows(FSymbols[Row].Standard, FSymbols[Row].Purpose, FSymbols[Row].Name, FLib.PlaceableObjects(CurrentSymPartID), FLib.ShowsInUse(CurrentSymPartID, FSymbols[Row].ID),
      FSymbols[Row].ShowsID);
    Dlg.LimitPurposes(FLib.SymbolPurposes(CurrentSymPartID));
    if FocusName then
      Dlg.ActiveControl := Dlg.edName;
    while Dlg.ShowModal = mrOK do
    begin
      if ChangeSymbolInfo(FSymbols[Row].ID, Dlg.Standard, Dlg.Purpose, Dlg.SymName) and ChangeSymbolShows(FSymbols[Row].ID, Dlg.ShowsID) then
        Break;
      ShowError(FLastError);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.CmdSymDefault;
var
  ID: Int64;
begin
  ID := SelectedSymbolID;
  if (FLib <> nil) and (ID <> 0) and (not MakeDefaultSymbol(ID)) then
    ShowError(FLastError);
end;

procedure TfrPartsEditor.CmdSymDelete;
var
  Row: Integer;
begin
  Row := SelectedSymbolRow;
  if (FLib = nil) or (Row < 0) then
    Exit;
  if (not FNoConfirm) and (not AppSettings.SymDeleteNoWarn) and (not AskSymbolDelete(FSymbols[Row].Name)) then
    Exit;
  if not RemoveSymbol(FSymbols[Row].ID) then
    ShowError(FLastError);
end;

procedure TfrPartsEditor.SymSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateSymButtons;
end;

procedure TfrPartsEditor.SymNewClick(Sender: TObject);
begin
  CmdSymNew;
end;

procedure TfrPartsEditor.SymEditClick(Sender: TObject);
begin
  CmdSymEdit;
end;

procedure TfrPartsEditor.SymImportClick(Sender: TObject);
begin
  CmdSymImport;
end;

{ ===========================================================================
  TfrPartsEditor.SymKeyDown  (procedure)
  Parameters:
    Sender: TObject; var Key: Word; Shift: TShiftState - a key pressed in the Symbols list
  Notes:
    F2 opens the properties of the symbol chosen with the focus in the Name box (type the new name, Enter stores it).
  =========================================================================== }
procedure TfrPartsEditor.SymKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_F2) and (Shift = []) and (SelectedSymbolRow >= 0) then
  begin
    Key := 0;
    CmdSymProps(True);
  end;
end;

procedure TfrPartsEditor.SymPropsClick(Sender: TObject);
begin
  CmdSymProps;
end;

procedure TfrPartsEditor.SymDefaultClick(Sender: TObject);
begin
  CmdSymDefault;
end;

procedure TfrPartsEditor.SymDeleteClick(Sender: TObject);
begin
  CmdSymDelete;
end;

{ ===========================================================================
  TfrPartsEditor.ImportProductsFile  (function)
  Parameters:
    const AFile: String - a CSV file (see TPartsLibrary.ImportProductsCsv for the columns)
    out Msg: String - the summary, or why nothing was imported
  Returns:
    Boolean - True when the file was imported; on False the parts file is unchanged
  Notes:
    The lists are shown again and OnChanged fires after an import.
  =========================================================================== }
function TfrPartsEditor.ImportProductsFile(const AFile: String; out Msg: String): Boolean;
var
  Csv: String;
  R: TProductImportResult;
  FS: TFileStream;
begin
  Result := False;
  Msg := '';
  try
    FS := TFileStream.Create(AFile, fmOpenRead or fmShareDenyWrite);
    try
      SetLength(Csv, FS.Size);
      if FS.Size > 0 then
        FS.ReadBuffer(Csv[1], FS.Size);
    finally
      FS.Free;
    end;
  except
    on E: Exception do
    begin
      Msg := Format(rsTheFileCannotBeRead, [E.Message]);
      Exit;
    end;
  end;
  try
    R := FLib.ImportProductsCsv(Csv);
  except
    on E: EPartsError do
    begin
      Msg := E.Message;
      FLastError := Msg;
      Exit;
    end;
  end;
  Refresh(SelectedPartID);
  Changed;
  Msg := Format(rsProductsAddedChangedRatingsAdded, [R.ProductsAdded, R.ProductsUpdated, R.RatingsAdded, R.RatingsUpdated, R.Suggestions]);
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.MergeFile  (function)
  Parameters:
    const AFile: String - the parts file to take new parts and products from
    Apply: Boolean - True merges, False only works out what would be merged
    out R: TMergeResult - the counts and the conflicts
    out Msg: String - why the merge could not be done
  Returns:
    Boolean - True when done (nothing is changed unless Apply)
  Notes:
    B13. After a merge the lists are shown again and OnChanged fires.
  =========================================================================== }
function TfrPartsEditor.MergeFile(const AFile: String; Apply: Boolean; out R: TMergeResult; out Msg: String): Boolean;
begin
  Result := False;
  Msg := '';
  R := Default(TMergeResult);
  if FLib = nil then
  begin
    Msg := rsNoPartsLibraryIsOpen;
    Exit;
  end;
  try
    R := FLib.MergeFrom(AFile, Apply);
  except
    on E: EPartsError do
    begin
      Msg := E.Message;
      FLastError := Msg;
      Exit;
    end;
  end;
  if Apply then
  begin
    Refresh(SelectedPartID);
    Changed;
  end;
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.ExportProductsFile  (function)
  Parameters:
    const AFile: String - the CSV file to write (UTF-8)
    out Msg: String - the summary, or why it could not be written
  Returns:
    Boolean - True when written
  =========================================================================== }
function TfrPartsEditor.ExportProductsFile(const AFile: String; out Msg: String): Boolean;
var
  Csv: String;
  FS: TFileStream;
begin
  Result := False;
  Msg := '';
  try
    Csv := FLib.ExportProductsCsv;
    FS := TFileStream.Create(AFile, fmCreate);
    try
      if Length(Csv) > 0 then
        FS.WriteBuffer(Csv[1], Length(Csv));
    finally
      FS.Free;
    end;
  except
    on E: Exception do
    begin
      Msg := Format(rsTheFileCannotBeWritten, [E.Message]);
      Exit;
    end;
  end;
  Msg := Format(rsProductsWritten, [Length(FLib.ProductRows)]);
  Result := True;
end;

{ ===========================================================================
  TfrPartsEditor.CmdImportProducts / CmdExportProducts  (procedures)
  Notes:
    Parts > Import Products from CSV...: asks for the file and imports it (all or nothing), then says what was done or why not. Export Products to CSV...: writes every product,
    its ratings and suggestions in the same layout.
  =========================================================================== }
procedure TfrPartsEditor.CmdImportProducts;
var
  Dlg: TOpenDialog;
  Msg: String;
begin
  if FLib = nil then
    Exit;
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Title := rsImportProductsFromCSV;
    Dlg.Filter := rsCSVFilesCsvCsvAll;
    if Dlg.Execute then
    begin
      if ImportProductsFile(Dlg.FileName, Msg) then
        MessageDlg(rsPartsLibrary, Msg, mtInformation, [mbOK], 0)
      else
        ShowError(Msg);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.CmdExportProducts;
var
  Dlg: TSaveDialog;
  Msg: String;
begin
  if FLib = nil then
    Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Title := rsExportProductsToCSV;
    Dlg.Filter := rsCSVFilesCsvCsvAll;
    Dlg.DefaultExt := 'csv';
    Dlg.Options := Dlg.Options + [ofOverwritePrompt];
    if Dlg.Execute then
    begin
      if ExportProductsFile(Dlg.FileName, Msg) then
        MessageDlg(rsPartsLibrary, Msg, mtInformation, [mbOK], 0)
      else
        ShowError(Msg);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.ProdAddClick(Sender: TObject);
begin
  CmdAddProduct;
end;

procedure TfrPartsEditor.ProdDuplicateClick(Sender: TObject);
begin
  CmdDuplicateProduct;
end;

procedure TfrPartsEditor.ProdEditClick(Sender: TObject);
begin
  CmdProductProperties;
end;

procedure TfrPartsEditor.ProdDeleteClick(Sender: TObject);
begin
  CmdDeleteProduct;
end;

procedure TfrPartsEditor.ProdSuggestClick(Sender: TObject);
begin
  CmdSuggestProduct;
end;

procedure TfrPartsEditor.ProdPreferredClick(Sender: TObject);
begin
  CmdPreferProduct;
end;

procedure TfrPartsEditor.ProdSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  { (J58: a product chosen by the user: its pages, with a part of its class) }
  if Selected and not FProdListFilling then
    ProductChosen(True)
  else
    UpdateProdButtons;
end;

{ ===========================================================================
  TfrPartsEditor.ProdPartChange / FpPartChange / MdPartChange  (event handlers)
  Parameters:
    Sender: TObject - one of the three Part boxes (Properties, Footprint, 3D Model)
  Notes:
    J58: the part of the Products page is the one chosen; the other boxes, the fit, the list's Fit and Suggested columns and the terminal lists follow.
  =========================================================================== }
procedure TfrPartsEditor.ProdPartChange(Sender: TObject);
var
  Cb: TComboBox;
begin
  if FProdFilling then
    Exit;     // (being filled)
  Cb := Sender as TComboBox;
  if (Cb.ItemIndex >= 0) and (Cb.ItemIndex <= High(FProdClassParts)) then
  begin
    FProdPartID := FProdClassParts[Cb.ItemIndex];
    UpdateProdFitColumns;
    FillProdClassParts;
    FillProdLinks;
    if FootprintPageShown then
      FillFpTerminals(0);
    if ModelPageShown then
      FillMdTerminals(0);
    UpdateProdButtons;
    Changed;
  end;
end;

procedure TfrPartsEditor.FpPartChange(Sender: TObject);
begin
  ProdPartChange(Sender);
end;

procedure TfrPartsEditor.MdPartChange(Sender: TObject);
begin
  ProdPartChange(Sender);
end;

procedure TfrPartsEditor.ProdRatAddClick(Sender: TObject);
begin
  CmdAddProdRating;
end;

procedure TfrPartsEditor.ProdRatEditClick(Sender: TObject);
begin
  CmdProdRatingProperties;
end;

procedure TfrPartsEditor.ProdRatDeleteClick(Sender: TObject);
begin
  CmdDeleteProdRating;
end;

procedure TfrPartsEditor.ProdRatSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateProdButtons;
end;

{ ===========================================================================
  TfrPartsEditor.ObjSwitchClick / SwitchChanged  (procedures)
  Notes:
    Poles and Contacts...: the dialog (Fswitching) for the part shown on the Objects page. Each change it makes goes straight to the file; SwitchChanged shows it in the tree, the part
    list (revision) and the rest.
  =========================================================================== }
procedure TfrPartsEditor.ObjSwitchClick(Sender: TObject);
var
  Dlg: TfrmSwitching;
begin
  if (FLib = nil) or (CurrentObjPartID = 0) then
    Exit;
  Dlg := TfrmSwitching.Create(Self);
  try
    Dlg.Setup(FLib, CurrentObjPartID);
    Dlg.OnChanged := @SwitchChanged;
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

procedure TfrPartsEditor.SwitchChanged(Sender: TObject);
var
  PartID: Int64;
begin
  PartID := CurrentObjPartID;
  Refresh(SelectedPartID);
  FillObjParts(PartID);
  FillObjects(0);
  Changed;
end;

procedure TfrPartsEditor.ObjAddClick(Sender: TObject);
begin
  CmdAddObject;
end;

procedure TfrPartsEditor.ObjEditClick(Sender: TObject);
begin
  CmdObjectProperties;
end;

procedure TfrPartsEditor.ObjDeleteClick(Sender: TObject);
begin
  CmdDeleteObject;
end;

procedure TfrPartsEditor.ObjDblClick(Sender: TObject);
begin
  CmdObjectProperties;
end;

procedure TfrPartsEditor.ObjChange(Sender: TObject; Node: TTreeNode);
begin
  UpdateObjButtons;
end;

procedure TfrPartsEditor.RatAddClick(Sender: TObject);
begin
  CmdAddRating;
end;

procedure TfrPartsEditor.RatEditClick(Sender: TObject);
begin
  CmdRatingProperties;
end;

procedure TfrPartsEditor.RatDeleteClick(Sender: TObject);
begin
  CmdDeleteRating;
end;

procedure TfrPartsEditor.RatDblClick(Sender: TObject);
begin
  CmdRatingProperties;
end;

procedure TfrPartsEditor.RatSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateRatButtons;
end;

procedure TfrPartsEditor.AddClick(Sender: TObject);
begin
  CmdAdd;
end;

procedure TfrPartsEditor.EditClick(Sender: TObject);
begin
  CmdProperties;
end;

procedure TfrPartsEditor.DuplicateClick(Sender: TObject);
begin
  CmdDuplicate;
end;

procedure TfrPartsEditor.DeleteClick(Sender: TObject);
begin
  CmdDelete;
end;

procedure TfrPartsEditor.LibApplyClick(Sender: TObject);
begin
  if (FLib <> nil) and (not ApplyLibraryInfo(edLibName.Text, edLibDesc.Text, edLibAuthor.Text)) then
    ShowError(FLastError);
end;

procedure TfrPartsEditor.PartsDblClick(Sender: TObject);
begin
  CmdProperties;
end;

procedure TfrPartsEditor.PartsSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateButtons;
  { the pages on the right show the part chosen in this list }
  FillObjects(0);
  FillRatings(0);
  FillValues(-1);
  FillSymbols(0);
  FillFootprints(0);
  FillModels(0);
  { (J58: the Products page follows: the part's preferred product, else one suggested for it, else the first of its class) }
  if Selected and (FLib <> nil) then
    FollowPart(SelectedPartID);
end;

{ ===========================================================================
  TfrPartsEditor.SelectPartByID  (procedure)
  Parameters:
    Id: Int64 - the part to choose in the list of parts
  Notes:
    Does nothing when the list has no such part. The pages on the right follow.
  =========================================================================== }
procedure TfrPartsEditor.ShowProductsOf(PartID: Int64);
begin
  ShowPage('products');
  FollowPart(PartID);
end;

procedure TfrPartsEditor.SelectPartByID(Id: Int64);
var
  i: Integer;
begin
  for i := 0 to lvParts.Items.Count - 1 do
    if PtrInt(lvParts.Items[i].Data) = Id then
    begin
      lvParts.Selected := lvParts.Items[i];
      lvParts.Items[i].MakeVisible(False);
      UpdateButtons;
      FillObjects(0);
      FillRatings(0);
      FillValues(-1);
      FillSymbols(0);
      FillFootprints(0);
      FillModels(0);
      Exit;
    end;
end;

function TfrPartsEditor.SelectedPartName: String;
begin
  Result := '';
  if lvParts.Selected <> nil then
    Result := lvParts.Selected.Caption;
end;

{ the Parts page (the list of parts with the pages of the chosen part) is the one shown }
function TfrPartsEditor.OnPartsPage: Boolean;
begin
  Result := pcEditor.ActivePage = tsParts;
end;

{ ============================================================================ J58: the Products page: the chosen product's Properties, its parts }

{ ===========================================================================
  VerdictText  (function)
  Parameters:
    const F: TProductInfo - a product with its verdict for a part (TPartsLibrary.Products)
  Returns:
    String - 'fits', 'fits, oversized', 'no requirements' or 'does not fit: 2 undersized, 1 missing'
  =========================================================================== }
function VerdictText(const F: TProductInfo): String;

  procedure Add(N: Integer; const What: String; var S: String);
  begin
    if N > 0 then
    begin
      if S <> '' then
        S := S + ', ';
      S := S + IntToStr(N) + ' ' + What;
    end;
  end;

var
  T: String;
begin
  if F.Verdict = 'fits' then
    Result := rsFits2
  else if F.Verdict = 'fits_oversized' then
    Result := rsFitsOversized2
  else if F.Verdict = 'no_requirements' then
    Result := rsNoRequirements2
  else
  begin
    T := '';
    Add(F.Undersized, rsUndersized2, T);
    Add(F.Missing, rsMissing2, T);
    Add(F.Mismatch, rsMismatch, T);
    Result := Format(rsDoesNotFit2, [T]);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FitTextFor  (function)
  Parameters:
    PartID, ProductID: Int64 - a part and a product
  Returns:
    String - how the product fits the part ('' with no part; '(other class)' when the product is not of the part's class)
  =========================================================================== }
function TfrPartsEditor.FitTextFor(PartID, ProductID: Int64): String;
var
  Prods: TProductInfoArray;
  i: Integer;
begin
  Result := '';
  if (FLib = nil) or (PartID = 0) or (FLib.PartIndexOfID(PartID) < 0) then
    Exit;     // (no part)
  Result := rsOtherClass;
  Prods := FLib.Products(PartID);
  for i := 0 to High(Prods) do
    if Prods[i].ID = ProductID then
      Result := VerdictText(Prods[i]);
end;

{ ===========================================================================
  TfrPartsEditor.ProductChosen  (procedure)
  Parameters:
    APickPart: Boolean - the user chose the product: when the page's part is not of its class, a part of its class is taken (the one that prefers the product,
      else one it is suggested for, else the first)
  Notes:
    The chosen product's pages: the property boxes, the parts of its class (the three Part boxes and the list of linked parts), the fit, its ratings, and
    its footprints or 3D models when that tab is shown. A new product or a copy being filled in is given up.
  =========================================================================== }
procedure TfrPartsEditor.ProductChosen(APickPart: Boolean);
var
  Pi, k, St, Best: Integer;
  Cls: Int64;
begin
  if FProdMode <> 0 then
  begin
    FProdMode := 0;
    lbProdMode.Caption := '';
  end;
  FProdDirty := False;
  FFpProductID := SelectedProductID;
  Pi := ProductIndexOfID(FFpProductID);
  if APickPart and (Pi >= 0) and (FLib <> nil) then
  begin
    Cls := FProducts[Pi].ClassID;
    if (CurrentProdPartID = 0) or (FLib.Parts[FLib.PartIndexOfID(CurrentProdPartID)].ClassID <> Cls) then
    begin
      FProdPartID := 0;
      Best := -2;
      for k := 0 to FLib.PartCount - 1 do
        if FLib.Parts[k].ClassID = Cls then
        begin
          St := FLib.SuggestionState(FLib.Parts[k].ID, FFpProductID);
          if St > Best then
          begin
            Best := St;
            FProdPartID := FLib.Parts[k].ID;
          end;
        end;
      UpdateProdFitColumns;
    end;
  end;
  FillProdFields;
  FillProdClassParts;
  FillProdLinks;
  FillProdRatings(0);
  if FootprintPageShown then
    FillFootprints(0);
  if ModelPageShown then
    FillModels(0);
  UpdateProdButtons;
end;

{ ===========================================================================
  TfrPartsEditor.FillProdClasses / SetProdClassBox / ProdFieldClassID  (class box)
  Notes:
    The Class box lists the classes that are not abstract (path from the root, sorted), as the Product dialog did.
  =========================================================================== }
procedure TfrPartsEditor.FillProdClasses;
var
  i, j, At, Guard: Integer;
  List: TStringList;
  Path: String;
begin
  FProdFilling := True;
  List := TStringList.Create;
  try
    cbProdClass.Items.Clear;
    SetLength(FProdClassIDs, 0);
    if FLib <> nil then
    begin
      for i := 0 to FLib.ClassCount - 1 do
        if not FLib.Classes[i].Abstract then
        begin
          Path := FLib.Classes[i].Name;
          At := i;
          Guard := 0;
          while (FLib.Classes[At].ParentID <> 0) and (Guard < 100) do
          begin
            j := FLib.ClassIndexOfID(FLib.Classes[At].ParentID);
            if j < 0 then
              Break;
            At := j;
            Path := FLib.Classes[At].Name + ' > ' + Path;
            Inc(Guard);
          end;
          List.AddObject(Path, TObject(PtrInt(FLib.Classes[i].ID)));
        end;
      List.Sort;
      SetLength(FProdClassIDs, List.Count);
      for i := 0 to List.Count - 1 do
      begin
        cbProdClass.Items.Add(List[i]);
        FProdClassIDs[i] := PtrInt(List.Objects[i]);
      end;
    end;
  finally
    List.Free;
    FProdFilling := False;
  end;
end;

procedure TfrPartsEditor.SetProdClassBox(ClassID: Int64);
var
  i: Integer;
begin
  cbProdClass.ItemIndex := -1;
  for i := 0 to High(FProdClassIDs) do
    if FProdClassIDs[i] = ClassID then
      cbProdClass.ItemIndex := i;
  if (cbProdClass.ItemIndex < 0) and (cbProdClass.Items.Count > 0) then
    cbProdClass.ItemIndex := 0;
end;

function TfrPartsEditor.ProdFieldClassID: Int64;
begin
  Result := 0;
  if (cbProdClass.ItemIndex >= 0) and (cbProdClass.ItemIndex <= High(FProdClassIDs)) then
    Result := FProdClassIDs[cbProdClass.ItemIndex];
end;

{ ===========================================================================
  TfrPartsEditor.FillProdFields  (procedure)
  Notes:
    The property boxes show the chosen product (empty without one); a new product or a copy being filled in keeps what was typed.
  =========================================================================== }
procedure TfrPartsEditor.FillProdFields;
var
  Pi: Integer;
begin
  if FProdMode <> 0 then
    Exit;     // (a new product or a copy is being filled in: what was typed stays)
  if cbProdClass.Items.Count = 0 then
    FillProdClasses;
  Pi := ProductIndexOfID(SelectedProductID);
  FProdFilling := True;
  try
    if Pi >= 0 then
    begin
      edProdManufacturer.Text := FProducts[Pi].Manufacturer;
      edProdMPN.Text := FProducts[Pi].MPN;
      edProdSeries.Text := FProducts[Pi].Series;
      edProdDescription.Text := FProducts[Pi].Description;
      cbProdStatus.ItemIndex := cbProdStatus.Items.IndexOf(FProducts[Pi].Status);
      SetProdClassBox(FProducts[Pi].ClassID);
      FillProdMounting(FProducts[Pi].ID);
    end
    else
    begin
      edProdManufacturer.Text := '';
      edProdMPN.Text := '';
      edProdSeries.Text := '';
      edProdDescription.Text := '';
      cbProdStatus.ItemIndex := -1;
      cbProdClass.ItemIndex := -1;
      FillProdMounting(0);
    end;
  finally
    FProdFilling := False;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FillMountChoices  (procedure)
  Notes:
    J70. The mounting types (the check list) and the form factors (the box: none first) of the open library; none in a file older than version 5.
  =========================================================================== }
procedure TfrPartsEditor.FillMountChoices;
var
  L: TMountingInfoArray;
  i: Integer;
begin
  clbProdMounting.Items.Clear;
  cbProdFormFactor.Items.Clear;
  SetLength(FMountIDs, 0);
  SetLength(FFormIDs, 1);
  FFormIDs[0] := 0;
  cbProdFormFactor.Items.Add(rsNoFormFactor);
  if FLib <> nil then
  begin
    L := FLib.MountingTypes;
    SetLength(FMountIDs, Length(L));
    for i := 0 to High(L) do
    begin
      FMountIDs[i] := L[i].ID;
      clbProdMounting.Items.Add(L[i].Name);
    end;
    L := FLib.FormFactors;
    SetLength(FFormIDs, Length(L) + 1);
    for i := 0 to High(L) do
    begin
      FFormIDs[i + 1] := L[i].ID;
      cbProdFormFactor.Items.Add(L[i].Name);
    end;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FillProdMounting  (procedure)
  Parameters:
    ProductID: Int64 - the product shown (0: none, the boxes emptied)
  Notes:
    J70. Its mounting types checked, its form factor chosen, the bases it plugs into listed.
  =========================================================================== }
procedure TfrPartsEditor.FillProdMounting(ProductID: Int64);
var
  M: TInt64DynArray;
  i, k: Integer;
  F: Int64;
begin
  if clbProdMounting.Items.Count <> Length(FMountIDs) then
    FillMountChoices;
  if (clbProdMounting.Items.Count = 0) and (FLib <> nil) then
    FillMountChoices;
  SetLength(M, 0);
  F := 0;
  SetLength(FProdBases, 0);
  if (FLib <> nil) and (ProductID <> 0) then
  begin
    M := FLib.ProductMountings(ProductID);
    F := FLib.ProductFormFactor(ProductID);
    FProdBases := FLib.ProductBases(ProductID);
  end;
  for i := 0 to clbProdMounting.Items.Count - 1 do
  begin
    clbProdMounting.Checked[i] := False;
    for k := 0 to High(M) do
      if M[k] = FMountIDs[i] then
        clbProdMounting.Checked[i] := True;
  end;
  cbProdFormFactor.ItemIndex := 0;
  for i := 1 to High(FFormIDs) do
    if FFormIDs[i] = F then
      cbProdFormFactor.ItemIndex := i;
  lstProdBases.Items.Clear;
  for i := 0 to High(FProdBases) do
    if FProdBases[i].Qty > 1 then
      lstProdBases.Items.Add(FProdBases[i].MPN + ' x' + IntToStr(FProdBases[i].Qty))
    else
      lstProdBases.Items.Add(FProdBases[i].MPN);
end;

function TfrPartsEditor.ChosenMountings: TInt64DynArray;
var
  i: Integer;
begin
  SetLength(Result, 0);
  for i := 0 to clbProdMounting.Items.Count - 1 do
    if clbProdMounting.Checked[i] and (i <= High(FMountIDs)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FMountIDs[i];
    end;
end;

function TfrPartsEditor.ChosenFormFactor: Int64;
begin
  Result := 0;
  if (cbProdFormFactor.ItemIndex > 0) and (cbProdFormFactor.ItemIndex <= High(FFormIDs)) then
    Result := FFormIDs[cbProdFormFactor.ItemIndex];
end;

{ ===========================================================================
  TfrPartsEditor.ProdBaseAddClick / ProdBaseRemoveClick / ProdBaseSelect  (procedures)
  Notes:
    J70. Add Base... chooses another product of the library the chosen one plugs into (a relay into its socket); Remove Base takes the chosen one off
    (a footprint drawn on it becomes one of the product alone). Each is one undo step and is stored at once (not with Apply).
  =========================================================================== }
procedure TfrPartsEditor.ProdBaseAddClick(Sender: TObject);
var
  Dlg: TfrmProdPick;
  Id, P: Int64;
begin
  P := SelectedProductID;
  if (FLib <> nil) and (P <> 0) then
  begin
    Dlg := TfrmProdPick.Create(Self);
    try
      Id := Dlg.Pick(rsChooseBase, FLib.ProductRows, P);
    finally
      Dlg.Free;
    end;
    if Id <> 0 then
    begin
      try
        FLib.NextUndoName := rsAddBase;
        FLib.SetProductBase(P, Id, 1);
      except
        on E: EPartsError do
          ShowError(E.Message);
      end;
      FillProdMounting(P);
      FillFootprints(0);
      UpdateProdButtons;
      Changed;
    end;
  end;
end;

procedure TfrPartsEditor.ProdBaseRemoveClick(Sender: TObject);
var
  P: Int64;
  i: Integer;
begin
  P := SelectedProductID;
  i := lstProdBases.ItemIndex;
  if (FLib <> nil) and (P <> 0) and (i >= 0) and (i <= High(FProdBases)) then
  begin
    try
      FLib.NextUndoName := rsRemoveBase;
      FLib.DeleteProductBase(P, FProdBases[i].BaseID);
    except
      on E: EPartsError do
        ShowError(E.Message);
    end;
    FillProdMounting(P);
    FillFootprints(0);
    UpdateProdButtons;
    Changed;
  end;
end;

procedure TfrPartsEditor.ProdBaseSelect(Sender: TObject);
begin
  UpdateProdButtons;
end;

{ ===========================================================================
  TfrPartsEditor.ProdMountingCheck / ProdFormFactorChange  (procedures)
  Notes:
    J70. The Mounting tab: a mounting type checked or unchecked, or another form factor, is stored for the chosen product at once (one undo step).
  =========================================================================== }
procedure TfrPartsEditor.ProdMountingCheck(Sender: TObject);
var
  P: Int64;
begin
  P := SelectedProductID;
  if (not FProdFilling) and (FLib <> nil) and (P <> 0) and (FProdMode = 0) then
  begin
    try
      FLib.NextUndoName := rsProductMounting;
      FLib.SetProductMountings(P, ChosenMountings);
    except
      on E: EPartsError do
        ShowError(E.Message);
    end;
    FProdFilling := True;
    try
      FillProdMounting(P);
    finally
      FProdFilling := False;
    end;
    Changed;
  end;
end;

procedure TfrPartsEditor.ProdFormFactorChange(Sender: TObject);
var
  P: Int64;
begin
  P := SelectedProductID;
  if (not FProdFilling) and (FLib <> nil) and (P <> 0) and (FProdMode = 0) then
  begin
    try
      FLib.NextUndoName := rsProductFormFactor;
      FLib.SetProductFormFactor(P, ChosenFormFactor);
    except
      on E: EPartsError do
        ShowError(E.Message);
    end;
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FillFpMount  (procedure)
  Notes:
    J70. The Fitted on box: the product alone, then the bases the product plugs into; the chosen footprint's base chosen (dimmed without a footprint or a base).
  =========================================================================== }
procedure TfrPartsEditor.FillFpMount;
var
  B: TProductBaseInfoArray;
  i, Row: Integer;
  Want: Int64;
begin
  FFpMountFilling := True;
  try
    cbFpMount.Items.Clear;
    SetLength(FFpMountIDs, 1);
    FFpMountIDs[0] := 0;
    cbFpMount.Items.Add(rsProductAlone);
    SetLength(B, 0);
    if (FLib <> nil) and (FFpProductID <> 0) then
      B := FLib.ProductBases(FFpProductID);
    SetLength(FFpMountIDs, Length(B) + 1);
    for i := 0 to High(B) do
    begin
      FFpMountIDs[i + 1] := B[i].BaseID;
      cbFpMount.Items.Add(B[i].MPN);
    end;
    Row := SelectedFootprintRow;
    Want := 0;
    if Row >= 0 then
      Want := FFootprints[Row].MountProductID;
    cbFpMount.ItemIndex := 0;
    for i := 1 to High(FFpMountIDs) do
      if FFpMountIDs[i] = Want then
        cbFpMount.ItemIndex := i;
    cbFpMount.Enabled := (Row >= 0) and ((Length(B) > 0) or (Want <> 0));
  finally
    FFpMountFilling := False;
  end;
end;

{ the base chosen in Fitted on: stored for the chosen footprint (one undo step) }
procedure TfrPartsEditor.FpMountChange(Sender: TObject);
var
  Id: Int64;
begin
  Id := SelectedFootprintID;
  if (not FFpMountFilling) and (FLib <> nil) and (Id <> 0) and (cbFpMount.ItemIndex >= 0) and (cbFpMount.ItemIndex <= High(FFpMountIDs)) then
  begin
    try
      FLib.NextUndoName := rsFootprintFittedOn;
      FLib.SetOutlineMount(Id, FFpMountIDs[cbFpMount.ItemIndex]);
    except
      on E: EPartsError do
        ShowError(E.Message);
    end;
    FillFootprints(Id);
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FillProdClassParts  (procedure)
  Notes:
    The three Part boxes (Properties, Footprint, 3D Model) list the parts of the chosen product's class; the page's part is chosen in them; the fit line
    says how the product fits it.
  =========================================================================== }
procedure TfrPartsEditor.FillProdClassParts;
var
  i, Pi, At: Integer;
  Cls: Int64;
  Names: TStringList;
begin
  SetLength(FProdClassParts, 0);
  Names := TStringList.Create;
  FProdFilling := True;
  try
    At := -1;
    Pi := ProductIndexOfID(SelectedProductID);
    if (FLib <> nil) and (Pi >= 0) then
    begin
      Cls := FProducts[Pi].ClassID;
      for i := 0 to FLib.PartCount - 1 do
        if FLib.Parts[i].ClassID = Cls then
        begin
          SetLength(FProdClassParts, Length(FProdClassParts) + 1);
          FProdClassParts[High(FProdClassParts)] := FLib.Parts[i].ID;
          Names.Add(FLib.Parts[i].Name);
          if FLib.Parts[i].ID = FProdPartID then
            At := High(FProdClassParts);
        end;
    end;
    cbProdPart.Items.Assign(Names);
    cbFpPart.Items.Assign(Names);
    cbMdPart.Items.Assign(Names);
    cbProdPart.ItemIndex := At;
    cbFpPart.ItemIndex := At;
    cbMdPart.ItemIndex := At;
  finally
    FProdFilling := False;
    Names.Free;
  end;
  if (At >= 0) and (SelectedProductID <> 0) then
    lbProdFit.Caption := FitTextFor(FProdPartID, SelectedProductID)
  else
    lbProdFit.Caption := '';
end;

{ ===========================================================================
  TfrPartsEditor.FillProdLinks  (procedure)
  Notes:
    The parts of the chosen product's class it is suggested for (one may prefer it), with how it fits each.
  =========================================================================== }
procedure TfrPartsEditor.FillProdLinks;
var
  k, St: Integer;
  It, Chosen: TListItem;
begin
  SetLength(FProdLinkParts, 0);
  Chosen := nil;
  lvProdLinks.Items.BeginUpdate;
  try
    lvProdLinks.Items.Clear;
    if (FLib <> nil) and (SelectedProductID <> 0) then
      for k := 0 to FLib.PartCount - 1 do
      begin
        St := FLib.SuggestionState(FLib.Parts[k].ID, SelectedProductID);
        if St >= 0 then
        begin
          SetLength(FProdLinkParts, Length(FProdLinkParts) + 1);
          FProdLinkParts[High(FProdLinkParts)] := FLib.Parts[k].ID;
          It := lvProdLinks.Items.Add;
          It.Caption := FLib.Parts[k].Name;
          if St = 1 then
            It.SubItems.Add(rsLinkPreferred)
          else
            It.SubItems.Add(rsLinkSuggested);
          It.SubItems.Add(FitTextFor(FLib.Parts[k].ID, SelectedProductID));
          It.SubItems.Add(FLib.Parts[k].Description);
          It.Data := Pointer(PtrInt(High(FProdLinkParts)));
          if FLib.Parts[k].ID = FProdPartID then
            Chosen := It;
        end;
      end;
  finally
    lvProdLinks.Items.EndUpdate;
  end;
  FProdFilling := True;
  try
    lvProdLinks.Selected := Chosen;
  finally
    FProdFilling := False;
  end;
end;

{ a linked part chosen in the list: it becomes the page's part }
procedure TfrPartsEditor.ProdLinkSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  k: Integer;
begin
  if Selected and (not FProdFilling) and (Item <> nil) then
  begin
    k := PtrInt(Item.Data);
    if (k >= 0) and (k <= High(FProdLinkParts)) and (FProdLinkParts[k] <> FProdPartID) then
    begin
      FProdPartID := FProdLinkParts[k];
      UpdateProdFitColumns;
      FillProdClassParts;
      if FootprintPageShown then
        FillFpTerminals(0);
      if ModelPageShown then
        FillMdTerminals(0);
    end;
  end;
  UpdateProdButtons;
end;

{ ===========================================================================
  TfrPartsEditor.ProdUnlinkClick  (event handler)
  Parameters:
    Sender: TObject - Remove Link
  Notes:
    The product is no longer suggested for the part chosen in the list of linked parts.
  =========================================================================== }
procedure TfrPartsEditor.ProdUnlinkClick(Sender: TObject);
var
  k: Integer;
begin
  if lvProdLinks.Selected <> nil then
  begin
    k := PtrInt(lvProdLinks.Selected.Data);
    if (k >= 0) and (k <= High(FProdLinkParts)) then
    begin
      FProdPartID := FProdLinkParts[k];
      if not SuggestProductFor(SelectedProductID, -1) then
        ShowError(FLastError);
    end;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.UpdateProdFitColumns  (procedure)
  Notes:
    The Fit and Suggested columns of the list of products, for the page's part (the rows stay where they are).
  =========================================================================== }
procedure TfrPartsEditor.UpdateProdFitColumns;
var
  k, i, S: Integer;
  Sug: String;
begin
  SetLength(FProdFit, 0);
  if (FLib <> nil) and (CurrentProdPartID <> 0) then
    FProdFit := FLib.Products(CurrentProdPartID);
  lvProducts.Items.BeginUpdate;
  try
    for k := 0 to lvProducts.Items.Count - 1 do
    begin
      i := PtrInt(lvProducts.Items[k].Data);
      if (i >= 0) and (i <= High(FProducts)) and (lvProducts.Items[k].SubItems.Count >= 7) then
      begin
        lvProducts.Items[k].SubItems[5] := FitText(FProducts[i]);
        Sug := '';
        if CurrentProdPartID <> 0 then
        begin
          S := FLib.SuggestionState(CurrentProdPartID, FProducts[i].ID);
          if S = 0 then
            Sug := 'suggested'
          else if S = 1 then
            Sug := 'preferred';
        end;
        lvProducts.Items[k].SubItems[6] := Sug;
      end;
    end;
  finally
    lvProducts.Items.EndUpdate;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.OnProductsPage / SetProdPart / FollowPart / ProdPartName  (the part of the Products page)
  Notes:
    SetProdPart: the part to judge the products against (the list's Fit and Suggested columns, the Part boxes). FollowPart (a part chosen on the Parts
    page): it becomes the page's part and its preferred product (else one suggested for it, else the first of its class) is chosen.
  =========================================================================== }
function TfrPartsEditor.OnProductsPage: Boolean;
begin
  Result := pcEditor.ActivePage = tsProducts;
end;

procedure TfrPartsEditor.SetProdPart(PartID: Int64);
begin
  FProdPartID := PartID;
  FillProducts(0);
end;

procedure TfrPartsEditor.FollowPart(PartID: Int64);
var
  Prods: TProductInfoArray;
  k: Integer;
begin
  if FLib = nil then
    Exit;     // (no library)
  FProdPartID := PartID;
  Prods := FLib.Products(PartID);
  k := DefaultProductIndex(PartID, Prods);
  if k >= 0 then
    FillProducts(Prods[k].ID)
  else
    FillProducts(0);
end;

function TfrPartsEditor.ProdPartName: String;
begin
  Result := '';
  if CurrentProdPartID <> 0 then
    Result := FLib.Parts[FLib.PartIndexOfID(CurrentProdPartID)].Name;
end;

{ ===========================================================================
  TfrPartsEditor.PartProducts / PartProductIndex / SelectPartProduct  (functions)
  Notes:
    The products of the class of the page's part, the ones that fit first (TPartsLibrary.Products); which of them is chosen (-1 none); choosing one of them
    by its place.
  =========================================================================== }
function TfrPartsEditor.PartProducts: TProductInfoArray;
begin
  SetLength(Result, 0);
  if CurrentProdPartID <> 0 then
    Result := FLib.Products(CurrentProdPartID);
end;

function TfrPartsEditor.PartProductIndex: Integer;
var
  Prods: TProductInfoArray;
  k: Integer;
begin
  Result := -1;
  Prods := PartProducts;
  for k := 0 to High(Prods) do
    if Prods[k].ID = SelectedProductID then
      Result := k;
end;

procedure TfrPartsEditor.SelectPartProduct(Index: Integer);
var
  Prods: TProductInfoArray;
begin
  Prods := PartProducts;
  if (Index >= 0) and (Index <= High(Prods)) then
    FillProducts(Prods[Index].ID);
end;

{ ============================================================================ B9c: the Footprint page }

{ ===========================================================================
  TfrPartsEditor.FillFootprints  (procedure)
  Parameters:
    WantOutlineID: Int64 - the footprint to choose afterwards; 0 keeps the one chosen now (or the first)
  Notes:
    The products are those of the chosen part's class (TPartsLibrary.Products: with their verdicts for the part, the ones that fit first); the product chosen
    stays chosen while it is one of them. Without a part, or a class without products, the page says what to do.
  =========================================================================== }
procedure TfrPartsEditor.FillFootprints(WantOutlineID: Int64);
var
  i, Chosen: Integer;
  It, ChosenIt: TListItem;
  FS: TFormatSettings;
  Bases: TProductBaseInfoArray;

  { (J70) the part number of the base a footprint is drawn on ('' the product alone) }
  function BaseName(BaseID: Int64): String;
  var
    k: Integer;
  begin
    Result := '';
    for k := 0 to High(Bases) do
      if Bases[k].BaseID = BaseID then
        Result := Bases[k].MPN;
    if (Result = '') and (BaseID <> 0) then
      Result := '#' + IntToStr(BaseID);
  end;

begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if WantOutlineID = 0 then
    WantOutlineID := SelectedFootprintID;
  SetLength(FFootprints, 0);
  { (J58: the product chosen in the list of products) }
  FFpProductID := SelectedProductID;
  if (FLib <> nil) and (FFpProductID <> 0) then
    Chosen := 0
  else
    Chosen := -1;
  ChosenIt := nil;
  lvFootprints.Items.BeginUpdate;
  try
    lvFootprints.Items.Clear;
    if Chosen >= 0 then
    begin
      FFootprints := FLib.Outlines(FFpProductID);
      Bases := FLib.ProductBases(FFpProductID);
      for i := 0 to High(FFootprints) do
      begin
        It := lvFootprints.Items.Add;
        It.Caption := FFootprints[i].Name;
        It.SubItems.Add(FormatFloat('0.##', FFootprints[i].Width, FS) + ' x ' + FormatFloat('0.##', FFootprints[i].Height, FS));
        It.SubItems.Add(IntToStr(FFootprints[i].TerminalCount));
        It.SubItems.Add(BaseName(FFootprints[i].MountProductID));
        It.Data := Pointer(PtrInt(i));
        if (FFootprints[i].OutlineID = WantOutlineID) or (ChosenIt = nil) then
          ChosenIt := It;
      end;
    end;
  finally
    lvFootprints.Items.EndUpdate;
  end;
  lvFootprints.Selected := ChosenIt;
  if Chosen < 0 then
    lbFpInfo.Caption := rsFpNoProduct
  else if Length(FFootprints) = 0 then
    lbFpInfo.Caption := rsFpNoFootprints
  else
    lbFpInfo.Caption := Format(rsFpCount, [Length(FFootprints)]);
  ShowFpPreview;
  FillFpMount;
  UpdateFpButtons;
end;

{ ===========================================================================
  TfrPartsEditor.ShowFpPreview  (procedure)
  Notes:
    The chosen footprint's drawing in the paint box (an empty box without one; a small footprint drawn large), its circles as snap points, the terminals
    with their places on it.
  =========================================================================== }
procedure TfrPartsEditor.ShowFpPreview;
var
  Id: Int64;
  Xml: String;
begin
  if FFpPreview = nil then
    FFpPreview := TSymbolPreview.Create;
  FFpPreview.Clear;
  FFpPreview.MaxZoom := 40;
  Id := SelectedFootprintID;
  Xml := '';
  if (Id <> 0) and (FLib <> nil) then
  begin
    Xml := FLib.OutlineDrawing(Id);
    FFpPreview.SetXml(Xml, FootprintRowAt(SelectedFootprintRow).Name);
  end;
  FindFpSnaps(Xml);
  FillFpTerminals(0);
  pbFootprint.Invalidate;
end;

{ ===========================================================================
  TfrPartsEditor.UpdateFpButtons  (procedure)
  Notes:
    Import needs a product; Replace, Rename and Delete a footprint; Place and the X, Y boxes a footprint and a terminal; Clear a terminal placed.
  =========================================================================== }
procedure TfrPartsEditor.UpdateFpButtons;
var
  HasFp: Boolean;
begin
  HasFp := SelectedFootprintRow >= 0;
  btnFpImport.Enabled := FpProductID <> 0;
  btnFpNew.Enabled := (FpProductID <> 0) and Assigned(FOnEditFootprint);
  btnFpEdit.Enabled := HasFp and Assigned(FOnEditFootprint);
  btnFpReplace.Enabled := HasFp;
  btnFpRename.Enabled := HasFp;
  btnFpDelete.Enabled := HasFp;
  cbFpPart.Enabled := Length(FProdClassParts) > 0;
  { (B9c2: a terminal is placed on a chosen footprint; Clear is for one placed) }
  btnFpPlace.Enabled := HasFp and (SelectedFpTermRow >= 0);
  btnFpClear.Enabled := btnFpPlace.Enabled and (edFpX.Text <> '');
  edFpX.Enabled := btnFpPlace.Enabled;
  edFpY.Enabled := btnFpPlace.Enabled;
end;

{ ===========================================================================
  TfrPartsEditor.SelectFpProduct  (function)
  Parameters:
    ProductID: Int64 - a product of the chosen part's class
  Returns:
    Boolean - True when it is in the box (it is chosen and its footprints are shown)
  =========================================================================== }
function TfrPartsEditor.SelectFpProduct(ProductID: Int64): Boolean;
begin
  Result := ProductIndexOfID(ProductID) >= 0;
  if Result then
    FillProducts(ProductID);
end;

{ ===========================================================================
  TfrPartsEditor.FpProductID  (function)
  Returns:
    Int64 - the product chosen in the list of products (0 none)
  =========================================================================== }
function TfrPartsEditor.FpProductID: Int64;
begin
  Result := SelectedProductID;
end;

{ ===========================================================================
  TfrPartsEditor.SelectedFootprintRow / SelectedFootprintID / FootprintRowAt  (functions)
  Returns:
    the chosen footprint's index in FFootprints (-1 none), its OutlineID (0 none), the footprint of an index (empty when out of range)
  =========================================================================== }
function TfrPartsEditor.SelectedFootprintRow: Integer;
begin
  Result := -1;
  if (lvFootprints.Selected <> nil) and (PtrInt(lvFootprints.Selected.Data) <= High(FFootprints)) then
    Result := PtrInt(lvFootprints.Selected.Data);
end;

function TfrPartsEditor.SelectedFootprintID: Int64;
begin
  Result := FootprintRowAt(SelectedFootprintRow).OutlineID;
end;

function TfrPartsEditor.FootprintRowAt(Row: Integer): TOutlineInfo;
begin
  Result := Default(TOutlineInfo);
  if (Row >= 0) and (Row <= High(FFootprints)) then
    Result := FFootprints[Row];
end;

{ ===========================================================================
  TfrPartsEditor.FootprintPageShown / FootprintPreviewShown  (functions)
  Returns:
    Boolean - the Footprint page is the one shown; the preview has a drawing
  =========================================================================== }
function TfrPartsEditor.FootprintPageShown: Boolean;
begin
  Result := (pcEditor.ActivePage = tsProducts) and (pcProduct.ActivePage = tsFootprint);
end;

function TfrPartsEditor.FootprintPreviewShown: Boolean;
begin
  Result := (FFpPreview <> nil) and FFpPreview.HasSymbol;
end;

{ ===========================================================================
  TfrPartsEditor.AddFootprint / ReplaceFootprint / RenameFootprint / RemoveFootprint  (functions)
  Parameters:
    the footprint (OutlineID) or, to add one, the product chosen in the box; its name, its drawing (symbol XML) and its size in millimetres
  Returns:
    Boolean - True when the library took the edit (the page is shown again, the new or changed footprint chosen, OnChanged fires); False with LastError
  =========================================================================== }
function TfrPartsEditor.AddFootprint(const AName, AXml: String; AWidthMm, AHeightMm: Double): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  Id := 0;
  if FpProductID = 0 then
    FLastError := rsFpNoProducts
  else
    try
      FLib.NextUndoName := rsFpUndoImport;
      Id := FLib.AddOutline(FpProductID, AName, AXml, AWidthMm, AHeightMm);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  if Result then
  begin
    FillFootprints(Id);
    Changed;
  end;
end;

function TfrPartsEditor.ReplaceFootprint(OutlineID: Int64; const AXml: String; AWidthMm, AHeightMm: Double): Boolean;
var
  i: Integer;
  FpName: String;
begin
  Result := False;
  FLastError := rsFpNoFootprint;
  for i := 0 to High(FFootprints) do
    if FFootprints[i].OutlineID = OutlineID then
    begin
      FpName := FFootprints[i].Name;
      FLastError := '';
    end;
  if FLastError = '' then
    try
      FLib.NextUndoName := rsFpUndoReplace;
      FLib.UpdateOutline(OutlineID, FpName, AXml, AWidthMm, AHeightMm);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  if Result then
  begin
    FillFootprints(OutlineID);
    Changed;
  end;
end;

function TfrPartsEditor.RenameFootprint(OutlineID: Int64; const AName: String): Boolean;
var
  i: Integer;
begin
  Result := False;
  FLastError := rsFpNoFootprint;
  i := 0;
  while (i <= High(FFootprints)) and (FFootprints[i].OutlineID <> OutlineID) do
    Inc(i);
  if Trim(AName) = '' then
    FLastError := rsFpNameEmpty
  else if i <= High(FFootprints) then
    try
      FLastError := '';
      FLib.NextUndoName := rsFpUndoRename;
      FLib.UpdateOutline(OutlineID, AName, FLib.OutlineDrawing(OutlineID), FFootprints[i].Width, FFootprints[i].Height);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  if Result then
  begin
    FillFootprints(OutlineID);
    Changed;
  end;
end;

function TfrPartsEditor.RemoveFootprint(OutlineID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.NextUndoName := rsFpUndoDelete;
    FLib.DeleteOutline(OutlineID);
    Result := True;
  except
    on E: EPartsError do
      FLastError := E.Message;
  end;
  if Result then
  begin
    FillFootprints(-1);
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.DxfDialog  (function)
  Parameters:
    const AFile: String - the DXF file; const AName: String - the name to start with ('' the file's name)
    out AXml, AOutName: String; out W, H: Double - the drawing, the name and the size taken
  Returns:
    Boolean - True on OK; False on Cancel or when the file cannot be read (said in a message)
  =========================================================================== }
function TfrPartsEditor.DxfDialog(const AFile, AName: String; out AXml, AOutName: String; out W, H: Double): Boolean;
var
  Dlg: TfrmDxfImport;
begin
  Result := False;
  AXml := '';
  AOutName := '';
  W := 0;
  H := 0;
  Dlg := TfrmDxfImport.Create(Self);
  try
    if not Dlg.LoadFile(AFile) then
      ShowError(Dlg.LastError)
    else
    begin
      if AName <> '' then
      begin
        Dlg.edName.Text := AName;
        Dlg.edName.Enabled := False;
      end;
      if Dlg.ShowModal = mrOK then
      begin
        AXml := Dlg.Xml;
        AOutName := Trim(Dlg.edName.Text);
        W := Dlg.WidthMm;
        H := Dlg.HeightMm;
        Result := True;
      end;
    end;
  finally
    Dlg.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdFpImport / CmdFpReplace / CmdFpRename / CmdFpDelete  (procedures)
  Notes:
    Import and Replace ask for a DXF file, then show it (Import DXF dialog: layers, units, what is skipped); Rename asks for the name; Delete asks first (the
    footprint's terminal places go with it). A refusal of the library is shown.
  =========================================================================== }
procedure TfrPartsEditor.CmdFpImport;
var
  Od: TOpenDialog;
  Xml, Nm: String;
  W, H: Double;
begin
  if FpProductID <> 0 then
  begin
    Od := TOpenDialog.Create(Self);
    try
      Od.Title := rsFpOpenDxf;
      Od.Filter := rsFpDxfFilter;
      Od.Options := [ofPathMustExist, ofFileMustExist, ofEnableSizing, ofViewDetail];
      if Od.Execute and DxfDialog(Od.FileName, '', Xml, Nm, W, H) then
        if not AddFootprint(Nm, Xml, W, H) then
          ShowError(FLastError);
    finally
      Od.Free;
    end;
  end;
end;

procedure TfrPartsEditor.CmdFpReplace;
var
  Od: TOpenDialog;
  Xml, Nm: String;
  W, H: Double;
  Id: Int64;
begin
  Id := SelectedFootprintID;
  if Id <> 0 then
  begin
    Od := TOpenDialog.Create(Self);
    try
      Od.Title := rsFpOpenDxf;
      Od.Filter := rsFpDxfFilter;
      Od.Options := [ofPathMustExist, ofFileMustExist, ofEnableSizing, ofViewDetail];
      if Od.Execute and DxfDialog(Od.FileName, FootprintRowAt(SelectedFootprintRow).Name, Xml, Nm, W, H) then
        if not ReplaceFootprint(Id, Xml, W, H) then
          ShowError(FLastError);
    finally
      Od.Free;
    end;
  end;
end;

procedure TfrPartsEditor.CmdFpRename;
var
  Nm: String;
  Id: Int64;
begin
  Id := SelectedFootprintID;
  if Id <> 0 then
  begin
    Nm := FootprintRowAt(SelectedFootprintRow).Name;
    if InputQuery(rsFpRename, rsFpRenameAsk, Nm) and (Nm <> FootprintRowAt(SelectedFootprintRow).Name) then
      if not RenameFootprint(Id, Nm) then
        ShowError(FLastError);
  end;
end;

procedure TfrPartsEditor.CmdFpDelete;
var
  Row: Integer;
  Msg: String;
begin
  Row := SelectedFootprintRow;
  if Row >= 0 then
  begin
    if FFootprints[Row].TerminalCount > 0 then
      Msg := Format(rsFpDeleteAskTerms, [FFootprints[Row].Name, FFootprints[Row].TerminalCount])
    else
      Msg := Format(rsFpDeleteAsk, [FFootprints[Row].Name]);
    if FNoConfirm or (MessageDlg(rsFpDelete, Msg, mtConfirmation, [mbYes, mbNo], 0) = mrYes) then
      if not RemoveFootprint(FFootprints[Row].OutlineID) then
        ShowError(FLastError);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.Fp...  (event handlers of the Footprint page)
  Parameters:
    Sender: TObject - the control; the others as the events give them
  Notes:
    F2 in the list renames, Del deletes; a product chosen shows its footprints; a footprint chosen is drawn.
  =========================================================================== }

procedure TfrPartsEditor.FpSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  ShowFpPreview;
  FillFpMount;
  UpdateFpButtons;
end;

procedure TfrPartsEditor.FpPaint(Sender: TObject);
var
  i: Integer;
  X, Y: Double;
  P: TPoint;
  C: TCanvas;
  Chosen: Boolean;
  Txt: String;
begin
  C := pbFootprint.Canvas;
  if FFpPreview <> nil then
    FFpPreview.Paint(C, pbFootprint.ClientRect)
  else
  begin
    C.Brush.Color := clWhite;
    C.FillRect(pbFootprint.ClientRect);
  end;
  { (B9c2: the terminals placed, the chosen one larger and filled) }
  if (FFpPreview <> nil) and (FFpPreview.Zoom > 0) then
    for i := 0 to High(FFpTerms) do
      if FpTermPlace(FFpTerms[i].ID, X, Y) and FFpPreview.MmToPixel(X, Y, P) then
      begin
        Chosen := FFpTerms[i].ID = FFpTermID;
        C.Pen.Width := 2;
        if Chosen then
        begin
          C.Pen.Color := clHighlight;
          C.Brush.Color := clHighlight;
          C.Ellipse(P.X - 6, P.Y - 6, P.X + 7, P.Y + 7);
        end
        else
        begin
          C.Pen.Color := clRed;
          C.Brush.Style := bsClear;
          C.Ellipse(P.X - 4, P.Y - 4, P.X + 5, P.Y + 5);
        end;
        C.Pen.Width := 1;
        C.Brush.Style := bsClear;
        C.Font.Color := C.Pen.Color;
        Txt := FFpTerms[i].Designator;
        if Txt = '' then
          Txt := FFpTerms[i].Name;
        C.TextOut(P.X + 8, P.Y - 8 - C.TextHeight(Txt), Txt);
        C.Brush.Style := bsSolid;
      end;
end;

procedure TfrPartsEditor.FpKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_F2) and (Shift = []) then
  begin
    Key := 0;
    CmdFpRename;
  end
  else if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    CmdFpDelete;
  end;
end;

procedure TfrPartsEditor.FpImportClick(Sender: TObject);
begin
  CmdFpImport;
end;

procedure TfrPartsEditor.FpNewClick(Sender: TObject);
begin
  CmdFpNew;
end;

procedure TfrPartsEditor.FpEditClick(Sender: TObject);
begin
  CmdFpEdit;
end;

{ ===========================================================================
  TfrPartsEditor.CmdFpNew / CmdFpEdit  (procedures)
  Notes:
    New...: the name of the new footprint is asked (the product's model number to start with, made different from the product's other footprints), then
    it is drawn in the symbol editor and added when it is stored. Edit: the chosen footprint is opened in the symbol editor.
  =========================================================================== }
procedure TfrPartsEditor.CmdFpNew;
var
  Nm, Base: String;
  Pi, i, n: Integer;
  Taken: Boolean;
begin
  if (FpProductID <> 0) and Assigned(FOnEditFootprint) then
  begin
    Base := '';
    Pi := ProductIndexOfID(FpProductID);
    if Pi >= 0 then
      Base := FProducts[Pi].MPN;
    Nm := Base;
    n := 1;
    repeat
      Taken := False;
      for i := 0 to High(FFootprints) do
        if SameText(FFootprints[i].Name, Nm) then
          Taken := True;
      if Taken then
      begin
        Inc(n);
        Nm := Base + ' (' + IntToStr(n) + ')';
      end;
    until not Taken;
    if InputQuery(rsFpNew, rsFpNewAsk, Nm) and (Trim(Nm) <> '') then
      FOnEditFootprint(Self, FpProductID, 0, Trim(Nm));
  end;
end;

procedure TfrPartsEditor.CmdFpEdit;
begin
  if (SelectedFootprintID <> 0) and Assigned(FOnEditFootprint) then
    FOnEditFootprint(Self, FpProductID, SelectedFootprintID, FootprintRowAt(SelectedFootprintRow).Name);
end;

procedure TfrPartsEditor.ReloadAfterFootprintStore(OutlineID: Int64);
begin
  FillFootprints(OutlineID);
  Changed;
end;

procedure TfrPartsEditor.FpReplaceClick(Sender: TObject);
begin
  CmdFpReplace;
end;

procedure TfrPartsEditor.FpRenameClick(Sender: TObject);
begin
  CmdFpRename;
end;

procedure TfrPartsEditor.FpDeleteClick(Sender: TObject);
begin
  CmdFpDelete;
end;

{ ============================================================================ B9c2: terminals on the footprint }

{ ===========================================================================
  TfrPartsEditor.FindFpSnaps  (procedure)
  Parameters:
    const Xml: String - the footprint's drawing (symbol XML, 5 units per mm from its top left)
  Notes:
    The centre of each ELLIPSE (a circle of the DXF: a screw, a hole) is a snap point.
  =========================================================================== }
procedure TfrPartsEditor.FindFpSnaps(const Xml: String);
var
  P, Q, N: Integer;

  { the two numbers of the attribute AName ('x,y') of the tag starting at From; False when it has none }
  function PairOf(From: Integer; const AName: String; out X, Y: Double): Boolean;
  var
    A, B, C: Integer;
    FS: TFormatSettings;
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    X := 0;
    Y := 0;
    Result := False;
    A := PosEx(' ' + AName + '=', Xml, From);
    if (A > 0) and (A < PosEx('>', Xml, From)) then
    begin
      A := A + Length(AName) + 3;
      B := PosEx(',', Xml, A);
      C := PosEx(Xml[A - 1], Xml, A);
      if (B > A) and (C > B) then
        Result := TryStrToFloat(Copy(Xml, A, B - A), X, FS) and TryStrToFloat(Copy(Xml, B + 1, C - B - 1), Y, FS);
    end;
  end;

var
  X1, Y1, X2, Y2: Double;
begin
  SetLength(FFpSnapX, 0);
  SetLength(FFpSnapY, 0);
  P := Pos('<ELLIPSE', Xml);
  while P > 0 do
  begin
    if PairOf(P, 'a', X1, Y1) and PairOf(P, 'b', X2, Y2) then
    begin
      N := Length(FFpSnapX);
      SetLength(FFpSnapX, N + 1);
      SetLength(FFpSnapY, N + 1);
      FFpSnapX[N] := (X1 + X2) / 10;
      FFpSnapY[N] := (Y1 + Y2) / 10;
    end;
    Q := P + 1;
    P := PosEx('<ELLIPSE', Xml, Q);
  end;
end;

function TfrPartsEditor.FpSnapCount: Integer;
begin
  Result := Length(FFpSnapX);
end;

{ ===========================================================================
  TfrPartsEditor.FillFpTerminals  (procedure)
  Parameters:
    WantObjectID: Int64 - the terminal to choose (0 the one chosen now, else the first)
  Notes:
    The chosen part's terminals (TPartsLibrary.TerminalObjects) and, of the chosen footprint, where they are (OutlineTerminals). The X and Y boxes show the
    chosen one's place.
  =========================================================================== }
procedure TfrPartsEditor.FillFpTerminals(WantObjectID: Int64);
var
  i: Integer;
  It, ChosenIt: TListItem;
  X, Y: Double;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if WantObjectID = 0 then
    WantObjectID := FFpTermID;
  SetLength(FFpTerms, 0);
  SetLength(FFpPlaces, 0);
  if (FLib <> nil) and (CurrentProdPartID <> 0) then
    FFpTerms := FLib.TerminalObjects(FProdPartID);
  if (FLib <> nil) and (SelectedFootprintID <> 0) then
    FFpPlaces := FLib.OutlineTerminals(SelectedFootprintID);
  ChosenIt := nil;
  FFpFilling := True;
  lvFpTerminals.Items.BeginUpdate;
  try
    lvFpTerminals.Items.Clear;
    for i := 0 to High(FFpTerms) do
    begin
      It := lvFpTerminals.Items.Add;
      It.Caption := FFpTerms[i].Name;
      It.SubItems.Add(FFpTerms[i].Designator);
      if FpTermPlace(FFpTerms[i].ID, X, Y) then
      begin
        It.SubItems.Add(FormatFloat('0.##', X, FS));
        It.SubItems.Add(FormatFloat('0.##', Y, FS));
      end
      else
      begin
        It.SubItems.Add('-');
        It.SubItems.Add('-');
      end;
      It.Data := Pointer(PtrInt(i));
      if (FFpTerms[i].ID = WantObjectID) or (ChosenIt = nil) then
        ChosenIt := It;
    end;
  finally
    lvFpTerminals.Items.EndUpdate;
  end;
  lvFpTerminals.Selected := ChosenIt;
  if ChosenIt <> nil then
    ChosenIt.MakeVisible(False);
  FFpFilling := False;
  FpTermSelectItem(lvFpTerminals, ChosenIt, ChosenIt <> nil);
end;

{ ===========================================================================
  TfrPartsEditor.SelectedFpTermRow / FootprintTermID / FpTermPlace  (functions)
  Returns:
    the chosen terminal's index in FFpTerms (-1 none); the ObjectID of a row (0 none); True with the place when a terminal is placed on the chosen footprint
  =========================================================================== }
function TfrPartsEditor.SelectedFpTermRow: Integer;
begin
  Result := -1;
  if (lvFpTerminals.Selected <> nil) and (PtrInt(lvFpTerminals.Selected.Data) <= High(FFpTerms)) then
    Result := PtrInt(lvFpTerminals.Selected.Data);
end;

function TfrPartsEditor.FootprintTermID(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row <= High(FFpTerms)) then
    Result := FFpTerms[Row].ID;
end;

function TfrPartsEditor.FpTermPlace(ObjectID: Int64; out Xmm, Ymm: Double): Boolean;
var
  i: Integer;
begin
  Result := False;
  Xmm := 0;
  Ymm := 0;
  for i := 0 to High(FFpPlaces) do
    if FFpPlaces[i].ObjectID = ObjectID then
    begin
      Xmm := FFpPlaces[i].X;
      Ymm := FFpPlaces[i].Y;
      Result := True;
    end;
end;

{ ===========================================================================
  TfrPartsEditor.PlaceFpTerminal  (function)
  Parameters:
    ObjectID: Int64 - a terminal of the chosen part; Xmm, Ymm: Double - its place (mm from the footprint's top left; kept on the footprint, to 0.01 mm)
  Returns:
    Boolean - True when stored (one undo step); False with LastError (no footprint chosen, not a terminal of the part, refused by the library)
  =========================================================================== }
function TfrPartsEditor.PlaceFpTerminal(ObjectID: Int64; Xmm, Ymm: Double): Boolean;
var
  Fp: TOutlineInfo;
  i, Row, NextRow: Integer;
  NextID: Int64;
  Dummy1, Dummy2: Double;
begin
  Result := False;
  FLastError := '';
  Fp := FootprintRowAt(SelectedFootprintRow);
  Row := -1;
  for i := 0 to High(FFpTerms) do
    if FFpTerms[i].ID = ObjectID then
      Row := i;
  if Fp.OutlineID = 0 then
    FLastError := rsFpNoFootprint
  else if Row < 0 then
    FLastError := rsFpNotATerminal
  else
  begin
    Xmm := System.Round(EnsureRange(Xmm, 0, Fp.Width) * 100) / 100;
    Ymm := System.Round(EnsureRange(Ymm, 0, Fp.Height) * 100) / 100;
    try
      FLib.NextUndoName := rsFpUndoTerminal;
      FLib.SetOutlineTerminal(Fp.OutlineID, ObjectID, Xmm, Ymm);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  end;
  if Result then
  begin
    { (the next one not placed yet, after this one, round to the start) }
    NextID := ObjectID;
    if cbFpNext.Checked then
      for i := 1 to High(FFpTerms) do
      begin
        NextRow := (Row + i) mod Length(FFpTerms);
        if (NextID = ObjectID) and not FpTermPlace(FFpTerms[NextRow].ID, Dummy1, Dummy2) then
          NextID := FFpTerms[NextRow].ID;
      end;
    FFpTermID := NextID;
    FillFootprints(Fp.OutlineID);
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.ClearFpTerminal  (function)
  Parameters:
    ObjectID: Int64 - a terminal placed on the chosen footprint
  Returns:
    Boolean - True when its place was removed (one undo step); False with LastError when it was not placed
  =========================================================================== }
function TfrPartsEditor.ClearFpTerminal(ObjectID: Int64): Boolean;
var
  X, Y: Double;
  Id: Int64;
begin
  Result := False;
  FLastError := rsFpNotPlaced;
  Id := SelectedFootprintID;
  if (Id <> 0) and FpTermPlace(ObjectID, X, Y) then
    try
      FLastError := '';
      FLib.NextUndoName := rsFpUndoTerminalClear;
      FLib.ClearOutlineTerminal(Id, ObjectID);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  if Result then
  begin
    FFpTermID := ObjectID;
    FillFootprints(Id);
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FpPixelOfMm / PlaceFpAtPixel  (functions)
  Parameters:
    Xmm, Ymm: Double; out P: TPoint - a place of the footprint and its pixel in the preview
    X, Y: Integer - a pixel of the preview
  Returns:
    Boolean - False before there is a drawing (PlaceFpAtPixel: no terminal chosen, the pixel off the footprint, or the library refused)
  Notes:
    A click within 10 pixels of a circle's centre places at the centre (Snap to circles); else to 0.1 mm.
  =========================================================================== }
function TfrPartsEditor.FpPixelOfMm(Xmm, Ymm: Double; out P: TPoint): Boolean;
begin
  P := Point(0, 0);
  Result := (FFpPreview <> nil) and FFpPreview.Fit(pbFootprint.ClientRect) and FFpPreview.MmToPixel(Xmm, Ymm, P);
end;

function TfrPartsEditor.PlaceFpAtPixel(X, Y: Integer): Boolean;
var
  Xmm, Ymm, D, Best: Double;
  Fp: TOutlineInfo;
  Row, i: Integer;
  SP: TPoint;
begin
  Result := False;
  FLastError := rsFpClickOff;
  Row := SelectedFpTermRow;
  Fp := FootprintRowAt(SelectedFootprintRow);
  if (Row >= 0) and (FFpPreview <> nil) and FFpPreview.Fit(pbFootprint.ClientRect) and FFpPreview.PixelToMm(X, Y, Xmm, Ymm) and
     (Xmm >= -0.5) and (Ymm >= -0.5) and (Xmm <= Fp.Width + 0.5) and (Ymm <= Fp.Height + 0.5) then
  begin
    Xmm := System.Round(Xmm * 10) / 10;
    Ymm := System.Round(Ymm * 10) / 10;
    if cbFpSnap.Checked then
    begin
      Best := 10;
      for i := 0 to High(FFpSnapX) do
        if FFpPreview.MmToPixel(FFpSnapX[i], FFpSnapY[i], SP) then
        begin
          D := Hypot(SP.X - X, SP.Y - Y);
          if D <= Best then
          begin
            Best := D;
            Xmm := FFpSnapX[i];
            Ymm := FFpSnapY[i];
          end;
        end;
    end;
    Result := PlaceFpTerminal(FFpTerms[Row].ID, Xmm, Ymm);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FpTerm... / FpPlace... / FpClearClick / FpMouse...  (event handlers of the terminal places)
  Parameters:
    Sender: TObject - the control; the others as the events give them
  Notes:
    A terminal chosen: its place in the boxes, its mark drawn larger. Enter in a box or Place: placed at the X and Y typed. Del in the list or Clear: not
    placed. A left click on the footprint places the chosen one; the pointer's place is shown above the drawing.
  =========================================================================== }
procedure TfrPartsEditor.FpTermSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  Row: Integer;
  X, Y: Double;
  FS: TFormatSettings;
begin
  if not FFpFilling then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    Row := SelectedFpTermRow;
    if Row >= 0 then
    begin
      FFpTermID := FFpTerms[Row].ID;
      if FpTermPlace(FFpTermID, X, Y) then
      begin
        edFpX.Text := FormatFloat('0.##', X, FS);
        edFpY.Text := FormatFloat('0.##', Y, FS);
      end
      else
      begin
        edFpX.Text := '';
        edFpY.Text := '';
      end;
    end;
    UpdateFpButtons;
    pbFootprint.Invalidate;
  end;
end;

procedure TfrPartsEditor.FpTermKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    FpClearClick(Sender);
  end;
end;

procedure TfrPartsEditor.FpPlaceKey(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    FpPlaceClick(Sender);
  end;
end;

procedure TfrPartsEditor.FpPlaceClick(Sender: TObject);
var
  X, Y: Double;
  FS: TFormatSettings;
  Row: Integer;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Row := SelectedFpTermRow;
  if Row >= 0 then
  begin
    if TryStrToFloat(StringReplace(Trim(edFpX.Text), ',', '.', []), X, FS) and TryStrToFloat(StringReplace(Trim(edFpY.Text), ',', '.', []), Y, FS) then
    begin
      if not PlaceFpTerminal(FFpTerms[Row].ID, X, Y) then
        ShowError(FLastError);
    end
    else
      ShowError(rsFpPlaceNumbers);
  end;
end;

procedure TfrPartsEditor.FpClearClick(Sender: TObject);
var
  Row: Integer;
begin
  Row := SelectedFpTermRow;
  if Row >= 0 then
    if not ClearFpTerminal(FFpTerms[Row].ID) then
      ShowError(FLastError);
end;

procedure TfrPartsEditor.FpMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    PlaceFpAtPixel(X, Y);
end;

procedure TfrPartsEditor.FpMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  Xmm, Ymm: Double;
  Fp: TOutlineInfo;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Fp := FootprintRowAt(SelectedFootprintRow);
  if (FFpPreview <> nil) and FFpPreview.PixelToMm(X, Y, Xmm, Ymm) and (Xmm >= 0) and (Ymm >= 0) and (Xmm <= Fp.Width) and (Ymm <= Fp.Height) then
    lbFpPos.Caption := Format(rsFpPointer, [FormatFloat('0.0', Xmm, FS), FormatFloat('0.0', Ymm, FS)])
  else
    lbFpPos.Caption := '';
end;

{ ============================================================================ B9d: the 3D Model page }

{ ===========================================================================
  TfrPartsEditor.FillModels  (procedure)
  Parameters:
    WantModelID: Int64 - the model to choose (0 the one chosen now, -1 the first)
  Notes:
    The products of the chosen part's class (the one chosen on the Footprint page stays chosen), the chosen product's models and the boxes of the chosen one.
  =========================================================================== }
procedure TfrPartsEditor.FillModels(WantModelID: Int64);
var
  i, Chosen: Integer;
  It, ChosenIt: TListItem;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if WantModelID = 0 then
    WantModelID := SelectedModelID;
  SetLength(FModels, 0);
  { (J58: the product chosen in the list of products) }
  FFpProductID := SelectedProductID;
  if (FLib <> nil) and (FFpProductID <> 0) then
    Chosen := 0
  else
    Chosen := -1;
  ChosenIt := nil;
  lvModels.Items.BeginUpdate;
  try
    lvModels.Items.Clear;
    if Chosen >= 0 then
    begin
      FModels := FLib.Models(FFpProductID);
      for i := 0 to High(FModels) do
      begin
        It := lvModels.Items.Add;
        It.Caption := ExtractFileName(FModels[i].FileName);
        It.SubItems.Add(FModels[i].Format);
        It.SubItems.Add(FormatFloat('0.##', FModels[i].Width, FS) + ' x ' + FormatFloat('0.##', FModels[i].Height, FS) + ' x ' + FormatFloat('0.##', FModels[i].Depth, FS));
        It.SubItems.Add(FModels[i].Mounting);
        It.SubItems.Add(ModelKeptText(FModels[i]));
        It.Data := Pointer(PtrInt(i));
        if (FModels[i].ModelID = WantModelID) or (ChosenIt = nil) then
          ChosenIt := It;
      end;
    end;
  finally
    lvModels.Items.EndUpdate;
  end;
  lvModels.Selected := ChosenIt;
  if Chosen < 0 then
    lbMdInfo.Caption := rsMdNoProduct
  else if Length(FModels) = 0 then
    lbMdInfo.Caption := rsMdNoModels
  else if FMdNote <> '' then
    lbMdInfo.Caption := FMdNote
  else
    lbMdInfo.Caption := Format(rsMdCount, [Length(FModels)]);
  ShowModelFields;
end;

{ ===========================================================================
  TfrPartsEditor.ShowModelFields  (procedure)
  Notes:
    The boxes show the chosen model (empty and dimmed without one); the buttons follow.
  =========================================================================== }
procedure TfrPartsEditor.ShowModelFields;
var
  M: TModelInfo;
  Has: Boolean;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  M := ModelRowAt(SelectedModelRow);
  Has := M.ModelID <> 0;
  FMdShownID := M.ModelID;
  FMdFilling := True;
  try
    if Has then
    begin
      if M.LinkedTo <> 0 then
        lbMdFile.Caption := Format(rsMdFileShared, [ExtractFileName(M.FileName), M.LinkedName, ByteSizeText(M.DataSize)])
      else if M.Embedded then
        lbMdFile.Caption := Format(rsMdFileKept, [ExtractFileName(M.FileName), ByteSizeText(M.DataSize)])
      else if FileExists(M.FileName) then
        lbMdFile.Caption := Format(rsMdFileLinked, [M.FileName])
      else
        lbMdFile.Caption := Format(rsMdFileMissing, [M.FileName]);
      cbMdFormat.Text := M.Format;
      cbMdUnits.Text := M.Units;
      edMdWidth.Text := FormatFloat('0.###', M.Width, FS);
      edMdHeight.Text := FormatFloat('0.###', M.Height, FS);
      edMdDepth.Text := FormatFloat('0.###', M.Depth, FS);
      cbMdMounting.Text := M.Mounting;
      mmMdOrigin.Text := M.OriginNote;
    end
    else
    begin
      lbMdFile.Caption := '';
      cbMdFormat.Text := '';
      cbMdUnits.Text := '';
      edMdWidth.Text := '';
      edMdHeight.Text := '';
      edMdDepth.Text := '';
      cbMdMounting.Text := '';
      mmMdOrigin.Text := '';
    end;
  finally
    FMdFilling := False;
  end;
  cbMdFormat.Enabled := Has;
  cbMdUnits.Enabled := Has;
  edMdWidth.Enabled := Has;
  edMdHeight.Enabled := Has;
  edMdDepth.Enabled := Has;
  cbMdMounting.Enabled := Has;
  mmMdOrigin.Enabled := Has;
  btnMdMeasure.Enabled := Has;
  btnMdReplace.Enabled := Has;
  btnMdDelete.Enabled := Has;
  btnMdSave.Enabled := Has and M.Embedded;
  btnMdAdd.Enabled := FFpProductID <> 0;
  cbMdPart.Enabled := Length(FProdClassParts) > 0;
  { (B9d2: the view shows the chosen model: read again when another one is chosen or its units changed) }
  if FMeshLoading then
    FMdReload := True     // (being read now: read again afterwards)
  else if not ModelPageShown then
    FMdReload := FMdReload or (FMesh = nil) or (FMeshModelID <> M.ModelID)     // (J54: read when the page is shown, not before)
  else if (FMesh = nil) or (FMeshModelID <> M.ModelID) or (FMeshUnits <> M.Units) or FMdReload then
  begin
    FMdReload := False;
    LoadModelMesh;
  end;
  FillMdTerminals(0);
end;

{ ===========================================================================
  TfrPartsEditor.SelectedModelRow / SelectedModelID / ModelRowAt / ModelPageShown  (functions)
  Returns:
    the chosen model's index in FModels (-1 none), its ModelID (0 none), the model of an index (empty when out of range), the 3D Model page is shown
  =========================================================================== }
function TfrPartsEditor.SelectedModelRow: Integer;
begin
  Result := -1;
  if (lvModels.Selected <> nil) and (PtrInt(lvModels.Selected.Data) <= High(FModels)) then
    Result := PtrInt(lvModels.Selected.Data);
end;

function TfrPartsEditor.SelectedModelID: Int64;
begin
  Result := ModelRowAt(SelectedModelRow).ModelID;
end;

function TfrPartsEditor.ModelRowAt(Row: Integer): TModelInfo;
begin
  Result := Default(TModelInfo);
  if (Row >= 0) and (Row <= High(FModels)) then
    Result := FModels[Row];
end;

function TfrPartsEditor.ModelPageShown: Boolean;
begin
  Result := (pcEditor.ActivePage = tsProducts) and (pcProduct.ActivePage = tsModel);
end;

{ ===========================================================================
  TfrPartsEditor.ReadModelFile  (function)
  Parameters:
    const AFile: String - a model file; out AData: String - its bytes
  Returns:
    Boolean - False with LastError when it cannot be read
  =========================================================================== }
function TfrPartsEditor.ReadModelFile(const AFile: String; out AData: String): Boolean;
begin
  AData := '';
  Result := False;
  try
    AData := ReadFileToString(AFile);
    Result := AData <> '';
    if not Result then
      FLastError := Format(rsMdCannotRead, [AFile, rsMdEmptyFile]);
  except
    on E: Exception do
      FLastError := Format(rsMdCannotRead, [AFile, E.Message]);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.MeasureNote  (function)
  Parameters:
    const Ex: TModelExtent; const AFormat: String - what was read from a file
  Returns:
    String - the line said under the page: how many points the size is from and its units, or that the size is to be typed
  =========================================================================== }
function TfrPartsEditor.MeasureNote(const Ex: TModelExtent; const AFormat: String): String;
begin
  if not Ex.Found then
    Result := Format(rsMdNotMeasured, [AFormat])
  else if Ex.Units = '' then
    Result := Format(rsMdMeasuredAssumed, [Ex.Points])
  else
    Result := Format(rsMdMeasured, [Ex.Points, Ex.Units]);
end;

{ ===========================================================================
  TfrPartsEditor.AddModelFile  (function)
  Parameters:
    const AFile: String - the model file; AEmbed: Boolean - kept in the library (else linked: only its name is kept)
  Returns:
    Boolean - True when added to the chosen product (chosen, one undo step); False with LastError
  Notes:
    The kind is taken from the file; the size is read from it when it can be (STEP, STL, WRL, OBJ).
  =========================================================================== }
function TfrPartsEditor.AddModelFile(const AFile: String; AEmbed: Boolean): Boolean;
var
  Data, Fmt, Kept: String;
  Ex: TModelExtent;
  Id: Int64;
begin
  { (J53: reading and storing a large file takes a while) }
  Screen.Cursor := crHourGlass;
  try
    Result := False;
    FLastError := '';
    Id := 0;
    if FFpProductID = 0 then
      FLastError := rsMdNoProducts
    else if ReadModelFile(AFile, Data) then
    begin
      Fmt := ModelFormatOf(AFile, Data);
      Ex := ModelExtent(Data, Fmt);
      if AEmbed then
        Kept := Data
      else
        Kept := '';
      try
        FLib.NextUndoName := rsMdUndoAdd;
        if AEmbed then
          Id := FLib.AddModel(FFpProductID, Fmt, IfThen(Ex.Units = '', 'mm', Ex.Units), ExtractFileName(AFile), Kept, Ex.Width, Ex.Height, Ex.Depth, '', '')
        else
          Id := FLib.AddModel(FFpProductID, Fmt, IfThen(Ex.Units = '', 'mm', Ex.Units), ExpandFileName(AFile), Kept, Ex.Width, Ex.Height, Ex.Depth, '', '');
        Result := True;
      except
        on E: EPartsError do
          FLastError := E.Message;
      end;
      if Result then
      begin
        FMdNote := MeasureNote(Ex, Fmt);
        FillModels(Id);
        FMdNote := '';
        Changed;
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.ReplaceModelWith  (function)
  Parameters:
    const AFile: String; AEmbed: Boolean - the new file of the chosen model, kept in the library or linked
  Returns:
    Boolean - True when replaced (its size, kind and units read again when the file has them); False with LastError
  =========================================================================== }
function TfrPartsEditor.ReplaceModelWith(const AFile: String; AEmbed: Boolean): Boolean;
var
  Data, Fmt: String;
  Ex: TModelExtent;
  M: TModelInfo;
begin
  { (J53: reading and storing a large file takes a while) }
  Screen.Cursor := crHourGlass;
  try
    Result := False;
    FLastError := rsMdNoModel;
    M := ModelRowAt(SelectedModelRow);
    if (M.ModelID <> 0) and ReadModelFile(AFile, Data) then
    begin
      FLastError := '';
      Fmt := ModelFormatOf(AFile, Data);
      Ex := ModelExtent(Data, Fmt);
      { (the file and what is read from it: one undo step) }
      FLib.BeginGroup(rsMdUndoReplace);
      try
        if AEmbed then
          FLib.ReplaceModelFile(M.ModelID, ExtractFileName(AFile), Data)
        else
          FLib.ReplaceModelFile(M.ModelID, ExpandFileName(AFile), '');
        if Ex.Found then
          FLib.UpdateModel(M.ModelID, Fmt, IfThen(Ex.Units = '', 'mm', Ex.Units), Ex.Width, Ex.Height, Ex.Depth, M.Mounting, M.OriginNote)
        else
          FLib.UpdateModel(M.ModelID, Fmt, M.Units, M.Width, M.Height, M.Depth, M.Mounting, M.OriginNote);
        Result := True;
      except
        on E: EPartsError do
          FLastError := E.Message;
      end;
      FLib.EndGroup(Result);
      if Result then
      begin
        FMdNote := MeasureNote(Ex, Fmt);
        FMdReload := True;
        FillModels(M.ModelID);
        FMdNote := '';
        Changed;
      end;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.SetModelField  (function)
  Parameters:
    const AField: String - format, units, width, height, depth, mounting or origin; const AValue: String - as typed
  Returns:
    Boolean - True when taken (one undo step; nothing done when it is the same), False with LastError (a size that is not a number of 0 or more)
  =========================================================================== }
function TfrPartsEditor.SetModelField(const AField, AValue: String): Boolean;
var
  i: Integer;
  M: TModelInfo;
  F: String;
  V: Double;
  FS: TFormatSettings;
  Same: Boolean;
begin
  Result := False;
  FLastError := rsMdNoModel;
  { (the model the boxes show; the list's selection only when they show none) }
  M := ModelRowAt(SelectedModelRow);
  for i := 0 to High(FModels) do
    if (FMdShownID <> 0) and (FModels[i].ModelID = FMdShownID) then
      M := FModels[i];
  F := LowerCase(AField);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if M.ModelID <> 0 then
  begin
    FLastError := '';
    V := 0;
    if (F = 'width') or (F = 'height') or (F = 'depth') then
      if not TryStrToFloat(StringReplace(Trim(AValue), ',', '.', []), V, FS) or (V < 0) then
        FLastError := Format(rsMdNotASize, [AValue]);
    if FLastError = '' then
    begin
      Same := False;
      if F = 'format' then
      begin
        Same := M.Format = Trim(AValue);
        M.Format := Trim(AValue);
      end
      else if F = 'units' then
      begin
        Same := M.Units = Trim(AValue);
        M.Units := Trim(AValue);
      end
      else if F = 'width' then
      begin
        Same := SameValue(M.Width, V);
        M.Width := V;
      end
      else if F = 'height' then
      begin
        Same := SameValue(M.Height, V);
        M.Height := V;
      end
      else if F = 'depth' then
      begin
        Same := SameValue(M.Depth, V);
        M.Depth := V;
      end
      else if F = 'mounting' then
      begin
        Same := M.Mounting = Trim(AValue);
        M.Mounting := Trim(AValue);
      end
      else if F = 'origin' then
      begin
        Same := M.OriginNote = Trim(AValue);
        M.OriginNote := Trim(AValue);
      end
      else
        FLastError := Format(rsMdNoSuchField, [AField]);
      if (FLastError = '') and Same then
        Result := True
      else if FLastError = '' then
        try
          FLib.NextUndoName := rsMdUndoChange;
          FLib.UpdateModel(M.ModelID, M.Format, M.Units, M.Width, M.Height, M.Depth, M.Mounting, M.OriginNote);
          Result := True;
          FillModels(M.ModelID);
          Changed;
        except
          on E: EPartsError do
            FLastError := E.Message;
        end;
    end;
  end;
  if not Result then
    ShowModelFields;
end;

{ ===========================================================================
  TfrPartsEditor.MeasureModel  (function)
  Returns:
    Boolean - True when the chosen model's size was read from its file (kept, or the linked file) and stored; False with LastError
  =========================================================================== }
function TfrPartsEditor.MeasureModel: Boolean;
var
  M: TModelInfo;
  Data: String;
  Ex: TModelExtent;
  HaveData: Boolean;
begin
  Result := False;
  FLastError := rsMdNoModel;
  M := ModelRowAt(SelectedModelRow);
  if M.ModelID <> 0 then
  begin
    if M.Embedded then
    begin
      Data := FLib.ModelData(M.ModelID);
      HaveData := Data <> '';
    end
    else
      HaveData := ReadModelFile(M.FileName, Data);
    if HaveData then
    begin
      Ex := ModelExtent(Data, M.Format);
      FLastError := MeasureNote(Ex, M.Format);
      if Ex.Found then
        try
          FLib.NextUndoName := rsMdUndoChange;
          FLib.UpdateModel(M.ModelID, M.Format, IfThen(Ex.Units = '', M.Units, Ex.Units), Ex.Width, Ex.Height, Ex.Depth, M.Mounting, M.OriginNote);
          Result := True;
          FMdNote := FLastError;
          FLastError := '';
          FillModels(M.ModelID);
          FMdNote := '';
          Changed;
        except
          on E: EPartsError do
            FLastError := E.Message;
        end;
    end;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.SaveModelTo / RemoveModel  (functions)
  Parameters:
    const AFile: String - where the chosen model's kept file is written; ModelID: Int64 - the model deleted
  Returns:
    Boolean - False with LastError (a linked model has no file kept, the file cannot be written, the library refused)
  =========================================================================== }
function TfrPartsEditor.SaveModelTo(const AFile: String): Boolean;
var
  M: TModelInfo;
  Data: String;
  St: TFileStream;
begin
  Result := False;
  FLastError := rsMdNotKept;
  M := ModelRowAt(SelectedModelRow);
  if (M.ModelID <> 0) and M.Embedded then
  begin
    Data := FLib.ModelData(M.ModelID);
    try
      St := TFileStream.Create(AFile, fmCreate);
      try
        if Data <> '' then
          St.WriteBuffer(Data[1], Length(Data));
      finally
        St.Free;
      end;
      FLastError := '';
      Result := True;
    except
      on E: Exception do
        FLastError := E.Message;
    end;
  end;
end;

function TfrPartsEditor.RemoveModel(ModelID: Int64): Boolean;
begin
  Result := False;
  FLastError := '';
  try
    FLib.NextUndoName := rsMdUndoDelete;
    FLib.DeleteModel(ModelID);
    Result := True;
  except
    on E: EPartsError do
      FLastError := E.Message;
  end;
  if Result then
  begin
    FillModels(-1);
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.AskModelFile  (function)
  Parameters:
    out AFile: String; out AEmbed: Boolean - the file chosen and whether it is kept in the library
  Returns:
    Boolean - False on Cancel
  =========================================================================== }
function TfrPartsEditor.AskModelFile(out AFile: String; out AEmbed: Boolean): Boolean;
var
  Od: TOpenDialog;
  R: TModalResult;
begin
  Result := False;
  AFile := '';
  AEmbed := True;
  Od := TOpenDialog.Create(Self);
  try
    Od.Title := rsMdOpen;
    Od.Filter := rsMdFilter;
    Od.Options := [ofPathMustExist, ofFileMustExist, ofEnableSizing, ofViewDetail];
    if Od.Execute then
    begin
      R := QuestionDlg(rsMdKeepTitle, Format(rsMdKeepAsk, [ExtractFileName(Od.FileName)]), mtConfirmation,
        [mrYes, rsMdKeepIn, mrNo, rsMdKeepLink, mrCancel, rsMdKeepCancel], 0);
      if R in [mrYes, mrNo] then
      begin
        AFile := Od.FileName;
        AEmbed := R = mrYes;
        Result := True;
      end;
    end;
  finally
    Od.Free;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.AddModelFrom  (function)
  Parameters:
    ASourceModelID: Int64 - a model of another product
    ALink: Boolean - True: the new model uses its file (one copy kept for both); False: a copy of the file
  Returns:
    Boolean - True when added (it is chosen); False with LastError
  Notes:
    J57. What is said of the model (format, units, size, mounting, origin) and its terminal places come along. One undo step.
  =========================================================================== }
function TfrPartsEditor.AddModelFrom(ASourceModelID: Int64; ALink: Boolean): Boolean;
var
  Id: Int64;
begin
  Result := False;
  FLastError := '';
  if FFpProductID = 0 then
    FLastError := rsMdNoProducts
  else
  try
    FLib.NextUndoName := rsMdUndoFrom;
    Id := FLib.AddModelFrom(FFpProductID, ASourceModelID, ALink);
    FillModels(Id);
    Result := True;
  except
    on E: EPartsError do
      FLastError := E.Message;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdMdFrom  (procedure)
  Parameters:
    ALink: Boolean - Link to (True) or Copy of (False) an existing model
  Notes:
    J57. The Existing 3D Models dialog lists the models of the other products; the one taken is added to the chosen product.
  =========================================================================== }
procedure TfrPartsEditor.CmdMdFrom(ALink: Boolean);
var
  Dlg: TfrmModelPick;
  All: TModelInfoArray;
begin
  if FFpProductID <> 0 then
  begin
    All := FLib.AllModels(FFpProductID);
    if Length(All) = 0 then
      ShowError(rsMdNoOtherModels)
    else
    begin
      Dlg := TfrmModelPick.Create(Self);
      try
        if ALink then
          Dlg.Setup(All, rsMdLinkTitle)
        else
          Dlg.Setup(All, rsMdCopyTitle);
        if (Dlg.ShowModal = mrOK) and (Dlg.ModelID <> 0) then
          if not AddModelFrom(Dlg.ModelID, ALink) then
            ShowError(FLastError);
      finally
        Dlg.Free;
      end;
    end;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.CmdMdAdd / CmdMdReplace / CmdMdSave / CmdMdDelete  (procedures)
  Notes:
    With their dialogs; a refusal is shown. Delete asks first.
  =========================================================================== }
procedure TfrPartsEditor.CmdMdAdd;
var
  F: String;
  Embed: Boolean;
begin
  if (FFpProductID <> 0) and AskModelFile(F, Embed) then
    if not AddModelFile(F, Embed) then
      ShowError(FLastError);
end;

procedure TfrPartsEditor.CmdMdReplace;
var
  F: String;
  Embed: Boolean;
begin
  if (SelectedModelID <> 0) and AskModelFile(F, Embed) then
    if not ReplaceModelWith(F, Embed) then
      ShowError(FLastError);
end;

procedure TfrPartsEditor.CmdMdSave;
var
  Sd: TSaveDialog;
  M: TModelInfo;
begin
  M := ModelRowAt(SelectedModelRow);
  if (M.ModelID <> 0) and M.Embedded then
  begin
    Sd := TSaveDialog.Create(Self);
    try
      Sd.Title := rsMdSave;
      Sd.FileName := ExtractFileName(M.FileName);
      Sd.Options := [ofOverwritePrompt, ofEnableSizing, ofViewDetail];
      if Sd.Execute then
        if not SaveModelTo(Sd.FileName) then
          ShowError(FLastError);
    finally
      Sd.Free;
    end;
  end;
end;

procedure TfrPartsEditor.CmdMdDelete;
var
  M: TModelInfo;
begin
  M := ModelRowAt(SelectedModelRow);
  if M.ModelID <> 0 then
    if FNoConfirm or (MessageDlg(rsMdDelete, Format(rsMdDeleteAsk, [ExtractFileName(M.FileName)]), mtConfirmation, [mbYes, mbNo], 0) = mrYes) then
      if not RemoveModel(M.ModelID) then
        ShowError(FLastError);
end;

{ ===========================================================================
  TfrPartsEditor.Md...  (event handlers of the 3D Model page)
  Parameters:
    Sender: TObject - the control; the others as the events give them
  Notes:
    A box left (or Enter in it) stores its value; Del in the list deletes.
  =========================================================================== }

procedure TfrPartsEditor.MdSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  ShowModelFields;
end;

procedure TfrPartsEditor.MdKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    CmdMdDelete;
  end;
end;

procedure TfrPartsEditor.MdFieldDone(Sender: TObject);
var
  F, V: String;
begin
  if not FMdFilling then
  begin
    F := '';
    V := '';
    if Sender = cbMdFormat then
    begin
      F := 'format';
      V := cbMdFormat.Text;
    end
    else if Sender = cbMdUnits then
    begin
      F := 'units';
      V := cbMdUnits.Text;
    end
    else if Sender = edMdWidth then
    begin
      F := 'width';
      V := edMdWidth.Text;
    end
    else if Sender = edMdHeight then
    begin
      F := 'height';
      V := edMdHeight.Text;
    end
    else if Sender = edMdDepth then
    begin
      F := 'depth';
      V := edMdDepth.Text;
    end
    else if Sender = cbMdMounting then
    begin
      F := 'mounting';
      V := cbMdMounting.Text;
    end
    else if Sender = mmMdOrigin then
    begin
      F := 'origin';
      V := mmMdOrigin.Text;
    end;
    { (no model shown: the box was left as the page was filled or emptied, nothing typed to store; a box left while one is being stored: the
      same value, stored already) }
    if (F <> '') and (FMdShownID <> 0) and not FMdSaving then
    begin
      FMdSaving := True;
      try
        if not SetModelField(F, V) then
          ShowError(FLastError);
      finally
        FMdSaving := False;
      end;
    end;
  end;
end;

procedure TfrPartsEditor.MdFieldKey(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    MdFieldDone(Sender);
  end;
end;

procedure TfrPartsEditor.MdAddClick(Sender: TObject);
begin
  CmdMdAdd;
end;

{ the Add Model menu: Link to an Existing Model... / Copy of an Existing Model... (J57) }
procedure TfrPartsEditor.MdLinkClick(Sender: TObject);
begin
  CmdMdFrom(True);
end;

procedure TfrPartsEditor.MdCopyClick(Sender: TObject);
begin
  CmdMdFrom(False);
end;

procedure TfrPartsEditor.MdReplaceClick(Sender: TObject);
begin
  CmdMdReplace;
end;

procedure TfrPartsEditor.MdSaveClick(Sender: TObject);
begin
  CmdMdSave;
end;

procedure TfrPartsEditor.MdDeleteClick(Sender: TObject);
begin
  CmdMdDelete;
end;

procedure TfrPartsEditor.MdMeasureClick(Sender: TObject);
begin
  if not MeasureModel then
    ShowError(FLastError);
end;

{ ============================================================================ B9d2: the 3D view and the terminals on the model }

{ ===========================================================================
  FacingText  (function)
  Parameters:
    NX, NY, NZ: Double - the direction a terminal faces
  Returns:
    String - +X, -Y ... when it is (nearly) along an axis, else the three numbers
  =========================================================================== }
function FacingText(NX, NY, NZ: Double): String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if Abs(NX) > 0.98 then
    Result := IfThen(NX > 0, '+X', '-X')
  else if Abs(NY) > 0.98 then
    Result := IfThen(NY > 0, '+Y', '-Y')
  else if Abs(NZ) > 0.98 then
    Result := IfThen(NZ > 0, '+Z', '-Z')
  else if (NX = 0) and (NY = 0) and (NZ = 0) then
    Result := ''
  else
    Result := FormatFloat('0.##', NX, FS) + ' ' + FormatFloat('0.##', NY, FS) + ' ' + FormatFloat('0.##', NZ, FS);
end;


{ ===========================================================================
  TfrPartsEditor.LoadModelMesh  (procedure)
  Notes:
    The chosen model's file (kept, or the linked file) read as a mesh in mm (its units) and shown fitted; the line under the view says what was read. Called
    when another model is chosen or its file or units change. A long reading shows a progress window with Cancel (MeshProgress); cancelled, the view is empty.
  =========================================================================== }
procedure TfrPartsEditor.LoadModelMesh;
var
  M: TModelInfo;
  Data: String;
  Frm: TCustomForm;
begin
  if FMesh = nil then
    FMesh := TMesh3D.Create;
  if FModelView = nil then
    FModelView := TModelView.Create;
  FMesh.Clear;
  M := ModelRowAt(SelectedModelRow);
  FMeshModelID := M.ModelID;
  FMeshUnits := M.Units;
  Data := '';
  if M.ModelID <> 0 then
  begin
    if M.Embedded then
      Data := FLib.ModelData(M.ModelID)
    else if FileExists(M.FileName) then
      try
        Data := ReadFileToString(M.FileName);
      except
        on E: Exception do
          Data := '';
      end;
  end;
  if Data <> '' then
  begin
    { (J53: a large file takes a while: after half a second a window shows how far it is, with Cancel; the window this is in takes no clicks meanwhile) }
    FMesh.OnProgress := @MeshProgress;
    FMeshStart := GetTickCount64;
    FMeshLoading := True;
    Frm := GetParentForm(Self);
    if Frm <> nil then
      Frm.Enabled := False;
    try
      try
        FMesh.Load(Data, M.Format, MmPerUnitOf(M.Units));
      except
        on E: EMeshCancelled do
        begin
          FMesh.Clear;
          FMeshModelID := -1;     // (so that choosing it again reads it)
          lbMdInfo.Caption := rsMdReadStopped;
        end;
      end;
    finally
      FMeshLoading := False;
      FMesh.OnProgress := nil;
      if Frm <> nil then
        Frm.Enabled := True;
      FreeAndNil(FMeshProg);
    end;
  end;
  FModelView.SetRect(pbModel.ClientRect);
  FModelView.SetMesh(FMesh);
  pbModel.Invalidate;
  { (another model was chosen while this one was read) }
  if FMdReload then
    FillModels(SelectedModelID);
end;

{ ===========================================================================
  TfrPartsEditor.DefaultProductIndex  (function)
  Parameters:
    PartID: Int64 - a part; const Prods: TProductInfoArray - the products of its class (FLib.Products)
  Returns:
    Integer - the one to show first on the Footprint and 3D Model pages: the part's preferred product, else one suggested for it, else the first; -1 when none
  =========================================================================== }
function TfrPartsEditor.DefaultProductIndex(PartID: Int64; const Prods: TProductInfoArray): Integer;
var
  i, St, Best: Integer;
begin
  Result := -1;
  Best := -2;
  for i := 0 to High(Prods) do
  begin
    St := FLib.SuggestionState(PartID, Prods[i].ID);
    if St > Best then
    begin
      Best := St;
      Result := i;
    end;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.MeshProgress  (procedure)
  Parameters:
    Percent: Integer - how far the reading is, 0..100; var Cancel: Boolean - set when Cancel was pressed
  Notes:
    TMesh3D.OnProgress while LoadModelMesh reads a model: the progress window is made once the reading has taken half a second.
  =========================================================================== }
procedure TfrPartsEditor.MeshProgress(Percent: Integer; var Cancel: Boolean);
begin
  if (FMeshProg = nil) and (GetTickCount64 - FMeshStart >= 500) then
  begin
    FMeshProg := TfrmProgress.Create(Self);
    FMeshProg.Caption := rsMdReading;
    FMeshProg.AllowCancel;
    FMeshProg.Show;
  end;
  if FMeshProg <> nil then
  begin
    FMeshProg.SetProgress(Percent);
    Cancel := FMeshProg.Cancelled;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.FillMdTerminals  (procedure)
  Parameters:
    WantObjectID: Int64 - the terminal to choose (0 the chosen one, else the first)
  Notes:
    The chosen part's terminals and where they are on the chosen model (ModelTerminals).
  =========================================================================== }
procedure TfrPartsEditor.FillMdTerminals(WantObjectID: Int64);
var
  i: Integer;
  It, ChosenIt: TListItem;
  T: TModelTerminal;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if WantObjectID = 0 then
    WantObjectID := FMdTermID;
  SetLength(FMdTerms, 0);
  SetLength(FMdPlaces, 0);
  if (FLib <> nil) and (SelectedPartID <> 0) then
    FMdTerms := FLib.TerminalObjects(FProdPartID);
  if (FLib <> nil) and (SelectedModelID <> 0) then
    FMdPlaces := FLib.ModelTerminals(SelectedModelID);
  ChosenIt := nil;
  FMdFilling := True;
  lvMdTerminals.Items.BeginUpdate;
  try
    lvMdTerminals.Items.Clear;
    for i := 0 to High(FMdTerms) do
    begin
      It := lvMdTerminals.Items.Add;
      It.Caption := FMdTerms[i].Name;
      It.SubItems.Add(FMdTerms[i].Designator);
      if MdTermPlace(FMdTerms[i].ID, T) then
      begin
        It.SubItems.Add(FormatFloat('0.##', T.X, FS) + ', ' + FormatFloat('0.##', T.Y, FS) + ', ' + FormatFloat('0.##', T.Z, FS));
        It.SubItems.Add(FacingText(T.NX, T.NY, T.NZ));
      end
      else
      begin
        It.SubItems.Add('-');
        It.SubItems.Add('');
      end;
      It.Data := Pointer(PtrInt(i));
      if (FMdTerms[i].ID = WantObjectID) or (ChosenIt = nil) then
        ChosenIt := It;
    end;
  finally
    lvMdTerminals.Items.EndUpdate;
  end;
  lvMdTerminals.Selected := ChosenIt;
  FMdFilling := False;
  MdTermSelectItem(lvMdTerminals, ChosenIt, ChosenIt <> nil);
end;

{ ===========================================================================
  TfrPartsEditor.SelectedMdTermRow / MdTermID / MdTermPlace  (functions)
  Returns:
    the chosen terminal's row (-1 none); the ObjectID of a row (0 none); True with its place when a terminal is placed on the chosen model
  =========================================================================== }
function TfrPartsEditor.SelectedMdTermRow: Integer;
begin
  Result := -1;
  if (lvMdTerminals.Selected <> nil) and (PtrInt(lvMdTerminals.Selected.Data) <= High(FMdTerms)) then
    Result := PtrInt(lvMdTerminals.Selected.Data);
end;

function TfrPartsEditor.MdTermID(Row: Integer): Int64;
begin
  Result := 0;
  if (Row >= 0) and (Row <= High(FMdTerms)) then
    Result := FMdTerms[Row].ID;
end;

function TfrPartsEditor.MdTermPlace(ObjectID: Int64; out T: TModelTerminal): Boolean;
var
  i: Integer;
begin
  Result := False;
  T := Default(TModelTerminal);
  for i := 0 to High(FMdPlaces) do
    if FMdPlaces[i].ObjectID = ObjectID then
    begin
      T := FMdPlaces[i];
      Result := True;
    end;
end;

{ ===========================================================================
  TfrPartsEditor.PlaceMdTerminal  (function)
  Parameters:
    ObjectID: Int64 - a terminal of the chosen part
    X, Y, Z, NX, NY, NZ: Double - its place (mm, the model's axes; to 0.01 mm) and the direction it faces (made one long)
  Returns:
    Boolean - True when stored (one undo step; with Then the next one the next terminal not placed is chosen); False with LastError
  =========================================================================== }
function TfrPartsEditor.PlaceMdTerminal(ObjectID: Int64; X, Y, Z, NX, NY, NZ: Double): Boolean;
var
  Id, NextID: Int64;
  i, Row, NextRow: Integer;
  L: Double;
  Dummy: TModelTerminal;
begin
  Result := False;
  FLastError := '';
  Id := SelectedModelID;
  Row := -1;
  for i := 0 to High(FMdTerms) do
    if FMdTerms[i].ID = ObjectID then
      Row := i;
  if Id = 0 then
    FLastError := rsMdNoModel
  else if Row < 0 then
    FLastError := rsFpNotATerminal
  else
  begin
    L := Sqrt(NX * NX + NY * NY + NZ * NZ);
    if L > 1E-9 then
    begin
      NX := System.Round(NX / L * 10000) / 10000;
      NY := System.Round(NY / L * 10000) / 10000;
      NZ := System.Round(NZ / L * 10000) / 10000;
    end;
    try
      FLib.NextUndoName := rsFpUndoTerminal;
      FLib.SetModelTerminal(Id, ObjectID, System.Round(X * 100) / 100, System.Round(Y * 100) / 100, System.Round(Z * 100) / 100, NX, NY, NZ);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  end;
  if Result then
  begin
    NextID := ObjectID;
    if cbMdNext.Checked then
      for i := 1 to High(FMdTerms) do
      begin
        NextRow := (Row + i) mod Length(FMdTerms);
        if (NextID = ObjectID) and not MdTermPlace(FMdTerms[NextRow].ID, Dummy) then
          NextID := FMdTerms[NextRow].ID;
      end;
    FMdTermID := NextID;
    FillMdTerminals(NextID);
    pbModel.Invalidate;
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.ClearMdTerminal  (function)
  Parameters:
    ObjectID: Int64 - a terminal placed on the chosen model
  Returns:
    Boolean - True when its place was removed (one undo step); False with LastError when it was not placed
  =========================================================================== }
function TfrPartsEditor.ClearMdTerminal(ObjectID: Int64): Boolean;
var
  T: TModelTerminal;
begin
  Result := False;
  FLastError := rsMdNotPlaced;
  if (SelectedModelID <> 0) and MdTermPlace(ObjectID, T) then
    try
      FLastError := '';
      FLib.NextUndoName := rsFpUndoTerminalClear;
      FLib.ClearModelTerminal(SelectedModelID, ObjectID);
      Result := True;
    except
      on E: EPartsError do
        FLastError := E.Message;
    end;
  if Result then
  begin
    FMdTermID := ObjectID;
    FillMdTerminals(ObjectID);
    pbModel.Invalidate;
    Changed;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.PlaceMdAtPixel  (function)
  Parameters:
    X, Y: Integer - a pixel of the view
  Returns:
    Boolean - True when the chosen terminal was placed on the model there (on a corner within 8 pixels with Snap to corners), facing out of the face
    there; False with LastError (no terminal chosen, the pixel misses the model)
  =========================================================================== }
function TfrPartsEditor.PlaceMdAtPixel(X, Y: Integer): Boolean;
var
  P, N, Q: TV3;
  Row: Integer;
  Hit: Boolean;
begin
  Result := False;
  FLastError := rsMdClickOff;
  Row := SelectedMdTermRow;
  if (Row >= 0) and (FModelView <> nil) and (FMeshModelID = SelectedModelID) then
  begin
    FModelView.SetRect(pbModel.ClientRect);
    Hit := FModelView.Pick(X, Y, P, N);
    { (a corner near the click, even just off the model's edge) }
    if cbMdSnap.Checked and FModelView.NearestPoint(X, Y, 8, Q) then
    begin
      P := Q;
      if not Hit then
        N := FModelView.EyeDir;
      Hit := True;
    end;
    if Hit then
      Result := PlaceMdTerminal(FMdTerms[Row].ID, P.X, P.Y, P.Z, N.X, N.Y, N.Z);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.MdPixelOf  (function)
  Parameters:
    X, Y, Z: Double - a point of the model (mm); out P: TPoint - its pixel in the view
  Returns:
    Boolean - False without a model shown
  =========================================================================== }
function TfrPartsEditor.MdPixelOf(X, Y, Z: Double; out P: TPoint): Boolean;
var
  D: Double;
begin
  P := Point(0, 0);
  Result := (FModelView <> nil) and (FMesh <> nil) and (FMesh.PointCount > 0);
  if Result then
  begin
    FModelView.SetRect(pbModel.ClientRect);
    P := FModelView.Project(V3(X, Y, Z), D);
  end;
end;

{ ===========================================================================
  TfrPartsEditor.SetModelViewName / ModelViewState / SaveModelView  (procedure, functions)
  Parameters:
    const AName: String - front, top, right, iso, fit; const AFile: String - a .png
  Returns:
    ModelViewState: String - what the view shows (points= triangles= edges= box= yaw= pitch= zoom=); SaveModelView: True when the picture was written
  =========================================================================== }
procedure TfrPartsEditor.SetModelViewName(const AName: String);
begin
  if FModelView <> nil then
  begin
    FModelView.SetRect(pbModel.ClientRect);
    if LowerCase(AName) = 'fit' then
      FModelView.Fit
    else
      FModelView.SetView(AName);
    pbModel.Invalidate;
  end;
end;

function TfrPartsEditor.ModelViewState: String;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if (FMesh = nil) or (FModelView = nil) then
    Result := 'points=0'
  else
    Result := 'points=' + IntToStr(FMesh.PointCount) + ' triangles=' + IntToStr(FMesh.TriangleCount) + ' edges=' + IntToStr(FMesh.EdgeCount) + ' box=' +
      FormatFloat('0.##', FMesh.MaxP.X - FMesh.MinP.X, FS) + 'x' + FormatFloat('0.##', FMesh.MaxP.Y - FMesh.MinP.Y, FS) + 'x' +
      FormatFloat('0.##', FMesh.MaxP.Z - FMesh.MinP.Z, FS) + ' yaw=' + FormatFloat('0.#', FModelView.Yaw, FS) + ' pitch=' + FormatFloat('0.#', FModelView.Pitch, FS) +
      ' zoom=' + FormatFloat('0.###', FModelView.Zoom, FS) + ' shaded=' + IntToStr(Ord(FModelView.Shaded)) + ' view=' + IntToStr(pbModel.ClientWidth) + 'x' + IntToStr(pbModel.ClientHeight);
end;

function TfrPartsEditor.SaveModelView(const AFile: String): Boolean;
var
  Bmp: TBitmap;
  Png: TPortableNetworkGraphic;
begin
  Result := False;
  if FModelView <> nil then
  begin
    Bmp := TBitmap.Create;
    Png := TPortableNetworkGraphic.Create;
    try
      Bmp.SetSize(Max(pbModel.ClientWidth, 50), Max(pbModel.ClientHeight, 50));
      FModelView.SetRect(Rect(0, 0, Bmp.Width, Bmp.Height));
      FModelView.Paint(Bmp.Canvas, MdMarks);
      Png.Assign(Bmp);
      Png.SaveToFile(AFile);
      Result := True;
    finally
      Png.Free;
      Bmp.Free;
    end;
  end;
end;

{ ===========================================================================
  TfrPartsEditor.MdMarks  (function)
  Returns:
    TModelMarkArray - the chosen part's terminals placed on the chosen model, the chosen one marked so
  =========================================================================== }
function TfrPartsEditor.MdMarks: TModelMarkArray;
var
  i, N: Integer;
  T: TModelTerminal;
begin
  SetLength(Result, 0);
  for i := 0 to High(FMdTerms) do
    if MdTermPlace(FMdTerms[i].ID, T) then
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].P := V3(T.X, T.Y, T.Z);
      Result[N].N := V3(T.NX, T.NY, T.NZ);
      Result[N].Text := FMdTerms[i].Designator;
      if Result[N].Text = '' then
        Result[N].Text := FMdTerms[i].Name;
      Result[N].Chosen := FMdTerms[i].ID = FMdTermID;
    end;
end;

{ ===========================================================================
  TfrPartsEditor.MdView... / MdTerm... / MdPlace... (event handlers of the 3D view and the Terminals page)
  Parameters:
    Sender: TObject - the control; the others as the events give them
  Notes:
    Left drag turns the model (0.5 degrees a pixel); a left click without a drag, with the Terminals page shown, places the chosen terminal. Right or middle
    drag moves it; the wheel zooms about the pointer.
  =========================================================================== }
procedure TfrPartsEditor.MdViewPaint(Sender: TObject);
begin
  if (FModelView = nil) or FMeshLoading then
  begin
    pbModel.Canvas.Brush.Color := $F4F4F4;
    pbModel.Canvas.FillRect(pbModel.ClientRect);
  end
  else
  begin
    FModelView.SetRect(pbModel.ClientRect);
    FModelView.Paint(pbModel.Canvas, MdMarks);
  end;
end;

procedure TfrPartsEditor.MdViewMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FMdDragButton := Button;
  FMdDownAt := Point(X, Y);
  FMdLastAt := Point(X, Y);
  FMdDragged := False;
end;

procedure TfrPartsEditor.MdViewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if (FModelView <> nil) and (Shift * [ssLeft, ssRight, ssMiddle] <> []) then
  begin
    if Abs(X - FMdDownAt.X) + Abs(Y - FMdDownAt.Y) > 3 then
      FMdDragged := True;
    if FMdDragged then
    begin
      if ssLeft in Shift then
        FModelView.Rotate((X - FMdLastAt.X) * 0.5, (Y - FMdLastAt.Y) * 0.5)
      else
        FModelView.Pan(X - FMdLastAt.X, Y - FMdLastAt.Y);
      FMdLastAt := Point(X, Y);
      FModelView.Quick := True;     // (J53: a very large model is drawn coarser while dragged)
      pbModel.Invalidate;
    end;
  end;
end;

procedure TfrPartsEditor.MdViewMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and not FMdDragged and (pcMdSide.ActivePage = tsMdTerms) then
    if not PlaceMdAtPixel(X, Y) then
      lbMdInfo.Caption := FLastError;
  if FMdDragged and (FModelView <> nil) then
  begin
    { (drawn fully again when let go) }
    FModelView.Quick := False;
    pbModel.Invalidate;
  end;
  FMdDragged := False;
end;

procedure TfrPartsEditor.MdViewMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  if FModelView <> nil then
  begin
    FModelView.SetRect(pbModel.ClientRect);
    if WheelDelta > 0 then
      FModelView.ZoomBy(1.2, MousePos.X, MousePos.Y)
    else
      FModelView.ZoomBy(1 / 1.2, MousePos.X, MousePos.Y);
    pbModel.Invalidate;
    Handled := True;
  end;
end;

procedure TfrPartsEditor.MdViewClick(Sender: TObject);
begin
  case (Sender as TComponent).Tag of
    1:
      SetModelViewName('front');
    2:
      SetModelViewName('top');
    3:
      SetModelViewName('right');
  else
    SetModelViewName('iso');
  end;
end;

procedure TfrPartsEditor.MdFitClick(Sender: TObject);
begin
  SetModelViewName('fit');
end;

procedure TfrPartsEditor.MdShadedChange(Sender: TObject);
begin
  if FModelView <> nil then
  begin
    FModelView.Shaded := cbMdShaded.Checked;
    pbModel.Invalidate;
  end;
end;

procedure TfrPartsEditor.MdTermSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  Row: Integer;
  T: TModelTerminal;
  FS: TFormatSettings;
begin
  if not FMdFilling then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    Row := SelectedMdTermRow;
    if Row >= 0 then
    begin
      FMdTermID := FMdTerms[Row].ID;
      if MdTermPlace(FMdTermID, T) then
      begin
        edMdTX.Text := FormatFloat('0.##', T.X, FS);
        edMdTY.Text := FormatFloat('0.##', T.Y, FS);
        edMdTZ.Text := FormatFloat('0.##', T.Z, FS);
      end
      else
      begin
        edMdTX.Text := '';
        edMdTY.Text := '';
        edMdTZ.Text := '';
      end;
    end;
    btnMdPlace.Enabled := (Row >= 0) and (SelectedModelID <> 0);
    btnMdTClear.Enabled := btnMdPlace.Enabled and (edMdTX.Text <> '');
    pbModel.Invalidate;
  end;
end;

procedure TfrPartsEditor.MdTermKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then
  begin
    Key := 0;
    MdTClearClick(Sender);
  end;
end;

procedure TfrPartsEditor.MdPlaceKey(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    MdPlaceClick(Sender);
  end;
end;

procedure TfrPartsEditor.MdPlaceClick(Sender: TObject);
var
  X, Y, Z: Double;
  FS: TFormatSettings;
  Row: Integer;
  T: TModelTerminal;
  N: TV3;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Row := SelectedMdTermRow;
  if Row >= 0 then
  begin
    if TryStrToFloat(StringReplace(Trim(edMdTX.Text), ',', '.', []), X, FS) and TryStrToFloat(StringReplace(Trim(edMdTY.Text), ',', '.', []), Y, FS) and
       TryStrToFloat(StringReplace(Trim(edMdTZ.Text), ',', '.', []), Z, FS) then
    begin
      { (it faces as it did; one not placed yet faces the eye) }
      if MdTermPlace(FMdTerms[Row].ID, T) and ((T.NX <> 0) or (T.NY <> 0) or (T.NZ <> 0)) then
        N := V3(T.NX, T.NY, T.NZ)
      else if FModelView <> nil then
        N := FModelView.EyeDir
      else
        N := V3(0, 0, 1);
      if not PlaceMdTerminal(FMdTerms[Row].ID, X, Y, Z, N.X, N.Y, N.Z) then
        ShowError(FLastError);
    end
    else
      ShowError(rsMdPlaceNumbers);
  end;
end;

procedure TfrPartsEditor.MdTClearClick(Sender: TObject);
var
  Row: Integer;
begin
  Row := SelectedMdTermRow;
  if Row >= 0 then
    if not ClearMdTerminal(FMdTerms[Row].ID) then
      ShowError(FLastError);
end;

end.
