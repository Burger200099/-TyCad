// SPDX-License-Identifier: LGPL-2.1-or-later
{ UPartsDb - reads a TyCAD parts database ("TCParts", see docs/parts_schema.sql and docs/parts_design_storage.md).

  NOT a TinyCAD library: the file says so (FormatInfo.TinyCADCompatible = 0) and TinyCAD cannot open it. SQLite is used through FPC's sqlite3dyn, loaded only when
  a parts file is opened (EnsureSqlite of ULibrary), as the symbol libraries do.

  Opening follows the rules at the top of docs/parts_upgrade.py:
    version = current : opened as is;   version < current : <file>.v<old>.bak is copied first, then each step old -> old+1 runs in one transaction that also sets
    FormatInfo.SchemaVersion, PRAGMA user_version and adds a SchemaHistory row (a failing step is rolled back and the file stays at the version it had);
    version > current, or Format not 'TyCAD-Parts' (a TinyCAD .TCLib, say) : refused, the file is not written.

  What is read: the library's name and GUID, the class tree, the generic parts (name, class, GUID, description), a part's icon (the PNG of the size nearest to the
  wanted one), its required ratings, and the products that can be chosen for it with the verdict of the fit check (view ProductFitSummary of the schema).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit UPartsDb;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, ctypes, sqlite3dyn, ULibrary, UPartData, UPartsSchema;

const
  PARTS_SCHEMA_CURRENT = 5;      // the schema version this program knows (docs/parts_upgrade.py CURRENT: keep both in step)
  { PARTS_SCHEMA_STEPS[v - 1] is the SQL that takes a file from version v to v + 1 (docs/parts_upgrade.py STEPS) }
  PARTS_SCHEMA_STEPS: array[0..3] of String = (
    'ALTER TABLE Symbol ADD COLUMN ShowsObject INTEGER REFERENCES PartObject(ObjectID)',
    { (J57: a model may use another model's file: one copy kept for several products) }
    'ALTER TABLE Model3D ADD COLUMN DataOf INTEGER REFERENCES Model3D(ModelID)',
    { (J63: two more purposes of a symbol, for enclosures: cabinet (the door, what panel was for them) and subpanel. SQLite cannot change a CHECK, so the
      table's text in the schema is changed and the schema read again ({SV+1}: the schema version the file has, plus one); then an enclosure's panel
      symbols become cabinet) }
    'PRAGMA writable_schema=ON;' +
    'UPDATE sqlite_master SET sql = replace(sql, ''''''panel'''',''''block'''')'', ''''''panel'''',''''block'''',''''cabinet'''',''''subpanel'''')'') WHERE type = ''table'' AND name = ''Symbol'';' +
    'PRAGMA writable_schema=OFF;' +
    'PRAGMA schema_version={SV+1};' +
    'UPDATE Symbol SET Purpose = ''cabinet'' WHERE Purpose = ''panel'' AND PartID IN (WITH RECURSIVE e(id) AS (SELECT ClassID FROM PartClass WHERE Name = ''Enclosure'' ' +
    'UNION SELECT c.ClassID FROM PartClass c JOIN e ON c.ParentID = e.id) SELECT PartID FROM Part WHERE ClassID IN e)',
    { (J70: mounting types and form factors, filled; a product's mountings and form factor; a product that plugs into another, a relay into its base;
      a footprint drawn fitted on a base. docs/parts_upgrade.py STEP_MOUNTING is the same text) }
    'CREATE TABLE MountingType (   MountingID INTEGER PRIMARY KEY, Code TEXT NOT NULL UNIQUE, Name TEXT NOT NULL, Rail TEXT, Typical TEXT, SortOrder INTEGER NOT NULL DEFAULT 0);' +
    'CREATE TABLE FormFactor (   FormFactorID INTEGER PRIMARY KEY, Code TEXT NOT NULL UNIQUE, Name TEXT NOT NULL, Typical TEXT, SortOrder INTEGER NOT NULL DEFAULT 0);' +
    'CREATE TABLE ProductMounting (   ProductID INTEGER NOT NULL REFERENCES Product(ProductID) ON DELETE CASCADE, MountingID INTEGER NOT NULL REFERENCES MountingType(MountingID),   PRIMARY KEY (ProductID, MountingID));' +
    'CREATE TABLE ProductMount (   ProductID INTEGER NOT NULL REFERENCES Product(ProductID) ON DELETE CASCADE, BaseID INTEGER NOT NULL REFERENCES Product(ProductID) ON DELETE CASCADE,   Qty INTEGER NOT NULL DEFAULT 1, Note TEXT, PRIMARY KEY (ProductID, BaseID));' +
    'ALTER TABLE Product ADD COLUMN FormFactorID INTEGER REFERENCES FormFactor(FormFactorID);' +
    'ALTER TABLE Outline2D ADD COLUMN MountProductID INTEGER REFERENCES Product(ProductID);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''din35'',''DIN rail – 35 mm'',''din35'',''Relays, terminal blocks, breakers'',10);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''din15'',''DIN rail – 15 mm'',''din15'',''Miniature terminal blocks'',20);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''panel'',''Panel mount'',NULL,''VFDs, power supplies, contactors'',30);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''flush'',''Flush mount'',NULL,''Meters, HMIs'',40);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''throughpanel'',''Through-panel mount'',NULL,''Pushbuttons, selector switches'',50);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''flange'',''Flange mount'',NULL,''Disconnect switches'',60);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''surface'',''Surface mount'',NULL,''Enclosures, electrical devices'',70);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''plugon'',''Stab-in / plug-on'',NULL,''Panelboard breakers'',80);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''boltin'',''Bolt-in'',NULL,''Panelboard breakers'',90);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''busbar'',''Busbar mount'',NULL,''Distribution components, fuse holders'',100);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''socket'',''Socket mount'',NULL,''Ice cube relays, timers'',110);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''rack'',''Rack mount'',NULL,''Industrial computers, network equipment'',120);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''drawout'',''Draw-out'',NULL,''Power circuit breakers'',130);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''pcb'',''PCB mount'',NULL,''Electronic components'',140);' +
    'INSERT INTO MountingType(Code,Name,Rail,Typical,SortOrder) VALUES (''free'',''Free-hanging'',NULL,NULL,150);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''moldedcase'',''Molded case'',''MCCBs, disconnects'',10);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''modular'',''Modular'',''Miniature breakers, DIN rail devices'',20);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''icecube'',''Ice cube / miniature plug-in'',''General-purpose relays'',30);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''slimline'',''Slimline'',''Interface relays, signal conditioners'',40);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''octal'',''Octal / circular'',''Relays and timers'',50);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''openframe'',''Open frame'',''Relays, transformers, power supplies'',60);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''enclosed'',''Enclosed'',''Power supplies, transformers'',70);' +
    'INSERT INTO FormFactor(Code,Name,Typical,SortOrder) VALUES (''potted'',''Encapsulated / potted'',''Power supplies, transformers, electronics'',80);' +
    'CREATE INDEX IF NOT EXISTS ix_ProductMounting_Mounting ON ProductMounting(MountingID)'
  );
  { J63: the purposes a symbol may have: of an enclosure part (its class is Enclosure or below it), and of every other part }
  ENCLOSURE_PURPOSES: array[0..1] of String = ('cabinet', 'subpanel');
  PART_PURPOSES: array[0..3] of String = ('schematic', 'oneline', 'panel', 'block');

type
  EPartsError = class(Exception);

  TPartClassInfo = record
    ID, ParentID: Int64;           // ParentID 0 for a root
    Name, Description: String;
    Abstract: Boolean;
  end;

  TFieldInfo = record
    ID, ClassID: Int64;
    DeclaredBy, Name, FieldType, Unit_, EnumValues, Description: String;
    Required, FromParent: Boolean;      // FromParent: declared by an ancestor of the class asked about
  end;

  TPartInfo = record
    ID: Int64;
    UID, Name, Description, ClassName, RefPrefix, Status, Revision, Modified: String;
    ClassID: Int64;
  end;

  TPartRating = record
    ID, ObjectID: Int64;                                 // RatingID; ObjectID 0 = the whole part
    Quantity, Unit_, Condition, ObjectName: String;      // ObjectName '' = the whole part
    HasMin, HasTyp, HasMax: Boolean;
    Min, Typ, Max: Double;
  end;

  TQuantityInfo = record
    Name, Unit_, Sense, Description: String;             // Sense: min (a product must be at least as much), max (at most), match (equal)
  end;

  TObjectRef = record
    ID: Int64;
    Name, Designator, Kind, Description: String;
    ParentID, KindID: Int64;                            // ParentID 0 = directly in the part
    Sort: Integer;
  end;

  { one switching element of a part (Poles and Contacts page): a coil, a pole or a contact with what it switches }
  TSwitchRow = record
    ID, ParentID: Int64;
    Kind, Name, Designator: String;       // Kind is Coil, Pole or Contact (or a kind below one of them)
    Form: String;                         // a contact's Form (NO, NC, CO ...), '' for the others
    Delay: String;                        // a contact's Delay: none, on-delay or off-delay ('none' when never set), '' for the others
    DelaySecs: Double;                    // the delay time in seconds, 0 for none
  end;
  TSwitchRowArray = array of TSwitchRow;

  TKindInfo = record
    ID: Int64;
    Name: String;
  end;

  TProductInfo = record
    ID: Int64;
    UID, Manufacturer, MPN, Description, Verdict: String;      // Verdict: does_not_fit, fits_oversized, fits, no_requirements (for the part asked about)
    Undersized, Missing, Mismatch, Oversized: Integer;
  end;

  TProductRow = record
    ID, ClassID: Int64;
    UID, ClassName, Manufacturer, MPN, Series, Description, Status, Revision, Modified: String;
  end;

  TValueRow = record
    ObjectID, FieldID: Int64;                              // ObjectID 0 = a field of the part's class
    ObjectName, FieldName, FieldType, Unit_, EnumValues, DeclaredBy, ValueText: String;
    Required, HasValue: Boolean;
  end;

  TProductImportResult = record
    ProductsAdded, ProductsUpdated, RatingsAdded, RatingsUpdated, Suggestions: Integer;
  end;

  TStringRow = array of String;
  TStringRows = array of TStringRow;

  { B13: what MergeFrom found: the things taken over (counts) and the things left alone, each with the reason }
  TMergeConflict = record
    Area, Item, Reason: String;
  end;
  TMergeConflictArray = array of TMergeConflict;
  TMergeResult = record
    ClassesAdded, KindsAdded, FieldsAdded, PartsAdded, PartsSame, ProductsAdded, ProductsSame, TerminalsSkipped: Integer;
    Conflicts: TMergeConflictArray;
  end;

  TSymbolRow = record
    ID: Int64;
    Standard, Purpose, Name: String;
    Bytes: Integer;
    IsDefault: Boolean;
    ShowsID: Int64;                                     // the Coil / Pole / Contact of the part the symbol draws; 0 = the whole device
    ShowsName: String;
  end;

  TInt64Array = array of Int64;
  TSymbolRowArray = array of TSymbolRow;
  TValueRowArray = array of TValueRow;
  TProductRowArray = array of TProductRow;
  TFieldInfoArray = array of TFieldInfo;
  TQuantityInfoArray = array of TQuantityInfo;
  TObjectRefArray = array of TObjectRef;

  { an object of a part drawn by a symbol of a given standard and purpose (TPartsLibrary.ShowsInUse) }
  TShowsUse = record
    Standard, Purpose: String;
    ObjectID: Int64;
  end;
  TShowsUseArray = array of TShowsUse;

  { a pin of a symbol that is about to be placed: its number and name and where it is on the symbol }
  TSymPin = record
    Number, Name: String;
    X, Y: Double;
  end;
  TSymPinArray = array of TSymPin;
  TKindInfoArray = array of TKindInfo;
  TPartRatingArray = array of TPartRating;
  TProductInfoArray = array of TProductInfo;

  { a footprint of a product (B9b): the drawing is TinyCAD symbol XML at 5 units to the millimetre, its top left at 0, 0; Width and Height are the size in millimetres }
  TOutlineInfo = record
    OutlineID, ProductID: Int64;
    Name, Units: String;
    Width, Height: Double;
    TerminalCount: Integer;
    MountProductID: Int64;        // J70: 0 the product alone; else it drawn fitted on that base
  end;

  { J70: a mounting type or a form factor (MountingType, FormFactor); Rail: the DIN rail a mounting type clips on ('din35', 'din15'), else '' }
  TMountingInfo = record
    ID: Int64;
    Code, Name, Rail, Typical: String;
  end;
  TMountingInfoArray = array of TMountingInfo;

  { J70: a base a product plugs into (ProductMount) }
  TProductBaseInfo = record
    BaseID: Int64;
    Manufacturer, MPN, Description: String;
    Qty: Integer;
  end;
  TProductBaseInfoArray = array of TProductBaseInfo;
  TOutlineInfoArray = array of TOutlineInfo;
  { where a terminal (an object of the part) is on the footprint, in the units of its drawing }
  TOutlineTerminal = record
    ObjectID: Int64;
    X, Y: Double;
  end;
  TOutlineTerminalArray = array of TOutlineTerminal;
  { a 3D model of a product (B9d): the file kept in the library (Embedded, Data) or only its name (a link to a file kept elsewhere); Width, Height and
    Depth in millimetres (the model's X, Y, Z); Units the file's own units }
  TModelInfo = record
    ModelID, ProductID: Int64;
    Format, Units, FileName, Mounting, OriginNote: String;
    Width, Height, Depth: Double;
    Embedded: Boolean;
    DataSize: Int64;
    { J57: LinkedTo the model whose file this one uses (0: its own); LinkedName that model's product (Manufacturer MPN); UsedBy how many other models
      use this one's file; ProductName this model's own product (AllModels) }
    LinkedTo: Int64;
    LinkedName, ProductName: String;
    UsedBy: Integer;
  end;
  TModelInfoArray = array of TModelInfo;
  { where a terminal is on a 3D model (B9d2): mm in the model's axes, and the direction it faces (wires come in along it) }
  TModelTerminal = record
    ObjectID: Int64;
    X, Y, Z, NX, NY, NZ: Double;
  end;
  TModelTerminalArray = array of TModelTerminal;

  { one step of the undo list of a library: a copy of the whole file (VACUUM INTO) from before the edit, and what the edit was }
  TUndoEntry = record
    FileName, Name: String;
  end;

  TPartsLibrary = class
  private
    FDb: Psqlite3;
    FReadOnly: Boolean;
    FLockedName: String;
    FUndo, FRedo: array of TUndoEntry;     // B11: the copies to go back to (newest last) and to go forward to
    FPendingFile, FPendingName: String;     // the copy taken before the edit in progress, and the edit's name (from its first statement)
    FNextUndoName: String;
    FUndoOff: Boolean;
    FUndoProblem: String;
    FUndoSeq: Integer;
    FBatch: Integer;             // > 0 while an import runs: its edits share one transaction (BeginTx / CommitTx / RollbackTx do nothing then)
    FFileName: String;
    FSchemaVersion: Integer;
    FLibraryName, FLibraryUID, FLibraryDescription, FLibraryAuthor: String;
    FClasses: array of TPartClassInfo;
    FParts: array of TPartInfo;
    function Prepare(const SQL: String): Psqlite3_stmt;
    procedure Exec(const SQL: String);
    function QueryInt(const SQL: String): Int64;
    procedure Touch;
    procedure Mutate(const Steps: array of String);
    function RevisionAfter(PartIndex: Integer): String;
    function NextRevision(const Rev: String): String;
    procedure CheckSymbolInfo(PartID: Int64; const AStandard, APurpose: String);
    procedure OpenAs(const AFileName: String; AEdit: Boolean);
    procedure RequireEdit;
    procedure BeginUndo;
    procedure EndUndo(Keep: Boolean);
    function TakeSnapshot: String;
    procedure RestoreFrom(const AFile: String);
    procedure DropUndoFiles(var AList: array of TUndoEntry);
    procedure TrimUndo;
    procedure NoteStatement(const SQL: String);
    procedure BeginTx;
    procedure CommitTx;
    procedure RollbackTx;
    procedure RunWithBlob(const Sql, Blob: String);
    function FieldValueText(const FieldType: String; ValueNum: Double; const ValueText: String): String;
    procedure CheckProduct(ProductID, ClassID: Int64; const AManufacturer, AMPN, AStatus: String);
    function ProductAppliesSql(const AAppliesTo: String): String;
    function QueryText(const SQL: String): String;
    function RatingValuesSql(const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double; out QUnit: String): String;
    function RatingObjectSql(PartID, ObjectID: Int64): String;
    function BadInheritance: Int64;
    procedure ClassTransaction(const Steps: array of String);
    function FieldNameTaken(AClassID: Int64; const AName: String; AExceptField: Int64): Boolean;
    procedure LoadAll;
    function GetPart(Index: Integer): TPartInfo;
    function GetClass(Index: Integer): TPartClassInfo;
  public
    destructor Destroy; override;
    { opens the file for reading only (the default: the library panel, placing parts, checks) }
    procedure Open(const AFileName: String);
    { opens it for editing: takes the edit lock (<file>.lock) and raises EPartsError when another program is editing the file }
    procedure OpenForEdit(const AFileName: String);
    property ReadOnly: Boolean read FReadOnly;
    { copies the file next to itself as <file>.<yyyymmdd-hhnnss>.bak before a bulk edit (the newest 5 are kept); returns the copy's name, '' when it could not be made }
    function BackupBeforeBulk: String;
    procedure Close;
    { reads the library details, classes and parts from the file again (it was changed through another connection) }
    procedure Reload;
    { --- B11: undo of the edits made through this object (in this session) --- }
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    function UndoName: String;              // what Undo would take back ('' when nothing)
    function RedoName: String;
    procedure Undo;
    procedure Redo;
    procedure ClearUndo;
    { the name the next edit gets in the Undo list, instead of the one made from its first statement; used once }
    property NextUndoName: String read FNextUndoName write FNextUndoName;
    { '' when undo works; else why it does not (SQLite older than 3.27 has no VACUUM INTO, the file is too large) }
    property UndoProblem: String read FUndoProblem;
    { B14/B13: the rows of a SELECT (every column as text, NULL as ''); for reports and checks, never for changing the file }
    function QueryRows(const SQL: String): TStringRows;
    function PartCount: Integer;
    function ClassCount: Integer;
    function FindPart(const UID: String): Integer;
    { the PNG (the bytes) of the part's icon whose size is nearest to Wanted; '' when the part has none; ActualSize is the size of the one found }
    function GlyphPng(PartID: Int64; Wanted: Integer; out ActualSize: Integer): String;
    { the glyph rows of a part: one PNG per square size }
    procedure SetGlyph(PartID: Int64; Size: Integer; const Png: String);
    procedure ClearGlyphs(PartID: Int64);
    function GlyphSizeList(PartID: Int64): TInt64Array;
    { the part's schematic symbol as TinyCAD XML (the BaseDefault one, else the first of purpose 'schematic'); '' when it has none }
    function SymbolXml(PartID: Int64): String;
    function Ratings(PartID: Int64): TPartRatingArray;
    procedure CheckObject(PartID, ObjectID, ParentID, KindID: Int64; const AName: String);
    function ObjectParentSql(ParentID: Int64): String;
    { the quantities that can be rated (name, its one unit, how a product is judged) and the child objects of a part a requirement can apply to }
    function Quantities: TQuantityInfoArray;
    function PartObjects(PartID: Int64): TObjectRefArray;
    { the terminals of a part: its objects of kind Terminal or a kind made from it, in the order of PartObjects (B9c2: placed on footprints) }
    function TerminalObjects(PartID: Int64): TObjectRefArray;
    function ObjectKinds(PartID: Int64): TKindInfoArray;
    function KindIDOfName(const AName: String): Int64;
    function ObjectSubtreeCount(ObjectID: Int64): Integer;
    function Products(PartID: Int64): TProductInfoArray;
    { --- products (the catalog items a generic part can be satisfied by) --- }
    function ProductRows: TProductRowArray;
    { --- the schematic symbols of a part (the drawing is TinyCAD symbol XML); the first schematic one becomes the default; every change raises the part's Revision --- }
    { --- bulk products: CSV text with a header row; columns Manufacturer, MPN (required), Series, Class, Status, Description, Part, Preferred, Quantity, Unit, Condition, AppliesTo, Min,
        Typ, Max in any order; all or nothing --- }
    function ImportProductsCsv(const Text: String): TProductImportResult;
    { B13: takes the parts and products of another parts file that this one does not have (matched by UID) into this one: new classes, kinds, fields and quantities by name, new parts
      with everything that belongs to them, new products with theirs. Nothing here is ever overwritten: a part or product with the same UID but other content, a name already taken,
      a class that differs are listed in Conflicts and left out. All or nothing; Apply = False does the merge and takes it back again (a preview with the exact counts). A backup is
      made first and the merge is one step of Undo. Raises EPartsError (file unchanged) when the other file cannot be merged }
    function MergeFrom(const AFile: String; Apply: Boolean): TMergeResult;
    function ExportProductsCsv: String;
    { reads everything again (another connection changed the file) }
    procedure Reread;
    function SymbolRows(PartID: Int64): TSymbolRowArray;
    { the objects of a part a symbol can draw: every Coil, Pole and Contact (or a kind below one of them), in the order of PartObjects }
    function FunctionObjects(PartID: Int64): TObjectRefArray;
    { FunctionObjects without the ones another symbol of the part (not ExceptSymbolID) already shows: what a symbol can still be given to show }
    function UnshownObjects(PartID, ExceptSymbolID: Int64; const AStandard: String = ''; const APurpose: String = ''): TObjectRefArray;
    { the objects the part's other symbols show, each with the symbol's standard and purpose (for the Shows list of the Symbol Properties dialog) }
    function ShowsInUse(PartID, ExceptSymbolID: Int64): TShowsUseArray;
    { the drawing standard of the part's default symbol ('' when the part has none) }
    function DefaultStandard(PartID: Int64): String;
    { the Form value (NO, NC ...) of a contact object; '' when it has none }
    function ContactForm(ObjectID: Int64): String;
    { a virtual object has no symbol and is not offered anywhere to be drawn: a contact or a pole whose Form is 'virtual' }
    function IsVirtualObject(ObjectID: Int64): Boolean;
    { FunctionObjects without the virtual ones: what can be drawn, placed or chosen from a list }
    function PlaceableObjects(PartID: Int64): TObjectRefArray;
    { the contacts of a part (kind Contact) with their forms, in the order of PartObjects; the virtual ones are not listed }
    function ContactObjects(PartID: Int64): TContactInfoArray;
    { Poles and Contacts: gives the Contact kind its Delay (none / on-delay / off-delay) and DelaySecs fields when the file does not have them yet (files made before them) }
    procedure EnsureDelayFields;
    { adds the Form 'virtual' to the Contact kind's list of forms when the file does not have it (files made before it) }
    procedure EnsureVirtualForm;
    { the values a Contact field takes (Form, Delay) as a comma list, '' when it has none }
    function ContactEnum(const AField: String): String;
    { the values the Pole kind's Form takes (standard, virtual) as a comma list; EnsureDelayFields gives a file the field when it has none }
    function PoleFormEnum: String;
    { sets the Form of a pole: standard or virtual (a virtual pole has no symbol and is not offered to be drawn; its contacts are separate objects) }
    procedure SetPoleForm(ObjectID: Int64; const AForm: String);
    { the coils, poles and contacts of a part in tree order, with each contact's Form, Delay and delay time }
    function SwitchRows(PartID: Int64): TSwitchRowArray;
    { adds the next Pole (named Pole n, PoleNo n) with one Contact inside it of this Form and delay; returns the pole's ObjectID }
    function AddSwitchPole(PartID: Int64; const AForm, ADelay: String; ADelaySecs: Double): Int64;
    { adds a Contact (named Contact n) inside the pole (0 = directly in the part); returns its ObjectID }
    function AddSwitchContact(PartID, PoleID: Int64; const AForm, ADelay: String; ADelaySecs: Double): Int64;
    { sets a contact's designator, Form, Delay and delay time in one revision step; a time needs a delay (on-delay / off-delay), none clears it }
    procedure SetSwitchContact(ObjectID: Int64; const ADesignator, AForm, ADelay: String; ADelaySecs: Double);
    { moves an object (with everything below it) into another parent (0 = directly in the part), before BeforeID (0 = after the parent's last object); one revision step }
    procedure MoveSwitchObject(ObjectID, NewParentID, BeforeID: Int64);
    { the drawing of a schematic symbol of the part that shows a contact, preferring one whose contact has this Form; '' when the part has none }
    function ContactSymbolXml(PartID: Int64; const Form: String): String;
    function ContactSymbolXmlOf(PartID: Int64; const Form, AStandard: String): String;
    { the drawing of the schematic symbol of the part that shows this object (a contact with no symbol of its own gets the contact symbol of its Form); '' when there is none }
    function ObjectSymbolXml(PartID, ObjectID: Int64; const Form: String): String;
    { SymbolID draws ObjectID (0 = the whole device); refused unless the object is one of FunctionObjects of the symbol's part. The part's Revision goes up }
    procedure SetSymbolShows(SymbolID, ObjectID: Int64);
    function SymbolDrawing(SymbolID: Int64): String;
    function SymbolPartID(SymbolID: Int64): Int64;
    { J63: the part's class is Enclosure or below it; the purposes its symbols may have (cabinet, subpanel for an enclosure; else schematic, oneline,
      panel, block) }
    function IsEnclosurePartID(PartID: Int64): Boolean;
    function SymbolPurposes(PartID: Int64): TStringDynArray;
    function AddSymbol(PartID: Int64; const AStandard, APurpose, AName, ABlob: String): Int64;
    { says which child object of the part a pin of the symbol is (at X, Y of the symbol); raises EPartsError for a symbol or object that is not there or not of the same part }
    procedure AddSymbolPin(SymbolID, ObjectID: Int64; X, Y: Double; ADirection: Integer);
    procedure UpdateSymbolDrawing(SymbolID: Int64; const ABlob: String);
    procedure UpdateSymbolInfo(SymbolID: Int64; const AStandard, APurpose, AName: String);
    procedure SetDefaultSymbol(PartID, SymbolID: Int64);
    { Parts > Change Default Standard: every part whose first schematic symbol of that drawing standard (in the order of SymbolRows) is not its default gets it as its
      default; a part with no schematic symbol of that standard is left as it is. One change (one undo step) for the whole library. Returns how many parts changed; Missing is
      how many parts have no schematic symbol of that standard. }
    { several edits as one: one transaction and one undo step named AName (EndGroup(False) takes them all back); groups do not nest }
    procedure BeginGroup(const AName: String);
    procedure EndGroup(Keep: Boolean);
    function ApplyDefaultStandard(const AStandard: String; out Missing: Integer; out ChangedIDs: TInt64Array): Integer;
    procedure DeleteSymbol(SymbolID: Int64);
    { --- the values of fields: of the part (its class's fields) and of its child objects (their kinds' fields) --- }
    function FieldValues(PartID: Int64): TValueRowArray;
    procedure SetFieldValue(PartID, ObjectID, FieldID: Int64; const AValue: String);
    function ProductRatings(ProductID: Int64): TPartRatingArray;
    function AppliesToChoices(ClassID: Int64): TStringDynArray;
    function SuggestionState(PartID, ProductID: Int64): Integer;
    procedure SetSuggestion(PartID, ProductID: Int64; State: Integer);
    { manufacturer + model number are unique (any case); the class must not be abstract; every change raises the product's Revision and stamps Modified. Raise EPartsError when refused }
    function AddProduct(ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Int64;
    { a new product with these details and copies of the source's ratings, footprints, 3D models, documents, approvals and options }
    function DuplicateProduct(SourceID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Int64;
    procedure UpdateProduct(ProductID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String);
    procedure DeleteProduct(ProductID: Int64);
    { ---- footprints (B9b): Outline2D, one or more per product; the drawing is TinyCAD symbol XML ---- }
    function Outlines(ProductID: Int64): TOutlineInfoArray;
    function OutlineDrawing(OutlineID: Int64): String;
    function AddOutline(ProductID: Int64; const AName, ADrawing: String; AWidthMm, AHeightMm: Double): Int64;
    procedure UpdateOutline(OutlineID: Int64; const AName, ADrawing: String; AWidthMm, AHeightMm: Double);
    procedure DeleteOutline(OutlineID: Int64);
    function OutlineTerminals(OutlineID: Int64): TOutlineTerminalArray;
    procedure SetOutlineTerminal(OutlineID, ObjectID: Int64; X, Y: Double);
    procedure ClearOutlineTerminal(OutlineID, ObjectID: Int64);
    { J70: the base a footprint shows the product fitted on (0: the product alone) }
    procedure SetOutlineMount(OutlineID, BaseID: Int64);
    { ---- J70: mounting types and form factors of products; bases products plug into ---- }
    function MountingTypes: TMountingInfoArray;
    function FormFactors: TMountingInfoArray;
    { the mounting types of a product (MountingType IDs) and setting them (all at once: one undo step) }
    function ProductMountings(ProductID: Int64): TInt64DynArray;
    procedure SetProductMountings(ProductID: Int64; const AIDs: array of Int64);
    { the form factor of a product (0 none) }
    function ProductFormFactor(ProductID: Int64): Int64;
    procedure SetProductFormFactor(ProductID, AFormFactorID: Int64);
    { the bases a product plugs into, and adding (or changing the quantity of) and removing one }
    function ProductBases(ProductID: Int64): TProductBaseInfoArray;
    procedure SetProductBase(ProductID, BaseID: Int64; AQty: Integer);
    procedure DeleteProductBase(ProductID, BaseID: Int64);
    { ---- B9d: 3D models of a product (Model3D) ---- }
    { the product's models, oldest first }
    function Models(ProductID: Int64): TModelInfoArray;
    { a model added: AData the file's bytes ('' a link: only AFileName is kept); returns its ModelID }
    function AddModel(ProductID: Int64; const AFormat, AUnits, AFileName, AData: String; AWidth, AHeight, ADepth: Double; const AMounting, AOriginNote: String): Int64;
    { what is said of a model (not its file) }
    procedure UpdateModel(ModelID: Int64; const AFormat, AUnits: String; AWidth, AHeight, ADepth: Double; const AMounting, AOriginNote: String);
    { another file for the model (embedded or a link, as for AddModel); its size stays unless the caller changes it }
    procedure ReplaceModelFile(ModelID: Int64; const AFileName, AData: String);
    { the embedded file's bytes ('' for a link to a file outside); a model linked to another gives that one's }
    function ModelData(ModelID: Int64): String;
    procedure DeleteModel(ModelID: Int64);
    { J57: the models of the whole library but those of one product (0: all), by product, with ProductName }
    function AllModels(ExceptProductID: Int64): TModelInfoArray;
    { J57: a model of the product from another model of the library: ALink uses its file (one copy kept for both), else a copy of the file; what is said of
      it and its terminal places come along. Returns the new ModelID }
    function AddModelFrom(ProductID, SourceModelID: Int64; ALink: Boolean): Int64;
    { B9d2: the terminals placed on a model }
    function ModelTerminals(ModelID: Int64): TModelTerminalArray;
    procedure SetModelTerminal(ModelID, ObjectID: Int64; X, Y, Z, NX, NY, NZ: Double);
    procedure ClearModelTerminal(ModelID, ObjectID: Int64);
    { ratings of a product: AAppliesTo '' = the whole product, an object's name, or 'kind:Contact'; the value rules are those of AddRating }
    function AddProductRating(ProductID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Int64;
    procedure UpdateProductRating(RatingID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double);
    procedure DeleteProductRating(RatingID: Int64);
    function PartCopyOf(PartIndex: Integer): TPartCopy;
    { D2b: for each pin of a symbol of the part (Xml is the symbol drawing as SymbolXml gives it) the library object it is - by the SymbolPin row at its position, else by the object's
      designator, else by its name - and the attributes of that object: the Signal, Direction and Function values, the voltage and the current from its ratings (the object's own,
      else those of the objects above it, else the part's), the channel it belongs to. A pin that is no object of the part still gets an entry, with only its number and name. }
    { C1: the IDs of the parts a text is found in beyond their own name, class and description: the manufacturer, model number or series of a product suggested for the part (or of a
      product of the part's class), and the tags of the part; the text is compared ignoring case }
    function PartIDsWithText(const Text: String): TInt64Array;
    { C2: how many products are suggested for the part (PartProduct rows) }
    function SuggestedProductCount(PartID: Int64): Integer;
    function BindPins(PartID: Int64; const Xml: String; const Pins: TSymPinArray): TPartPinArray;
    { --- editing (each call is one transaction; the part list is read again afterwards, so the indexes of Parts can change) --- }
    { requirements of a part: ObjectID 0 = the whole part. AUnit '' takes the quantity's unit; any other must be it. At least one of min / typ / max, and min <= typ <= max.
      The part's Revision goes up by one and Modified is stamped, as for any change of the part. Raise EPartsError when refused (nothing changes) }
    function AddRating(PartID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Int64;
    procedure UpdateRating(RatingID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double);
    procedure DeleteRating(RatingID: Int64);
    { child objects of a part (terminals, poles, channels ...): the kind must be one the part's class allows, the name is unique in the part, the parent is another object of the part
      (never the object itself or one below it); the part's Revision goes up. Deleting takes the objects below with it and is refused while a symbol pin, outline or 3D terminal uses them }
    function AddObject(PartID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer): Int64;
    procedure UpdateObject(ObjectID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer);
    procedure DeleteObject(ObjectID: Int64);
    { a new generic part of a (non abstract) class; returns its PartID. Raises EPartsError when the name is empty or the class has a part of that name already }
    function AddPart(const AName: String; AClassID: Int64; const ARefPrefix, ADescription: String): Int64;
    { changes name, reference letters, description and status ('active', 'obsolete', 'preview', 'custom') of a part; its Revision goes up by one and Modified is stamped }
    procedure UpdatePart(PartID: Int64; const AName, ARefPrefix, ADescription, AStatus: String);
    { a full copy of a part (values, child objects with their values, requirements, links, symbols with their pins, icons, tags, rules, suggested products) under a new name and GUID; returns its PartID }
    function DuplicatePart(PartID: Int64; const NewName: String): Int64;
    { how many products are listed as suitable for the part (PartProduct); deleting the part removes those suggestions, the products stay }
    function SuggestionCount(PartID: Int64): Integer;
    { deletes a part with everything that belongs to it, and the suggestions and rules that point at it }
    procedure DeletePart(PartID: Int64);
    { the name, description and author of the library (LibraryInfo) }
    procedure SetLibraryInfo(const AName, ADescription, AAuthor: String);
    function PartIndexOfID(PartID: Int64): Integer;
    { --- classes and their fields (the class tree editor) --- }
    function ClassIndexOfID(ClassID: Int64): Integer;
    function ClassPartCount(ClassID: Int64): Integer;
    function ClassProductCount(ClassID: Int64): Integer;
    { the whole field set of a class: the ancestors' fields from the root down (FromParent = True), then its own }
    function ClassFieldList(ClassID: Int64): TFieldInfoArray;
    function FieldValueCount(FieldID: Int64): Integer;
    { a new class under a parent (0 = a root); returns its ClassID }
    function AddClass(const AName: String; AParentID: Int64; AAbstract: Boolean; const ADescription: String): Int64;
    { the enclosure classes (Enclosure, SafetyLabel, the kind CoverHardware and their fields: PARTS_ENCLOSURE_SQL), the pieces that are not there yet,
      as one change; True when something was added (False: they were all there) }
    function AddEnclosureClasses: Boolean;
    { name, parent (moves the class with its subclasses), abstract flag and description }
    procedure UpdateClass(AClassID: Int64; const AName: String; AParentID: Int64; AAbstract: Boolean; const ADescription: String);
    { refused while the class has subclasses, parts, products or rules that name it }
    procedure DeleteClass(AClassID: Int64);
    function AddField(AClassID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADescription: String): Int64;
    procedure UpdateField(AFieldID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADescription: String);
    procedure DeleteField(AFieldID: Int64);
    function ProductChoiceOf(ProductID: Int64): TProductChoice;
    property Parts[Index: Integer]: TPartInfo read GetPart;
    property Classes[Index: Integer]: TPartClassInfo read GetClass;
    property SchemaVersion: Integer read FSchemaVersion;
    property LibraryName: String read FLibraryName;
    property LibraryUID: String read FLibraryUID;
    property LibraryDescription: String read FLibraryDescription;
    property LibraryAuthor: String read FLibraryAuthor;
    property FileName: String read FFileName;
  end;

{ brings the file at Path up to version Current by running Steps[v - 1] (the SQL text of the step v -> v+1, statements separated by semicolons) for each version v
  it is behind; returns the version the file has afterwards. The rules are in the unit's header; Current and Steps are parameters so the machinery can be tested
  before a real step exists. Raises EPartsError when the file is newer, not ours, or a step fails (that step is undone and the backup is kept). }
function UpgradePartsFile(const Path: String; Current: Integer; const Steps: array of String): Integer;

{ makes a new, empty parts file at Path (which must not exist): the schema of this program's version, the starting classes, fields, child kinds and rating
  quantities, FormatInfo, LibraryInfo with a new GUID and no parts or products. Raises EPartsError (and leaves no file) when it cannot. }
procedure CreatePartsFile(const Path, LibName, Description, Author: String);

{ Reads the pictures (PartGlyph) of a parts file through a connection of its own, so a background thread can do it while the library object is used by the program's main thread.
  One reader per thread; it opens the file read only. Create raises EPartsError when the file cannot be opened. }
type
  TGlyphReader = class
  private
    FDb: Psqlite3;
    FSt: Psqlite3_stmt;
  public
    constructor Create(const AFileName: String);
    destructor Destroy; override;
    { the PNG bytes of the part's picture nearest to Wanted pixels (the larger at equal distance), '' when it has none; ActualSize is the size found }
    function Png(PartID: Int64; Wanted: Integer; out ActualSize: Integer): String;
  end;

implementation


uses UStrings;

{ ===========================================================================
  ColText  (function)
  Parameters:
    St: Psqlite3_stmt - the statement
    Col: Integer - column number
  Returns:
    String - the column as text, empty for NULL
  Notes:
    Reads a result column as text (also a number).
  =========================================================================== }
function ColText(St: Psqlite3_stmt; Col: Integer): String;
var
  P: PChar;
begin
  P := PChar(sqlite3_column_text(St, Col));
  if P = nil then
    Result := ''
  else
    SetString(Result, P, sqlite3_column_bytes(St, Col));
end;

{ ===========================================================================
  OpenDb  (function)
  Parameters:
    const Path: String - the file
  Returns:
    Psqlite3 - the open database (the caller closes it)
  Notes:
    Opens an existing file (never creates one) and raises EPartsError with SQLite's message when it cannot.
  =========================================================================== }
function OpenDb(const Path: String; AReadOnly: Boolean = False): Psqlite3;
var
  Flags: Integer;
begin
  Result := nil;
  if AReadOnly then
    Flags := SQLITE_OPEN_READONLY
  else
    Flags := SQLITE_OPEN_READWRITE;
  EnsureSqlite;
  if not FileExists(Path) then
    raise EPartsError.Create(Format(rsThePartsFileDoesNot, [Path]));
  if sqlite3_open_v2(PChar(Path), @Result, Flags, nil) = SQLITE_OK then
    sqlite3_busy_timeout(Result, 3000)      { (a file in use by another program is waited for a little, then reported as busy) }
  else
  begin
    sqlite3_close(Result);
    raise EPartsError.Create(Format(rsCannotOpenThePartsFile, [Path]));
  end;
end;

{ ===========================================================================
  DbExec  (procedure)
  Parameters:
    Db: Psqlite3 - the database
    const SQL: String - one or more statements
  Notes:
    Runs statements that return no rows; raises EPartsError with SQLite's message on failure.
  =========================================================================== }
procedure DbExec(Db: Psqlite3; const SQL: String);
var
  Err: PChar;
  Msg: String;
begin
  Err := nil;
  if sqlite3_exec(Db, PChar(SQL), nil, nil, @Err) <> SQLITE_OK then
  begin
    if Err <> nil then
      Msg := String(Err)
    else
      Msg := rsUnknownError;
    sqlite3_free(Err);
    raise EPartsError.Create(Msg);
  end;
end;

{ ===========================================================================
  FormatAndVersion  (procedure)
  Parameters:
    Db: Psqlite3 - the open database
    out Version: Integer - SchemaVersion of FormatInfo
  Notes:
    Checks the file is a TyCAD parts file (a table FormatInfo whose Format is 'TyCAD-Parts'); a TinyCAD library or any other database is refused.
  =========================================================================== }
procedure FormatAndVersion(Db: Psqlite3; out Version: Integer);
var
  St: Psqlite3_stmt;
begin
  St := nil;
  if sqlite3_prepare_v2(Db, 'select Format, SchemaVersion from FormatInfo', -1, @St, nil) <> SQLITE_OK then
  begin
    if Pos('locked', String(sqlite3_errmsg(Db))) > 0 then
      raise EPartsError.Create(rsPartsFileBusy);
    raise EPartsError.Create(rsThisIsNotATyCAD);
  end;
  try
    if (sqlite3_step(St) <> SQLITE_ROW) or (ColText(St, 0) <> 'TyCAD-Parts') then
      raise EPartsError.Create(rsThisIsNotATyCAD);
    Version := sqlite3_column_int(St, 0 + 1);
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  DbSchemaVersion  (function)
  Parameters:
    Db: Psqlite3 - an open file
  Returns:
    Integer - PRAGMA schema_version (SQLite's count of schema changes; an upgrade step that changes the schema's text sets it one higher, {SV+1})
  =========================================================================== }
function DbSchemaVersion(Db: Psqlite3): Integer;
var
  St: Psqlite3_stmt;
begin
  Result := 0;
  if sqlite3_prepare_v2(Db, 'PRAGMA schema_version', -1, @St, nil) = SQLITE_OK then
  begin
    if sqlite3_step(St) = SQLITE_ROW then
      Result := sqlite3_column_int(St, 0);
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  UpgradePartsFile  (function)
  Parameters:
    const Path: String - the file
    Current: Integer - the version wanted
    const Steps: array of String - Steps[v - 1] is the SQL of the step v -> v + 1
  Returns:
    Integer - the version the file has afterwards
  Notes:
    Follows the rules in the unit header: untouched when already current; refuses a newer file and a file that is not ours (without writing); checks every
    step exists before touching anything; copies <file>.v<old>.bak; runs each step in one transaction that also writes FormatInfo, PRAGMA user_version and
    SchemaHistory; a failing step is rolled back and reported, the steps already done stay.
  =========================================================================== }
function UpgradePartsFile(const Path: String; Current: Integer; const Steps: array of String): Integer;
var
  Db: Psqlite3;
  V, K: Integer;
  Stp: String;
  Src, Dst: TFileStream;
begin
  Db := OpenDb(Path);
  try
    FormatAndVersion(Db, V);
    Result := V;
    if V = Current then
      Exit;
    if V > Current then
      raise EPartsError.CreateFmt(rsThePartsFileIsVersion, [V, Current]);
    for K := V to Current - 1 do
      if (K - 1 > High(Steps)) or (K - 1 < 0) then
        raise EPartsError.CreateFmt(rsNoUpgradeStepFromVersion, [K]);
  finally
    sqlite3_close(Db);
  end;
  Src := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Dst := TFileStream.Create(Format('%s.v%d.bak', [Path, V]), fmCreate);
    try
      Dst.CopyFrom(Src, 0);
    finally
      Dst.Free;
    end;
  finally
    Src.Free;
  end;
  Db := OpenDb(Path);
  try
    for K := V to Current - 1 do
    begin
      DbExec(Db, 'BEGIN');
      try
        Stp := Steps[K - 1];
        if Pos('{SV+1}', Stp) > 0 then
          Stp := StringReplace(Stp, '{SV+1}', IntToStr(DbSchemaVersion(Db) + 1), [rfReplaceAll]);
        DbExec(Db, Stp);
        DbExec(Db, Format('update FormatInfo set SchemaVersion=%d', [K + 1]));
        DbExec(Db, Format('insert into SchemaHistory values (%d,%d,datetime(''now''),''TyCAD'','''')', [K, K + 1]));
        DbExec(Db, Format('PRAGMA user_version=%d', [K + 1]));
        DbExec(Db, 'COMMIT');
      except
        on E: Exception do
        begin
          try
            DbExec(Db, 'ROLLBACK');
          except
          end;
          raise EPartsError.CreateFmt(rsStepFailedAndWasUndone, [K, K + 1, E.Message, Path, V]);
        end;
      end;
      Result := K + 1;
    end;
  finally
    sqlite3_close(Db);
  end;
end;

{ ===========================================================================
  TPartsLibrary.Destroy  (destructor)
  Parameters:  none
  Notes:
    Closes the file.
  =========================================================================== }
destructor TPartsLibrary.Destroy;
begin
  Close;
  inherited Destroy;
end;

{ ===========================================================================
  TPartsLibrary.Prepare  (function)
  Parameters:
    const SQL: String - the statement
  Returns:
    Psqlite3_stmt - the statement (finalise when done)
  Notes:
    Compiles a statement; a failure raises EPartsError with SQLite's message.
  =========================================================================== }
function TPartsLibrary.Prepare(const SQL: String): Psqlite3_stmt;
begin
  Result := nil;
  if sqlite3_prepare_v2(FDb, PChar(SQL), -1, @Result, nil) <> SQLITE_OK then
  begin
    if Pos('locked', String(sqlite3_errmsg(FDb))) > 0 then
      raise EPartsError.Create(rsPartsFileBusy);
    raise EPartsError.Create(rsCannotReadThePartsFile + String(sqlite3_errmsg(FDb)));
  end;
end;

{ ===========================================================================
  TPartsLibrary.Exec  (procedure)
  Parameters:
    const SQL: String - the statement
  Notes:
    Runs a statement that returns no rows.
  =========================================================================== }
procedure TPartsLibrary.Exec(const SQL: String);
begin
  if FPendingFile <> '' then
    NoteStatement(SQL);
  DbExec(FDb, SQL);
end;

{ ===========================================================================
  The edit lock (B10).  A file opened for editing has a lock file <file>.lock whose stream stays open, exclusive, for as long as the file is open for editing in this program;
  the operating system lets go of it when the program ends, so a crash leaves no stale lock. A second program that wants to edit the same file is refused. Inside this program
  several connections may edit one file (the library editor, Make Part from Symbol, the symbol editor): the lock is counted.
  =========================================================================== }
type
  TEditLock = class
    Name: String;
    Stream: TFileStream;
    Count: Integer;
  end;

var
  EditLocks: TList;

function FindEditLock(const AName: String): TEditLock;
var
  i: Integer;
begin
  Result := nil;
  if EditLocks = nil then
    Exit;
  for i := 0 to EditLocks.Count - 1 do
    if SameFileName(TEditLock(EditLocks[i]).Name, AName) then
      Exit(TEditLock(EditLocks[i]));
end;

procedure AcquireEditLock(const AFileName: String);
var
  L: TEditLock;
  S: TFileStream;
  Info: String;
begin
  if EditLocks = nil then
    EditLocks := TList.Create;
  L := FindEditLock(AFileName);
  if L <> nil then
  begin
    Inc(L.Count);
    Exit;
  end;
  try
    S := TFileStream.Create(AFileName + '.lock', fmCreate or fmShareExclusive);
  except
    on E: Exception do
      raise EPartsError.Create(Format(rsPartsFileInUse, [ExtractFileName(AFileName)]));
  end;
  Info := IntToStr(GetProcessID) + LineEnding;
  S.WriteBuffer(Info[1], Length(Info));
  L := TEditLock.Create;
  L.Name := AFileName;
  L.Stream := S;
  L.Count := 1;
  EditLocks.Add(L);
end;

procedure ReleaseEditLock(const AFileName: String);
var
  L: TEditLock;
begin
  L := FindEditLock(AFileName);
  if L = nil then
    Exit;
  Dec(L.Count);
  if L.Count > 0 then
    Exit;
  EditLocks.Remove(L);
  L.Stream.Free;
  DeleteFile(AFileName + '.lock');
  L.Free;
end;

{ ===========================================================================
  TPartsLibrary.Open  (procedure)
  Parameters:
    const AFileName: String - the parts file
  Notes:
    Opens the file by the rules in the unit header (upgrading it when it is older), turns foreign keys on and reads the library's name and GUID, the class
    tree and the list of parts (sorted by class name, then part name, ignoring case). Raises EPartsError when the file cannot be used.
  =========================================================================== }
procedure TPartsLibrary.Open(const AFileName: String);
begin
  OpenAs(AFileName, False);
end;

procedure TPartsLibrary.OpenForEdit(const AFileName: String);
begin
  OpenAs(AFileName, True);
end;

procedure TPartsLibrary.OpenAs(const AFileName: String; AEdit: Boolean);
var
  i: Integer;
begin
  Close;
  if AEdit then
  begin
    AcquireEditLock(AFileName);
    FLockedName := AFileName;      { (Close lets it go again, whatever goes wrong below) }
  end;
  try
    FSchemaVersion := UpgradePartsFile(AFileName, PARTS_SCHEMA_CURRENT, PARTS_SCHEMA_STEPS);
    FDb := OpenDb(AFileName, not AEdit);
    FFileName := AFileName;
    FReadOnly := not AEdit;
    Exec('PRAGMA foreign_keys=ON');
    { the indexes are not part of the format: a file made before they were added gets them when it is opened for editing (without them the fit views take many seconds on a large library) }
    if AEdit then
      for i := Low(PARTS_SCHEMA_SQL) to High(PARTS_SCHEMA_SQL) do
        if Pos('CREATE INDEX IF NOT EXISTS', PARTS_SCHEMA_SQL[i]) = 1 then
          Exec(PARTS_SCHEMA_SQL[i]);
    LoadAll;
  except
    Close;
    raise;
  end;
end;

{ ===========================================================================
  TPartsLibrary.Close  (procedure)
  Parameters:  none
  Notes:
    Closes the file and forgets what was read.
  =========================================================================== }
procedure TPartsLibrary.Close;
begin
  ClearUndo;
  if FLockedName <> '' then
    ReleaseEditLock(FLockedName);
  FLockedName := '';
  FReadOnly := True;
  FUndoOff := False;
  FUndoProblem := '';
  if FDb <> nil then
    sqlite3_close(FDb);
  FDb := nil;
  FFileName := '';
  SetLength(FClasses, 0);
  SetLength(FParts, 0);
end;

{ ===========================================================================
  TPartsLibrary.Reload  (procedure)
  Notes:
    Reads everything again from the open file, so changes made through another connection (the library editor's) show.
  =========================================================================== }
procedure TPartsLibrary.Reload;
begin
  if FDb <> nil then
    LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.LoadAll  (procedure)
  Parameters:  none
  Notes:
    Reads LibraryInfo, the class tree and the parts into memory.
  =========================================================================== }
procedure TPartsLibrary.LoadAll;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  FLibraryName := '';
  FLibraryUID := '';
  FLibraryDescription := '';
  FLibraryAuthor := '';
  St := Prepare('select Name, LibraryUID, coalesce(Description, ''''), coalesce(Author, '''') from LibraryInfo limit 1');
  try
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      FLibraryName := ColText(St, 0);
      FLibraryUID := ColText(St, 1);
      FLibraryDescription := ColText(St, 2);
      FLibraryAuthor := ColText(St, 3);
    end;
  finally
    sqlite3_finalize(St);
  end;
  SetLength(FClasses, 0);
  St := Prepare('select ClassID, coalesce(ParentID, 0), Name, Abstract, coalesce(Description, '''') from PartClass order by ClassID');
  try
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(FClasses);
      SetLength(FClasses, N + 1);
      FClasses[N].ID := sqlite3_column_int64(St, 0);
      FClasses[N].ParentID := sqlite3_column_int64(St, 1);
      FClasses[N].Name := ColText(St, 2);
      FClasses[N].Abstract := sqlite3_column_int(St, 3) <> 0;
      FClasses[N].Description := ColText(St, 4);
    end;
  finally
    sqlite3_finalize(St);
  end;
  SetLength(FParts, 0);
  St := Prepare('select p.PartID, p.UID, p.Name, coalesce(p.Description, ''''), c.Name, p.ClassID, coalesce(p.RefPrefix, ''''), p.Status, coalesce(p.Revision, ''''), coalesce(p.Modified, '''') from Part p join PartClass c using(ClassID) ' +
                'order by lower(c.Name), lower(p.Name)');
  try
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(FParts);
      SetLength(FParts, N + 1);
      FParts[N].ID := sqlite3_column_int64(St, 0);
      FParts[N].UID := ColText(St, 1);
      FParts[N].Name := ColText(St, 2);
      FParts[N].Description := ColText(St, 3);
      FParts[N].ClassName := ColText(St, 4);
      FParts[N].ClassID := sqlite3_column_int64(St, 5);
      FParts[N].RefPrefix := ColText(St, 6);
      FParts[N].Status := ColText(St, 7);
      FParts[N].Revision := ColText(St, 8);
      FParts[N].Modified := ColText(St, 9);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

function TPartsLibrary.GetPart(Index: Integer): TPartInfo;
begin
  Result := FParts[Index];
end;

function TPartsLibrary.GetClass(Index: Integer): TPartClassInfo;
begin
  Result := FClasses[Index];
end;

function TPartsLibrary.PartCount: Integer;
begin
  Result := Length(FParts);
end;

function TPartsLibrary.ClassCount: Integer;
begin
  Result := Length(FClasses);
end;

{ ===========================================================================
  TPartsLibrary.FindPart  (function)
  Parameters:
    const UID: String - the part's GUID
  Returns:
    Integer - the index in Parts, -1 when there is none
  Notes:
    Finds a part by its GUID (how a placed part finds the library part again).
  =========================================================================== }
function TPartsLibrary.FindPart(const UID: String): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FParts) do
    if SameText(FParts[i].UID, UID) then
      Exit(i);
end;

{ ===========================================================================
  TPartsLibrary.GlyphPng  (function)
  Parameters:
    PartID: Int64 - the part
    Wanted: Integer - the size in pixels the caller would like
    out ActualSize: Integer - the size of the image returned (0 when none)
  Returns:
    String - the PNG file's bytes, '' when the part has no icon
  Notes:
    Takes the size nearest to Wanted; at equal distance the larger one (it scales down better).
  =========================================================================== }
function TPartsLibrary.GlyphPng(PartID: Int64; Wanted: Integer; out ActualSize: Integer): String;
var
  St: Psqlite3_stmt;
  P: Pointer;
begin
  Result := '';
  ActualSize := 0;
  St := Prepare('select Size, Png from PartGlyph where PartID=? order by abs(Size - ?), Size desc limit 1');
  try
    sqlite3_bind_int64(St, 1, PartID);
    sqlite3_bind_int(St, 2, Wanted);
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      ActualSize := sqlite3_column_int(St, 0);
      P := sqlite3_column_blob(St, 1);
      SetLength(Result, sqlite3_column_bytes(St, 1));
      if Length(Result) > 0 then
        Move(P^, Result[1], Length(Result));
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TGlyphReader  (class)
  Notes:
    The same question as TPartsLibrary.GlyphPng, asked on a separate read only connection (SQLite lets each thread have its own).
  =========================================================================== }
constructor TGlyphReader.Create(const AFileName: String);
begin
  inherited Create;
  FDb := OpenDb(AFileName, True);
  if sqlite3_prepare_v2(FDb, 'select Size, Png from PartGlyph where PartID=? order by abs(Size - ?), Size desc limit 1', -1, @FSt, nil) <> SQLITE_OK then
  begin
    sqlite3_close(FDb);
    FDb := nil;
    raise EPartsError.Create(Format(rsCannotOpenThePartsFile, [AFileName]));
  end;
end;

destructor TGlyphReader.Destroy;
begin
  if FSt <> nil then
    sqlite3_finalize(FSt);
  if FDb <> nil then
    sqlite3_close(FDb);
  inherited Destroy;
end;

function TGlyphReader.Png(PartID: Int64; Wanted: Integer; out ActualSize: Integer): String;
var
  P: Pointer;
begin
  Result := '';
  ActualSize := 0;
  sqlite3_reset(FSt);
  sqlite3_bind_int64(FSt, 1, PartID);
  sqlite3_bind_int(FSt, 2, Wanted);
  if sqlite3_step(FSt) = SQLITE_ROW then
  begin
    ActualSize := sqlite3_column_int(FSt, 0);
    P := sqlite3_column_blob(FSt, 1);
    SetLength(Result, sqlite3_column_bytes(FSt, 1));
    if Length(Result) > 0 then
      Move(P^, Result[1], Length(Result));
  end;
  sqlite3_reset(FSt);
end;

{ ===========================================================================
  TPartsLibrary.SetGlyph / ClearGlyphs / GlyphSizeList  (procedures / function)
  Parameters:
    PartID: Int64 - the part; Size: Integer - the side of the square picture in pixels; const Png: String - the PNG file's bytes
  Notes:
    SetGlyph stores (replaces) the picture of that size; ClearGlyphs removes all of the part's; GlyphSizeList gives the sizes stored. Glyphs are derived data, so the part's
    Revision is not touched. Raises EPartsError for an unknown part, a size below 8 or above 512, or empty bytes.
  =========================================================================== }
procedure TPartsLibrary.SetGlyph(PartID: Int64; Size: Integer; const Png: String);
begin
  if PartIndexOfID(PartID) < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  if (Size < 8) or (Size > 512) then
    raise EPartsError.Create(rsAGlyphIsBetweenAnd);
  if Png = '' then
    raise EPartsError.Create(rsTheGlyphHasNoPicture);
  BeginTx;
  try
    Exec('DELETE FROM PartGlyph WHERE PartID = ' + IntToStr(PartID) + ' AND Size = ' + IntToStr(Size));
    RunWithBlob('INSERT INTO PartGlyph(PartID, Size, Png) VALUES (' + IntToStr(PartID) + ', ' + IntToStr(Size) + ', ?)', Png);
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

procedure TPartsLibrary.ClearGlyphs(PartID: Int64);
begin
  if PartIndexOfID(PartID) < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  Exec('DELETE FROM PartGlyph WHERE PartID = ' + IntToStr(PartID));
end;

function TPartsLibrary.GlyphSizeList(PartID: Int64): TInt64Array;
var
  St: Psqlite3_stmt;
begin
  SetLength(Result, 0);
  St := Prepare('select Size from PartGlyph where PartID = ? order by Size');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := sqlite3_column_int(St, 0);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.SymbolXml  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    String - the symbol's TinyCAD XML, '' when the part has no symbol
  Notes:
    The part's default symbol (Part.BaseDefault), else its first schematic symbol: the same XML a .TCLib keeps for a symbol, so the symbol loader reads it as is.
  =========================================================================== }
function TPartsLibrary.SymbolXml(PartID: Int64): String;
var
  St: Psqlite3_stmt;
  P: Pointer;
begin
  Result := '';
  St := Prepare('select s.Drawing from Symbol s where s.PartID=? and s.Purpose=''schematic'' order by (s.SymbolID = (select BaseDefault from Part where PartID=s.PartID)) desc, s.SymbolID limit 1');
  try
    sqlite3_bind_int64(St, 1, PartID);
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      P := sqlite3_column_blob(St, 0);
      SetLength(Result, sqlite3_column_bytes(St, 0));
      if Length(Result) > 0 then
        Move(P^, Result[1], Length(Result));
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.PartIDsWithText  (function)
  Parameters:
    const Text: String - the text to find
  Returns:
    TInt64Array - the PartIDs
  =========================================================================== }
function TPartsLibrary.PartIDsWithText(const Text: String): TInt64Array;
var
  St: Psqlite3_stmt;
  Pat: String;
begin
  SetLength(Result, 0);
  if Trim(Text) = '' then
    Exit;
  Pat := '%' + StringReplace(StringReplace(StringReplace(Trim(Text), '\', '\\', [rfReplaceAll]), '%', '\%', [rfReplaceAll]), '_', '\_', [rfReplaceAll]) + '%';
  St := Prepare('select distinct PartID from (' +
    'select pp.PartID as PartID from PartProduct pp join Product p on p.ProductID = pp.ProductID where p.MPN like ?1 escape ''\'' or p.Manufacturer like ?1 escape ''\'' or coalesce(p.Series, '''') like ?1 escape ''\'' ' +
    'union select PartID from PartTag where Tag like ?1 escape ''\'')');
  try
    sqlite3_bind_text(St, 1, PChar(Pat), Length(Pat), sqlite3_destructor_type(-1));
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := sqlite3_column_int64(St, 0);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

function TPartsLibrary.SuggestedProductCount(PartID: Int64): Integer;
begin
  Result := QueryInt('select count(*) from PartProduct where PartID = ' + IntToStr(PartID));
end;

{ ===========================================================================
  TPartsLibrary.BindPins  (function)
  Parameters:
    PartID: Int64 - the part
    const Xml: String - the drawing of the part's symbol that is being placed
    const Pins: TSymPinArray - its pins
  Returns:
    TPartPinArray - one entry for each pin, in the order given
  Notes:
    D2b. See the declaration. The Signal / Direction / Function values are taken from the nearest object going up from the bound one (a terminal takes its channel's Signal); a rating
    counts as a voltage when its quantity has "voltage" in its name and as a current when it has "current" (a mA unit is turned into amperes); the value is the Max, else the Typ,
    else the Min.
  =========================================================================== }
function TPartsLibrary.BindPins(PartID: Int64; const Xml: String; const Pins: TSymPinArray): TPartPinArray;
type
  TObjRow = record
    ID, Parent: Int64;
    Name, Desig, Kind, Signal, Direction, Func: String;
    HasV, HasI: Boolean;
    V, I: Double;
    HasPos: Boolean;
    X, Y: Double;
  end;
var
  O: array of TObjRow;
  St: Psqlite3_stmt;
  i, k, n: Integer;
  Id: Int64;
  Q, Fld, Txt, Un: String;
  Val: Double;
  HasVal: Boolean;
  PartV, PartI: Double;
  PartHasV, PartHasI: Boolean;

  function Find(AID: Int64): Integer;
  var
    j: Integer;
  begin
    for j := 0 to High(O) do
      if O[j].ID = AID then
        Exit(j);
    Result := -1;
  end;

  function Up(Idx: Integer): Integer;       // the parent's row, -1 at the top
  begin
    if Idx < 0 then
      Exit(-1);
    Result := Find(O[Idx].Parent);
  end;

  procedure Resolve(Idx: Integer; var R: TPartPin);
  var
    c, g: Integer;
  begin
    c := Idx;
    g := 0;
    while (c >= 0) and (g < 20) do
    begin
      if (R.Signal = '') and (O[c].Signal <> '') then R.Signal := O[c].Signal;
      if (R.Direction = '') and (O[c].Direction <> '') then R.Direction := O[c].Direction;
      if (R.Func = '') and (O[c].Func <> '') then R.Func := O[c].Func;
      if (R.Channel = '') and SameText(O[c].Kind, 'Channel') then R.Channel := O[c].Name;
      if (not R.HasVoltage) and O[c].HasV then begin R.HasVoltage := True; R.Voltage := O[c].V; end;
      if (not R.HasCurrent) and O[c].HasI then begin R.HasCurrent := True; R.Current := O[c].I; end;
      c := Up(c);
      Inc(g);
    end;
    if (not R.HasVoltage) and PartHasV then begin R.HasVoltage := True; R.Voltage := PartV; end;
    if (not R.HasCurrent) and PartHasI then begin R.HasCurrent := True; R.Current := PartI; end;
  end;

  function Bound(const P: TSymPin): Integer;
  var
    j: Integer;
  begin
    for j := 0 to High(O) do
      if O[j].HasPos and (Abs(O[j].X - P.X) < 0.5) and (Abs(O[j].Y - P.Y) < 0.5) then
        Exit(j);
    if P.Number <> '' then
      for j := 0 to High(O) do
        if (O[j].Desig <> '') and SameText(O[j].Desig, P.Number) then
          Exit(j);
    for j := 0 to High(O) do
      if ((P.Number <> '') and SameText(O[j].Name, P.Number)) or ((P.Name <> '') and SameText(O[j].Name, P.Name)) then
        Exit(j);
    Result := -1;
  end;

begin
  SetLength(Result, Length(Pins));
  SetLength(O, 0);
  PartHasV := False; PartHasI := False; PartV := 0; PartI := 0;
  { the objects }
  St := Prepare('select o.ObjectID, coalesce(o.ParentObjectID, 0), o.Name, coalesce(o.Designator, ''''), k.Name from PartObject o join ObjectKind k on k.KindID = o.KindID where o.PartID = ?');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      n := Length(O);
      SetLength(O, n + 1);
      O[n].ID := sqlite3_column_int64(St, 0);
      O[n].Parent := sqlite3_column_int64(St, 1);
      O[n].Name := ColText(St, 2);
      O[n].Desig := ColText(St, 3);
      O[n].Kind := ColText(St, 4);
      O[n].Signal := ''; O[n].Direction := ''; O[n].Func := '';
      O[n].HasV := False; O[n].HasI := False; O[n].HasPos := False;
      O[n].V := 0; O[n].I := 0; O[n].X := 0; O[n].Y := 0;
    end;
  finally
    sqlite3_finalize(St);
  end;
  { the values }
  St := Prepare('select v.ObjectID, f.Name, coalesce(v.ValueText, '''') from ObjectValue v join PartObject o on o.ObjectID = v.ObjectID join KindFieldDef f on f.FieldID = v.FieldID ' +
    'where o.PartID = ? and f.Name in (''Signal'', ''Direction'', ''Function'')');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      k := Find(sqlite3_column_int64(St, 0));
      if k < 0 then
        Continue;
      Fld := ColText(St, 1);
      Txt := ColText(St, 2);
      if Fld = 'Signal' then O[k].Signal := Txt
      else if Fld = 'Direction' then O[k].Direction := Txt
      else O[k].Func := Txt;
    end;
  finally
    sqlite3_finalize(St);
  end;
  { the ratings of the part itself (no product): by object, and for the part as a whole }
  St := Prepare('select coalesce(r.ObjectID, 0), r.Quantity, r.Min, r.Typ, r.Max, coalesce(r.Unit, q.Unit, '''') from Rating r left join RatingQuantity q on q.Name = r.Quantity ' +
    'where r.PartID = ? and r.ProductID is null');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      Id := sqlite3_column_int64(St, 0);
      Q := LowerCase(ColText(St, 1));
      HasVal := True;
      if sqlite3_column_type(St, 4) <> SQLITE_NULL then Val := sqlite3_column_double(St, 4)
      else if sqlite3_column_type(St, 3) <> SQLITE_NULL then Val := sqlite3_column_double(St, 3)
      else if sqlite3_column_type(St, 2) <> SQLITE_NULL then Val := sqlite3_column_double(St, 2)
      else begin HasVal := False; Val := 0; end;
      if not HasVal then
        Continue;
      Un := ColText(St, 5);
      if SameText(Un, 'mA') then
        Val := Val / 1000;
      k := -1;
      if Id <> 0 then
        k := Find(Id);
      if Pos('voltage', Q) > 0 then
      begin
        if k >= 0 then
        begin
          if not O[k].HasV then begin O[k].HasV := True; O[k].V := Val; end;
        end
        else if (Id = 0) and not PartHasV then begin PartHasV := True; PartV := Val; end;
      end
      else if Pos('current', Q) > 0 then
      begin
        if k >= 0 then
        begin
          if not O[k].HasI then begin O[k].HasI := True; O[k].I := Val; end;
        end
        else if (Id = 0) and not PartHasI then begin PartHasI := True; PartI := Val; end;
      end;
    end;
  finally
    sqlite3_finalize(St);
  end;
  { where the symbol's pins are bound to objects }
  St := Prepare('select ObjectID, X, Y from SymbolPin where SymbolID = (select SymbolID from Symbol where PartID = ? and Drawing = ? limit 1)');
  try
    sqlite3_bind_int64(St, 1, PartID);
    if Length(Xml) > 0 then
      sqlite3_bind_blob(St, 2, @Xml[1], Length(Xml), sqlite3_destructor_type(-1))
    else
      sqlite3_bind_null(St, 2);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      k := Find(sqlite3_column_int64(St, 0));
      if k < 0 then
        Continue;
      O[k].HasPos := True;
      O[k].X := sqlite3_column_double(St, 1);
      O[k].Y := sqlite3_column_double(St, 2);
    end;
  finally
    sqlite3_finalize(St);
  end;
  for i := 0 to High(Pins) do
  begin
    Result[i].Pin := Pins[i].Number;
    if Result[i].Pin = '' then
      Result[i].Pin := Pins[i].Name;
    Result[i].PinName := Pins[i].Name;
    Result[i].ObjectName := ''; Result[i].ObjectKind := ''; Result[i].Channel := '';
    Result[i].Func := ''; Result[i].Direction := ''; Result[i].Signal := '';
    Result[i].HasVoltage := False; Result[i].HasCurrent := False; Result[i].Voltage := 0; Result[i].Current := 0;
    k := Bound(Pins[i]);
    if k < 0 then
      Continue;
    Result[i].ObjectName := O[k].Name;
    Result[i].ObjectKind := O[k].Kind;
    Resolve(k, Result[i]);
  end;
end;

{ ===========================================================================
  TPartsLibrary.ObjectSymbolXml  (function)
  Parameters:
    PartID, ObjectID: Int64 - the part and one of its coil / pole / contact objects
    const Form: String - the form (NO, NC ...) of the object when it is a contact, '' otherwise
  Returns:
    String - the symbol's XML, '' when no symbol shows the object (and, for a contact, none shows a contact)
  Notes:
    The Part ribbon uses it to draw the picture of an object and to place it: the schematic symbol that shows exactly that object, else for a contact the contact symbol of the part
    that suits its form (ContactSymbolXml).
  =========================================================================== }
function TPartsLibrary.ObjectSymbolXml(PartID, ObjectID: Int64; const Form: String): String;
var
  St: Psqlite3_stmt;
  P: Pointer;
begin
  Result := '';
  { the symbol of the default's drawing standard first (a coil may have an IEC and an ANSI symbol), else the first }
  St := Prepare('select Drawing from Symbol s where PartID = ? and Purpose = ''schematic'' and ShowsObject = ? order by (upper(coalesce(s.Standard, '''')) = upper(coalesce((select d.Standard ' +
    'from Symbol d join Part p on p.BaseDefault = d.SymbolID where p.PartID = s.PartID), ''''))) desc, SymbolID limit 1');
  try
    sqlite3_bind_int64(St, 1, PartID);
    sqlite3_bind_int64(St, 2, ObjectID);
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      P := sqlite3_column_blob(St, 0);
      SetLength(Result, sqlite3_column_bytes(St, 0));
      if Length(Result) > 0 then
        Move(P^, Result[1], Length(Result));
    end;
  finally
    sqlite3_finalize(St);
  end;
  if (Result = '') and (Form <> '') then
    Result := ContactSymbolXml(PartID, Form);
end;

{ ===========================================================================
  TPartsLibrary.Ratings  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TPartRatingArray - the part's required ratings, whole-part ones first, then by object name and quantity
  Notes:
    The requirements of a generic part (a product's own ratings are not listed here).
  =========================================================================== }
function TPartsLibrary.Ratings(PartID: Int64): TPartRatingArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select r.Quantity, r.Unit, coalesce(r.Condition, ''''), coalesce(o.Name, ''''), r.Min, r.Typ, r.Max, r.RatingID, coalesce(r.ObjectID, 0) from Rating r ' +
                'left join PartObject o on o.ObjectID = r.ObjectID where r.PartID=? order by o.Name is not null, o.Name, r.Quantity');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].Quantity := ColText(St, 0);
      Result[N].Unit_ := ColText(St, 1);
      Result[N].Condition := ColText(St, 2);
      Result[N].ObjectName := ColText(St, 3);
      Result[N].HasMin := sqlite3_column_type(St, 4) <> SQLITE_NULL;
      Result[N].HasTyp := sqlite3_column_type(St, 5) <> SQLITE_NULL;
      Result[N].HasMax := sqlite3_column_type(St, 6) <> SQLITE_NULL;
      Result[N].Min := sqlite3_column_double(St, 4);
      Result[N].Typ := sqlite3_column_double(St, 5);
      Result[N].Max := sqlite3_column_double(St, 6);
      Result[N].ID := sqlite3_column_int64(St, 7);
      Result[N].ObjectID := sqlite3_column_int64(St, 8);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.Products  (function)
  Parameters:
    PartID: Int64 - the generic part
  Returns:
    TProductInfoArray - every product of the part's class with its verdict for this part, the ones that fit first
  Notes:
    The verdict comes from the schema's view ProductFitSummary (oversized is allowed; undersized, missing and mismatched ratings do not fit).
  =========================================================================== }
function TPartsLibrary.Products(PartID: Int64): TProductInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select p.ProductID, p.UID, p.Manufacturer, p.MPN, coalesce(p.Description, ''''), f.Verdict, f.Undersized, f.Missing, f.Mismatch, f.Oversized ' +
                'from ProductFitSummary f join Product p using(ProductID) where f.PartID=? ' +
                'order by f.Verdict = ''does_not_fit'', lower(p.Manufacturer), lower(p.MPN)');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ID := sqlite3_column_int64(St, 0);
      Result[N].UID := ColText(St, 1);
      Result[N].Manufacturer := ColText(St, 2);
      Result[N].MPN := ColText(St, 3);
      Result[N].Description := ColText(St, 4);
      Result[N].Verdict := ColText(St, 5);
      Result[N].Undersized := sqlite3_column_int(St, 6);
      Result[N].Missing := sqlite3_column_int(St, 7);
      Result[N].Mismatch := sqlite3_column_int(St, 8);
      Result[N].Oversized := sqlite3_column_int(St, 9);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  FillRating  (procedure)
  Parameters:
    St: Psqlite3_stmt - the statement
    var R: TRatingData - the rating to fill
    Col: Integer - the column of Min (Typ and Max follow)
  Notes:
    Reads the three values of a rating, remembering which are NULL.
  =========================================================================== }
procedure FillRating(St: Psqlite3_stmt; var R: TRatingData; Col: Integer);
begin
  R.HasMin := sqlite3_column_type(St, Col) <> SQLITE_NULL;
  R.HasTyp := sqlite3_column_type(St, Col + 1) <> SQLITE_NULL;
  R.HasMax := sqlite3_column_type(St, Col + 2) <> SQLITE_NULL;
  R.Min := sqlite3_column_double(St, Col);
  R.Typ := sqlite3_column_double(St, Col + 1);
  R.Max := sqlite3_column_double(St, Col + 2);
end;

{ ===========================================================================
  TPartsLibrary.PartCopyOf  (function)
  Parameters:
    PartIndex: Integer - the part in Parts
  Returns:
    TPartCopy - what a design keeps of the generic part
  Notes:
    The part's GUID, the library's, its name and class, and its requirements (every rating of the part with the way it is judged and the kinds of the object it is on,
    so the fit check needs no library). Also what the part's default schematic symbol shows of the device (ObjectName / ObjectKind / ObjectForm, see SetSymbolShows); empty
    when it draws the whole device.
  =========================================================================== }
function TPartsLibrary.PartCopyOf(PartIndex: Integer): TPartCopy;
var
  St: Psqlite3_stmt;
  N, i: Integer;
  ShowsID: Int64;
  Objs: TObjectRefArray;
begin
  Result.ObjectName := ''; Result.ObjectKind := ''; Result.ObjectForm := '';
  Result.UID := FParts[PartIndex].UID;
  Result.LibraryUID := FLibraryUID;
  Result.Name := FParts[PartIndex].Name;
  Result.ClassName := FParts[PartIndex].ClassName;
  Result.Revision := FParts[PartIndex].Revision;
  SetLength(Result.Needs, 0);
  St := Prepare('select r.Quantity, r.Unit, coalesce(r.Condition, ''''), coalesce(o.Name, ''''), q.Sense, r.Min, r.Typ, r.Max, ' +
                'coalesce((select group_concat(k.Name, '','') from KindAncestors ka join ObjectKind k on k.KindID = ka.AncestorID where ka.KindID = o.KindID), '''') ' +
                'from Rating r join RatingQuantity q on q.Name = r.Quantity left join PartObject o on o.ObjectID = r.ObjectID where r.PartID=? order by r.RatingID');
  try
    sqlite3_bind_int64(St, 1, FParts[PartIndex].ID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result.Needs);
      SetLength(Result.Needs, N + 1);
      Result.Needs[N].Quantity := ColText(St, 0);
      Result.Needs[N].Unit_ := ColText(St, 1);
      Result.Needs[N].Condition := ColText(St, 2);
      Result.Needs[N].AppliesTo := ColText(St, 3);
      Result.Needs[N].Sense := ColText(St, 4);
      FillRating(St, Result.Needs[N], 5);
      Result.Needs[N].Kinds := ColText(St, 8);
    end;
  finally
    sqlite3_finalize(St);
  end;
  { the function the part's default schematic symbol draws }
  ShowsID := QueryInt('select coalesce((select s.ShowsObject from Symbol s where s.PartID = ' + IntToStr(FParts[PartIndex].ID) +
    ' and s.Purpose = ''schematic'' order by (s.SymbolID = (select BaseDefault from Part where PartID = s.PartID)) desc, s.SymbolID limit 1), 0)');
  if ShowsID <> 0 then
  begin
    Objs := PartObjects(FParts[PartIndex].ID);
    for i := 0 to High(Objs) do
      if Objs[i].ID = ShowsID then
      begin
        Result.ObjectName := Objs[i].Name;
        Result.ObjectKind := Objs[i].Kind;
        Result.ObjectForm := ContactForm(ShowsID);
      end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.ProductChoiceOf  (function)
  Parameters:
    ProductID: Int64 - the product
  Returns:
    TProductChoice - what a design keeps of the chosen product
  Notes:
    The product's GUID, manufacturer and model number and its ratings (with the object or kind each is on).
  =========================================================================== }
function TPartsLibrary.ProductChoiceOf(ProductID: Int64): TProductChoice;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  Result.UID := '';
  Result.Manufacturer := '';
  Result.MPN := '';
  SetLength(Result.Haves, 0);
  St := Prepare('select UID, Manufacturer, MPN from Product where ProductID=?');
  try
    sqlite3_bind_int64(St, 1, ProductID);
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      Result.UID := ColText(St, 0);
      Result.Manufacturer := ColText(St, 1);
      Result.MPN := ColText(St, 2);
    end;
  finally
    sqlite3_finalize(St);
  end;
  St := Prepare('select Quantity, Unit, coalesce(Condition, ''''), coalesce(AppliesTo, ''''), Min, Typ, Max from Rating where ProductID=? order by RatingID');
  try
    sqlite3_bind_int64(St, 1, ProductID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result.Haves);
      SetLength(Result.Haves, N + 1);
      Result.Haves[N].Quantity := ColText(St, 0);
      Result.Haves[N].Unit_ := ColText(St, 1);
      Result.Haves[N].Condition := ColText(St, 2);
      Result.Haves[N].AppliesTo := ColText(St, 3);
      Result.Haves[N].Sense := '';
      Result.Haves[N].Kinds := '';
      FillRating(St, Result.Haves[N], 4);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;


{ ===========================================================================
  SqlQ  (function)
  Parameters:
    const S: String - text
  Returns:
    String - the text as an SQL string literal
  Notes:
    Quotes text for an SQL statement (single quotes doubled).
  =========================================================================== }
function SqlQ(const S: String): String;
begin
  Result := '''' + StringReplace(S, '''', '''''', [rfReplaceAll]) + '''';
end;

{ ===========================================================================
  NewGuidText  (function)
  Parameters:  none
  Returns:
    String - a new GUID in lower case without braces
  Notes:
    The UID of a new part.
  =========================================================================== }
function NewGuidText: String;
var
  G: TGuid;
begin
  CreateGUID(G);
  Result := LowerCase(Copy(GUIDToString(G), 2, 36));
end;

{ ===========================================================================
  TPartsLibrary.QueryInt  (function)
  Parameters:
    const SQL: String - a query whose first column of the first row is a number
  Returns:
    Int64 - that number, 0 when there is no row
  Notes:
    Reads one number from the file.
  =========================================================================== }
function TPartsLibrary.QueryInt(const SQL: String): Int64;
var
  St: Psqlite3_stmt;
begin
  Result := 0;
  St := Prepare(SQL);
  try
    if sqlite3_step(St) = SQLITE_ROW then
      Result := sqlite3_column_int64(St, 0);
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.Touch  (procedure)
  Parameters:  none
  Notes:
    Stamps the library as changed now (LibraryInfo.Modified); part of every editing transaction.
  =========================================================================== }
procedure TPartsLibrary.Touch;
begin
  Exec('UPDATE LibraryInfo SET Modified = datetime(''now'')');
end;

{ ===========================================================================
  TPartsLibrary.Mutate  (procedure)
  Parameters:
    const Steps: array of String - statements
  Notes:
    Runs the statements in one transaction with the library's Modified stamp; on any error the transaction is rolled back and EPartsError says what SQLite
    said, with the common constraint messages in plain words. The part list is read again afterwards.
  =========================================================================== }
procedure TPartsLibrary.Mutate(const Steps: array of String);
var
  i: Integer;
  Msg: String;
begin
  if FDb = nil then
    raise EPartsError.Create(rsNoPartsLibraryIsOpen);
  BeginTx;
  try
    for i := Low(Steps) to High(Steps) do
      Exec(Steps[i]);
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      Msg := E.Message;
      if Pos('UNIQUE constraint failed: Part.ClassID, Part.Name', Msg) > 0 then
        Msg := rsTheClassAlreadyHasA
      else if Pos('readonly', Msg) > 0 then
        Msg := rsThePartsFileCannotBe
      else if Pos('locked', Msg) > 0 then
        Msg := rsPartsFileBusy;
      raise EPartsError.Create(Msg);
    end;
  end;
  if FBatch = 0 then
    LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.Quantities  (function)
  Returns:
    TQuantityInfoArray - every quantity that can be rated, sorted by name
  =========================================================================== }
function TPartsLibrary.Quantities: TQuantityInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select Name, Unit, Sense, coalesce(Description, '''') from RatingQuantity order by lower(Name)');
  try
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].Name := ColText(St, 0);
      Result[N].Unit_ := ColText(St, 1);
      Result[N].Sense := ColText(St, 2);
      Result[N].Description := ColText(St, 3);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.PartObjects  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TObjectRefArray - its child objects (terminals, channels, poles ...) with their kind, in the order the part keeps them
  =========================================================================== }
function TPartsLibrary.PartObjects(PartID: Int64): TObjectRefArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select o.ObjectID, o.Name, coalesce(o.Designator, ''''), k.Name, coalesce(o.ParentObjectID, 0), o.KindID, o.Sort, coalesce(o.Description, '''') from PartObject o join ObjectKind k on k.KindID = o.KindID where o.PartID = ? order by o.Sort, o.ObjectID');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ID := sqlite3_column_int64(St, 0);
      Result[N].Name := ColText(St, 1);
      Result[N].Designator := ColText(St, 2);
      Result[N].Kind := ColText(St, 3);
      Result[N].ParentID := sqlite3_column_int64(St, 4);
      Result[N].KindID := sqlite3_column_int64(St, 5);
      Result[N].Sort := sqlite3_column_int(St, 6);
      Result[N].Description := ColText(St, 7);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.TerminalObjects  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TObjectRefArray - its objects whose kind is Terminal or below it (PartObjects' order)
  =========================================================================== }
function TPartsLibrary.TerminalObjects(PartID: Int64): TObjectRefArray;
var
  All: TObjectRefArray;
  Kinds: TStringList;
  St: Psqlite3_stmt;
  i, N: Integer;
begin
  SetLength(Result, 0);
  All := PartObjects(PartID);
  Kinds := TStringList.Create;
  try
    St := Prepare('with recursive k(i) as (select KindID from ObjectKind where Name = ''Terminal'' union all select o.KindID from ObjectKind o join k on o.ParentID = k.i) select i from k');
    try
      while sqlite3_step(St) = SQLITE_ROW do
        Kinds.Add(IntToStr(sqlite3_column_int64(St, 0)));
    finally
      sqlite3_finalize(St);
    end;
    for i := 0 to High(All) do
      if Kinds.IndexOf(IntToStr(All[i].KindID)) >= 0 then
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N] := All[i];
      end;
  finally
    Kinds.Free;
  end;
end;

{ ===========================================================================
  TPartsLibrary.RevisionAfter  (function)
  Parameters:
    PartIndex: Integer - index in Parts
  Returns:
    String - the part's next revision: none counts as 1 so '2'; a number goes up by one; anything else gets '.1' added
  =========================================================================== }
function TPartsLibrary.RevisionAfter(PartIndex: Integer): String;
var
  Rev: Integer;
begin
  if FParts[PartIndex].Revision = '' then
    Result := '2'
  else if TryStrToInt(FParts[PartIndex].Revision, Rev) then
    Result := IntToStr(Rev + 1)
  else
    Result := FParts[PartIndex].Revision + '.1';
end;

{ a number as SQL text, always with a point }
function SqlFloat(V: Double): String;
var
  F: TFormatSettings;
begin
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  Result := FloatToStrF(V, ffGeneral, 15, 0, F);
end;

{ ===========================================================================
  TPartsLibrary.QueryText  (function)
  Parameters:
    const SQL: String - a query
  Returns:
    String - the first column of the first row, '' for none
  =========================================================================== }
function TPartsLibrary.QueryText(const SQL: String): String;
var
  St: Psqlite3_stmt;
begin
  Result := '';
  St := Prepare(SQL);
  try
    if sqlite3_step(St) = SQLITE_ROW then
      Result := ColText(St, 0);
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.QueryRows  (function)
  Parameters:
    const SQL: String - a SELECT (or PRAGMA) statement
  Returns:
    TStringRows - its rows, each column as text ('' for NULL)
  =========================================================================== }
function TPartsLibrary.QueryRows(const SQL: String): TStringRows;
var
  St: Psqlite3_stmt;
  N, c, Cols: Integer;
begin
  SetLength(Result, 0);
  St := Prepare(SQL);
  try
    Cols := sqlite3_column_count(St);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      SetLength(Result[N], Cols);
      for c := 0 to Cols - 1 do
        Result[N][c] := ColText(St, c);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.RatingValuesSql  (function)
  Parameters:
    AQuantity, AUnit, ACondition: the entries; HasMin.. / AMin..: which values are given and their numbers
    out QUnit: String - the quantity's unit
  Returns:
    String - the SQL text of "Quantity, Min, Typ, Max, Unit, Condition" values (NULL for a value not given)
  Notes:
    The rules of a requirement: the quantity exists; the unit is its unit (an empty unit takes it); at least one value; min <= typ <= max among the ones given.
    Raises EPartsError with the reason.
  =========================================================================== }
function TPartsLibrary.RatingValuesSql(const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double; out QUnit: String): String;
  function V(Has: Boolean; X: Double): String;
  begin
    if Has then
      Result := SqlFloat(X)
    else
      Result := 'NULL';
  end;
var
  Cond: String;
begin
  QUnit := '';
  if Trim(AQuantity) = '' then
    raise EPartsError.Create(rsChooseWhatIsRatedA);
  if QueryInt('select count(*) from RatingQuantity where Name = ' + SqlQ(AQuantity)) = 0 then
    raise EPartsError.Create(Format(rsIsNotAQuantityOf, [AQuantity]));
  QUnit := QueryText('select Unit from RatingQuantity where Name = ' + SqlQ(AQuantity));
  if (Trim(AUnit) <> '') and (Trim(AUnit) <> QUnit) then
    raise EPartsError.Create(Format(rsTheUnitOfIsNot, [AQuantity, QUnit, Trim(AUnit)]));
  if not (HasMin or HasTyp or HasMax) then
    raise EPartsError.Create(rsGiveAtLeastOneOf);
  if HasMin and HasTyp and (AMin > ATyp) then
    raise EPartsError.Create(rsTheMinimumIsAboveThe);
  if HasTyp and HasMax and (ATyp > AMax) then
    raise EPartsError.Create(rsTheTypicalValueIsAbove);
  if HasMin and HasMax and (AMin > AMax) then
    raise EPartsError.Create(rsTheMinimumIsAboveThe2);
  Cond := Trim(ACondition);
  Result := SqlQ(AQuantity) + ', ' + V(HasMin, AMin) + ', ' + V(HasTyp, ATyp) + ', ' + V(HasMax, AMax) + ', ' + SqlQ(QUnit) + ', ';
  if Cond = '' then
    Result := Result + 'NULL'
  else
    Result := Result + SqlQ(Cond);
end;

{ ===========================================================================
  TPartsLibrary.RatingObjectSql  (function)
  Parameters:
    PartID, ObjectID: Int64 - the part and the object (0 = the whole part)
  Returns:
    String - 'NULL' or the object's number; raises EPartsError when the object is not a child of the part
  =========================================================================== }
function TPartsLibrary.RatingObjectSql(PartID, ObjectID: Int64): String;
begin
  if ObjectID = 0 then
    Exit('NULL');
  if QueryInt('select count(*) from PartObject where ObjectID = ' + IntToStr(ObjectID) + ' and PartID = ' + IntToStr(PartID)) = 0 then
    raise EPartsError.Create(rsThatObjectIsNotA);
  Result := IntToStr(ObjectID);
end;

{ ===========================================================================
  TPartsLibrary.AddRating  (function)
  Parameters:
    PartID, ObjectID: Int64 - the part and the child object it applies to (0 = the whole part)
    const AQuantity, AUnit, ACondition: String - what is rated, its unit ('' = the quantity's), the condition (such as 'AC-15 230 V', '' for none)
    HasMin, HasTyp, HasMax: Boolean - which values are given
    AMin, ATyp, AMax: Double - the values
  Returns:
    Int64 - the RatingID
  Notes:
    Adds a requirement to the part (see RatingValuesSql for the rules). Refused as well: an object that is not of this part, and a second requirement for the same
    quantity and condition on the same object (a product's rating is matched on those, so two would be ambiguous). The part's Revision goes up and Modified is stamped.
  =========================================================================== }
function TPartsLibrary.AddRating(PartID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Int64;
var
  Idx: Integer;
  QUnit, Vals, Obj: String;
begin
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  Vals := RatingValuesSql(AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax, QUnit);
  Obj := RatingObjectSql(PartID, ObjectID);
  if QueryInt('select count(*) from Rating where PartID = ' + IntToStr(PartID) + ' and ObjectID is ' + Obj + ' and Quantity = ' + SqlQ(AQuantity) +
    ' and coalesce(Condition, '''') = ' + SqlQ(Trim(ACondition))) > 0 then
    raise EPartsError.Create(Format(rsThePartAlreadyHasA, [AQuantity]));
  Mutate(['INSERT INTO Rating(PartID, ObjectID, Quantity, Min, Typ, Max, Unit, Condition) VALUES (' + IntToStr(PartID) + ', ' + Obj + ', ' + Vals + ')',
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
  Result := QueryInt('select max(RatingID) from Rating where PartID = ' + IntToStr(PartID));
end;

{ ===========================================================================
  TPartsLibrary.UpdateRating  (procedure)
  Parameters:
    RatingID: Int64 - the requirement; the other parameters as for AddRating
  Notes:
    Changes a requirement of a part (not a product's rating); the same rules as AddRating, and a requirement can be changed without clashing with itself.
  =========================================================================== }
procedure TPartsLibrary.UpdateRating(RatingID, ObjectID: Int64; const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double);
var
  PartID: Int64;
  Idx: Integer;
  QUnit, Vals, Obj: String;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from Rating where RatingID = ' + IntToStr(RatingID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatRequirementIsNotIn);
  Vals := RatingValuesSql(AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax, QUnit);
  Obj := RatingObjectSql(PartID, ObjectID);
  if QueryInt('select count(*) from Rating where PartID = ' + IntToStr(PartID) + ' and RatingID <> ' + IntToStr(RatingID) + ' and ObjectID is ' + Obj + ' and Quantity = ' +
    SqlQ(AQuantity) + ' and coalesce(Condition, '''') = ' + SqlQ(Trim(ACondition))) > 0 then
    raise EPartsError.Create(Format(rsThePartAlreadyHasA, [AQuantity]));
  Mutate(['UPDATE Rating SET ObjectID = ' + Obj + ', (Quantity, Min, Typ, Max, Unit, Condition) = (' + Vals + ') WHERE RatingID = ' + IntToStr(RatingID),
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.DeleteRating  (procedure)
  Parameters:
    RatingID: Int64 - the requirement
  Notes:
    Deletes a requirement of a part; the part's Revision goes up and Modified is stamped.
  =========================================================================== }
procedure TPartsLibrary.DeleteRating(RatingID: Int64);
var
  PartID: Int64;
  Idx: Integer;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from Rating where RatingID = ' + IntToStr(RatingID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatRequirementIsNotIn);
  Mutate(['DELETE FROM Rating WHERE RatingID = ' + IntToStr(RatingID),
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.ObjectKinds  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TKindInfoArray - the kinds of child object the part's class allows (its own and its ancestors', with their sub-kinds), not the abstract ones, sorted by name
  Notes:
    The same set the library's own rule (trigger PartObject_kind) accepts, minus the kinds that only group others.
  =========================================================================== }
function TPartsLibrary.ObjectKinds(PartID: Int64): TKindInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select k.KindID, k.Name from ObjectKind k join ClassKinds ck on ck.KindID = k.KindID join Part p on p.ClassID = ck.ClassID ' +
    'where p.PartID = ? and k.Abstract = 0 order by lower(k.Name)');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ID := sqlite3_column_int64(St, 0);
      Result[N].Name := ColText(St, 1);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.KindIDOfName  (function)
  Parameters:
    const AName: String - the name of an object kind
  Returns:
    Int64 - its KindID (any kind, allowed or not, abstract or not; any case), 0 when there is none
  =========================================================================== }
function TPartsLibrary.KindIDOfName(const AName: String): Int64;
begin
  Result := QueryInt('select KindID from ObjectKind where lower(Name) = ' + SqlQ(LowerCase(Trim(AName))));
end;

{ ===========================================================================
  TPartsLibrary.CheckObject  (procedure)
  Parameters:
    PartID, ObjectID: Int64 - the part, and the object being changed (0 = a new one)
    ParentID, KindID: Int64 - the wanted parent object (0 = none) and kind
    const AName: String - the wanted name
  Notes:
    Raises EPartsError when: the name is empty or another object of the part has it (any case); the kind is unknown, abstract or not allowed by the part's class;
    the parent is not an object of the same part, is the object itself or lies below it; the kind of an existing object changes while it holds values
    of a field the new kind lacks. Nothing is written.
  =========================================================================== }
procedure TPartsLibrary.CheckObject(PartID, ObjectID, ParentID, KindID: Int64; const AName: String);
var
  Sub: String;
begin
  if Trim(AName) = '' then
    raise EPartsError.Create(rsTheObjectNeedsAName);
  if QueryInt('select count(*) from PartObject where PartID = ' + IntToStr(PartID) + ' and ObjectID <> ' + IntToStr(ObjectID) + ' and lower(Name) = ' + SqlQ(LowerCase(Trim(AName)))) > 0 then
    raise EPartsError.Create(Format(rsThePartAlreadyHasAn, [Trim(AName)]));
  if QueryInt('select count(*) from ObjectKind where KindID = ' + IntToStr(KindID)) = 0 then
    raise EPartsError.Create(rsChooseTheKindOfThe);
  if QueryInt('select Abstract from ObjectKind where KindID = ' + IntToStr(KindID)) <> 0 then
    raise EPartsError.Create(rsThatKindOnlyGroupsOther);
  if QueryInt('select count(*) from Part p join ClassKinds ck on ck.ClassID = p.ClassID where p.PartID = ' + IntToStr(PartID) + ' and ck.KindID = ' + IntToStr(KindID)) = 0 then
    raise EPartsError.Create(rsThePartSClassDoes);
  if ParentID <> 0 then
  begin
    if QueryInt('select count(*) from PartObject where ObjectID = ' + IntToStr(ParentID) + ' and PartID = ' + IntToStr(PartID)) = 0 then
      raise EPartsError.Create(rsTheParentIsNotAn);
    if ObjectID > 0 then
    begin
      Sub := 'with recursive s(i) as (select ' + IntToStr(ObjectID) + ' union all select o.ObjectID from PartObject o join s on o.ParentObjectID = s.i) select count(*) from s where i = ' + IntToStr(ParentID);
      if QueryInt(Sub) > 0 then
        raise EPartsError.Create(rsAnObjectCannotBePlaced);
    end;
  end;
  if (ObjectID > 0) and (QueryInt('select KindID from PartObject where ObjectID = ' + IntToStr(ObjectID)) <> KindID) and
    (QueryInt('select count(*) from ObjectValue where ObjectID = ' + IntToStr(ObjectID) + ' and FieldID not in (select FieldID from KindFields where KindID = ' + IntToStr(KindID) + ')') > 0) then
    raise EPartsError.Create(rsTheObjectHoldsValuesOf);
end;

{ ===========================================================================
  TPartsLibrary.ObjectParentSql  (function)
  Parameters:
    ParentID: Int64 - an object or 0
  Returns:
    String - 'NULL' or the number, for a statement
  =========================================================================== }
function TPartsLibrary.ObjectParentSql(ParentID: Int64): String;
begin
  if ParentID > 0 then
    Result := IntToStr(ParentID)
  else
    Result := 'NULL';
end;

{ ===========================================================================
  TPartsLibrary.AddObject  (function)
  Parameters:
    PartID: Int64 - the part
    ParentID: Int64 - the object it sits in (a pole holds its contacts and terminals), 0 = directly in the part
    KindID: Int64 - the kind (see ObjectKinds)
    const AName, ADesignator, ADescription: String - name (unique in the part), the number or label printed on it, free text
    ASort: Integer - its place among the others (smaller first)
  Returns:
    Int64 - the new ObjectID
  Notes:
    Adds a child object (terminal, pole, channel ...) to a part. The part's Revision goes up and Modified is stamped. Raises EPartsError (see CheckObject);
    the MinCount / MaxCount a class gives a kind are not enforced here.
  =========================================================================== }
function TPartsLibrary.AddObject(PartID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer): Int64;
var
  Idx: Integer;
begin
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  CheckObject(PartID, 0, ParentID, KindID, AName);
  Mutate(['INSERT INTO PartObject(PartID, ParentObjectID, KindID, Name, Designator, Sort, Description) VALUES (' + IntToStr(PartID) + ', ' + ObjectParentSql(ParentID) + ', ' +
    IntToStr(KindID) + ', ' + SqlQ(Trim(AName)) + ', ' + SqlQ(Trim(ADesignator)) + ', ' + IntToStr(ASort) + ', ' + SqlQ(ADescription) + ')',
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
  Result := QueryInt('select max(ObjectID) from PartObject where PartID = ' + IntToStr(PartID));
end;

{ ===========================================================================
  TPartsLibrary.UpdateObject  (procedure)
  Parameters:
    ObjectID: Int64 - the object; the other parameters as for AddObject
  Notes:
    Changes name, designator, kind, parent, order and description of a child object; the same rules as AddObject. The part's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.UpdateObject(ObjectID, ParentID, KindID: Int64; const AName, ADesignator, ADescription: String; ASort: Integer);
var
  PartID: Int64;
  Idx: Integer;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from PartObject where ObjectID = ' + IntToStr(ObjectID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatObjectIsNotIn);
  CheckObject(PartID, ObjectID, ParentID, KindID, AName);
  Mutate(['UPDATE PartObject SET ParentObjectID = ' + ObjectParentSql(ParentID) + ', KindID = ' + IntToStr(KindID) + ', Name = ' + SqlQ(Trim(AName)) + ', Designator = ' +
    SqlQ(Trim(ADesignator)) + ', Sort = ' + IntToStr(ASort) + ', Description = ' + SqlQ(ADescription) + ' WHERE ObjectID = ' + IntToStr(ObjectID),
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.ObjectSubtreeCount  (function)
  Parameters:
    ObjectID: Int64 - an object
  Returns:
    Integer - how many objects lie below it, at any depth
  =========================================================================== }
function TPartsLibrary.ObjectSubtreeCount(ObjectID: Int64): Integer;
begin
  Result := QueryInt('with recursive s(i) as (select ' + IntToStr(ObjectID) + ' union all select o.ObjectID from PartObject o join s on o.ParentObjectID = s.i) select count(*) - 1 from s');
end;

{ ===========================================================================
  TPartsLibrary.DeleteObject  (procedure)
  Parameters:
    ObjectID: Int64 - the object
  Notes:
    Deletes the object with everything below it, their requirements, field values and links inside the part. Refused while a symbol pin, outline terminal or
    3D terminal names the object or one below it (that placement would be lost; remove it first). The part's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.DeleteObject(ObjectID: Int64);
var
  PartID: Int64;
  Idx: Integer;
  Sub: String;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from PartObject where ObjectID = ' + IntToStr(ObjectID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatObjectIsNotIn);
  Sub := '(with recursive s(i) as (select ' + IntToStr(ObjectID) + ' union all select o.ObjectID from PartObject o join s on o.ParentObjectID = s.i) select i from s)';
  if QueryInt('select (select count(*) from SymbolPin where ObjectID in ' + Sub + ') + (select count(*) from OutlineTerminal where ObjectID in ' + Sub +
    ') + (select count(*) from ModelTerminal where ObjectID in ' + Sub + ') + (select count(*) from Symbol where ShowsObject in ' + Sub + ')') > 0 then
    raise EPartsError.Create(rsASymbolPinOutlineTerminal);
  Mutate(['DELETE FROM Link WHERE FromObject IN ' + Sub + ' OR ToObject IN ' + Sub,
    'DELETE FROM PartObject WHERE ObjectID = ' + IntToStr(ObjectID),
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.NextRevision  (function)
  Parameters:
    const Rev: String - a revision text
  Returns:
    String - the next one: none counts as 1 so '2'; a number goes up by one; anything else gets '.1' added
  =========================================================================== }
function TPartsLibrary.NextRevision(const Rev: String): String;
var
  N: Integer;
begin
  if Rev = '' then
    Result := '2'
  else if TryStrToInt(Rev, N) then
    Result := IntToStr(N + 1)
  else
    Result := Rev + '.1';
end;

{ ===========================================================================
  TPartsLibrary.ProductRows  (function)
  Returns:
    TProductRowArray - every product of the library with its class, sorted by manufacturer then model number (any case)
  =========================================================================== }
function TPartsLibrary.ProductRows: TProductRowArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select p.ProductID, p.UID, p.ClassID, c.Name, p.Manufacturer, p.MPN, coalesce(p.Series, ''''), coalesce(p.Description, ''''), p.Status, coalesce(p.Revision, ''''), ' +
    'coalesce(p.Modified, '''') from Product p join PartClass c on c.ClassID = p.ClassID order by lower(p.Manufacturer), lower(p.MPN)');
  try
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ID := sqlite3_column_int64(St, 0);
      Result[N].UID := ColText(St, 1);
      Result[N].ClassID := sqlite3_column_int64(St, 2);
      Result[N].ClassName := ColText(St, 3);
      Result[N].Manufacturer := ColText(St, 4);
      Result[N].MPN := ColText(St, 5);
      Result[N].Series := ColText(St, 6);
      Result[N].Description := ColText(St, 7);
      Result[N].Status := ColText(St, 8);
      Result[N].Revision := ColText(St, 9);
      Result[N].Modified := ColText(St, 10);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.ProductRatings  (function)
  Parameters:
    ProductID: Int64 - the product
  Returns:
    TPartRatingArray - what the product is rated for; ObjectName holds what a rating applies to ('' = the whole product, an object's name, or 'kind:Name'), ObjectID is 0
  =========================================================================== }
function TPartsLibrary.ProductRatings(ProductID: Int64): TPartRatingArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select Quantity, Unit, coalesce(Condition, ''''), coalesce(AppliesTo, ''''), Min, Typ, Max, RatingID from Rating where ProductID = ? ' +
    'order by AppliesTo is not null, AppliesTo, Quantity, Condition');
  try
    sqlite3_bind_int64(St, 1, ProductID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N] := Default(TPartRating);
      Result[N].Quantity := ColText(St, 0);
      Result[N].Unit_ := ColText(St, 1);
      Result[N].Condition := ColText(St, 2);
      Result[N].ObjectName := ColText(St, 3);
      Result[N].HasMin := sqlite3_column_type(St, 4) <> SQLITE_NULL;
      Result[N].HasTyp := sqlite3_column_type(St, 5) <> SQLITE_NULL;
      Result[N].HasMax := sqlite3_column_type(St, 6) <> SQLITE_NULL;
      Result[N].Min := sqlite3_column_double(St, 4);
      Result[N].Typ := sqlite3_column_double(St, 5);
      Result[N].Max := sqlite3_column_double(St, 6);
      Result[N].ID := sqlite3_column_int64(St, 7);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.AppliesToChoices  (function)
  Parameters:
    ClassID: Int64 - a product's class
  Returns:
    TStringDynArray - what a product rating can apply to: 'kind:Name' for every non-abstract kind, then the names of the child objects of the class's parts (each once)
  =========================================================================== }
function TPartsLibrary.AppliesToChoices(ClassID: Int64): TStringDynArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select ''kind:'' || Name from ObjectKind where Abstract = 0 union all select Name from (select distinct o.Name from PartObject o join Part p using(PartID) where p.ClassID = ' +
    IntToStr(ClassID) + ' order by o.Name)');
  try
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N] := ColText(St, 0);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.SuggestionState  (function)
  Parameters:
    PartID, ProductID: Int64 - a generic part and a product
  Returns:
    Integer - -1 when the library author has not suggested the product for the part, 0 when suggested, 1 when it is the preferred one
  =========================================================================== }
function TPartsLibrary.SuggestionState(PartID, ProductID: Int64): Integer;
begin
  if QueryInt('select count(*) from PartProduct where PartID = ' + IntToStr(PartID) + ' and ProductID = ' + IntToStr(ProductID)) = 0 then
    Exit(-1);
  Result := Ord(QueryInt('select Preferred from PartProduct where PartID = ' + IntToStr(PartID) + ' and ProductID = ' + IntToStr(ProductID)) <> 0);
end;

{ ===========================================================================
  TPartsLibrary.SetSuggestion  (procedure)
  Parameters:
    PartID, ProductID: Int64 - a generic part and a product
    State: Integer - -1 removes the suggestion, 0 suggests the product for the part, 1 makes it the preferred one (the part's other preferred product, if any, becomes a plain suggestion)
  Notes:
    The suggestions are the library author's short list (PartProduct); any product of the part's class can still be chosen. Raises EPartsError when the product's class
    is not the part's class. The parts' own Revision is not touched.
  =========================================================================== }
procedure TPartsLibrary.SetSuggestion(PartID, ProductID: Int64; State: Integer);
var
  P, Q: String;
begin
  P := IntToStr(PartID);
  Q := IntToStr(ProductID);
  if PartIndexOfID(PartID) < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  if QueryInt('select count(*) from Product where ProductID = ' + Q) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  if State < 0 then
  begin
    Mutate(['DELETE FROM PartProduct WHERE PartID = ' + P + ' AND ProductID = ' + Q]);
    Exit;
  end;
  if QueryInt('select count(*) from Part p join Product r on r.ClassID = p.ClassID where p.PartID = ' + P + ' and r.ProductID = ' + Q) = 0 then
    raise EPartsError.Create(rsTheProductBelongsToAnother);
  if State > 0 then
    Mutate(['UPDATE PartProduct SET Preferred = 0 WHERE PartID = ' + P,
      'INSERT OR REPLACE INTO PartProduct(PartID, ProductID, Preferred, Note) VALUES (' + P + ', ' + Q + ', 1, (SELECT Note FROM PartProduct WHERE PartID = ' + P + ' AND ProductID = ' + Q + '))'])
  else
    Mutate(['INSERT OR REPLACE INTO PartProduct(PartID, ProductID, Preferred, Note) VALUES (' + P + ', ' + Q + ', 0, (SELECT Note FROM PartProduct WHERE PartID = ' + P + ' AND ProductID = ' + Q + '))']);
end;

{ ===========================================================================
  TPartsLibrary.CheckProduct  (procedure)
  Parameters:
    ProductID: Int64 - the product being changed, 0 for a new one
    ClassID: Int64 - its class
    const AManufacturer, AMPN, AStatus: String
  Notes:
    Raises EPartsError when manufacturer or model number is empty, the pair is used by another product, the class is unknown or abstract, or the status is not active,
    obsolete, preview or custom. A class change is refused while the product is suggested for parts (their class would no longer match).
  =========================================================================== }
procedure TPartsLibrary.CheckProduct(ProductID, ClassID: Int64; const AManufacturer, AMPN, AStatus: String);
begin
  if Trim(AManufacturer) = '' then
    raise EPartsError.Create(rsTheProductNeedsAManufacturer);
  if Trim(AMPN) = '' then
    raise EPartsError.Create(rsTheProductNeedsAModel);
  if (AStatus <> 'active') and (AStatus <> 'obsolete') and (AStatus <> 'preview') and (AStatus <> 'custom') then
    raise EPartsError.Create(rsTheStatusMustBeActive);
  if QueryInt('select count(*) from PartClass where ClassID = ' + IntToStr(ClassID) + ' and Abstract = 0') = 0 then
    raise EPartsError.Create(rsChooseAClassForThe);
  if QueryInt('select count(*) from Product where ProductID <> ' + IntToStr(ProductID) + ' and lower(Manufacturer) = ' + SqlQ(LowerCase(Trim(AManufacturer))) + ' and lower(MPN) = ' +
    SqlQ(LowerCase(Trim(AMPN)))) > 0 then
    raise EPartsError.Create(Format(rsTheLibraryAlreadyHasA, [Trim(AManufacturer), Trim(AMPN)]));
  if (ProductID > 0) and (QueryInt('select ClassID from Product where ProductID = ' + IntToStr(ProductID)) <> ClassID) and
    (QueryInt('select count(*) from PartProduct where ProductID = ' + IntToStr(ProductID)) > 0) then
    raise EPartsError.Create(rsTheProductIsSuggestedFor);
end;

{ ===========================================================================
  TPartsLibrary.AddProduct  (function)
  Parameters:
    ClassID: Int64 - the (non abstract) class the product can be chosen for
    const AManufacturer, AMPN, ASeries, ADescription, AStatus: String - manufacturer and model number (together unique, any case), series, text, status
  Returns:
    Int64 - the new ProductID
  Notes:
    Adds a catalog product with a new GUID, revision 1 and Modified stamped. Raises EPartsError when refused (see CheckProduct); nothing changes.
  =========================================================================== }
function TPartsLibrary.AddProduct(ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Int64;
begin
  CheckProduct(0, ClassID, AManufacturer, AMPN, AStatus);
  Mutate(['INSERT INTO Product(UID, ClassID, Manufacturer, MPN, Series, Description, Status, Revision, Modified) VALUES (' + SqlQ(NewGuidText) + ', ' + IntToStr(ClassID) + ', ' +
    SqlQ(Trim(AManufacturer)) + ', ' + SqlQ(Trim(AMPN)) + ', ' + SqlQ(Trim(ASeries)) + ', ' + SqlQ(ADescription) + ', ' + SqlQ(AStatus) + ', ''1'', datetime(''now''))']);
  Result := QueryInt('select max(ProductID) from Product');
end;

{ ===========================================================================
  TPartsLibrary.DuplicateProduct  (function)
  Parameters:
    SourceID: Int64 - the product copied
    ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String - the new product's details (as for AddProduct: the manufacturer and
    model number together must be new)
  Returns:
    Int64 - the new ProductID
  Notes:
    A new product (its own GUID, revision 1, Modified stamped) with copies of what the source has: its ratings, footprints (with their terminal places),
    3D models (with theirs), documents, approvals and options. Not copied: the parts it is suggested for, the offers of suppliers, substitutes and what it
    replaces (those are about the one model number). One undo step; refused as AddProduct is (EPartsError, nothing changes).
  =========================================================================== }
function TPartsLibrary.DuplicateProduct(SourceID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String): Int64;
var
  S, N: String;
  Olds: array of Int64;
  St: Psqlite3_stmt;
  NewRow: Int64;

  { the columns of a table but the ones left out, comma separated }
  function ColsOf(const ATable: String; const Skip: array of String): String;
  var
    Q: Psqlite3_stmt;
    C: String;
    k: Integer;
    Keep: Boolean;
  begin
    Result := '';
    Q := Prepare('pragma table_info(' + ATable + ')');
    try
      while sqlite3_step(Q) = SQLITE_ROW do
      begin
        C := ColText(Q, 1);
        Keep := True;
        for k := 0 to High(Skip) do
          if SameText(C, Skip[k]) then
            Keep := False;
        if Keep then
        begin
          if Result <> '' then
            Result := Result + ', ';
          Result := Result + C;
        end;
      end;
    finally
      sqlite3_finalize(Q);
    end;
  end;

  { the rows of a table that belong to the source, copied to the new product (their own key column, if any, made new) }
  procedure CopyRows(const ATable, AKey: String);
  var
    Cols: String;
  begin
    if AKey = '' then
      Cols := ColsOf(ATable, ['ProductID'])
    else
      Cols := ColsOf(ATable, ['ProductID', AKey]);
    Exec('INSERT INTO ' + ATable + '(ProductID, ' + Cols + ') SELECT ' + N + ', ' + Cols + ' FROM ' + ATable + ' WHERE ProductID = ' + S);
  end;

  { the rows of a table with children (a footprint and its terminal places, a model and its): each row copied, then its children to the copy }
  procedure CopyWithChildren(const ATable, AKey, AChild: String);
  var
    Cols, ChildCols: String;
    i: Integer;
  begin
    Cols := ColsOf(ATable, ['ProductID', AKey]);
    ChildCols := ColsOf(AChild, [AKey]);
    SetLength(Olds, 0);
    St := Prepare('select ' + AKey + ' from ' + ATable + ' where ProductID = ' + S + ' order by ' + AKey);
    try
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        SetLength(Olds, Length(Olds) + 1);
        Olds[High(Olds)] := sqlite3_column_int64(St, 0);
      end;
    finally
      sqlite3_finalize(St);
    end;
    for i := 0 to High(Olds) do
    begin
      Exec('INSERT INTO ' + ATable + '(ProductID, ' + Cols + ') SELECT ' + N + ', ' + Cols + ' FROM ' + ATable + ' WHERE ' + AKey + ' = ' + IntToStr(Olds[i]));
      NewRow := sqlite3_last_insert_rowid(FDb);
      Exec('INSERT INTO ' + AChild + '(' + AKey + ', ' + ChildCols + ') SELECT ' + IntToStr(NewRow) + ', ' + ChildCols + ' FROM ' + AChild + ' WHERE ' + AKey + ' = ' +
        IntToStr(Olds[i]));
    end;
  end;

begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(SourceID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  CheckProduct(0, ClassID, AManufacturer, AMPN, AStatus);
  S := IntToStr(SourceID);
  BeginTx;
  try
    Exec('INSERT INTO Product(UID, ClassID, Manufacturer, MPN, Series, Description, Status, Revision, Modified) VALUES (' + SqlQ(NewGuidText) + ', ' + IntToStr(ClassID) + ', ' +
      SqlQ(Trim(AManufacturer)) + ', ' + SqlQ(Trim(AMPN)) + ', ' + SqlQ(Trim(ASeries)) + ', ' + SqlQ(ADescription) + ', ' + SqlQ(AStatus) + ', ''1'', datetime(''now''))');
    Result := sqlite3_last_insert_rowid(FDb);
    N := IntToStr(Result);
    CopyRows('Rating', 'RatingID');
    CopyWithChildren('Outline2D', 'OutlineID', 'OutlineTerminal');
    CopyWithChildren('Model3D', 'ModelID', 'ModelTerminal');
    CopyRows('Document', 'DocID');
    CopyRows('Approval', '');
    CopyRows('ProductOption', 'OptionID');
    CopyRows('ProductMounting', '');      // (J70: its mountings, form factor and bases)
    CopyRows('ProductMount', '');
    Exec('UPDATE Product SET FormFactorID = (SELECT FormFactorID FROM Product WHERE ProductID = ' + S + ') WHERE ProductID = ' + N);
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.UpdateProduct  (procedure)
  Parameters:
    ProductID: Int64 - the product; the other parameters as for AddProduct
  Notes:
    Changes the product; its Revision goes up by one and Modified is stamped. The same rules as AddProduct.
  =========================================================================== }
procedure TPartsLibrary.UpdateProduct(ProductID, ClassID: Int64; const AManufacturer, AMPN, ASeries, ADescription, AStatus: String);
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  CheckProduct(ProductID, ClassID, AManufacturer, AMPN, AStatus);
  Mutate(['UPDATE Product SET ClassID = ' + IntToStr(ClassID) + ', Manufacturer = ' + SqlQ(Trim(AManufacturer)) + ', MPN = ' + SqlQ(Trim(AMPN)) + ', Series = ' + SqlQ(Trim(ASeries)) +
    ', Description = ' + SqlQ(ADescription) + ', Status = ' + SqlQ(AStatus) + ', Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' +
    IntToStr(ProductID)))) + ', Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID)]);
end;

{ ===========================================================================
  TPartsLibrary.DeleteProduct  (procedure)
  Parameters:
    ProductID: Int64 - the product
  Notes:
    Deletes the product with its ratings, suggestions, offers, documents, outlines and models. Other products that name it as their replacement or as a substitute
    lose that mention (the products themselves stay).
  =========================================================================== }
procedure TPartsLibrary.DeleteProduct(ProductID: Int64);
var
  Q: String;
  Ms: TModelInfoArray;
  Steps: TStringDynArray;
  k, N: Integer;
  H: Int64;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  Q := IntToStr(ProductID);
  { (J57: a model of another product that uses the file of one of this product's models takes the file first; all in one undo step) }
  Ms := Models(ProductID);
  SetLength(Steps, 0);
  for k := 0 to High(Ms) do
  begin
    H := QueryInt('select coalesce(min(ModelID), 0) from Model3D where DataOf = ' + IntToStr(Ms[k].ModelID) + ' and ProductID <> ' + Q);
    if H <> 0 then
    begin
      N := Length(Steps);
      SetLength(Steps, N + 2);
      Steps[N] := 'UPDATE Model3D SET DataOf = ' + IntToStr(H) + ' WHERE DataOf = ' + IntToStr(Ms[k].ModelID) + ' AND ModelID <> ' + IntToStr(H);
      Steps[N + 1] := 'UPDATE Model3D SET Data = (select Data from Model3D where ModelID = ' + IntToStr(Ms[k].ModelID) + '), DataOf = NULL WHERE ModelID = ' + IntToStr(H);
    end;
  end;
  N := Length(Steps);
  SetLength(Steps, N + 3);
  Steps[N] := 'UPDATE Product SET ReplacedBy = NULL WHERE ReplacedBy = ' + Q;
  Steps[N + 1] := 'DELETE FROM Substitute WHERE ProductID = ' + Q + ' OR SubstituteID = ' + Q;
  Steps[N + 2] := 'DELETE FROM Product WHERE ProductID = ' + Q;
  { (J70: its mountings, and the products that plug into it or that it plugs into lose that; a footprint drawn on it as a base becomes one of the product alone) }
  SetLength(Steps, N + 6);
  Steps[N + 5] := Steps[N + 2];
  Steps[N + 2] := 'DELETE FROM ProductMounting WHERE ProductID = ' + Q;
  Steps[N + 3] := 'DELETE FROM ProductMount WHERE ProductID = ' + Q + ' OR BaseID = ' + Q;
  Steps[N + 4] := 'UPDATE Outline2D SET MountProductID = NULL WHERE MountProductID = ' + Q;
  Mutate(Steps);
end;

{ ===========================================================================
  TPartsLibrary.Outlines  (function)
  Parameters:
    ProductID: Int64 - the product
  Returns:
    TOutlineInfoArray - its footprints (oldest first), without the drawings
  =========================================================================== }
function TPartsLibrary.Outlines(ProductID: Int64): TOutlineInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  if FDb = nil then
    Exit;
  St := Prepare('select u.OutlineID, u.ProductID, coalesce(u.Name, ''''), u.Units, coalesce(u.Width, 0), coalesce(u.Height, 0), ' +
    '(select count(*) from OutlineTerminal t where t.OutlineID = u.OutlineID), coalesce(u.MountProductID, 0) from Outline2D u where u.ProductID = ? order by u.OutlineID');
  try
    sqlite3_bind_int64(St, 1, ProductID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].OutlineID := sqlite3_column_int64(St, 0);
      Result[N].ProductID := sqlite3_column_int64(St, 1);
      Result[N].Name := ColText(St, 2);
      Result[N].Units := ColText(St, 3);
      Result[N].Width := sqlite3_column_double(St, 4);
      Result[N].Height := sqlite3_column_double(St, 5);
      Result[N].TerminalCount := sqlite3_column_int(St, 6);
      Result[N].MountProductID := sqlite3_column_int64(St, 7);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ the drawing (symbol XML) of a footprint; '' for one that is not there }
function TPartsLibrary.OutlineDrawing(OutlineID: Int64): String;
var
  St: Psqlite3_stmt;
  Len: Integer;
begin
  Result := '';
  if FDb = nil then
    Exit;
  St := Prepare('select Drawing from Outline2D where OutlineID = ?');
  try
    sqlite3_bind_int64(St, 1, OutlineID);
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      Len := sqlite3_column_bytes(St, 0);
      if Len > 0 then
      begin
        SetLength(Result, Len);
        Move(sqlite3_column_blob(St, 0)^, Result[1], Len);
      end;
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.AddOutline  (function)
  Parameters:
    ProductID: Int64 - the product
    const AName, ADrawing: String - the footprint's name (e.g. 'Front') and its drawing (TinyCAD symbol XML)
    AWidthMm, AHeightMm: Double - its size in millimetres
  Returns:
    Int64 - the new OutlineID
  Notes:
    Raises EPartsError (nothing changes) when the product is not there, the drawing is empty or a size is negative.
  =========================================================================== }
function TPartsLibrary.AddOutline(ProductID: Int64; const AName, ADrawing: String; AWidthMm, AHeightMm: Double): Int64;
var
  FS: TFormatSettings;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  if ADrawing = '' then
    raise EPartsError.Create(rsTheFootprintHasNoDrawing);
  if (AWidthMm < 0) or (AHeightMm < 0) then
    raise EPartsError.Create(rsTheFootprintSizeIsNot);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  BeginTx;
  try
    RunWithBlob('INSERT INTO Outline2D(ProductID, Name, Drawing, Width, Height, Units) VALUES (' + IntToStr(ProductID) + ', ' + SqlQ(Trim(AName)) + ', ?, ' +
      FloatToStr(AWidthMm, FS) + ', ' + FloatToStr(AHeightMm, FS) + ', ''mm'')', ADrawing);
    Result := sqlite3_last_insert_rowid(FDb);
    Exec('UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID));
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.UpdateOutline  (procedure)
  Parameters:
    OutlineID: Int64 - the footprint
    const AName, ADrawing: String; AWidthMm, AHeightMm: Double - as for AddOutline
  Notes:
    Replaces the name, drawing and size. The terminal places stay (they are in the units of the drawing, so a new drawing of another size may need them moved).
  =========================================================================== }
procedure TPartsLibrary.UpdateOutline(OutlineID: Int64; const AName, ADrawing: String; AWidthMm, AHeightMm: Double);
var
  FS: TFormatSettings;
  PID: Int64;
begin
  PID := QueryInt('select coalesce(ProductID, 0) from Outline2D where OutlineID = ' + IntToStr(OutlineID));
  if PID = 0 then
    raise EPartsError.Create(rsTheFootprintIsNotIn);
  if ADrawing = '' then
    raise EPartsError.Create(rsTheFootprintHasNoDrawing);
  if (AWidthMm < 0) or (AHeightMm < 0) then
    raise EPartsError.Create(rsTheFootprintSizeIsNot);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  BeginTx;
  try
    RunWithBlob('UPDATE Outline2D SET Name = ' + SqlQ(Trim(AName)) + ', Width = ' + FloatToStr(AWidthMm, FS) + ', Height = ' + FloatToStr(AHeightMm, FS) + ', Drawing = ? WHERE OutlineID = ' + IntToStr(OutlineID), ADrawing);
    Exec('UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(PID));
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

{ removes a footprint and the places of its terminals }
procedure TPartsLibrary.DeleteOutline(OutlineID: Int64);
var
  PID: Int64;
begin
  PID := QueryInt('select coalesce(ProductID, 0) from Outline2D where OutlineID = ' + IntToStr(OutlineID));
  if PID = 0 then
    raise EPartsError.Create(rsTheFootprintIsNotIn);
  Mutate(['DELETE FROM OutlineTerminal WHERE OutlineID = ' + IntToStr(OutlineID), 'DELETE FROM Outline2D WHERE OutlineID = ' + IntToStr(OutlineID),
    'UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(PID)]);
end;

{ ===========================================================================
  TPartsLibrary.SetOutlineMount  (procedure)
  Parameters:
    OutlineID: Int64 - a footprint
    BaseID: Int64 - the base it shows its product fitted on, or 0 for the product alone
  Notes:
    J70. The base should be one the product plugs into (ProductBases); one undo step.
  =========================================================================== }
procedure TPartsLibrary.SetOutlineMount(OutlineID, BaseID: Int64);
var
  PID: Int64;
  B: String;
begin
  PID := QueryInt('select coalesce(ProductID, 0) from Outline2D where OutlineID = ' + IntToStr(OutlineID));
  if PID = 0 then
    raise EPartsError.Create(rsTheFootprintIsNotIn);
  if BaseID = 0 then
    B := 'NULL'
  else
    B := IntToStr(BaseID);
  Mutate(['UPDATE Outline2D SET MountProductID = ' + B + ' WHERE OutlineID = ' + IntToStr(OutlineID),
    'UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(PID)]);
end;

{ ===========================================================================
  TPartsLibrary.MountingTypes / FormFactors  (functions)
  Returns:
    TMountingInfoArray - the mounting types (with their rails) or the form factors of the file, in their order (none in a file older than version 5)
  =========================================================================== }
function TPartsLibrary.MountingTypes: TMountingInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  if (FDb <> nil) and (QueryInt('select count(*) from sqlite_master where type = ''table'' and name = ''MountingType''') > 0) then
  begin
    St := Prepare('select MountingID, Code, Name, coalesce(Rail, ''''), coalesce(Typical, '''') from MountingType order by SortOrder, MountingID');
    try
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N].ID := sqlite3_column_int64(St, 0);
        Result[N].Code := ColText(St, 1);
        Result[N].Name := ColText(St, 2);
        Result[N].Rail := ColText(St, 3);
        Result[N].Typical := ColText(St, 4);
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
end;

function TPartsLibrary.FormFactors: TMountingInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  if (FDb <> nil) and (QueryInt('select count(*) from sqlite_master where type = ''table'' and name = ''FormFactor''') > 0) then
  begin
    St := Prepare('select FormFactorID, Code, Name, coalesce(Typical, '''') from FormFactor order by SortOrder, FormFactorID');
    try
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N].ID := sqlite3_column_int64(St, 0);
        Result[N].Code := ColText(St, 1);
        Result[N].Name := ColText(St, 2);
        Result[N].Typical := ColText(St, 3);
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
end;

function TPartsLibrary.ProductMountings(ProductID: Int64): TInt64DynArray;
var
  St: Psqlite3_stmt;
begin
  SetLength(Result, 0);
  if (FDb <> nil) and (FSchemaVersion >= 5) then
  begin
    St := Prepare('select m.MountingID from ProductMounting m join MountingType t on t.MountingID = m.MountingID where m.ProductID = ? order by t.SortOrder, t.MountingID');
    try
      sqlite3_bind_int64(St, 1, ProductID);
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := sqlite3_column_int64(St, 0);
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.SetProductMountings  (procedure)
  Parameters:
    ProductID: Int64 - the product
    const AIDs: array of Int64 - its mounting types (MountingType IDs; none clears them)
  Notes:
    J70. All of them at once, one undo step; the product's Revision goes up and Modified is stamped.
  =========================================================================== }
procedure TPartsLibrary.SetProductMountings(ProductID: Int64; const AIDs: array of Int64);
var
  Steps: TStringDynArray;
  i: Integer;
  Q: String;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  Q := IntToStr(ProductID);
  SetLength(Steps, Length(AIDs) + 2);
  Steps[0] := 'DELETE FROM ProductMounting WHERE ProductID = ' + Q;
  for i := 0 to High(AIDs) do
    Steps[i + 1] := 'INSERT OR IGNORE INTO ProductMounting(ProductID, MountingID) VALUES (' + Q + ', ' + IntToStr(AIDs[i]) + ')';
  Steps[High(Steps)] := 'UPDATE Product SET Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' + Q))) +
    ', Modified = datetime(''now'') WHERE ProductID = ' + Q;
  Mutate(Steps);
end;

function TPartsLibrary.ProductFormFactor(ProductID: Int64): Int64;
begin
  Result := 0;
  if (FDb <> nil) and (FSchemaVersion >= 5) then
    Result := QueryInt('select coalesce(FormFactorID, 0) from Product where ProductID = ' + IntToStr(ProductID));
end;

procedure TPartsLibrary.SetProductFormFactor(ProductID, AFormFactorID: Int64);
var
  Q, F: String;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  Q := IntToStr(ProductID);
  if AFormFactorID = 0 then
    F := 'NULL'
  else
    F := IntToStr(AFormFactorID);
  Mutate(['UPDATE Product SET FormFactorID = ' + F + ', Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' + Q))) +
    ', Modified = datetime(''now'') WHERE ProductID = ' + Q]);
end;

function TPartsLibrary.ProductBases(ProductID: Int64): TProductBaseInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  if (FDb <> nil) and (FSchemaVersion >= 5) then
  begin
    St := Prepare('select m.BaseID, p.Manufacturer, p.MPN, coalesce(p.Description, ''''), m.Qty from ProductMount m join Product p on p.ProductID = m.BaseID ' +
      'where m.ProductID = ? order by p.MPN');
    try
      sqlite3_bind_int64(St, 1, ProductID);
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        N := Length(Result);
        SetLength(Result, N + 1);
        Result[N].BaseID := sqlite3_column_int64(St, 0);
        Result[N].Manufacturer := ColText(St, 1);
        Result[N].MPN := ColText(St, 2);
        Result[N].Description := ColText(St, 3);
        Result[N].Qty := sqlite3_column_int(St, 4);
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.SetProductBase / DeleteProductBase  (procedures)
  Parameters:
    ProductID, BaseID: Int64 - the product (a relay) and the base it plugs into (another product, not itself)
    AQty: Integer - how many bases (at least 1)
  Notes:
    J70. One undo step each; removing a base makes the product's footprints drawn on it ones of the product alone.
  =========================================================================== }
procedure TPartsLibrary.SetProductBase(ProductID, BaseID: Int64; AQty: Integer);
var
  Q: String;
  Qty: Integer;
begin
  Qty := AQty;
  if Qty < 1 then
    Qty := 1;
  if (QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0) or
    (QueryInt('select count(*) from Product where ProductID = ' + IntToStr(BaseID)) = 0) then
    raise EPartsError.Create(rsTheProductIsNotIn);
  if BaseID = ProductID then
    raise EPartsError.Create(rsBaseIsTheProduct);
  Q := IntToStr(ProductID);
  Mutate(['INSERT INTO ProductMount(ProductID, BaseID, Qty) VALUES (' + Q + ', ' + IntToStr(BaseID) + ', ' + IntToStr(Qty) + ') ' +
    'ON CONFLICT(ProductID, BaseID) DO UPDATE SET Qty = excluded.Qty',
    'UPDATE Product SET Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' + Q))) +
    ', Modified = datetime(''now'') WHERE ProductID = ' + Q]);
end;

procedure TPartsLibrary.DeleteProductBase(ProductID, BaseID: Int64);
var
  Q: String;
begin
  Q := IntToStr(ProductID);
  Mutate(['DELETE FROM ProductMount WHERE ProductID = ' + Q + ' AND BaseID = ' + IntToStr(BaseID),
    'UPDATE Outline2D SET MountProductID = NULL WHERE ProductID = ' + Q + ' AND MountProductID = ' + IntToStr(BaseID),
    'UPDATE Product SET Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' + Q))) +
    ', Modified = datetime(''now'') WHERE ProductID = ' + Q]);
end;

function TPartsLibrary.OutlineTerminals(OutlineID: Int64): TOutlineTerminalArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  if FDb = nil then
    Exit;
  St := Prepare('select ObjectID, X, Y from OutlineTerminal where OutlineID = ? order by ObjectID');
  try
    sqlite3_bind_int64(St, 1, OutlineID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ObjectID := sqlite3_column_int64(St, 0);
      Result[N].X := sqlite3_column_double(St, 1);
      Result[N].Y := sqlite3_column_double(St, 2);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ puts a terminal (an object of a part) on the footprint, or moves it; raises EPartsError when the footprint or the object is not there }
procedure TPartsLibrary.SetOutlineTerminal(OutlineID, ObjectID: Int64; X, Y: Double);
var
  FS: TFormatSettings;
begin
  if QueryInt('select count(*) from Outline2D where OutlineID = ' + IntToStr(OutlineID)) = 0 then
    raise EPartsError.Create(rsTheFootprintIsNotIn);
  if QueryInt('select count(*) from PartObject where ObjectID = ' + IntToStr(ObjectID)) = 0 then
    raise EPartsError.Create(rsTheObjectIsNotIn);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Mutate(['INSERT OR REPLACE INTO OutlineTerminal(OutlineID, ObjectID, X, Y) VALUES (' + IntToStr(OutlineID) + ', ' + IntToStr(ObjectID) + ', ' + FloatToStr(X, FS) + ', ' + FloatToStr(Y, FS) + ')']);
end;

procedure TPartsLibrary.ClearOutlineTerminal(OutlineID, ObjectID: Int64);
begin
  Mutate(['DELETE FROM OutlineTerminal WHERE OutlineID = ' + IntToStr(OutlineID) + ' AND ObjectID = ' + IntToStr(ObjectID)]);
end;

const
  { J57: the columns of a model as ReadModelRow reads them: a model linked to another (DataOf) is kept in the library and has that one's size; LinkedName
    the product of the model it uses; UsedBy how many models use this one's file }
  MODEL_SELECT = 'select m.ModelID, m.ProductID, coalesce(m.Format, ''''), coalesce(m.Units, ''''), coalesce(m.FileName, ''''), coalesce(m.Mounting, ''''), ' +
    'coalesce(m.OriginNote, ''''), coalesce(m.Width, 0), coalesce(m.Height, 0), coalesce(m.Depth, 0), (m.Data is not null) or (m.DataOf is not null), ' +
    'coalesce(length(m.Data), (select length(s.Data) from Model3D s where s.ModelID = m.DataOf), 0), coalesce(m.DataOf, 0), ' +
    'coalesce((select trim(p.Manufacturer || '' '' || p.MPN) from Model3D s join Product p on p.ProductID = s.ProductID where s.ModelID = m.DataOf), ''''), ' +
    '(select count(*) from Model3D u where u.DataOf = m.ModelID), ' +
    'coalesce((select trim(p.Manufacturer || '' '' || p.MPN) from Product p where p.ProductID = m.ProductID), '''') from Model3D m ';

{ ===========================================================================
  ReadModelRow  (procedure)
  Parameters:
    St: Psqlite3_stmt - a row of MODEL_SELECT; var M: TModelInfo - filled from it
  =========================================================================== }
procedure ReadModelRow(St: Psqlite3_stmt; var M: TModelInfo);

  function Col(i: Integer): String;
  var
    P: PChar;
  begin
    P := PChar(sqlite3_column_text(St, i));
    if P = nil then
      Result := ''
    else
      Result := String(P);
  end;

begin
  M.ModelID := sqlite3_column_int64(St, 0);
  M.ProductID := sqlite3_column_int64(St, 1);
  M.Format := Col(2);
  M.Units := Col(3);
  M.FileName := Col(4);
  M.Mounting := Col(5);
  M.OriginNote := Col(6);
  M.Width := sqlite3_column_double(St, 7);
  M.Height := sqlite3_column_double(St, 8);
  M.Depth := sqlite3_column_double(St, 9);
  M.Embedded := sqlite3_column_int(St, 10) <> 0;
  M.DataSize := sqlite3_column_int64(St, 11);
  M.LinkedTo := sqlite3_column_int64(St, 12);
  M.LinkedName := Col(13);
  M.UsedBy := sqlite3_column_int(St, 14);
  M.ProductName := Col(15);
end;

{ ===========================================================================
  TPartsLibrary.Models  (function)
  Parameters:
    ProductID: Int64 - the product
  Returns:
    TModelInfoArray - its 3D models (B9d), by ModelID; DataSize is the embedded file's size (0 for a link)
  =========================================================================== }
function TPartsLibrary.Models(ProductID: Int64): TModelInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare(MODEL_SELECT + 'where m.ProductID = ? order by m.ModelID');
  try
    sqlite3_bind_int64(St, 1, ProductID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      ReadModelRow(St, Result[N]);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.AllModels  (function)
  Parameters:
    ExceptProductID: Int64 - a product whose models are left out (0: none)
  Returns:
    TModelInfoArray - the models of the library, by manufacturer, model number and file, with ProductName (J57: Link to / Copy of an existing model)
  =========================================================================== }
function TPartsLibrary.AllModels(ExceptProductID: Int64): TModelInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  if FDb = nil then
    Exit;     // (no library)
  St := Prepare(MODEL_SELECT + 'join Product q on q.ProductID = m.ProductID where m.ProductID <> ? order by q.Manufacturer, q.MPN, m.FileName');
  try
    sqlite3_bind_int64(St, 1, ExceptProductID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      ReadModelRow(St, Result[N]);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;


{ ===========================================================================
  TPartsLibrary.AddModel  (function)
  Parameters:
    ProductID: Int64 - the product
    const AFormat, AUnits, AFileName, AData: String - the kind (STEP, WRL ...), the file's units, its name and its bytes ('' keeps only the name: a link)
    AWidth, AHeight, ADepth: Double - the size in millimetres (0 not known)
    const AMounting, AOriginNote: String - how it is mounted (DIN rail, panel ...) and where its origin is
  Returns:
    Int64 - the new ModelID
  Notes:
    Refused: a product not in the library, no file name, a negative size. One undo step; the product's Modified is set.
  =========================================================================== }
function TPartsLibrary.AddModel(ProductID: Int64; const AFormat, AUnits, AFileName, AData: String; AWidth, AHeight, ADepth: Double; const AMounting, AOriginNote: String): Int64;
var
  FS: TFormatSettings;
  Sql, DataSql: String;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  if Trim(AFileName) = '' then
    raise EPartsError.Create(rsTheModelHasNoFile);
  if (AWidth < 0) or (AHeight < 0) or (ADepth < 0) then
    raise EPartsError.Create(rsTheModelSizeIsNot);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if AData = '' then
    DataSql := 'NULL'
  else
    DataSql := '?';
  BeginTx;
  try
    Sql := 'INSERT INTO Model3D(ProductID, Format, Units, FileName, Data, Width, Height, Depth, Mounting, OriginNote) VALUES (' + IntToStr(ProductID) + ', ' +
      SqlQ(AFormat) + ', ' + SqlQ(AUnits) + ', ' + SqlQ(AFileName) + ', ' + DataSql + ', ' + FloatToStr(AWidth, FS) + ', ' + FloatToStr(AHeight, FS) + ', ' +
      FloatToStr(ADepth, FS) + ', ' + SqlQ(AMounting) + ', ' + SqlQ(AOriginNote) + ')';
    if AData = '' then
      Exec(Sql)
    else
      RunWithBlob(Sql, AData);
    Result := sqlite3_last_insert_rowid(FDb);
    Exec('UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID));
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.UpdateModel  (procedure)
  Parameters:
    ModelID: Int64 - the model; the rest as for AddModel
  =========================================================================== }
procedure TPartsLibrary.UpdateModel(ModelID: Int64; const AFormat, AUnits: String; AWidth, AHeight, ADepth: Double; const AMounting, AOriginNote: String);
var
  FS: TFormatSettings;
  PID: String;
begin
  if QueryInt('select count(*) from Model3D where ModelID = ' + IntToStr(ModelID)) = 0 then
    raise EPartsError.Create(rsTheModelIsNotIn);
  if (AWidth < 0) or (AHeight < 0) or (ADepth < 0) then
    raise EPartsError.Create(rsTheModelSizeIsNot);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  PID := IntToStr(QueryInt('select ProductID from Model3D where ModelID = ' + IntToStr(ModelID)));
  Mutate(['UPDATE Model3D SET Format = ' + SqlQ(AFormat) + ', Units = ' + SqlQ(AUnits) + ', Width = ' + FloatToStr(AWidth, FS) + ', Height = ' + FloatToStr(AHeight, FS) +
    ', Depth = ' + FloatToStr(ADepth, FS) + ', Mounting = ' + SqlQ(AMounting) + ', OriginNote = ' + SqlQ(AOriginNote) + ' WHERE ModelID = ' + IntToStr(ModelID),
    'UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + PID]);
end;

{ ===========================================================================
  TPartsLibrary.ReplaceModelFile  (procedure)
  Parameters:
    ModelID: Int64 - the model; const AFileName, AData: String - the new file (AData '' a link)
  =========================================================================== }
procedure TPartsLibrary.ReplaceModelFile(ModelID: Int64; const AFileName, AData: String);
var
  Sql, DataSql: String;
begin
  if QueryInt('select count(*) from Model3D where ModelID = ' + IntToStr(ModelID)) = 0 then
    raise EPartsError.Create(rsTheModelIsNotIn);
  if Trim(AFileName) = '' then
    raise EPartsError.Create(rsTheModelHasNoFile);
  if AData = '' then
    DataSql := 'NULL'
  else
    DataSql := '?';
  BeginTx;
  try
    { (J57: its own file now, no longer another model's; models that use this one's file get the new one) }
    Sql := 'UPDATE Model3D SET FileName = ' + SqlQ(AFileName) + ', Data = ' + DataSql + ', DataOf = NULL WHERE ModelID = ' + IntToStr(ModelID);
    if AData = '' then
      Exec(Sql)
    else
      RunWithBlob(Sql, AData);
    Exec('UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = (select ProductID from Model3D where ModelID = ' + IntToStr(ModelID) + ')');
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.ModelData  (function)
  Parameters:
    ModelID: Int64 - the model
  Returns:
    String - the bytes of its embedded file ('' for a link or no such model)
  =========================================================================== }
function TPartsLibrary.ModelData(ModelID: Int64): String;
var
  St: Psqlite3_stmt;
  Len: Integer;
begin
  Result := '';
  if FDb <> nil then
  begin
    { (J57: a model linked to another has that one's file) }
    St := Prepare('select coalesce(m.Data, (select s.Data from Model3D s where s.ModelID = m.DataOf)) from Model3D m where m.ModelID = ?');
    try
      sqlite3_bind_int64(St, 1, ModelID);
      if sqlite3_step(St) = SQLITE_ROW then
      begin
        Len := sqlite3_column_bytes(St, 0);
        if Len > 0 then
        begin
          SetLength(Result, Len);
          Move(sqlite3_column_blob(St, 0)^, Result[1], Len);
        end;
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.ModelTerminals  (function)
  Parameters:
    ModelID: Int64 - a 3D model
  Returns:
    TModelTerminalArray - where terminals are on it (mm in the model's axes, the direction each faces), by ObjectID (B9d2)
  =========================================================================== }
function TPartsLibrary.ModelTerminals(ModelID: Int64): TModelTerminalArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select ObjectID, coalesce(X, 0), coalesce(Y, 0), coalesce(Z, 0), coalesce(NormalX, 0), coalesce(NormalY, 0), coalesce(NormalZ, 0) from ModelTerminal ' +
    'where ModelID = ? order by ObjectID');
  try
    sqlite3_bind_int64(St, 1, ModelID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ObjectID := sqlite3_column_int64(St, 0);
      Result[N].X := sqlite3_column_double(St, 1);
      Result[N].Y := sqlite3_column_double(St, 2);
      Result[N].Z := sqlite3_column_double(St, 3);
      Result[N].NX := sqlite3_column_double(St, 4);
      Result[N].NY := sqlite3_column_double(St, 5);
      Result[N].NZ := sqlite3_column_double(St, 6);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.SetModelTerminal / ClearModelTerminal  (procedures)
  Parameters:
    ModelID, ObjectID: Int64 - the model and the terminal (an object of a part)
    X, Y, Z, NX, NY, NZ: Double - where it is (mm, the model's axes) and the direction it faces (one long; 0, 0, 0 none)
  Notes:
    One row per model and terminal: placing it again moves it. One undo step each.
  =========================================================================== }
procedure TPartsLibrary.SetModelTerminal(ModelID, ObjectID: Int64; X, Y, Z, NX, NY, NZ: Double);
var
  FS: TFormatSettings;
begin
  if QueryInt('select count(*) from Model3D where ModelID = ' + IntToStr(ModelID)) = 0 then
    raise EPartsError.Create(rsTheModelIsNotIn);
  if QueryInt('select count(*) from PartObject where ObjectID = ' + IntToStr(ObjectID)) = 0 then
    raise EPartsError.Create(rsTheObjectIsNotIn);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Mutate(['INSERT OR REPLACE INTO ModelTerminal(ModelID, ObjectID, X, Y, Z, NormalX, NormalY, NormalZ) VALUES (' + IntToStr(ModelID) + ', ' + IntToStr(ObjectID) + ', ' +
    FloatToStr(X, FS) + ', ' + FloatToStr(Y, FS) + ', ' + FloatToStr(Z, FS) + ', ' + FloatToStr(NX, FS) + ', ' + FloatToStr(NY, FS) + ', ' + FloatToStr(NZ, FS) + ')']);
end;

procedure TPartsLibrary.ClearModelTerminal(ModelID, ObjectID: Int64);
begin
  Mutate(['DELETE FROM ModelTerminal WHERE ModelID = ' + IntToStr(ModelID) + ' AND ObjectID = ' + IntToStr(ObjectID)]);
end;

{ ===========================================================================
  TPartsLibrary.DeleteModel  (procedure)
  Parameters:
    ModelID: Int64 - the model (its terminal places in 3D go with it)
  =========================================================================== }
procedure TPartsLibrary.DeleteModel(ModelID: Int64);
var
  H: Int64;
  M: String;
begin
  if QueryInt('select count(*) from Model3D where ModelID = ' + IntToStr(ModelID)) = 0 then
    raise EPartsError.Create(rsTheModelIsNotIn);
  M := IntToStr(ModelID);
  { (J57: models that use its file keep it: the first of them takes the file, the others use that one's) }
  H := QueryInt('select coalesce(min(ModelID), 0) from Model3D where DataOf = ' + M);
  if H <> 0 then
    Mutate(['UPDATE Model3D SET DataOf = ' + IntToStr(H) + ' WHERE DataOf = ' + M + ' AND ModelID <> ' + IntToStr(H),
      'UPDATE Model3D SET Data = (select Data from Model3D where ModelID = ' + M + '), DataOf = NULL WHERE ModelID = ' + IntToStr(H),
      'DELETE FROM ModelTerminal WHERE ModelID = ' + M,
      'UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = (select ProductID from Model3D where ModelID = ' + M + ')',
      'DELETE FROM Model3D WHERE ModelID = ' + M])
  else
    Mutate(['DELETE FROM ModelTerminal WHERE ModelID = ' + M, 'UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = (select ProductID from Model3D where ModelID = ' +
      M + ')', 'DELETE FROM Model3D WHERE ModelID = ' + M]);
end;

{ ===========================================================================
  TPartsLibrary.AddModelFrom  (function)
  Parameters:
    ProductID: Int64 - the product that gets the model
    SourceModelID: Int64 - a model of the library (of any product)
    ALink: Boolean - True: the new model uses the source's file (one copy kept; linked to the model that keeps the file, never to a link); False: a copy
  Returns:
    Int64 - the new ModelID
  Notes:
    J57. Format, units, file name, size, mounting and origin note come along, and the places of terminals on it. A source that is a link to a file outside the
    library gives a link to the same file either way. One undo step.
  =========================================================================== }
function TPartsLibrary.AddModelFrom(ProductID, SourceModelID: Int64; ALink: Boolean): Int64;
var
  Src, Root: String;
  HasData: Boolean;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  if QueryInt('select count(*) from Model3D where ModelID = ' + IntToStr(SourceModelID)) = 0 then
    raise EPartsError.Create(rsTheModelIsNotIn);
  Src := IntToStr(SourceModelID);
  Root := IntToStr(QueryInt('select coalesce(DataOf, ModelID) from Model3D where ModelID = ' + Src));
  HasData := QueryInt('select count(*) from Model3D where ModelID = ' + Root + ' and Data is not null') > 0;
  BeginTx;
  try
    if ALink and HasData then
      Exec('INSERT INTO Model3D(ProductID, Format, Units, FileName, Data, Width, Height, Depth, Mounting, OriginNote, DataOf) SELECT ' + IntToStr(ProductID) +
        ', Format, Units, FileName, NULL, Width, Height, Depth, Mounting, OriginNote, ' + Root + ' FROM Model3D WHERE ModelID = ' + Src)
    else
      Exec('INSERT INTO Model3D(ProductID, Format, Units, FileName, Data, Width, Height, Depth, Mounting, OriginNote) SELECT ' + IntToStr(ProductID) +
        ', Format, Units, FileName, (select Data from Model3D where ModelID = ' + Root + '), Width, Height, Depth, Mounting, OriginNote FROM Model3D WHERE ModelID = ' + Src);
    Result := sqlite3_last_insert_rowid(FDb);
    Exec('INSERT INTO ModelTerminal(ModelID, ObjectID, X, Y, Z, NormalX, NormalY, NormalZ) SELECT ' + IntToStr(Result) +
      ', ObjectID, X, Y, Z, NormalX, NormalY, NormalZ FROM ModelTerminal WHERE ModelID = ' + Src);
    Exec('UPDATE Product SET Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID));
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.ProductAppliesSql  (function)
  Parameters:
    const AAppliesTo: String - what a rating applies to
  Returns:
    String - 'NULL' for the whole product; for 'kind:Name' the quoted text with the kind's own spelling; otherwise the quoted object name
  Notes:
    Raises EPartsError for a 'kind:' that names no kind of the library. An object name cannot be checked (the product is not tied to one part).
  =========================================================================== }
function TPartsLibrary.ProductAppliesSql(const AAppliesTo: String): String;
var
  T, K: String;
begin
  T := Trim(AAppliesTo);
  if T = '' then
    Exit('NULL');
  if SameText(Copy(T, 1, 5), 'kind:') then
  begin
    K := QueryText('select Name from ObjectKind where lower(Name) = ' + SqlQ(LowerCase(Trim(Copy(T, 6, MaxInt)))));
    if K = '' then
      raise EPartsError.Create(Format(rsIsNotAKindOf, [Trim(Copy(T, 6, MaxInt))]));
    Exit(SqlQ('kind:' + K));
  end;
  Result := SqlQ(T);
end;

{ ===========================================================================
  TPartsLibrary.AddProductRating  (function)
  Parameters:
    ProductID: Int64 - the product
    const AAppliesTo: String - '' for the whole product, an object's name ('Pole 1'), or 'kind:Contact' for every object of that kind
    const AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double - as for AddRating
  Returns:
    Int64 - the new RatingID
  Notes:
    What the product is actually rated for (a part's requirement is compared with it by quantity, condition and object). Same value rules as AddRating; a second rating
    for the same target, quantity and condition is refused. The product's Revision goes up and Modified is stamped.
  =========================================================================== }
function TPartsLibrary.AddProductRating(ProductID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double): Int64;
var
  QUnit, Vals, App: String;
begin
  if QueryInt('select count(*) from Product where ProductID = ' + IntToStr(ProductID)) = 0 then
    raise EPartsError.Create(rsTheProductIsNotIn);
  Vals := RatingValuesSql(AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax, QUnit);
  App := ProductAppliesSql(AAppliesTo);
  if QueryInt('select count(*) from Rating where ProductID = ' + IntToStr(ProductID) + ' and AppliesTo is ' + App + ' and Quantity = ' + SqlQ(AQuantity) +
    ' and coalesce(Condition, '''') = ' + SqlQ(Trim(ACondition))) > 0 then
    raise EPartsError.Create(Format(rsTheProductAlreadyHasA, [AQuantity]));
  Mutate(['INSERT INTO Rating(ProductID, AppliesTo, Quantity, Min, Typ, Max, Unit, Condition) VALUES (' + IntToStr(ProductID) + ', ' + App + ', ' + Vals + ')',
    'UPDATE Product SET Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' + IntToStr(ProductID)))) +
    ', Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID)]);
  Result := QueryInt('select max(RatingID) from Rating where ProductID = ' + IntToStr(ProductID));
end;

{ ===========================================================================
  TPartsLibrary.UpdateProductRating  (procedure)
  Parameters:
    RatingID: Int64 - the product rating; the other parameters as for AddProductRating
  Notes:
    Changes a product's rating (not a part's requirement); the same rules, and it can be changed without clashing with itself.
  =========================================================================== }
procedure TPartsLibrary.UpdateProductRating(RatingID: Int64; const AAppliesTo, AQuantity, AUnit, ACondition: String; HasMin, HasTyp, HasMax: Boolean; AMin, ATyp, AMax: Double);
var
  ProductID: Int64;
  QUnit, Vals, App: String;
begin
  ProductID := QueryInt('select coalesce(ProductID, 0) from Rating where RatingID = ' + IntToStr(RatingID));
  if ProductID = 0 then
    raise EPartsError.Create(rsThatRatingIsNotA);
  Vals := RatingValuesSql(AQuantity, AUnit, ACondition, HasMin, HasTyp, HasMax, AMin, ATyp, AMax, QUnit);
  App := ProductAppliesSql(AAppliesTo);
  if QueryInt('select count(*) from Rating where ProductID = ' + IntToStr(ProductID) + ' and RatingID <> ' + IntToStr(RatingID) + ' and AppliesTo is ' + App + ' and Quantity = ' +
    SqlQ(AQuantity) + ' and coalesce(Condition, '''') = ' + SqlQ(Trim(ACondition))) > 0 then
    raise EPartsError.Create(Format(rsTheProductAlreadyHasA, [AQuantity]));
  Mutate(['UPDATE Rating SET AppliesTo = ' + App + ', (Quantity, Min, Typ, Max, Unit, Condition) = (' + Vals + ') WHERE RatingID = ' + IntToStr(RatingID),
    'UPDATE Product SET Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' + IntToStr(ProductID)))) +
    ', Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID)]);
end;

{ ===========================================================================
  TPartsLibrary.DeleteProductRating  (procedure)
  Parameters:
    RatingID: Int64 - the product rating
  Notes:
    Deletes a product's rating; the product's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.DeleteProductRating(RatingID: Int64);
var
  ProductID: Int64;
begin
  ProductID := QueryInt('select coalesce(ProductID, 0) from Rating where RatingID = ' + IntToStr(RatingID));
  if ProductID = 0 then
    raise EPartsError.Create(rsThatRatingIsNotA);
  Mutate(['DELETE FROM Rating WHERE RatingID = ' + IntToStr(RatingID), 'UPDATE Product SET Revision = ' + SqlQ(NextRevision(QueryText('select coalesce(Revision, '''') from Product where ProductID = ' +
    IntToStr(ProductID)))) + ', Modified = datetime(''now'') WHERE ProductID = ' + IntToStr(ProductID)]);
end;

{ ===========================================================================
  TPartsLibrary.FieldValueText  (function)
  Parameters:
    const FieldType: String - text, int, real, bool, enum or ref
    ValueNum: Double; const ValueText: String - the stored columns
  Returns:
    String - the value as a person reads it: numbers with a point and no trailing zeros, bool as yes / no
  =========================================================================== }
function TPartsLibrary.FieldValueText(const FieldType: String; ValueNum: Double; const ValueText: String): String;
var
  F: TFormatSettings;
begin
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  if (FieldType = 'int') or (FieldType = 'real') then
    Result := FloatToStrF(ValueNum, ffGeneral, 12, 0, F)
  else if FieldType = 'bool' then
  begin
    if ValueNum <> 0 then
      Result := 'yes'
    else
      Result := 'no';
  end
  else
    Result := ValueText;
end;

{ ===========================================================================
  TPartsLibrary.FieldValues  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TValueRowArray - one row for every field the part can hold a value for: first the fields of its class (own and inherited, ancestors first; ObjectID 0), then for each
    child object, in the part's order, the fields of its kind (the kind's ancestors' first). HasValue says whether a value is stored; ValueText shows it.
  =========================================================================== }
function TPartsLibrary.FieldValues(PartID: Int64): TValueRowArray;
var
  Idx, i, N: Integer;
  Fields: TFieldInfoArray;
  Objs: TObjectRefArray;

  procedure Fetch(const Sql: String; KeyId: Int64; const ObjName: String; FieldId: Int64; const FType: String; var Row: TValueRow);
  var
    St: Psqlite3_stmt;
  begin
    St := Prepare(Sql);
    try
      sqlite3_bind_int64(St, 1, KeyId);
      sqlite3_bind_int64(St, 2, FieldId);
      Row.HasValue := sqlite3_step(St) = SQLITE_ROW;
      if Row.HasValue then
        Row.ValueText := FieldValueText(FType, sqlite3_column_double(St, 0), ColText(St, 1))
      else
        Row.ValueText := '';
    finally
      sqlite3_finalize(St);
    end;
  end;

  procedure AddRow(ObjId: Int64; const ObjName: String; FieldId: Int64; const AName, AType, AUnit, AEnum, ADecl: String; AReq: Boolean);
  begin
    N := Length(Result);
    SetLength(Result, N + 1);
    Result[N] := Default(TValueRow);
    Result[N].ObjectID := ObjId;
    Result[N].ObjectName := ObjName;
    Result[N].FieldID := FieldId;
    Result[N].FieldName := AName;
    Result[N].FieldType := AType;
    Result[N].Unit_ := AUnit;
    Result[N].EnumValues := AEnum;
    Result[N].DeclaredBy := ADecl;
    Result[N].Required := AReq;
    if ObjId = 0 then
      Fetch('select ValueNum, ValueText from PartValue where PartID = ? and FieldID = ?', PartID, ObjName, FieldId, AType, Result[N])
    else
      Fetch('select ValueNum, ValueText from ObjectValue where ObjectID = ? and FieldID = ?', ObjId, ObjName, FieldId, AType, Result[N]);
  end;

  procedure KindFieldsOf(ObjId: Int64; const ObjName: String; KindId: Int64);
  var
    St: Psqlite3_stmt;
    Tmp: array of TValueRow;
    j: Integer;
  begin
    SetLength(Tmp, 0);
    St := Prepare('select f.FieldID, f.Name, f.Type, coalesce(f.Unit, ''''), coalesce(f.EnumValues, ''''), f.Required, k.Name from KindAncestors a join KindFieldDef f on f.KindID = a.AncestorID ' +
      'join ObjectKind k on k.KindID = f.KindID where a.KindID = ' + IntToStr(KindId) + ' order by a.Depth desc, f.FieldID');
    try
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        j := Length(Tmp);
        SetLength(Tmp, j + 1);
        Tmp[j] := Default(TValueRow);
        Tmp[j].FieldID := sqlite3_column_int64(St, 0);
        Tmp[j].FieldName := ColText(St, 1);
        Tmp[j].FieldType := ColText(St, 2);
        Tmp[j].Unit_ := ColText(St, 3);
        Tmp[j].EnumValues := ColText(St, 4);
        Tmp[j].Required := sqlite3_column_int(St, 5) <> 0;
        Tmp[j].DeclaredBy := ColText(St, 6);
      end;
    finally
      sqlite3_finalize(St);
    end;
    for j := 0 to High(Tmp) do
      AddRow(ObjId, ObjName, Tmp[j].FieldID, Tmp[j].FieldName, Tmp[j].FieldType, Tmp[j].Unit_, Tmp[j].EnumValues, Tmp[j].DeclaredBy, Tmp[j].Required);
  end;
begin
  SetLength(Result, 0);
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    Exit;
  Fields := ClassFieldList(FParts[Idx].ClassID);
  for i := 0 to High(Fields) do
    AddRow(0, '', Fields[i].ID, Fields[i].Name, Fields[i].FieldType, Fields[i].Unit_, Fields[i].EnumValues, Fields[i].DeclaredBy, Fields[i].Required);
  Objs := PartObjects(PartID);
  for i := 0 to High(Objs) do
    KindFieldsOf(Objs[i].ID, Objs[i].Name, Objs[i].KindID);
end;

{ ===========================================================================
  TPartsLibrary.SetFieldValue  (procedure)
  Parameters:
    PartID: Int64 - the part
    ObjectID: Int64 - 0 for a field of the part's class, else a child object of the part (a field of its kind)
    FieldID: Int64 - the field (FieldValues gives it)
    const AValue: String - the value as typed; empty removes the stored value
  Notes:
    Stores the value in the column its type uses (int, real and bool as a number, the rest as text). int must be a whole number; real accepts a point or a comma; bool takes
    yes / no / true / false / 1 / 0 in any case; enum must be one of the field's values (stored with the field's spelling). Refused (nothing changes): a field the part's class
    (or the object's kind) does not have, an object of another part, a wrong value. The part's Revision goes up by one and Modified is stamped. A required field can be emptied
    (the list marks it); nothing else depends on it yet.
  =========================================================================== }
procedure TPartsLibrary.SetFieldValue(PartID, ObjectID, FieldID: Int64; const AValue: String);
var
  Idx: Integer;
  FType, Enum, T, Canon, Cols, Where, Tbl, Keys, Item: String;
  V: Double;
  Items: TStringList;
  k: Integer;
  Num: Boolean;
  F: TFormatSettings;
begin
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  if ObjectID = 0 then
  begin
    if QueryInt('select count(*) from ClassFields where ClassID = ' + IntToStr(FParts[Idx].ClassID) + ' and FieldID = ' + IntToStr(FieldID)) = 0 then
      raise EPartsError.Create(rsThatFieldIsNotA);
    FType := QueryText('select Type from FieldDef where FieldID = ' + IntToStr(FieldID));
    Enum := QueryText('select coalesce(EnumValues, '''') from FieldDef where FieldID = ' + IntToStr(FieldID));
    Tbl := 'PartValue';
    Keys := 'PartID, FieldID';
    Where := 'PartID = ' + IntToStr(PartID) + ' AND FieldID = ' + IntToStr(FieldID);
    Cols := IntToStr(PartID) + ', ' + IntToStr(FieldID);
  end
  else
  begin
    if QueryInt('select count(*) from PartObject where ObjectID = ' + IntToStr(ObjectID) + ' and PartID = ' + IntToStr(PartID)) = 0 then
      raise EPartsError.Create(rsThatObjectIsNotAn);
    if QueryInt('select count(*) from PartObject o join KindFields kf on kf.KindID = o.KindID where o.ObjectID = ' + IntToStr(ObjectID) + ' and kf.FieldID = ' + IntToStr(FieldID)) = 0 then
      raise EPartsError.Create(rsThatFieldIsNotA2);
    FType := QueryText('select Type from KindFieldDef where FieldID = ' + IntToStr(FieldID));
    Enum := QueryText('select coalesce(EnumValues, '''') from KindFieldDef where FieldID = ' + IntToStr(FieldID));
    Tbl := 'ObjectValue';
    Keys := 'ObjectID, FieldID';
    Where := 'ObjectID = ' + IntToStr(ObjectID) + ' AND FieldID = ' + IntToStr(FieldID);
    Cols := IntToStr(ObjectID) + ', ' + IntToStr(FieldID);
  end;
  T := Trim(AValue);
  if T = '' then
  begin
    Mutate(['DELETE FROM ' + Tbl + ' WHERE ' + Where, 'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
    Exit;
  end;
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  Num := True;
  V := 0;
  Canon := T;
  if FType = 'int' then
  begin
    if (not TryStrToFloat(StringReplace(T, ',', '.', []), V, F)) or (Frac(V) <> 0) then
      raise EPartsError.Create(Format(rsIsNotAWholeNumber, [T]));
  end
  else if FType = 'real' then
  begin
    if not TryStrToFloat(StringReplace(T, ',', '.', []), V, F) then
      raise EPartsError.Create(Format(rsIsNotANumber, [T]));
  end
  else if FType = 'bool' then
  begin
    if SameText(T, 'yes') or SameText(T, 'true') or (T = '1') then
      V := 1
    else if SameText(T, 'no') or SameText(T, 'false') or (T = '0') then
      V := 0
    else
      raise EPartsError.Create(Format(rsIsNotYesOrNo, [T]));
  end
  else
  begin
    Num := False;
    if FType = 'enum' then
    begin
      Items := TStringList.Create;
      try
        Items.Delimiter := ',';
        Items.StrictDelimiter := True;
        Items.DelimitedText := Enum;
        Canon := '';
        for k := 0 to Items.Count - 1 do
        begin
          Item := Trim(Items[k]);
          if SameText(Item, T) then
            Canon := Item;
        end;
      finally
        Items.Free;
      end;
      if Canon = '' then
        raise EPartsError.Create(Format(rsIsNotOneOf, [T, Enum]));
    end;
  end;
  if Num then
    Mutate(['INSERT OR REPLACE INTO ' + Tbl + '(' + Keys + ', ValueNum, ValueText) VALUES (' + Cols + ', ' + SqlFloat(V) + ', NULL)',
      'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)])
  else
    Mutate(['INSERT OR REPLACE INTO ' + Tbl + '(' + Keys + ', ValueNum, ValueText) VALUES (' + Cols + ', NULL, ' + SqlQ(Canon) + ')',
      'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

procedure TPartsLibrary.Reread;
begin
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.BeginTx / CommitTx / RollbackTx  (procedures)
  Notes:
    The transaction of one edit. During an import (FBatch > 0) the whole import is the transaction, so these do nothing and an error is left to the import to roll back.
  =========================================================================== }
procedure TPartsLibrary.BeginTx;
begin
  RequireEdit;
  if FBatch = 0 then
  begin
    BeginUndo;
    Exec('BEGIN');
  end;
end;

procedure TPartsLibrary.CommitTx;
begin
  if FBatch = 0 then
  begin
    Exec('COMMIT');
    EndUndo(True);
  end;
end;

procedure TPartsLibrary.RollbackTx;
begin
  if FBatch = 0 then
  begin
    sqlite3_exec(FDb, 'ROLLBACK', nil, nil, nil);
    EndUndo(False);
  end;
end;

{ ===========================================================================
  B11 undo.  Every edit is one transaction (BeginTx .. CommitTx, or an import). Before it starts, the whole file is copied (VACUUM INTO a temporary file); the copy is the
  edit's undo step. Undo puts a copy of the present state on the redo list and writes the old copy back INTO the open database (the tables are emptied and filled from the
  copy in one transaction, the file itself is not replaced, so the library panel's connection to the same file sees the change). A new edit empties the redo list. The lists
  are kept for the session only and hold at most UNDO_MAX steps; a file above UNDO_MAX_BYTES is not copied (UndoProblem says so).
  =========================================================================== }
const
  UNDO_MAX = 50;
  UNDO_MAX_BYTES = 200 * 1024 * 1024;

function TPartsLibrary.TakeSnapshot: String;
var
  Bytes: Int64;
begin
  Result := '';
  if FUndoOff or (FDb = nil) then
    Exit;
  try
    Bytes := QueryInt('PRAGMA page_count') * QueryInt('PRAGMA page_size');
    if Bytes > UNDO_MAX_BYTES then
    begin
      FUndoProblem := Format(rsUndoFileTooLarge, [UNDO_MAX_BYTES div (1024 * 1024)]);
      Exit;
    end;
    Inc(FUndoSeq);
    Result := IncludeTrailingPathDelimiter(GetTempDir) + 'tycad_undo_' + IntToStr(GetProcessID) + '_' + IntToStr(PtrUInt(Self)) + '_' + IntToStr(FUndoSeq) + '.db';
    if FileExists(Result) then
      DeleteFile(Result);
    Exec('VACUUM INTO ' + SqlQ(Result));
    FUndoProblem := '';
  except
    on E: Exception do
    begin
      FUndoOff := True;
      FUndoProblem := E.Message;
      Result := '';
    end;
  end;
end;

procedure TPartsLibrary.RequireEdit;
begin
  if FDb = nil then
    raise EPartsError.Create(rsNoPartsLibraryIsOpen);
  if FReadOnly then
    raise EPartsError.Create(rsPartsLibraryOpenedForReading);
end;

function TPartsLibrary.BackupBeforeBulk: String;
var
  Mask: String;
  SR: TSearchRec;
  Names: TStringList;
  i: Integer;
begin
  Result := '';
  if (FDb = nil) or FReadOnly then
    Exit;
  Result := FFileName + '.' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.bak';
  try
    if FileExists(Result) then
      DeleteFile(Result);
    Exec('VACUUM INTO ' + SqlQ(Result));
  except
    Result := '';
    Exit;
  end;
  { keep the newest 5 }
  Names := TStringList.Create;
  try
    Mask := ExtractFileName(FFileName) + '.2*.bak';
    if FindFirst(ExtractFilePath(FFileName) + Mask, faAnyFile, SR) = 0 then
    begin
      repeat
        Names.Add(SR.Name);
      until FindNext(SR) <> 0;
      FindClose(SR);
    end;
    Names.Sort;
    for i := 0 to Names.Count - 6 do
      DeleteFile(ExtractFilePath(FFileName) + Names[i]);
  finally
    Names.Free;
  end;
end;

procedure TPartsLibrary.BeginUndo;
begin
  FPendingName := '';
  FPendingFile := TakeSnapshot;
end;

procedure TPartsLibrary.NoteStatement(const SQL: String);
var
  U, Verb, Tbl: String;
  p: Integer;
begin
  if FPendingName <> '' then
    Exit;
  U := TrimLeft(SQL);
  p := 0;
  if SameText(Copy(U, 1, 12), 'INSERT INTO ') then begin Verb := rsUndoAdd; p := 13; end
  else if SameText(Copy(U, 1, 7), 'UPDATE ') then begin Verb := rsUndoChange; p := 8; end
  else if SameText(Copy(U, 1, 12), 'DELETE FROM ') then begin Verb := rsUndoDelete; p := 13; end;
  if p = 0 then
    Exit;
  Tbl := Copy(U, p, MaxInt);
  p := 1;
  while (p <= Length(Tbl)) and (Tbl[p] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(p);
  Tbl := Copy(Tbl, 1, p - 1);
  if SameText(Tbl, 'LibraryInfo') then
    Exit;      { (the Modified stamp is no edit by itself) }
  FPendingName := Verb + ' ' + Tbl;
end;

procedure TPartsLibrary.EndUndo(Keep: Boolean);
var
  N: Integer;
begin
  if FPendingFile = '' then
  begin
    FNextUndoName := '';
    Exit;
  end;
  if Keep then
  begin
    DropUndoFiles(FRedo);
    SetLength(FRedo, 0);
    N := Length(FUndo);
    SetLength(FUndo, N + 1);
    FUndo[N].FileName := FPendingFile;
    if FNextUndoName <> '' then
      FUndo[N].Name := FNextUndoName
    else if FPendingName <> '' then
      FUndo[N].Name := FPendingName
    else
      FUndo[N].Name := rsUndoEdit;
    TrimUndo;
  end
  else
    DeleteFile(FPendingFile);
  FPendingFile := '';
  FPendingName := '';
  FNextUndoName := '';
end;

procedure TPartsLibrary.DropUndoFiles(var AList: array of TUndoEntry);
var
  i: Integer;
begin
  for i := 0 to High(AList) do
    if AList[i].FileName <> '' then
      DeleteFile(AList[i].FileName);
end;

procedure TPartsLibrary.TrimUndo;
var
  i, Extra: Integer;
begin
  Extra := Length(FUndo) - UNDO_MAX;
  if Extra <= 0 then
    Exit;
  for i := 0 to Extra - 1 do
    DeleteFile(FUndo[i].FileName);
  for i := Extra to High(FUndo) do
    FUndo[i - Extra] := FUndo[i];
  SetLength(FUndo, Length(FUndo) - Extra);
end;

procedure TPartsLibrary.ClearUndo;
begin
  DropUndoFiles(FUndo);
  DropUndoFiles(FRedo);
  SetLength(FUndo, 0);
  SetLength(FRedo, 0);
  if FPendingFile <> '' then
    DeleteFile(FPendingFile);
  FPendingFile := '';
end;

function TPartsLibrary.CanUndo: Boolean;
begin
  Result := (FDb <> nil) and (Length(FUndo) > 0);
end;

function TPartsLibrary.CanRedo: Boolean;
begin
  Result := (FDb <> nil) and (Length(FRedo) > 0);
end;

function TPartsLibrary.UndoName: String;
begin
  if CanUndo then
    Result := FUndo[High(FUndo)].Name
  else
    Result := '';
end;

function TPartsLibrary.RedoName: String;
begin
  if CanRedo then
    Result := FRedo[High(FRedo)].Name
  else
    Result := '';
end;

{ ===========================================================================
  TPartsLibrary.RestoreFrom  (procedure)
  Parameters:
    const AFile: String - a copy made by TakeSnapshot
  Notes:
    Replaces the content of every table by the copy's, in one transaction with foreign keys and the validating triggers off while it runs (they are put back as they
    were). Raises EPartsError, with the database as it was, when anything fails.
  =========================================================================== }
procedure TPartsLibrary.RestoreFrom(const AFile: String);
var
  Tables, TrigNames, TrigSql: TStringList;
  St: Psqlite3_stmt;
  i: Integer;
  Attached, InTx: Boolean;
begin
  Tables := TStringList.Create;
  TrigNames := TStringList.Create;
  TrigSql := TStringList.Create;
  Attached := False;
  InTx := False;
  try
    St := Prepare('select name from sqlite_master where type = ''table'' and name not like ''sqlite_%'' order by name');
    try
      while sqlite3_step(St) = SQLITE_ROW do
        Tables.Add(ColText(St, 0));
    finally
      sqlite3_finalize(St);
    end;
    St := Prepare('select name, sql from sqlite_master where type = ''trigger''');
    try
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        TrigNames.Add(ColText(St, 0));
        TrigSql.Add(StringReplace(ColText(St, 1), LineEnding, #1, [rfReplaceAll]));      { (a statement on one line for the list) }
      end;
    finally
      sqlite3_finalize(St);
    end;
    Exec('PRAGMA foreign_keys=OFF');
    try
      Exec('ATTACH DATABASE ' + SqlQ(AFile) + ' AS snap');
      Attached := True;
      Exec('BEGIN');
      InTx := True;
      for i := 0 to TrigNames.Count - 1 do
        Exec('DROP TRIGGER "' + TrigNames[i] + '"');
      for i := 0 to Tables.Count - 1 do
      begin
        Exec('DELETE FROM main."' + Tables[i] + '"');
        Exec('INSERT INTO main."' + Tables[i] + '" SELECT * FROM snap."' + Tables[i] + '"');
      end;
      if (QueryInt('select count(*) from main.sqlite_master where name = ''sqlite_sequence''') > 0) and
         (QueryInt('select count(*) from snap.sqlite_master where name = ''sqlite_sequence''') > 0) then
      begin
        Exec('DELETE FROM main.sqlite_sequence');
        Exec('INSERT INTO main.sqlite_sequence SELECT * FROM snap.sqlite_sequence');
      end;
      for i := 0 to TrigSql.Count - 1 do
        Exec(StringReplace(TrigSql[i], #1, LineEnding, [rfReplaceAll]));
      Exec('COMMIT');
      InTx := False;
    except
      on E: Exception do
      begin
        if InTx then
          sqlite3_exec(FDb, 'ROLLBACK', nil, nil, nil);
        if Attached then
          sqlite3_exec(FDb, 'DETACH DATABASE snap', nil, nil, nil);
        sqlite3_exec(FDb, 'PRAGMA foreign_keys=ON', nil, nil, nil);
        raise EPartsError.Create(E.Message);
      end;
    end;
    sqlite3_exec(FDb, 'DETACH DATABASE snap', nil, nil, nil);
    sqlite3_exec(FDb, 'PRAGMA foreign_keys=ON', nil, nil, nil);
  finally
    Tables.Free;
    TrigNames.Free;
    TrigSql.Free;
  end;
end;

{ ===========================================================================
  TPartsLibrary.Undo / Redo  (procedures)
  Notes:
    Take back the last edit / do it again. The present state is copied first, so the step can be gone back over; the part list is read again. Raise EPartsError when there
    is nothing to do or the copy cannot be put back (nothing changes then).
  =========================================================================== }
procedure TPartsLibrary.Undo;
var
  Cur: String;
  N: Integer;
begin
  if not CanUndo then
    raise EPartsError.Create(rsNothingToUndo);
  Cur := TakeSnapshot;
  if Cur = '' then
    raise EPartsError.Create(rsUndoUnavailable + ' ' + FUndoProblem);
  try
    RestoreFrom(FUndo[High(FUndo)].FileName);
  except
    DeleteFile(Cur);
    raise;
  end;
  N := Length(FRedo);
  SetLength(FRedo, N + 1);
  FRedo[N].FileName := Cur;
  FRedo[N].Name := FUndo[High(FUndo)].Name;
  DeleteFile(FUndo[High(FUndo)].FileName);
  SetLength(FUndo, Length(FUndo) - 1);
  LoadAll;
end;

procedure TPartsLibrary.Redo;
var
  Cur: String;
  N: Integer;
begin
  if not CanRedo then
    raise EPartsError.Create(rsNothingToRedo);
  Cur := TakeSnapshot;
  if Cur = '' then
    raise EPartsError.Create(rsUndoUnavailable + ' ' + FUndoProblem);
  try
    RestoreFrom(FRedo[High(FRedo)].FileName);
  except
    DeleteFile(Cur);
    raise;
  end;
  N := Length(FUndo);
  SetLength(FUndo, N + 1);
  FUndo[N].FileName := Cur;
  FUndo[N].Name := FRedo[High(FRedo)].Name;
  DeleteFile(FRedo[High(FRedo)].FileName);
  SetLength(FRedo, Length(FRedo) - 1);
  LoadAll;
end;

{ ===========================================================================
  ParseCsvText  (function)
  Parameters:
    const Text: String - CSV text (UTF-8, a leading byte order mark is ignored)
  Returns:
    TStringRows - the records, each an array of fields
  Notes:
    RFC 4180 quoting: fields may be quoted, a doubled quote is a quote, quoted fields may hold the delimiter and line breaks. The delimiter is the first of comma, semicolon or tab
    found in the first line outside quotes (comma when none). Empty lines are skipped.
  =========================================================================== }
function ParseCsvText(const Text: String): TStringRows;
var
  i, N: Integer;
  Delim: Char;
  InQ, Started: Boolean;
  Field, S: String;
  Row: TStringRow;
  procedure EndField;
  begin
    SetLength(Row, Length(Row) + 1);
    Row[High(Row)] := Field;
    Field := '';
    Started := False;
  end;
  procedure EndRow;
  begin
    if (Length(Row) > 1) or ((Length(Row) = 1) and (Trim(Row[0]) <> '')) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Row;
    end;
    SetLength(Row, 0);
  end;
begin
  SetLength(Result, 0);
  S := Text;
  if Copy(S, 1, 3) = #$EF#$BB#$BF then
    Delete(S, 1, 3);
  Delim := ',';
  InQ := False;
  for i := 1 to Length(S) do
  begin
    if S[i] = '"' then
      InQ := not InQ
    else if (not InQ) and (S[i] in [#10, #13]) then
      Break
    else if (not InQ) and (S[i] in [',', ';', #9]) then
    begin
      Delim := S[i];
      Break;
    end;
  end;
  InQ := False;
  Started := False;
  Field := '';
  SetLength(Row, 0);
  N := Length(S);
  i := 1;
  while i <= N do
  begin
    if InQ then
    begin
      if S[i] = '"' then
      begin
        if (i < N) and (S[i + 1] = '"') then
        begin
          Field := Field + '"';
          Inc(i);
        end
        else
          InQ := False;
      end
      else
        Field := Field + S[i];
    end
    else if (S[i] = '"') and (not Started) then
    begin
      InQ := True;
      Started := True;
    end
    else if S[i] = Delim then
      EndField
    else if S[i] = #13 then
    begin
      if (i < N) and (S[i + 1] = #10) then
        Inc(i);
      EndField;
      EndRow;
    end
    else if S[i] = #10 then
    begin
      EndField;
      EndRow;
    end
    else
    begin
      Field := Field + S[i];
      Started := True;
    end;
    Inc(i);
  end;
  if (Field <> '') or (Length(Row) > 0) then
  begin
    EndField;
    EndRow;
  end;
end;

function CsvQuote(const S: String): String;
begin
  if (Pos(',', S) > 0) or (Pos('"', S) > 0) or (Pos(#10, S) > 0) or (Pos(#13, S) > 0) or (Pos(';', S) > 0) or (S <> Trim(S)) then
    Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"'
  else
    Result := S;
end;

{ ===========================================================================
  TPartsLibrary.ImportProductsCsv  (function)
  Parameters:
    const Text: String - the CSV text; first line = column names
  Returns:
    TProductImportResult - products added / changed, ratings added / changed, suggestions made or changed
  Notes:
    One line per product, or per rating of a product (repeat Manufacturer and MPN): columns Manufacturer and MPN (required, any case; together they name the product), Series,
    Class (the class name; required for a product that is not in the library yet, or the class of the Part), Status (active when empty), Description, Part (the generic part to suggest
    the product for), Preferred (yes / no: the product is the part's preferred one), Quantity, Unit, Condition, AppliesTo (empty, an object name or kind:Name), Min, Typ, Max (a comma is
    accepted as the decimal mark). A product that is in the library has its non-empty Series, Class, Status and Description changed; a rating with the same AppliesTo, Quantity
    and Condition is replaced, otherwise added. The edits are those of the editor (same rules and messages). All or nothing: an error raises EPartsError "Line n: reason" and the
    file is unchanged.
  =========================================================================== }
function TPartsLibrary.ImportProductsCsv(const Text: String): TProductImportResult;
const
  Known: array[0..14] of String = ('manufacturer', 'mpn', 'series', 'class', 'status', 'description', 'part', 'preferred', 'quantity', 'unit', 'condition', 'appliesto', 'min', 'typ', 'max');
var
  Rows: TStringRows;
  Col: array[0..14] of Integer;
  i, j, k, LineNo: Integer;
  H: String;
  Seen: array of Int64;
  function Cell(const R: TStringRow; Idx: Integer): String;
  begin
    if (Col[Idx] >= 0) and (Col[Idx] < Length(R)) then
      Result := Trim(R[Col[Idx]])
    else
      Result := '';
  end;
  function Num(const S, What: String; out Has: Boolean): Double;
  var
    F: TFormatSettings;
  begin
    Has := Trim(S) <> '';
    Result := 0;
    if not Has then
      Exit;
    F := DefaultFormatSettings;
    F.DecimalSeparator := '.';
    if not TryStrToFloat(StringReplace(Trim(S), ',', '.', []), Result, F) then
      raise EPartsError.Create(Format(rsIsNotANumber2, [S, What]));
  end;
  function Yes(const S: String): Boolean;
  begin
    Result := SameText(S, 'yes') or SameText(S, 'true') or (S = '1') or SameText(S, 'y');
  end;
  function SeenBefore(Pid: Int64): Boolean;
  var
    n: Integer;
  begin
    Result := False;
    for n := 0 to High(Seen) do
      if Seen[n] = Pid then
        Result := True;
  end;
  procedure Remember(Pid: Int64);
  begin
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := Pid;
  end;
  procedure OneLine(const R: TStringRow);
  var
    Man, Mpn, Ser, Cls, Stat, Desc, PartN, Pref, Qty, Cond, App, Un: String;
    Pid, Cid, RatId, Part: Int64;
    PRow: TProductRow;
    HasMin, HasTyp, HasMax: Boolean;
    VMin, VTyp, VMax: Double;
    Cnt, State, Want, n: Integer;
    Rs: TProductRowArray;
  begin
    Man := Cell(R, 0);
    Mpn := Cell(R, 1);
    Ser := Cell(R, 2);
    Cls := Cell(R, 3);
    Stat := LowerCase(Cell(R, 4));
    Desc := Cell(R, 5);
    PartN := Cell(R, 6);
    Pref := Cell(R, 7);
    Qty := Cell(R, 8);
    Un := Cell(R, 9);
    Cond := Cell(R, 10);
    App := Cell(R, 11);
    if Man = '' then
      raise EPartsError.Create(rsTheManufacturerIsEmpty);
    if Mpn = '' then
      raise EPartsError.Create(rsTheModelNumberMPNIs);
    Part := 0;
    if PartN <> '' then
    begin
      Cnt := QueryInt('select count(*) from Part where lower(Name) = ' + SqlQ(LowerCase(PartN)));
      if Cnt = 0 then
        raise EPartsError.Create(Format(rsIsNotAPartOf, [PartN]));
      if Cnt > 1 then
        raise EPartsError.Create(Format(rsNamesPartsOfMoreThan, [PartN]));
      Part := QueryInt('select PartID from Part where lower(Name) = ' + SqlQ(LowerCase(PartN)));
    end;
    Cid := 0;
    if Cls <> '' then
    begin
      Cid := QueryInt('select coalesce(max(ClassID), 0) from PartClass where lower(Name) = ' + SqlQ(LowerCase(Cls)));
      if Cid = 0 then
        raise EPartsError.Create(Format(rsIsNotAClassOf, [Cls]));
    end
    else if Part <> 0 then
      Cid := QueryInt('select ClassID from Part where PartID = ' + IntToStr(Part));
    Pid := QueryInt('select coalesce(max(ProductID), 0) from Product where lower(Manufacturer) = ' + SqlQ(LowerCase(Man)) + ' and lower(MPN) = ' + SqlQ(LowerCase(Mpn)));
    if Pid = 0 then
    begin
      if Cid = 0 then
        raise EPartsError.Create(Format(rsTheProductIsNewSo, [Man, Mpn]));
      if Stat = '' then
        Stat := 'active';
      Pid := AddProduct(Cid, Man, Mpn, Ser, Desc, Stat);
      Remember(Pid);
      Inc(Result.ProductsAdded);
    end
    else
    begin
      if (Ser <> '') or (Cls <> '') or (Stat <> '') or (Desc <> '') then
      begin
        Rs := ProductRows;
        PRow := Default(TProductRow);
        for n := 0 to High(Rs) do
          if Rs[n].ID = Pid then
            PRow := Rs[n];
        if Ser = '' then
          Ser := PRow.Series;
        if Desc = '' then
          Desc := PRow.Description;
        if Stat = '' then
          Stat := PRow.Status;
        if Cid = 0 then
          Cid := PRow.ClassID;
        if (Ser <> PRow.Series) or (Desc <> PRow.Description) or (Stat <> PRow.Status) or (Cid <> PRow.ClassID) then
        begin
          UpdateProduct(Pid, Cid, PRow.Manufacturer, PRow.MPN, Ser, Desc, Stat);
          if not SeenBefore(Pid) then
            Inc(Result.ProductsUpdated);
        end;
      end;
      Remember(Pid);
    end;
    VMin := Num(Cell(R, 12), 'minimum', HasMin);
    VTyp := Num(Cell(R, 13), 'typical', HasTyp);
    VMax := Num(Cell(R, 14), 'maximum', HasMax);
    if Qty <> '' then
    begin
      RatId := QueryInt('select coalesce(max(RatingID), 0) from Rating where ProductID = ' + IntToStr(Pid) + ' and AppliesTo is ' + ProductAppliesSql(App) + ' and Quantity = ' +
        SqlQ(Qty) + ' and coalesce(Condition, '''') = ' + SqlQ(Cond));
      if RatId = 0 then
      begin
        AddProductRating(Pid, App, Qty, Un, Cond, HasMin, HasTyp, HasMax, VMin, VTyp, VMax);
        Inc(Result.RatingsAdded);
      end
      else
      begin
        UpdateProductRating(RatId, App, Qty, Un, Cond, HasMin, HasTyp, HasMax, VMin, VTyp, VMax);
        Inc(Result.RatingsUpdated);
      end;
    end
    else if HasMin or HasTyp or HasMax or (Cond <> '') or (App <> '') or (Un <> '') then
      raise EPartsError.Create(rsARatingNeedsAQuantity);
    if Part <> 0 then
    begin
      Want := 0;
      if Yes(Pref) then
        Want := 1;
      State := SuggestionState(Part, Pid);
      if (State <> Want) and (not ((State = 1) and (Pref = ''))) then
      begin
        SetSuggestion(Part, Pid, Want);
        Inc(Result.Suggestions);
      end;
    end;
  end;
begin
  Result := Default(TProductImportResult);
  SetLength(Seen, 0);
  LineNo := 1;
  if FDb = nil then
    raise EPartsError.Create(rsNoPartsLibraryIsOpen);
  Rows := ParseCsvText(Text);
  if Length(Rows) = 0 then
    raise EPartsError.Create(rsTheFileHasNoLines);
  for k := 0 to High(Col) do
    Col[k] := -1;
  for j := 0 to High(Rows[0]) do
  begin
    H := LowerCase(Trim(Rows[0][j]));
    k := -1;
    for i := 0 to High(Known) do
      if Known[i] = H then
        k := i;
    if k < 0 then
      raise EPartsError.Create(Format(rsLineIsNotAColumn, [Trim(Rows[0][j])]));
    if Col[k] >= 0 then
      raise EPartsError.Create(Format(rsLineTheColumnIsThere, [Trim(Rows[0][j])]));
    Col[k] := j;
  end;
  if (Col[0] < 0) or (Col[1] < 0) then
    raise EPartsError.Create(rsLineTheColumnsManufacturerAnd);
  RequireEdit;
  BackupBeforeBulk;
  Inc(FBatch);
  BeginUndo;
  FNextUndoName := rsUndoImportProducts;
  Exec('BEGIN');
  try
    for i := 1 to High(Rows) do
    begin
      LineNo := i + 1;
      OneLine(Rows[i]);
    end;
    Touch;
    Exec('COMMIT');
    EndUndo(True);
  except
    on E: Exception do
    begin
      sqlite3_exec(FDb, 'ROLLBACK', nil, nil, nil);
      EndUndo(False);
      Dec(FBatch);
      LoadAll;
      raise EPartsError.Create(Format(rsLine, [LineNo, E.Message]));
    end;
  end;
  Dec(FBatch);
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.MergeFrom  (function)
  Parameters:
    const AFile: String - the other parts file (read only, never changed)
    Apply: Boolean - True keeps the merge; False does it and rolls it back (a preview)
  Returns:
    TMergeResult - counts of what was (or would be) added and the list of conflicts
  Notes:
    B13. The other file is attached as "mg". Classes and kinds are matched by name, parts and products by UID. A part or product that is in both files is the same when its Revision and
    Modified stamp are equal; otherwise it is a conflict and this file's version stays. New parts and products are copied with their children by adding a fixed number to the row
    numbers of the other file (so no mapping tables are needed); the ones that cannot be taken over (name taken, class or fields that differ, units that differ) are listed instead.
    Afterwards the file must be no less consistent than before (foreign keys, inheritance rules), else everything is undone.
  =========================================================================== }
function TPartsLibrary.MergeFrom(const AFile: String; Apply: Boolean): TMergeResult;
var
  R: TMergeResult;
  OffP, OffPr, OffO, OffS, OffU, OffM: Int64;
  BadBefore, FkBefore, TermBefore: Int64;
  Attached, InTx: Boolean;
  OtherVersion: Integer;
  Msg: String;
  QRows: TStringRows;
  qi: Integer;

  procedure AddConflict(const AArea, AItem, AReason: String);
  var
    N: Integer;
  begin
    N := Length(R.Conflicts);
    SetLength(R.Conflicts, N + 1);
    R.Conflicts[N].Area := AArea;
    R.Conflicts[N].Item := AItem;
    R.Conflicts[N].Reason := AReason;
  end;

  { ~ is a quote; @PR @P @O @S @U @M are the numbers added to the row numbers of the other file }
  function Fix(const SQL: String): String;
  begin
    Result := StringReplace(SQL, '~', '''', [rfReplaceAll]);
    Result := StringReplace(Result, '@PR', IntToStr(OffPr), [rfReplaceAll]);
    Result := StringReplace(Result, '@P', IntToStr(OffP), [rfReplaceAll]);
    Result := StringReplace(Result, '@O', IntToStr(OffO), [rfReplaceAll]);
    Result := StringReplace(Result, '@S', IntToStr(OffS), [rfReplaceAll]);
    Result := StringReplace(Result, '@U', IntToStr(OffU), [rfReplaceAll]);
    Result := StringReplace(Result, '@M', IntToStr(OffM), [rfReplaceAll]);
  end;

  procedure X(const SQL: String);
  begin
    Exec(Fix(SQL));
  end;

  function Q(const SQL: String): TStringRows;
  begin
    Result := QueryRows(Fix(SQL));
  end;

  function Changes: Integer;
  begin
    Result := QueryInt('select changes()');
  end;

  function Quoted(const S: String): String;
  begin
    Result := StringReplace(S, '''', '''''', [rfReplaceAll]);
  end;

  { classes (T = PartClass) and kinds (ObjectKind): matched by name; new ones are added parent first; the fields this file lacks are added; same-named fields of another type are conflicts }
  procedure MergeTree(const T, Id, FT, AreaName, Map: String; var Added: Integer);
  var
    Rows: TStringRows;
    i, Round, N: Integer;
  begin
    Rows := Q('SELECT o.Name, 1 FROM mg.' + T + ' o JOIN ' + T + ' m ON m.Name = o.Name WHERE coalesce((SELECT p.Name FROM mg.' + T + ' p WHERE p.' + Id + ' = o.ParentID), ~~) <> ' +
      'coalesce((SELECT p.Name FROM ' + T + ' p WHERE p.' + Id + ' = m.ParentID), ~~) OR o.Abstract <> m.Abstract');
    for i := 0 to High(Rows) do
    begin
      AddConflict(AreaName, Rows[i][0], rsMergeClassDiffers);
      if T = 'PartClass' then
        X('INSERT OR IGNORE INTO mg_badclass VALUES (~' + Quoted(Rows[i][0]) + '~)');
    end;
    X('INSERT INTO ' + Map + ' SELECT Name FROM mg.' + T + ' WHERE Name NOT IN (SELECT Name FROM ' + T + ')');
    for Round := 1 to 200 do
    begin
      X('INSERT INTO ' + T + '(ParentID, Name, Abstract, Description) SELECT (SELECT m.' + Id + ' FROM ' + T + ' m WHERE m.Name = (SELECT p.Name FROM mg.' + T + ' p WHERE p.' + Id +
        ' = o.ParentID)), o.Name, o.Abstract, o.Description FROM mg.' + T + ' o WHERE o.Name NOT IN (SELECT Name FROM ' + T + ') AND (o.ParentID IS NULL OR ' +
        '(SELECT p.Name FROM mg.' + T + ' p WHERE p.' + Id + ' = o.ParentID) IN (SELECT Name FROM ' + T + '))');
      N := Changes;
      Inc(Added, N);
      if N = 0 then
        Break;
    end;
    Rows := Q('SELECT ot.Name || ~.~ || f.Name, 1 FROM mg.' + FT + ' f JOIN mg.' + T + ' ot ON ot.' + Id + ' = f.' + Id + ' JOIN ' + T + ' mt ON mt.Name = ot.Name JOIN ' + FT +
      ' g ON g.' + Id + ' = mt.' + Id + ' AND g.Name = f.Name WHERE g.Type <> f.Type OR coalesce(g.EnumValues, ~~) <> coalesce(f.EnumValues, ~~)');
    for i := 0 to High(Rows) do
      AddConflict(AreaName, Rows[i][0], Format(rsMergeFieldDiffers, [Rows[i][0]]));
    X('INSERT INTO ' + FT + '(' + Id + ', Name, Type, Unit, EnumValues, Required, Description) SELECT (SELECT m.' + Id + ' FROM ' + T + ' m WHERE m.Name = ot.Name), f.Name, f.Type, f.Unit, ' +
      'f.EnumValues, f.Required, f.Description FROM mg.' + FT + ' f JOIN mg.' + T + ' ot ON ot.' + Id + ' = f.' + Id + ' WHERE ot.Name IN (SELECT Name FROM ' + T + ') AND NOT EXISTS ' +
      '(SELECT 1 FROM ' + FT + ' g JOIN ' + T + ' gt ON gt.' + Id + ' = g.' + Id + ' WHERE gt.Name = ot.Name AND g.Name = f.Name)');
    Inc(R.FieldsAdded, Changes);
  end;

  { leaves out the new parts (PartsOrProducts = 'np' / 'nprod') for which Cond holds, naming each as a conflict; Cond may use p (their row), oc (their class) and mc (this file's class of that name) }
  procedure Exclude(const Tbl, Idc, Reason, Cond: String);
  var
    Rows: TStringRows;
    i: Integer;
    NameSql, AreaName, SetTbl: String;
  begin
    if Tbl = 'Part' then
    begin
      NameSql := 'p.Name || ~ (~ || oc.Name || ~)~';
      AreaName := rsIntAreaParts;
      SetTbl := 'mg_np';
    end
    else
    begin
      NameSql := 'p.Manufacturer || ~ ~ || p.MPN';
      AreaName := rsIntAreaProducts;
      SetTbl := 'mg_nprod';
    end;
    Rows := Q('SELECT p.' + Idc + ', ' + NameSql + ' FROM mg.' + Tbl + ' p JOIN mg.PartClass oc ON oc.ClassID = p.ClassID LEFT JOIN PartClass mc ON mc.Name = oc.Name WHERE p.' + Idc +
      ' IN (SELECT Old FROM ' + SetTbl + ') AND (' + Cond + ')');
    for i := 0 to High(Rows) do
    begin
      AddConflict(AreaName, Rows[i][1], Reason);
      X('DELETE FROM ' + SetTbl + ' WHERE Old = ' + Rows[i][0]);
    end;
  end;

  { parts / products in both files: the same when Revision and Modified are equal, else a conflict }
  procedure CompareExisting(const Tbl, Idc, NameSql, AreaName, Reason: String; var Same: Integer);
  var
    Rows: TStringRows;
    i: Integer;
  begin
    Rows := Q('SELECT ' + NameSql + ', coalesce(m.Revision, ~~), coalesce(m.Modified, ~~), coalesce(p.Revision, ~~), coalesce(p.Modified, ~~) FROM mg.' + Tbl + ' p JOIN ' + Tbl + ' m ON m.UID = p.UID');
    for i := 0 to High(Rows) do
      if (Rows[i][1] = Rows[i][3]) and (Rows[i][2] = Rows[i][4]) then
        Inc(Same)
      else
        AddConflict(AreaName, Rows[i][0], Format(Reason, [Rows[i][1], Rows[i][2], Rows[i][3], Rows[i][4]]));
  end;

  function PrMap(const Col: String): String;
  begin
    Result := '(SELECT m.ProductID FROM Product m JOIN mg.Product t ON t.UID = m.UID WHERE t.ProductID = ' + Col + ')';
  end;

begin
  R := Default(TMergeResult);
  SetLength(R.Conflicts, 0);
  Result := R;
  RequireEdit;
  if SameFileName(ExpandFileName(AFile), ExpandFileName(FFileName)) then
    raise EPartsError.Create(rsMergeSameFile);
  if not FileExists(AFile) then
    raise EPartsError.Create(Format(rsTheFileCannotBeRead, [AFile]));
  Attached := False;
  InTx := False;
  try
    try
      Exec('ATTACH DATABASE ' + SqlQ(AFile) + ' AS mg');
      Attached := True;
      if QueryInt('select count(*) from mg.sqlite_master where name = ''FormatInfo''') = 0 then
        raise EPartsError.Create(rsMergeNotParts);
      if QueryText('select Format from mg.FormatInfo') <> 'TyCAD-Parts' then
        raise EPartsError.Create(rsMergeNotParts);
      OtherVersion := QueryInt('select SchemaVersion from mg.FormatInfo');
      if OtherVersion <> FSchemaVersion then
        raise EPartsError.Create(Format(rsMergeOtherVersion, [OtherVersion, FSchemaVersion]));
      if Apply then
        BackupBeforeBulk;
      OffP := QueryInt('select coalesce(max(PartID), 0) from Part');
      OffPr := QueryInt('select coalesce(max(ProductID), 0) from Product');
      OffO := QueryInt('select coalesce(max(ObjectID), 0) from PartObject');
      OffS := QueryInt('select coalesce(max(SymbolID), 0) from Symbol');
      OffU := QueryInt('select coalesce(max(OutlineID), 0) from Outline2D');
      OffM := QueryInt('select coalesce(max(ModelID), 0) from Model3D');
      BadBefore := BadInheritance;
      FkBefore := QueryInt('select count(*) from pragma_foreign_key_check');
      Inc(FBatch);
      BeginUndo;
      FNextUndoName := rsUndoMergeParts;
      Exec('BEGIN');
      InTx := True;
      X('CREATE TEMP TABLE IF NOT EXISTS mg_np(Old INTEGER PRIMARY KEY)');
      X('CREATE TEMP TABLE IF NOT EXISTS mg_nprod(Old INTEGER PRIMARY KEY)');
      X('CREATE TEMP TABLE IF NOT EXISTS mg_field(Old INTEGER PRIMARY KEY, New INTEGER)');
      X('CREATE TEMP TABLE IF NOT EXISTS mg_kfield(Old INTEGER PRIMARY KEY, New INTEGER)');
      X('CREATE TEMP TABLE IF NOT EXISTS mg_badclass(Name TEXT PRIMARY KEY)');
      X('CREATE TEMP TABLE IF NOT EXISTS mg_newclass(Name TEXT PRIMARY KEY)');
      X('CREATE TEMP TABLE IF NOT EXISTS mg_newkind(Name TEXT PRIMARY KEY)');
      X('DELETE FROM mg_np'); X('DELETE FROM mg_nprod'); X('DELETE FROM mg_field'); X('DELETE FROM mg_kfield');
      X('DELETE FROM mg_badclass'); X('DELETE FROM mg_newclass'); X('DELETE FROM mg_newkind');

      { quantities: the ones this file lacks are added; one with another unit or sense is a conflict (this file's stays) }
      QRows := Q('SELECT o.Name, o.Unit || ~/~ || o.Sense || ~ there, ~ || m.Unit || ~/~ || m.Sense || ~ here~ FROM mg.RatingQuantity o JOIN RatingQuantity m ON m.Name = o.Name ' +
        'WHERE o.Unit <> m.Unit OR o.Sense <> m.Sense');
      for qi := 0 to High(QRows) do
        AddConflict(rsIntAreaRatings, QRows[qi][0], Format(rsMergeQuantityDiffers, [QRows[qi][1]]));
      X('INSERT INTO RatingQuantity(Name, Unit, Sense, Description) SELECT Name, Unit, Sense, Description FROM mg.RatingQuantity WHERE Name NOT IN (SELECT Name FROM RatingQuantity)');
      MergeTree('ObjectKind', 'KindID', 'KindFieldDef', rsIntAreaClasses, 'mg_newkind', R.KindsAdded);
      MergeTree('PartClass', 'ClassID', 'FieldDef', rsIntAreaClasses, 'mg_newclass', R.ClassesAdded);
      X('INSERT OR IGNORE INTO ClassAllowsKind(ClassID, KindID, MinCount, MaxCount) SELECT mc.ClassID, mk.KindID, a.MinCount, a.MaxCount FROM mg.ClassAllowsKind a ' +
        'JOIN mg.PartClass oc ON oc.ClassID = a.ClassID JOIN mg.ObjectKind ok ON ok.KindID = a.KindID JOIN PartClass mc ON mc.Name = oc.Name JOIN ObjectKind mk ON mk.Name = ok.Name ' +
        'WHERE oc.Name IN (SELECT Name FROM mg_newclass)');
      X('INSERT INTO mg_field SELECT f.FieldID, g.FieldID FROM mg.FieldDef f JOIN mg.PartClass ot ON ot.ClassID = f.ClassID JOIN PartClass mt ON mt.Name = ot.Name JOIN FieldDef g ' +
        'ON g.ClassID = mt.ClassID AND g.Name = f.Name AND g.Type = f.Type AND coalesce(g.EnumValues, ~~) = coalesce(f.EnumValues, ~~)');
      X('INSERT INTO mg_kfield SELECT f.FieldID, g.FieldID FROM mg.KindFieldDef f JOIN mg.ObjectKind ot ON ot.KindID = f.KindID JOIN ObjectKind mt ON mt.Name = ot.Name JOIN KindFieldDef g ' +
        'ON g.KindID = mt.KindID AND g.Name = f.Name AND g.Type = f.Type AND coalesce(g.EnumValues, ~~) = coalesce(f.EnumValues, ~~)');

      { parts and products in both files }
      CompareExisting('Part', 'PartID', 'p.Name', rsIntAreaParts, rsMergePartDiffers, R.PartsSame);
      CompareExisting('Product', 'ProductID', '(p.Manufacturer || ~ ~ || p.MPN)', rsIntAreaProducts, rsMergePartDiffers, R.ProductsSame);

      { the new ones that can be taken over }
      X('INSERT INTO mg_np SELECT PartID FROM mg.Part WHERE UID NOT IN (SELECT UID FROM Part)');
      X('INSERT INTO mg_nprod SELECT ProductID FROM mg.Product WHERE UID NOT IN (SELECT UID FROM Product)');
      Exclude('Part', 'PartID', rsMergeNoClass, 'mc.ClassID IS NULL');
      Exclude('Part', 'PartID', rsMergeClassBad, 'oc.Name IN (SELECT Name FROM mg_badclass)');
      Exclude('Part', 'PartID', rsMergeClassAbstract, 'mc.Abstract = 1');
      Exclude('Part', 'PartID', rsMergeNameTaken, 'EXISTS (SELECT 1 FROM Part m WHERE m.ClassID = mc.ClassID AND m.Name = p.Name)');
      Exclude('Part', 'PartID', rsMergeValueField, 'EXISTS (SELECT 1 FROM mg.PartValue v WHERE v.PartID = p.PartID AND v.FieldID NOT IN ' +
        '(SELECT f.Old FROM mg_field f JOIN ClassFields cf ON cf.FieldID = f.New WHERE cf.ClassID = mc.ClassID))');
      Exclude('Part', 'PartID', rsMergeChildKind, 'EXISTS (SELECT 1 FROM mg.PartObject o JOIN mg.ObjectKind ok ON ok.KindID = o.KindID WHERE o.PartID = p.PartID AND NOT EXISTS ' +
        '(SELECT 1 FROM ClassKinds ck JOIN ObjectKind mk ON mk.KindID = ck.KindID WHERE ck.ClassID = mc.ClassID AND mk.Name = ok.Name))');
      Exclude('Part', 'PartID', rsMergeChildField, 'EXISTS (SELECT 1 FROM mg.ObjectValue ov JOIN mg.PartObject o ON o.ObjectID = ov.ObjectID JOIN mg.ObjectKind ok ON ok.KindID = o.KindID ' +
        'WHERE o.PartID = p.PartID AND ov.FieldID NOT IN (SELECT kf.Old FROM mg_kfield kf JOIN KindFields x ON x.FieldID = kf.New JOIN ObjectKind mk ON mk.KindID = x.KindID WHERE mk.Name = ok.Name))');
      Exclude('Part', 'PartID', rsMergeRatingUnit, 'EXISTS (SELECT 1 FROM mg.Rating r WHERE r.PartID = p.PartID AND (SELECT q.Unit FROM RatingQuantity q WHERE q.Name = r.Quantity) IS NOT r.Unit)');
      Exclude('Product', 'ProductID', rsMergeNoClass, 'mc.ClassID IS NULL');
      Exclude('Product', 'ProductID', rsMergeClassBad, 'oc.Name IN (SELECT Name FROM mg_badclass)');
      Exclude('Product', 'ProductID', rsMergeClassAbstract, 'mc.Abstract = 1');
      Exclude('Product', 'ProductID', rsMergeProductNameTaken, 'EXISTS (SELECT 1 FROM Product m WHERE m.Manufacturer = p.Manufacturer AND m.MPN = p.MPN)');
      Exclude('Product', 'ProductID', rsMergeRatingUnit, 'EXISTS (SELECT 1 FROM mg.Rating r WHERE r.ProductID = p.ProductID AND (SELECT q.Unit FROM RatingQuantity q WHERE q.Name = r.Quantity) IS NOT r.Unit)');
      R.PartsAdded := QueryInt('select count(*) from mg_np');
      R.ProductsAdded := QueryInt('select count(*) from mg_nprod');

      { parts }
      X('INSERT INTO Part(PartID, UID, ClassID, Name, Description, RefPrefix, Status, BaseDefault, Revision, Modified) SELECT p.PartID + @P, p.UID, mc.ClassID, p.Name, p.Description, ' +
        'p.RefPrefix, p.Status, NULL, p.Revision, p.Modified FROM mg.Part p JOIN mg.PartClass oc ON oc.ClassID = p.ClassID JOIN PartClass mc ON mc.Name = oc.Name WHERE p.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO PartValue(PartID, FieldID, ValueNum, ValueText) SELECT v.PartID + @P, f.New, v.ValueNum, v.ValueText FROM mg.PartValue v JOIN mg_field f ON f.Old = v.FieldID ' +
        'WHERE v.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO PartObject(ObjectID, PartID, ParentObjectID, KindID, Name, Designator, Sort, Description) SELECT o.ObjectID + @O, o.PartID + @P, NULL, mk.KindID, o.Name, o.Designator, ' +
        'o.Sort, o.Description FROM mg.PartObject o JOIN mg.ObjectKind ok ON ok.KindID = o.KindID JOIN ObjectKind mk ON mk.Name = ok.Name WHERE o.PartID IN (SELECT Old FROM mg_np)');
      X('UPDATE PartObject SET ParentObjectID = (SELECT o.ParentObjectID + @O FROM mg.PartObject o WHERE o.ObjectID = PartObject.ObjectID - @O) WHERE PartID IN (SELECT Old + @P FROM mg_np) ' +
        'AND (SELECT o.ParentObjectID FROM mg.PartObject o WHERE o.ObjectID = PartObject.ObjectID - @O) IS NOT NULL');
      X('INSERT INTO ObjectValue(ObjectID, FieldID, ValueNum, ValueText) SELECT ov.ObjectID + @O, kf.New, ov.ValueNum, ov.ValueText FROM mg.ObjectValue ov JOIN mg.PartObject o ON o.ObjectID = ov.ObjectID ' +
        'JOIN mg_kfield kf ON kf.Old = ov.FieldID WHERE o.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO Rating(PartID, ProductID, ObjectID, AppliesTo, Quantity, Min, Typ, Max, Unit, Condition) SELECT r.PartID + @P, NULL, CASE WHEN r.ObjectID IS NULL THEN NULL ELSE r.ObjectID + @O END, ' +
        'NULL, r.Quantity, r.Min, r.Typ, r.Max, r.Unit, r.Condition FROM mg.Rating r WHERE r.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO Link(PartID, FromObject, ToObject, Relation) SELECT l.PartID + @P, l.FromObject + @O, l.ToObject + @O, l.Relation FROM mg.Link l WHERE l.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO Symbol(SymbolID, PartID, Standard, Purpose, PartNo, Name, Drawing, OriginX, OriginY, ShowsObject) SELECT s.SymbolID + @S, s.PartID + @P, s.Standard, s.Purpose, s.PartNo, s.Name, ' +
        's.Drawing, s.OriginX, s.OriginY, CASE WHEN s.ShowsObject IS NULL THEN NULL ELSE s.ShowsObject + @O END FROM mg.Symbol s WHERE s.PartID IN (SELECT Old FROM mg_np)');
      X('UPDATE Part SET BaseDefault = (SELECT p.BaseDefault + @S FROM mg.Part p WHERE p.PartID = Part.PartID - @P) WHERE PartID IN (SELECT Old + @P FROM mg_np) ' +
        'AND (SELECT p.BaseDefault FROM mg.Part p WHERE p.PartID = Part.PartID - @P) IS NOT NULL');
      X('INSERT INTO SymbolPin(SymbolID, ObjectID, X, Y, Direction) SELECT sp.SymbolID + @S, sp.ObjectID + @O, sp.X, sp.Y, sp.Direction FROM mg.SymbolPin sp JOIN mg.Symbol s ON s.SymbolID = sp.SymbolID ' +
        'WHERE s.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO PartGlyph(PartID, Size, Png) SELECT g.PartID + @P, g.Size, g.Png FROM mg.PartGlyph g WHERE g.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO PartTag(PartID, Tag) SELECT t.PartID + @P, t.Tag FROM mg.PartTag t WHERE t.PartID IN (SELECT Old FROM mg_np)');
      X('INSERT INTO PartRule(PartID, Kind, TargetClassID, TargetPartID, Note) SELECT r.PartID + @P, r.Kind, (SELECT mc.ClassID FROM PartClass mc JOIN mg.PartClass oc ON oc.Name = mc.Name WHERE oc.ClassID = r.TargetClassID), ' +
        '(SELECT m.PartID FROM Part m JOIN mg.Part t ON t.UID = m.UID WHERE t.PartID = r.TargetPartID), r.Note FROM mg.PartRule r WHERE r.PartID IN (SELECT Old FROM mg_np)');

      { products }
      X('INSERT INTO Product(ProductID, UID, ClassID, Manufacturer, MPN, Series, Description, Status, ReplacedBy, Revision, Modified) SELECT p.ProductID + @PR, p.UID, mc.ClassID, p.Manufacturer, p.MPN, ' +
        'p.Series, p.Description, p.Status, NULL, p.Revision, p.Modified FROM mg.Product p JOIN mg.PartClass oc ON oc.ClassID = p.ClassID JOIN PartClass mc ON mc.Name = oc.Name ' +
        'WHERE p.ProductID IN (SELECT Old FROM mg_nprod)');
      X('UPDATE Product SET ReplacedBy = ' + PrMap('(SELECT o.ReplacedBy FROM mg.Product o WHERE o.ProductID = Product.ProductID - @PR)') + ' WHERE ProductID IN (SELECT Old + @PR FROM mg_nprod)');
      X('INSERT INTO Rating(PartID, ProductID, ObjectID, AppliesTo, Quantity, Min, Typ, Max, Unit, Condition) SELECT NULL, r.ProductID + @PR, NULL, r.AppliesTo, r.Quantity, r.Min, r.Typ, r.Max, r.Unit, ' +
        'r.Condition FROM mg.Rating r WHERE r.ProductID IN (SELECT Old FROM mg_nprod)');
      X('INSERT INTO Outline2D(OutlineID, ProductID, Name, Drawing, Width, Height, Units, HolesJson, KeepOutJson) SELECT u.OutlineID + @U, u.ProductID + @PR, u.Name, u.Drawing, u.Width, u.Height, u.Units, ' +
        'u.HolesJson, u.KeepOutJson FROM mg.Outline2D u WHERE u.ProductID IN (SELECT Old FROM mg_nprod)');
      TermBefore := QueryInt(Fix('select count(*) from mg.OutlineTerminal t join mg.Outline2D u on u.OutlineID = t.OutlineID where u.ProductID in (select Old from mg_nprod)')) +
        QueryInt(Fix('select count(*) from mg.ModelTerminal t join mg.Model3D d on d.ModelID = t.ModelID where d.ProductID in (select Old from mg_nprod)'));
      X('INSERT INTO OutlineTerminal(OutlineID, ObjectID, X, Y) SELECT t.OutlineID + @U, t.ObjectID + @O, t.X, t.Y FROM mg.OutlineTerminal t JOIN mg.Outline2D u ON u.OutlineID = t.OutlineID ' +
        'JOIN mg.PartObject o ON o.ObjectID = t.ObjectID WHERE u.ProductID IN (SELECT Old FROM mg_nprod) AND o.PartID IN (SELECT Old FROM mg_np)');
      Dec(TermBefore, Changes);
      { (J57: a model linked to another takes a copy of its file: the one it uses may not come along) }
      X('INSERT INTO Model3D(ModelID, ProductID, Format, Units, FileName, Data, Width, Height, Depth, Mounting, OriginNote) SELECT d.ModelID + @M, d.ProductID + @PR, d.Format, d.Units, d.FileName, ' +
        'coalesce(d.Data, (select s.Data from mg.Model3D s where s.ModelID = d.DataOf)), ' +
        'd.Width, d.Height, d.Depth, d.Mounting, d.OriginNote FROM mg.Model3D d WHERE d.ProductID IN (SELECT Old FROM mg_nprod)');
      X('INSERT INTO ModelTerminal(ModelID, ObjectID, X, Y, Z, NormalX, NormalY, NormalZ) SELECT t.ModelID + @M, t.ObjectID + @O, t.X, t.Y, t.Z, t.NormalX, t.NormalY, t.NormalZ FROM mg.ModelTerminal t ' +
        'JOIN mg.Model3D d ON d.ModelID = t.ModelID JOIN mg.PartObject o ON o.ObjectID = t.ObjectID WHERE d.ProductID IN (SELECT Old FROM mg_nprod) AND o.PartID IN (SELECT Old FROM mg_np)');
      Dec(TermBefore, Changes);
      R.TerminalsSkipped := TermBefore;
      X('INSERT INTO Document(ProductID, Kind, Title, Url, FileName, Data, Revision, Sha256) SELECT d.ProductID + @PR, d.Kind, d.Title, d.Url, d.FileName, d.Data, d.Revision, d.Sha256 FROM mg.Document d ' +
        'WHERE d.ProductID IN (SELECT Old FROM mg_nprod)');
      X('INSERT INTO Approval(ProductID, Body, Certificate, Scope, Expires) SELECT a.ProductID + @PR, a.Body, a.Certificate, a.Scope, a.Expires FROM mg.Approval a WHERE a.ProductID IN (SELECT Old FROM mg_nprod)');
      X('INSERT OR IGNORE INTO Supplier(Name) SELECT s.Name FROM mg.Supplier s WHERE s.SupplierID IN (SELECT o.SupplierID FROM mg.Offer o WHERE o.ProductID IN (SELECT Old FROM mg_nprod))');
      X('INSERT INTO Offer(ProductID, SupplierID, SKU, Url, Currency, UnitPrice, MinQty, LeadDays, Checked) SELECT o.ProductID + @PR, (SELECT m.SupplierID FROM Supplier m JOIN mg.Supplier t ON t.Name = m.Name ' +
        'WHERE t.SupplierID = o.SupplierID), o.SKU, o.Url, o.Currency, o.UnitPrice, o.MinQty, o.LeadDays, o.Checked FROM mg.Offer o WHERE o.ProductID IN (SELECT Old FROM mg_nprod)');
      X('INSERT INTO ProductOption(ProductID, Code, Description, ChangesField, Value) SELECT o.ProductID + @PR, o.Code, o.Description, (SELECT f.New FROM mg_field f WHERE f.Old = o.ChangesField), o.Value ' +
        'FROM mg.ProductOption o WHERE o.ProductID IN (SELECT Old FROM mg_nprod)');
      X('INSERT OR IGNORE INTO Substitute(ProductID, SubstituteID, DropIn, Note) SELECT ' + PrMap('s.ProductID') + ', ' + PrMap('s.SubstituteID') + ', s.DropIn, s.Note FROM mg.Substitute s ' +
        'WHERE s.ProductID IN (SELECT Old FROM mg_nprod) AND ' + PrMap('s.ProductID') + ' IS NOT NULL AND ' + PrMap('s.SubstituteID') + ' IS NOT NULL');
      X('INSERT OR IGNORE INTO PartProduct(PartID, ProductID, Preferred, Note) SELECT pp.PartID + @P, ' + PrMap('pp.ProductID') + ', pp.Preferred, pp.Note FROM mg.PartProduct pp ' +
        'WHERE pp.PartID IN (SELECT Old FROM mg_np) AND ' + PrMap('pp.ProductID') + ' IS NOT NULL');

      if BadInheritance > BadBefore then
        raise EPartsError.Create(rsMergeBroke);
      if QueryInt('select count(*) from pragma_foreign_key_check') > FkBefore then
        raise EPartsError.Create(rsMergeBroke);
      if Apply and ((R.PartsAdded + R.ProductsAdded + R.ClassesAdded + R.KindsAdded + R.FieldsAdded) > 0) then
        Touch;
      if Apply then
      begin
        Exec('COMMIT');
        EndUndo(True);
      end
      else
      begin
        sqlite3_exec(FDb, 'ROLLBACK', nil, nil, nil);
        EndUndo(False);
      end;
      InTx := False;
    except
      on E: Exception do
      begin
        Msg := E.Message;
        if InTx then
        begin
          sqlite3_exec(FDb, 'ROLLBACK', nil, nil, nil);
          EndUndo(False);
          InTx := False;
        end;
        R.PartsAdded := 0;
        if FBatch > 0 then
          Dec(FBatch);
        if Attached then
          sqlite3_exec(FDb, 'DETACH DATABASE mg', nil, nil, nil);
        Attached := False;
        LoadAll;
        if E is EPartsError then
          raise EPartsError.Create(Format(rsMergeFailed, [Msg]))
        else
          raise;
      end;
    end;
    if FBatch > 0 then
      Dec(FBatch);
  finally
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_np', nil, nil, nil);
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_nprod', nil, nil, nil);
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_field', nil, nil, nil);
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_kfield', nil, nil, nil);
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_badclass', nil, nil, nil);
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_newclass', nil, nil, nil);
    sqlite3_exec(FDb, 'DROP TABLE IF EXISTS temp.mg_newkind', nil, nil, nil);
    if Attached then
      sqlite3_exec(FDb, 'DETACH DATABASE mg', nil, nil, nil);
  end;
  LoadAll;
  Result := R;
end;

{ ===========================================================================
  TPartsLibrary.ExportProductsCsv  (function)
  Returns:
    String - every product as CSV text in the layout ImportProductsCsv reads: a line per rating (a product without ratings: one line), then a line per suggestion (Part, Preferred)
  Notes:
    Importing the text into a library with the same classes and parts gives the same products, ratings and suggestions.
  =========================================================================== }
function TPartsLibrary.ExportProductsCsv: String;
var
  Pr: TProductRowArray;
  Rt: TPartRatingArray;
  i, j: Integer;
  St: Psqlite3_stmt;
  function Base(const P: TProductRow): String;
  begin
    Result := CsvQuote(P.Manufacturer) + ',' + CsvQuote(P.MPN) + ',' + CsvQuote(P.Series) + ',' + CsvQuote(P.ClassName) + ',' + CsvQuote(P.Status) + ',' + CsvQuote(P.Description);
  end;
  function N(Has: Boolean; X: Double): String;
  begin
    if Has then
      Result := SqlFloat(X)
    else
      Result := '';
  end;
begin
  Result := 'Manufacturer,MPN,Series,Class,Status,Description,Part,Preferred,Quantity,Unit,Condition,AppliesTo,Min,Typ,Max' + LineEnding;
  Pr := ProductRows;
  for i := 0 to High(Pr) do
  begin
    Rt := ProductRatings(Pr[i].ID);
    if Length(Rt) = 0 then
      Result := Result + Base(Pr[i]) + ',,,,,,,,,' + LineEnding;
    for j := 0 to High(Rt) do
      Result := Result + Base(Pr[i]) + ',,,' + CsvQuote(Rt[j].Quantity) + ',' + CsvQuote(Rt[j].Unit_) + ',' + CsvQuote(Rt[j].Condition) + ',' + CsvQuote(Rt[j].ObjectName) + ',' +
        N(Rt[j].HasMin, Rt[j].Min) + ',' + N(Rt[j].HasTyp, Rt[j].Typ) + ',' + N(Rt[j].HasMax, Rt[j].Max) + LineEnding;
    St := Prepare('select p.Name, pp.Preferred from PartProduct pp join Part p using(PartID) where pp.ProductID = ? order by p.PartID');
    try
      sqlite3_bind_int64(St, 1, Pr[i].ID);
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        Result := Result + Base(Pr[i]) + ',' + CsvQuote(ColText(St, 0)) + ',';
        if sqlite3_column_int(St, 1) <> 0 then
          Result := Result + 'yes'
        else
          Result := Result + 'no';
        Result := Result + ',,,,,,,' + LineEnding;
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.SymbolRows  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TSymbolRowArray - the part's symbols (id, standard, purpose, name, size of the drawing in bytes, whether it is the part's default), in the order they were made
  =========================================================================== }
function TPartsLibrary.SymbolRows(PartID: Int64): TSymbolRowArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select s.SymbolID, s.Standard, s.Purpose, coalesce(s.Name, ''''), length(s.Drawing), s.SymbolID = coalesce(p.BaseDefault, 0), coalesce(s.ShowsObject, 0), coalesce((select o.Name from PartObject o where o.ObjectID = s.ShowsObject), '''') from Symbol s join Part p using(PartID) where s.PartID = ? order by s.SymbolID');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ID := sqlite3_column_int64(St, 0);
      Result[N].Standard := ColText(St, 1);
      Result[N].Purpose := ColText(St, 2);
      Result[N].Name := ColText(St, 3);
      Result[N].Bytes := sqlite3_column_int(St, 4);
      Result[N].IsDefault := sqlite3_column_int(St, 5) <> 0;
      Result[N].ShowsID := sqlite3_column_int64(St, 6);
      Result[N].ShowsName := ColText(St, 7);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.UnshownObjects  (function)
  Parameters:
    PartID: Int64 - the part
    ExceptSymbolID: Int64 - a symbol whose own choice stays on offer (0 or -1 for a symbol that is not stored yet)
    const AStandard, APurpose: String - only symbols of this drawing standard and purpose count ('' for any): a coil can have an IEC and an ANSI symbol
  Returns:
    TObjectRefArray - the coils, poles and contacts of the part that no other symbol (of that standard and purpose) shows yet, in the order of FunctionObjects
  =========================================================================== }
function TPartsLibrary.UnshownObjects(PartID, ExceptSymbolID: Int64; const AStandard: String; const APurpose: String): TObjectRefArray;
var
  All: TObjectRefArray;
  Used: array of Int64;
  St: Psqlite3_stmt;
  i, N: Integer;
  Unused: Boolean;
begin
  SetLength(Result, 0);
  SetLength(Used, 0);
  All := PlaceableObjects(PartID);
  St := Prepare('select ShowsObject from Symbol where PartID = ? and SymbolID <> ? and ShowsObject is not null and (? = '''' or upper(Standard) = upper(?)) and (? = '''' or Purpose = ?)');
  try
    sqlite3_bind_int64(St, 1, PartID);
    sqlite3_bind_int64(St, 2, ExceptSymbolID);
    sqlite3_bind_text(St, 3, PChar(AStandard), Length(AStandard), sqlite3_destructor_type(-1));
    sqlite3_bind_text(St, 4, PChar(AStandard), Length(AStandard), sqlite3_destructor_type(-1));
    sqlite3_bind_text(St, 5, PChar(APurpose), Length(APurpose), sqlite3_destructor_type(-1));
    sqlite3_bind_text(St, 6, PChar(APurpose), Length(APurpose), sqlite3_destructor_type(-1));
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      SetLength(Used, Length(Used) + 1);
      Used[High(Used)] := sqlite3_column_int64(St, 0);
    end;
  finally
    sqlite3_finalize(St);
  end;
  for i := 0 to High(All) do
  begin
    Unused := True;
    for N := 0 to High(Used) do
      if Used[N] = All[i].ID then
        Unused := False;
    if Unused then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := All[i];
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.ShowsInUse  (function)
  Parameters:
    PartID, ExceptSymbolID: Int64 - the part, and a symbol left out (the one being edited; 0 for none)
  Returns:
    TShowsUseArray - for each other symbol that shows an object: its standard, purpose and the object
  =========================================================================== }
function TPartsLibrary.ShowsInUse(PartID, ExceptSymbolID: Int64): TShowsUseArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select coalesce(Standard, ''''), coalesce(Purpose, ''''), ShowsObject from Symbol where PartID = ? and SymbolID <> ? and ShowsObject is not null');
  try
    sqlite3_bind_int64(St, 1, PartID);
    sqlite3_bind_int64(St, 2, ExceptSymbolID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].Standard := ColText(St, 0);
      Result[N].Purpose := ColText(St, 1);
      Result[N].ObjectID := sqlite3_column_int64(St, 2);
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.DefaultStandard  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    String - the drawing standard of the part's default symbol, '' when it has none
  =========================================================================== }
function TPartsLibrary.DefaultStandard(PartID: Int64): String;
begin
  Result := QueryText('select coalesce((select s.Standard from Symbol s join Part p on p.BaseDefault = s.SymbolID where p.PartID = ' + IntToStr(PartID) + '), '''')');
end;

{ ===========================================================================
  TPartsLibrary.FunctionObjects  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TObjectRefArray - the Coil, Pole and Contact objects of the part (and objects of a kind below those)
  Notes:
    These are the functions of a device that a symbol can draw: the coil of a relay, one pole of a contactor, one contact of a relay. Terminals and the like are not
    listed; they are drawn as part of the function they belong to.
  =========================================================================== }
function TPartsLibrary.FunctionObjects(PartID: Int64): TObjectRefArray;
var
  All: TObjectRefArray;
  Ok: array of Int64;
  St: Psqlite3_stmt;
  i, N: Integer;
begin
  SetLength(Result, 0);
  SetLength(Ok, 0);
  All := PartObjects(PartID);
  St := Prepare('select o.ObjectID from PartObject o where o.PartID = ? and exists (select 1 from KindAncestors ka join ObjectKind k on k.KindID = ka.AncestorID ' +
    'where ka.KindID = o.KindID and k.Name in (''Coil'', ''Pole'', ''Contact''))');
  try
    sqlite3_bind_int64(St, 1, PartID);
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      SetLength(Ok, Length(Ok) + 1);
      Ok[High(Ok)] := sqlite3_column_int64(St, 0);
    end;
  finally
    sqlite3_finalize(St);
  end;
  for i := 0 to High(All) do
    for N := 0 to High(Ok) do
      if Ok[N] = All[i].ID then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := All[i];
        Break;
      end;
end;

{ ===========================================================================
  TPartsLibrary.ContactForm  (function)
  Parameters:
    ObjectID: Int64 - an object of a part
  Returns:
    String - its Form value (NO, NC, CO ...), '' when it has none
  =========================================================================== }
function TPartsLibrary.ContactForm(ObjectID: Int64): String;
begin
  Result := QueryText('select coalesce(v.ValueText, '''') from ObjectValue v join KindFieldDef f on f.FieldID = v.FieldID where v.ObjectID = ' + IntToStr(ObjectID) +
    ' and f.Name = ''Form''');
end;

{ ===========================================================================
  TPartsLibrary.ContactObjects  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TContactInfoArray - every object of kind Contact with its Form, in the order of PartObjects
  =========================================================================== }
function TPartsLibrary.ContactObjects(PartID: Int64): TContactInfoArray;
var
  F: TObjectRefArray;
  i: Integer;
begin
  SetLength(Result, 0);
  F := FunctionObjects(PartID);
  for i := 0 to High(F) do
    if (F[i].Kind = 'Contact') and not IsVirtualObject(F[i].ID) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Name := F[i].Name;
      Result[High(Result)].Form := ContactForm(F[i].ID);
    end;
end;

{ ===========================================================================
  TPartsLibrary.EnsureDelayFields  (procedure)
  Notes:
    Adds the fields Delay (enum none, on-delay, off-delay) and DelaySecs (real, s) to the Contact kind when it does not have them (a parts file made before the Poles and Contacts page);
    new files have them from the start. Safe to call again; nothing else changes.
  =========================================================================== }
procedure TPartsLibrary.EnsureDelayFields;
begin
  if QueryInt('select count(*) from ObjectKind where Name = ''Contact''') = 0 then
    Exit;
  if QueryInt('select count(*) from KindFieldDef where Name = ''Delay'' and KindID = (select KindID from ObjectKind where Name = ''Contact'')') = 0 then
    Mutate(['INSERT INTO KindFieldDef(KindID, Name, Type, EnumValues, Required, Description) SELECT KindID, ''Delay'', ''enum'', ''none,on-delay,off-delay'', 0, ''timing relay contact: switches after the coil is on or off'' FROM ObjectKind WHERE Name = ''Contact''']);
  if QueryInt('select count(*) from KindFieldDef where Name = ''DelaySecs'' and KindID = (select KindID from ObjectKind where Name = ''Contact'')') = 0 then
    Mutate(['INSERT INTO KindFieldDef(KindID, Name, Type, Unit, Required, Description) SELECT KindID, ''DelaySecs'', ''real'', ''s'', 0, ''the delay time'' FROM ObjectKind WHERE Name = ''Contact''']);
  if (QueryInt('select count(*) from ObjectKind where Name = ''Pole''') > 0) and
     (QueryInt('select count(*) from KindFieldDef where Name = ''Form'' and KindID = (select KindID from ObjectKind where Name = ''Pole'')') = 0) then
    Mutate(['INSERT INTO KindFieldDef(KindID, Name, Type, EnumValues, Required, Description) SELECT KindID, ''Form'', ''enum'', ''standard,virtual'', 0, ''virtual: the pole has no symbol and is not offered to be drawn'' FROM ObjectKind WHERE Name = ''Pole''']);
end;

{ ===========================================================================
  TPartsLibrary.EnsureVirtualForm  (procedure)
  Notes:
    A contact of Form virtual stands for a contact that exists in the device (its number, its place in the pole) but is not drawn on the schematic: it has no symbol and is
    hidden from the lists a symbol is chosen from. Files made before it get the value added to the list of the Form field; nothing else changes. Safe to call again.
  =========================================================================== }
procedure TPartsLibrary.EnsureVirtualForm;
var
  E: String;
begin
  E := QueryText('select coalesce(EnumValues, '''') from KindFieldDef where Name = ''Form'' and KindID = (select KindID from ObjectKind where Name = ''Contact'')');
  if (E = '') or (Pos('virtual', E) > 0) then
    Exit;
  Mutate(['UPDATE KindFieldDef SET EnumValues = EnumValues || '',virtual'' WHERE Name = ''Form'' AND KindID = (SELECT KindID FROM ObjectKind WHERE Name = ''Contact'')']);
end;

{ ===========================================================================
  TPartsLibrary.IsVirtualObject  (function)
  Parameters:
    ObjectID: Int64 - an object of a part
  Returns:
    Boolean - True for a contact or a pole whose Form is virtual
  =========================================================================== }
function TPartsLibrary.IsVirtualObject(ObjectID: Int64): Boolean;
var
  Kind: String;
begin
  Result := False;
  Kind := QueryText('select k.Name from PartObject o join ObjectKind k on k.KindID = o.KindID where o.ObjectID = ' + IntToStr(ObjectID));
  if SameText(Kind, 'Contact') then
    Result := SameText(ContactForm(ObjectID), 'virtual')
  else if SameText(Kind, 'Pole') then
    Result := SameText(ContactForm(ObjectID), 'virtual');
end;

{ ===========================================================================
  TPartsLibrary.PlaceableObjects  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TObjectRefArray - FunctionObjects without the virtual objects
  =========================================================================== }
function TPartsLibrary.PlaceableObjects(PartID: Int64): TObjectRefArray;
var
  All: TObjectRefArray;
  i: Integer;
begin
  SetLength(Result, 0);
  All := FunctionObjects(PartID);
  for i := 0 to High(All) do
    if not IsVirtualObject(All[i].ID) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := All[i];
    end;
end;

{ ===========================================================================
  TPartsLibrary.PoleFormEnum  (function)
  Returns:
    String - the values of the Pole kind's Form field (standard,virtual), '' when the kind has none
  =========================================================================== }
function TPartsLibrary.PoleFormEnum: String;
begin
  EnsureDelayFields;
  Result := QueryText('select coalesce(EnumValues, '''') from KindFieldDef where Name = ''Form'' and KindID = (select KindID from ObjectKind where Name = ''Pole'')');
end;

{ ===========================================================================
  TPartsLibrary.SetPoleForm  (procedure)
  Parameters:
    ObjectID: Int64 - a pole
    const AForm: String - standard or virtual
  Notes:
    Raises EPartsError when the object is not a pole or the value is not one of the field's. The part's revision goes up.
  =========================================================================== }
procedure TPartsLibrary.SetPoleForm(ObjectID: Int64; const AForm: String);
var
  PartID, FForm: Int64;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from PartObject where ObjectID = ' + IntToStr(ObjectID));
  if PartID = 0 then
    raise EPartsError.Create(rsThatObjectIsNotAn);
  EnsureDelayFields;
  FForm := QueryInt('select f.FieldID from KindFieldDef f join PartObject o on o.KindID = f.KindID where f.Name = ''Form'' and o.ObjectID = ' + IntToStr(ObjectID) +
    ' and o.KindID = (select KindID from ObjectKind where Name = ''Pole'')');
  if FForm = 0 then
    raise EPartsError.Create(rsThatObjectIsNotAPole);
  SetFieldValue(PartID, ObjectID, FForm, AForm);
end;

function TPartsLibrary.ContactEnum(const AField: String): String;
begin
  EnsureDelayFields;
  EnsureVirtualForm;
  Result := QueryText('select coalesce(EnumValues, '''') from KindFieldDef where Name = ' + SqlQ(AField) + ' and KindID = (select KindID from ObjectKind where Name = ''Contact'')');
end;

{ ===========================================================================
  TPartsLibrary.SwitchRows  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    TSwitchRowArray - every Coil, Pole and Contact (or kind below one) in the order of PartObjects
  Notes:
    A contact's Delay reads 'none' when it has no value. Delay time is the DelaySecs value.
  =========================================================================== }
function TPartsLibrary.SwitchRows(PartID: Int64): TSwitchRowArray;
var
  F: TObjectRefArray;
  i: Integer;
  FS: TFormatSettings;
  T: String;
begin
  SetLength(Result, 0);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  F := FunctionObjects(PartID);
  SetLength(Result, Length(F));
  for i := 0 to High(F) do
  begin
    Result[i].ID := F[i].ID;
    Result[i].ParentID := F[i].ParentID;
    Result[i].Kind := F[i].Kind;
    Result[i].Name := F[i].Name;
    Result[i].Designator := F[i].Designator;
    Result[i].Form := '';
    Result[i].Delay := '';
    Result[i].DelaySecs := 0;
    if F[i].Kind = 'Pole' then
      Result[i].Form := ContactForm(F[i].ID);      // (the Form field of the Pole kind: standard / virtual; '' for a file made before it)
    if F[i].Kind = 'Contact' then
    begin
      Result[i].Form := ContactForm(F[i].ID);
      T := QueryText('select coalesce(v.ValueText, '''') from ObjectValue v join KindFieldDef f on f.FieldID = v.FieldID where v.ObjectID = ' + IntToStr(F[i].ID) + ' and f.Name = ''Delay''');
      if T = '' then
        T := 'none';
      Result[i].Delay := T;
      T := QueryText('select coalesce(cast(v.ValueNum as text), '''') from ObjectValue v join KindFieldDef f on f.FieldID = v.FieldID where v.ObjectID = ' + IntToStr(F[i].ID) + ' and f.Name = ''DelaySecs''');
      Result[i].DelaySecs := StrToFloatDef(T, 0, FS);
    end;
  end;
end;

{ ===========================================================================
  TPartsLibrary.AddSwitchContact  (function)
  Parameters:
    PartID, PoleID: Int64 - the part and the pole the contact goes in (0 = directly in the part)
    const AForm, ADelay: String - Form (NO, NC ...) and Delay (none, on-delay, off-delay); ADelaySecs the time in seconds
  Returns:
    Int64 - the new contact's ObjectID
  Notes:
    Named "Contact n" with n one past the highest number the part's contacts have, placed after the others in the pole. Rules of AddObject and SetFieldValue apply (the class must allow
    contacts, the form must be one of the field's values); when a value is refused the contact is not left behind.
  =========================================================================== }
function TPartsLibrary.AddSwitchContact(PartID, PoleID: Int64; const AForm, ADelay: String; ADelaySecs: Double): Int64;
var
  KindID, N, Sort: Int64;
  Nm: String;
begin
  EnsureDelayFields;
  KindID := QueryInt('select KindID from ObjectKind where Name = ''Contact''');
  N := QueryInt('select count(*) from PartObject where PartID = ' + IntToStr(PartID) + ' and KindID = ' + IntToStr(KindID)) + 1;
  Nm := 'Contact ' + IntToStr(N);
  while QueryInt('select count(*) from PartObject where PartID = ' + IntToStr(PartID) + ' and lower(Name) = ' + SqlQ(LowerCase(Nm))) > 0 do
  begin
    Inc(N);
    Nm := 'Contact ' + IntToStr(N);
  end;
  Sort := QueryInt('select coalesce(max(Sort), 0) from PartObject where PartID = ' + IntToStr(PartID)) + 10;
  Result := AddObject(PartID, PoleID, KindID, Nm, '', '', Sort);
  try
    SetSwitchContact(Result, '', AForm, ADelay, ADelaySecs);
  except
    DeleteObject(Result);
    raise;
  end;
end;

{ ===========================================================================
  TPartsLibrary.AddSwitchPole  (function)
  Parameters:
    PartID: Int64 - the part
    const AForm, ADelay: String; ADelaySecs: Double - as AddSwitchContact, for the contact the pole starts with
  Returns:
    Int64 - the new pole's ObjectID
  Notes:
    Named "Pole n" with PoleNo n (one past the highest number the part has), after the other objects; its Form is virtual. Raises EPartsError when the class does not allow poles; a refused contact removes the pole again.
  =========================================================================== }
function TPartsLibrary.AddSwitchPole(PartID: Int64; const AForm, ADelay: String; ADelaySecs: Double): Int64;
var
  KindID, N, Sort, FieldID: Int64;
  Nm: String;
begin
  EnsureDelayFields;
  KindID := QueryInt('select KindID from ObjectKind where Name = ''Pole''');
  N := QueryInt('select count(*) from PartObject where PartID = ' + IntToStr(PartID) + ' and KindID = ' + IntToStr(KindID)) + 1;
  Nm := 'Pole ' + IntToStr(N);
  while QueryInt('select count(*) from PartObject where PartID = ' + IntToStr(PartID) + ' and lower(Name) = ' + SqlQ(LowerCase(Nm))) > 0 do
  begin
    Inc(N);
    Nm := 'Pole ' + IntToStr(N);
  end;
  Sort := QueryInt('select coalesce(max(Sort), 0) from PartObject where PartID = ' + IntToStr(PartID)) + 10;
  Result := AddObject(PartID, 0, KindID, Nm, '', '', Sort);
  try
    FieldID := QueryInt('select FieldID from KindFieldDef where Name = ''PoleNo'' and KindID = ' + IntToStr(KindID));
    if FieldID <> 0 then
      SetFieldValue(PartID, Result, FieldID, IntToStr(N));
    SetPoleForm(Result, 'virtual');      // a new pole is virtual until it is given a symbol of its own
    AddSwitchContact(PartID, Result, AForm, ADelay, ADelaySecs);
  except
    DeleteObject(Result);
    raise;
  end;
end;

{ ===========================================================================
  TPartsLibrary.MoveSwitchObject  (procedure)
  Parameters:
    ObjectID: Int64 - the object to move (a contact or a pole of the Poles and Contacts dialog; any object works)
    NewParentID: Int64 - the object it goes in, 0 = directly in the part
    BeforeID: Int64 - the object it is put in front of (an object of NewParentID), 0 = after the last object below NewParentID
  Notes:
    The objects below ObjectID go along. The part's objects are numbered again in their new order (Sort 10, 20 ...). The rules of AddObject apply to the new parent (the
    class must allow the kind, an object cannot go inside itself); BeforeID must not be the object or one below it. One undo step, one revision of the part.
  =========================================================================== }
procedure TPartsLibrary.MoveSwitchObject(ObjectID, NewParentID, BeforeID: Int64);
var
  PartID: Int64;
  Idx, i, j, Pos_, N: Integer;
  All, Rest, Block, Order: TObjectRefArray;
  Moved: array of Boolean;
  Changed: Boolean;
  Steps: array of String;
  Me: TObjectRef;

  { True when the object at index k of All is ObjectID or lies below it }
  function Below(k: Integer; Top: Int64): Boolean;
  var
    Cur: Int64;
    Guard, m: Integer;
  begin
    Result := False;
    Cur := All[k].ID;
    Guard := 0;
    while (Cur <> 0) and (Guard <= Length(All)) do
    begin
      if Cur = Top then
      begin
        Result := True;
        Break;
      end;
      m := 0;
      while (m <= High(All)) and (All[m].ID <> Cur) do
        Inc(m);
      if m > High(All) then
        Cur := 0
      else
        Cur := All[m].ParentID;
      Inc(Guard);
    end;
  end;

begin
  PartID := QueryInt('select coalesce(PartID, 0) from PartObject where ObjectID = ' + IntToStr(ObjectID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatObjectIsNotIn);
  All := PartObjects(PartID);
  SetLength(Moved, Length(All));
  Me.ID := 0;
  for i := 0 to High(All) do
  begin
    Moved[i] := Below(i, ObjectID);
    if All[i].ID = ObjectID then
      Me := All[i];
  end;
  CheckObject(PartID, ObjectID, NewParentID, Me.KindID, Me.Name);
  SetLength(Rest, 0);
  SetLength(Block, 0);
  for i := 0 to High(All) do
    if Moved[i] then
    begin
      SetLength(Block, Length(Block) + 1);
      Block[High(Block)] := All[i];
    end
    else
    begin
      SetLength(Rest, Length(Rest) + 1);
      Rest[High(Rest)] := All[i];
    end;
  { where the block goes in the objects that stay }
  Pos_ := -1;
  if BeforeID <> 0 then
  begin
    for i := 0 to High(Rest) do
      if Rest[i].ID = BeforeID then
        Pos_ := i;
    if Pos_ < 0 then
      raise EPartsError.Create(rsAnObjectCannotBePlaced);
  end
  else if NewParentID <> 0 then
  begin
    for i := 0 to High(Rest) do
      for j := 0 to High(All) do
        if (All[j].ID = Rest[i].ID) and Below(j, NewParentID) then
          Pos_ := i + 1;
    if Pos_ < 0 then
      raise EPartsError.Create(rsTheParentIsNotAn);
  end
  else
    Pos_ := Length(Rest);
  SetLength(Order, 0);
  for i := 0 to Pos_ - 1 do
  begin
    SetLength(Order, Length(Order) + 1);
    Order[High(Order)] := Rest[i];
  end;
  for i := 0 to High(Block) do
  begin
    SetLength(Order, Length(Order) + 1);
    Order[High(Order)] := Block[i];
  end;
  for i := Pos_ to High(Rest) do
  begin
    SetLength(Order, Length(Order) + 1);
    Order[High(Order)] := Rest[i];
  end;
  Changed := Me.ParentID <> NewParentID;
  SetLength(Steps, 0);
  for i := 0 to High(Order) do
  begin
    N := (i + 1) * 10;
    if Order[i].Sort <> N then
    begin
      SetLength(Steps, Length(Steps) + 1);
      Steps[High(Steps)] := 'UPDATE PartObject SET Sort = ' + IntToStr(N) + ' WHERE ObjectID = ' + IntToStr(Order[i].ID);
    end;
    if Order[i].ID <> All[i].ID then
      Changed := True;
  end;
  if not Changed then
    Exit;      { (dropped where it already is: nothing to store, no revision) }
  SetLength(Steps, Length(Steps) + 2);
  Steps[High(Steps) - 1] := 'UPDATE PartObject SET ParentObjectID = ' + ObjectParentSql(NewParentID) + ' WHERE ObjectID = ' + IntToStr(ObjectID);
  Steps[High(Steps)] := 'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID);
  Mutate(Steps);
end;

{ ===========================================================================
  TPartsLibrary.SetSwitchContact  (procedure)
  Parameters:
    ObjectID: Int64 - a contact
    const ADesignator, AForm, ADelay: String; ADelaySecs: Double - the new values
  Notes:
    Sets the designator (terminal numbers printed on it), the Form (one of the field's values), the Delay and its time. none (or empty) removes the Delay and the time; a time of
    0 or less with on-delay / off-delay is refused. Raises EPartsError and changes nothing when a value is not accepted. Each stored value is a revision step of the part.
  =========================================================================== }
procedure TPartsLibrary.SetSwitchContact(ObjectID: Int64; const ADesignator, AForm, ADelay: String; ADelaySecs: Double);
var
  PartID, FForm, FDelay, FSecs, KindID: Int64;
  Dl: String;
  i: Integer;
  Rows: TObjectRefArray;
  FS: TFormatSettings;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from PartObject where ObjectID = ' + IntToStr(ObjectID));
  if PartID = 0 then
    raise EPartsError.Create(rsThatObjectIsNotAn);
  EnsureDelayFields;
  KindID := QueryInt('select KindID from PartObject where ObjectID = ' + IntToStr(ObjectID));
  FForm := QueryInt('select f.FieldID from KindFieldDef f where f.Name = ''Form'' and f.KindID = ' + IntToStr(KindID));
  FDelay := QueryInt('select f.FieldID from KindFieldDef f where f.Name = ''Delay'' and f.KindID = ' + IntToStr(KindID));
  FSecs := QueryInt('select f.FieldID from KindFieldDef f where f.Name = ''DelaySecs'' and f.KindID = ' + IntToStr(KindID));
  if (FForm = 0) or (FDelay = 0) or (FSecs = 0) then
    raise EPartsError.Create(rsThatObjectIsNotAContact);
  Dl := Trim(ADelay);
  if SameText(Dl, 'none') then
    Dl := '';
  if (Dl <> '') and (ADelaySecs <= 0) then
    raise EPartsError.Create(rsADelayedContactNeedsA);
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  Rows := PartObjects(PartID);
  for i := 0 to High(Rows) do
    if Rows[i].ID = ObjectID then
      UpdateObject(ObjectID, Rows[i].ParentID, Rows[i].KindID, Rows[i].Name, ADesignator, Rows[i].Description, Rows[i].Sort);
  SetFieldValue(PartID, ObjectID, FForm, AForm);
  SetFieldValue(PartID, ObjectID, FDelay, Dl);
  if Dl = '' then
    SetFieldValue(PartID, ObjectID, FSecs, '')
  else
    SetFieldValue(PartID, ObjectID, FSecs, FloatToStr(ADelaySecs, FS));
end;

{ ===========================================================================
  TPartsLibrary.ContactSymbolXml  (function)
  Parameters:
    PartID: Int64 - the part
    const Form: String - the Form wanted (NO, NC ...), '' = any
  Returns:
    String - the drawing (TinyCAD symbol XML) of a schematic symbol that shows a contact, '' when there is none
  Notes:
    The symbol of a contact is a template: it is placed for whichever contact of the part is next free, so a symbol whose own contact has the Form wanted is preferred,
    else the first contact symbol (the placed symbol then says which contact it is, in its part data).
  =========================================================================== }
function TPartsLibrary.ContactSymbolXml(PartID: Int64; const Form: String): String;
var
  Std: String;
begin
  { the contact symbols of the default's drawing standard first (IEC and ANSI contact symbols can both be stored), else those of any standard }
  Std := DefaultStandard(PartID);
  Result := '';
  if Std <> '' then
    Result := ContactSymbolXmlOf(PartID, Form, Std);
  if Result = '' then
    Result := ContactSymbolXmlOf(PartID, Form, '');
end;

function TPartsLibrary.ContactSymbolXmlOf(PartID: Int64; const Form, AStandard: String): String;
var
  St: Psqlite3_stmt;
  P: Pointer;
  Forms: TContactInfoArray;
  Match: Boolean;
  i: Integer;
begin
  Result := '';
  Forms := ContactObjects(PartID);
  St := Prepare('select s.Drawing, o.Name from Symbol s join PartObject o on o.ObjectID = s.ShowsObject join ObjectKind k on k.KindID = o.KindID ' +
    'where s.PartID = ? and s.Purpose = ''schematic'' and k.Name = ''Contact'' and (? = '''' or upper(s.Standard) = upper(?)) order by s.SymbolID');
  try
    sqlite3_bind_int64(St, 1, PartID);
    sqlite3_bind_text(St, 2, PChar(AStandard), Length(AStandard), sqlite3_destructor_type(-1));
    sqlite3_bind_text(St, 3, PChar(AStandard), Length(AStandard), sqlite3_destructor_type(-1));
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      Match := Form = '';
      for i := 0 to High(Forms) do
        if SameText(Forms[i].Name, ColText(St, 1)) and SameText(Forms[i].Form, Form) then
          Match := True;
      if (Result = '') or Match then
      begin
        P := sqlite3_column_blob(St, 0);
        SetLength(Result, sqlite3_column_bytes(St, 0));
        if Length(Result) > 0 then
          Move(P^, Result[1], Length(Result));
      end;
      if Match then
        Break;
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.SetSymbolShows  (procedure)
  Parameters:
    SymbolID, ObjectID: Int64 - the symbol and the object of its part it draws (0 = the whole device)
  Notes:
    A relay is drawn as a coil symbol on one sheet and contact symbols on others; this says which one a symbol is, so a placed symbol knows it. The object must be one of
    FunctionObjects of the symbol's part. The part's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.SetSymbolShows(SymbolID, ObjectID: Int64);
var
  PartID: Int64;
  Idx, i: Integer;
  F: TObjectRefArray;
  Found: Boolean;
  V: String;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from Symbol where SymbolID = ' + IntToStr(SymbolID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatSymbolIsNotIn);
  if ObjectID = 0 then
    V := 'NULL'
  else
  begin
    Found := False;
    F := FunctionObjects(PartID);
    for i := 0 to High(F) do
      if F[i].ID = ObjectID then
        Found := True;
    if not Found then
      raise EPartsError.Create(rsASymbolCanOnlyShow);
    V := IntToStr(ObjectID);
  end;
  Mutate(['UPDATE Symbol SET ShowsObject = ' + V + ' WHERE SymbolID = ' + IntToStr(SymbolID),
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.SymbolDrawing  (function)
  Parameters:
    SymbolID: Int64 - a symbol of the library
  Returns:
    String - its drawing (TinyCAD symbol XML), '' when there is no such symbol
  =========================================================================== }
function TPartsLibrary.SymbolDrawing(SymbolID: Int64): String;
var
  St: Psqlite3_stmt;
  P: Pointer;
begin
  Result := '';
  St := Prepare('select Drawing from Symbol where SymbolID = ?');
  try
    sqlite3_bind_int64(St, 1, SymbolID);
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      P := sqlite3_column_blob(St, 0);
      SetLength(Result, sqlite3_column_bytes(St, 0));
      if Length(Result) > 0 then
        Move(P^, Result[1], Length(Result));
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.SymbolPartID  (function)
  Parameters:
    SymbolID: Int64 - a symbol
  Returns:
    Int64 - the part it belongs to, 0 when there is no such symbol
  =========================================================================== }
function TPartsLibrary.SymbolPartID(SymbolID: Int64): Int64;
begin
  Result := QueryInt('select coalesce(PartID, 0) from Symbol where SymbolID = ' + IntToStr(SymbolID));
end;

{ ===========================================================================
  TPartsLibrary.CheckSymbolInfo  (procedure)
  Parameters:
    const AStandard, APurpose: String - drawing standard (IEC, ANSI ...) and purpose
  Notes:
    Raises EPartsError when the standard is empty or the purpose is not one the part may have (SymbolPurposes: schematic, oneline, panel or block; an
    enclosure's cabinet or subpanel).
  =========================================================================== }
procedure TPartsLibrary.CheckSymbolInfo(PartID: Int64; const AStandard, APurpose: String);
var
  P: TStringDynArray;
  i: Integer;
  Ok: Boolean;
  Txt: String;
begin
  if Trim(AStandard) = '' then
    raise EPartsError.Create(rsTheSymbolNeedsADrawing);
  P := SymbolPurposes(PartID);
  Ok := False;
  for i := 0 to High(P) do
    if APurpose = P[i] then
      Ok := True;
  if not Ok then
  begin
    Txt := '';
    for i := 0 to High(P) do
    begin
      if Txt <> '' then
        Txt := Txt + ', ';
      Txt := Txt + P[i];
    end;
    raise EPartsError.CreateFmt(rsThePurposeMustBeOneOf, [Txt]);
  end;
end;

{ ===========================================================================
  TPartsLibrary.IsEnclosurePartID / SymbolPurposes  (functions)
  Parameters:
    PartID: Int64 - a part
  Returns:
    Boolean - its class is Enclosure or a class below it; TStringDynArray - the purposes its symbols may have: cabinet and subpanel for an enclosure (the
    door and the plate inside), schematic, oneline, panel and block for any other part
  =========================================================================== }
function TPartsLibrary.IsEnclosurePartID(PartID: Int64): Boolean;
var
  Idx, Ci, G: Integer;
  Cls: Int64;
begin
  Result := False;
  Idx := PartIndexOfID(PartID);
  if Idx >= 0 then
  begin
    Cls := FParts[Idx].ClassID;
    G := 0;
    while (Cls <> 0) and (G < 100) and not Result do
    begin
      Ci := ClassIndexOfID(Cls);
      if Ci < 0 then
        Cls := 0
      else
      begin
        Result := SameText(Classes[Ci].Name, 'Enclosure');
        Cls := Classes[Ci].ParentID;
      end;
      Inc(G);
    end;
  end;
end;

function TPartsLibrary.SymbolPurposes(PartID: Int64): TStringDynArray;
var
  i: Integer;
begin
  if IsEnclosurePartID(PartID) then
  begin
    SetLength(Result, Length(ENCLOSURE_PURPOSES));
    for i := 0 to High(ENCLOSURE_PURPOSES) do
      Result[i] := ENCLOSURE_PURPOSES[i];
  end
  else
  begin
    SetLength(Result, Length(PART_PURPOSES));
    for i := 0 to High(PART_PURPOSES) do
      Result[i] := PART_PURPOSES[i];
  end;
end;

{ ===========================================================================
  TPartsLibrary.BindDrawingSql  (function)
  Parameters:
    const Sql: String - a statement with one ? for the drawing
    const Blob: String - the drawing
  Notes:
    Runs the statement with the drawing bound as a blob, inside the transaction the caller has open (see AddSymbol).
  =========================================================================== }
procedure TPartsLibrary.RunWithBlob(const Sql, Blob: String);
var
  St: Psqlite3_stmt;
begin
  St := Prepare(Sql);
  try
    if Length(Blob) > 0 then
      sqlite3_bind_blob(St, 1, @Blob[1], Length(Blob), sqlite3_destructor_type(-1))
    else
      sqlite3_bind_zeroblob(St, 1, 0);
    if sqlite3_step(St) <> SQLITE_DONE then
      raise EPartsError.Create(rsTheSymbolCouldNotBe);
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.AddSymbolPin  (procedure)
  Parameters:
    SymbolID, ObjectID: Int64 - the symbol and the child object (of the same part) its pin is
    X, Y: Double - where the pin is on the symbol
    ADirection: Integer - the pin's direction as the symbol keeps it
  Notes:
    One SymbolPin row; the object may have one pin on a symbol (a second one replaces the first).
  =========================================================================== }
procedure TPartsLibrary.AddSymbolPin(SymbolID, ObjectID: Int64; X, Y: Double; ADirection: Integer);
begin
  if QueryInt('select count(*) from Symbol s join PartObject o on o.PartID = s.PartID where s.SymbolID = ' + IntToStr(SymbolID) + ' and o.ObjectID = ' + IntToStr(ObjectID)) = 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  Mutate(['INSERT OR REPLACE INTO SymbolPin(SymbolID, ObjectID, X, Y, Direction) VALUES (' + IntToStr(SymbolID) + ', ' + IntToStr(ObjectID) + ', ' +
    StringReplace(FloatToStr(X), ',', '.', []) + ', ' + StringReplace(FloatToStr(Y), ',', '.', []) + ', ' + IntToStr(ADirection) + ')']);
end;

{ ===========================================================================
  TPartsLibrary.AddSymbol  (function)
  Parameters:
    PartID: Int64 - the part
    const AStandard, APurpose, AName: String - drawing standard, purpose (schematic, oneline, panel, block), name (empty takes the part's)
    const ABlob: String - the drawing: TinyCAD symbol XML, as a .TCLib keeps it
  Returns:
    Int64 - the new SymbolID
  Notes:
    Adds a symbol to the part. The first schematic symbol of a part becomes its default. The part's Revision goes up and Modified is stamped. Raises EPartsError (nothing changes)
    for an empty drawing, an unknown purpose or an empty standard. Whether the text is a symbol the loader reads is for the caller (the editor checks it).
  =========================================================================== }
function TPartsLibrary.AddSymbol(PartID: Int64; const AStandard, APurpose, AName, ABlob: String): Int64;
var
  Idx: Integer;
  Nm: String;
begin
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  CheckSymbolInfo(PartID, AStandard, APurpose);
  if ABlob = '' then
    raise EPartsError.Create(rsTheSymbolHasNoDrawing);
  Nm := Trim(AName);
  if Nm = '' then
    Nm := FParts[Idx].Name;
  BeginTx;
  try
    RunWithBlob('INSERT INTO Symbol(PartID, Standard, Purpose, Name, Drawing) VALUES (' + IntToStr(PartID) + ', ' + SqlQ(Trim(AStandard)) + ', ' + SqlQ(APurpose) + ', ' + SqlQ(Nm) + ', ?)', ABlob);
    Result := sqlite3_last_insert_rowid(FDb);
    Exec('UPDATE Part SET BaseDefault = ' + IntToStr(Result) + ' WHERE PartID = ' + IntToStr(PartID) + ' AND BaseDefault IS NULL AND ' + SqlQ(APurpose) + ' = ''schematic''');
    Exec('UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID));
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.UpdateSymbolDrawing  (procedure)
  Parameters:
    SymbolID: Int64 - the symbol
    const ABlob: String - its new drawing
  Notes:
    Replaces the drawing (the symbol editor storing its work). Pin assignments to the part's objects stay. The part's Revision goes up. Refused for an empty drawing.
  =========================================================================== }
procedure TPartsLibrary.UpdateSymbolDrawing(SymbolID: Int64; const ABlob: String);
var
  PartID: Int64;
  Idx: Integer;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from Symbol where SymbolID = ' + IntToStr(SymbolID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatSymbolIsNotIn);
  if ABlob = '' then
    raise EPartsError.Create(rsTheSymbolHasNoDrawing);
  BeginTx;
  try
    RunWithBlob('UPDATE Symbol SET Drawing = ? WHERE SymbolID = ' + IntToStr(SymbolID), ABlob);
    Exec('UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID));
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      raise EPartsError.Create(E.Message);
    end;
  end;
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.UpdateSymbolInfo  (procedure)
  Parameters:
    SymbolID: Int64 - the symbol
    const AStandard, APurpose, AName: String - as for AddSymbol
  Notes:
    Changes standard, purpose and name. The default symbol of a part must be a schematic one: changing the purpose of the default to anything else is refused (make
    another symbol the default first). The part's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.UpdateSymbolInfo(SymbolID: Int64; const AStandard, APurpose, AName: String);
var
  PartID: Int64;
  Idx: Integer;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from Symbol where SymbolID = ' + IntToStr(SymbolID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatSymbolIsNotIn);
  CheckSymbolInfo(PartID, AStandard, APurpose);
  if (APurpose <> 'schematic') and (QueryInt('select count(*) from Part where BaseDefault = ' + IntToStr(SymbolID)) > 0) then
    raise EPartsError.Create(rsThisIsThePartS);
  Mutate(['UPDATE Symbol SET Standard = ' + SqlQ(Trim(AStandard)) + ', Purpose = ' + SqlQ(APurpose) + ', Name = ' + SqlQ(Trim(AName)) + ' WHERE SymbolID = ' + IntToStr(SymbolID),
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.SetDefaultSymbol  (procedure)
  Parameters:
    PartID, SymbolID: Int64 - the part and one of its schematic symbols
  Notes:
    The symbol placed by default (Part.BaseDefault). Refused for a symbol of another part or one that is not a schematic one. The part's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.SetDefaultSymbol(PartID, SymbolID: Int64);
var
  Idx: Integer;
begin
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  if QueryInt('select count(*) from Symbol where SymbolID = ' + IntToStr(SymbolID) + ' and PartID = ' + IntToStr(PartID)) = 0 then
    raise EPartsError.Create(rsThatSymbolBelongsToAnother);
  if QueryText('select Purpose from Symbol where SymbolID = ' + IntToStr(SymbolID)) <> 'schematic' then
    raise EPartsError.Create(rsOnlyASchematicSymbolCan);
  Mutate(['UPDATE Part SET BaseDefault = ' + IntToStr(SymbolID) + ', Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.BeginGroup / EndGroup  (procedures)
  Parameters:
    const AName: String - the name of the undo step
    Keep: Boolean - True commits the edits made since BeginGroup (one undo step), False rolls them back
  Notes:
    As an import does: the edits in between share one transaction (BeginTx / CommitTx do nothing then). Used where an edit and the list pictures drawn after it must be
    taken back together (Parts > Change Default Standard).
  =========================================================================== }
procedure TPartsLibrary.BeginGroup(const AName: String);
begin
  RequireEdit;
  Inc(FBatch);
  BeginUndo;
  FNextUndoName := AName;
  Exec('BEGIN');
end;

procedure TPartsLibrary.EndGroup(Keep: Boolean);
begin
  if Keep then
  begin
    Touch;
    Exec('COMMIT');
    EndUndo(True);
  end
  else
  begin
    sqlite3_exec(FDb, 'ROLLBACK', nil, nil, nil);
    EndUndo(False);
  end;
  if FBatch > 0 then
    Dec(FBatch);
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.ApplyDefaultStandard  (function)
  Parameters:
    const AStandard: String - the drawing standard (IEC, ANSI, JIC, DIN ...), any case
    out Missing: Integer - parts with no schematic symbol of that standard (not changed)
    out ChangedIDs: TInt64Array - the parts that got a new default (their list pictures are drawn again by the caller)
  Returns:
    Integer - how many parts got a new default symbol
  Notes:
    For each part: its symbols in the order the Symbols page lists them (SymbolRows); the first schematic one of that standard becomes the default unless it is already. All
    the changes are made together (one undo step, named after the standard); each changed part's Revision goes up, as with Make Default. Nothing to change: the file is not
    touched.
  =========================================================================== }
function TPartsLibrary.ApplyDefaultStandard(const AStandard: String; out Missing: Integer; out ChangedIDs: TInt64Array): Integer;
var
  i, k, n: Integer;
  Rows: TSymbolRowArray;
  Want: Int64;
  Cur: Int64;
  Steps: array of String;
begin
  Result := 0;
  Missing := 0;
  SetLength(ChangedIDs, 0);
  SetLength(Steps, 0);
  for i := 0 to PartCount - 1 do
  begin
    Rows := SymbolRows(FParts[i].ID);
    Want := 0;
    Cur := 0;
    for k := 0 to High(Rows) do
    begin
      if Rows[k].IsDefault then
        Cur := Rows[k].ID;
      if (Want = 0) and SameText(Rows[k].Standard, AStandard) and (Rows[k].Purpose = 'schematic') then
        Want := Rows[k].ID;
    end;
    if Want = 0 then
    begin
      Inc(Missing);
      Continue;
    end;
    if Want = Cur then
      Continue;
    n := Length(Steps);
    SetLength(Steps, n + 1);
    Steps[n] := 'UPDATE Part SET BaseDefault = ' + IntToStr(Want) + ', Revision = ' + SqlQ(RevisionAfter(i)) + ', Modified = datetime(''now'') WHERE PartID = ' +
      IntToStr(FParts[i].ID);
    SetLength(ChangedIDs, Length(ChangedIDs) + 1);
    ChangedIDs[High(ChangedIDs)] := FParts[i].ID;
    Inc(Result);
  end;
  if Result = 0 then
    Exit;
  FNextUndoName := Format(rsUndoDefaultStandard, [UpperCase(AStandard)]);
  Mutate(Steps);
end;

{ ===========================================================================
  TPartsLibrary.DeleteSymbol  (procedure)
  Parameters:
    SymbolID: Int64 - the symbol
  Notes:
    Deletes the symbol with its pin assignments. If it was the part's default, the part's first other schematic symbol takes its place (none: the part has no default). The
    part's Revision goes up.
  =========================================================================== }
procedure TPartsLibrary.DeleteSymbol(SymbolID: Int64);
var
  PartID: Int64;
  Idx: Integer;
  S: String;
begin
  PartID := QueryInt('select coalesce(PartID, 0) from Symbol where SymbolID = ' + IntToStr(SymbolID));
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThatSymbolIsNotIn);
  S := IntToStr(SymbolID);
  Mutate(['UPDATE Part SET BaseDefault = NULL WHERE BaseDefault = ' + S, 'DELETE FROM Symbol WHERE SymbolID = ' + S,
    'UPDATE Part SET BaseDefault = (SELECT min(SymbolID) FROM Symbol WHERE PartID = ' + IntToStr(PartID) + ' AND Purpose = ''schematic'') WHERE PartID = ' + IntToStr(PartID) + ' AND BaseDefault IS NULL',
    'UPDATE Part SET Revision = ' + SqlQ(RevisionAfter(Idx)) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.PartIndexOfID  (function)
  Parameters:
    PartID: Int64 - a part's row number in the file
  Returns:
    Integer - the index in Parts, -1 when there is none
  Notes:
    Finds a part by its PartID (the list is sorted, so the index changes when parts are added or renamed).
  =========================================================================== }
function TPartsLibrary.PartIndexOfID(PartID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FParts) do
    if FParts[i].ID = PartID then
      Exit(i);
end;

{ ===========================================================================
  TPartsLibrary.AddPart  (function)
  Parameters:
    const AName: String - the part's name (not empty, unique within its class)
    AClassID: Int64 - the class (not an abstract one)
    const ARefPrefix: String - the reference letters ('K' gives K1, K2 ...)
    const ADescription: String - what it is
  Returns:
    Int64 - the new part's PartID
  Notes:
    Adds a generic part with a new GUID, status 'active', revision '1' and the Modified stamp, in one transaction. Raises EPartsError for an empty name, an unknown or
    abstract class, or a name the class has already.
  =========================================================================== }
function TPartsLibrary.AddPart(const AName: String; AClassID: Int64; const ARefPrefix, ADescription: String): Int64;
begin
  if Trim(AName) = '' then
    raise EPartsError.Create(rsThePartNeedsAName);
  if QueryInt('select count(*) from PartClass where ClassID = ' + IntToStr(AClassID) + ' and Abstract = 0') = 0 then
    raise EPartsError.Create(rsChooseAClassForThe2);
  Mutate(['INSERT INTO Part(UID, ClassID, Name, Description, RefPrefix, Status, Revision, Modified) VALUES (' + SqlQ(NewGuidText) + ', ' + IntToStr(AClassID) + ', ' +
    SqlQ(Trim(AName)) + ', ' + SqlQ(ADescription) + ', ' + SqlQ(Trim(ARefPrefix)) + ', ''active'', ''1'', datetime(''now''))']);
  Result := QueryInt('select PartID from Part where ClassID = ' + IntToStr(AClassID) + ' and Name = ' + SqlQ(Trim(AName)));
end;

{ ===========================================================================
  TPartsLibrary.UpdatePart  (procedure)
  Parameters:
    PartID: Int64 - the part
    const AName, ARefPrefix, ADescription, AStatus: String - the new values
  Notes:
    Changes the part's name, reference letters, description and status; Revision goes up by one (none counts as 1; a number is added to; any other text gets ".1" appended) and
    Modified is stamped, in one transaction. The class is not changed here. Raises EPartsError for an empty name, a bad status or a name the class has already.
  =========================================================================== }
procedure TPartsLibrary.UpdatePart(PartID: Int64; const AName, ARefPrefix, ADescription, AStatus: String);
var
  Idx: Integer;
  NewRev: String;
begin
  if Trim(AName) = '' then
    raise EPartsError.Create(rsThePartNeedsAName);
  if (AStatus <> 'active') and (AStatus <> 'obsolete') and (AStatus <> 'preview') and (AStatus <> 'custom') then
    raise EPartsError.Create(rsTheStatusMustBeActive);
  Idx := PartIndexOfID(PartID);
  if Idx < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  NewRev := RevisionAfter(Idx);
  Mutate(['UPDATE Part SET Name = ' + SqlQ(Trim(AName)) + ', RefPrefix = ' + SqlQ(Trim(ARefPrefix)) + ', Description = ' + SqlQ(ADescription) + ', Status = ' + SqlQ(AStatus) +
    ', Revision = ' + SqlQ(NewRev) + ', Modified = datetime(''now'') WHERE PartID = ' + IntToStr(PartID)]);
end;

{ ===========================================================================
  TPartsLibrary.SuggestionCount  (function)
  Parameters:
    PartID: Int64 - the part
  Returns:
    Integer - how many products are listed as suitable for it
  Notes:
    PartProduct rows of the part.
  =========================================================================== }
function TPartsLibrary.SuggestionCount(PartID: Int64): Integer;
begin
  Result := QueryInt('select count(*) from PartProduct where PartID = ' + IntToStr(PartID));
end;

{ ===========================================================================
  TPartsLibrary.DeletePart  (procedure)
  Parameters:
    PartID: Int64 - the part
  Notes:
    Deletes the part with its values, child objects, requirements, links, symbols, icons, tags and suggestions, in one transaction. Rules of other parts that name it
    as their target, and the 2D outline and 3D model terminals of products that point at its child objects, are removed first (they would block the delete). Products
    stay. A design that has placed the part keeps its own copy. Raises EPartsError when the part is not in the library.
  =========================================================================== }
procedure TPartsLibrary.DeletePart(PartID: Int64);
var
  Id: String;
begin
  if PartIndexOfID(PartID) < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  Id := IntToStr(PartID);
  Mutate(['DELETE FROM PartRule WHERE TargetPartID = ' + Id,
          'UPDATE Part SET BaseDefault = NULL WHERE PartID = ' + Id,
          'DELETE FROM OutlineTerminal WHERE ObjectID IN (SELECT ObjectID FROM PartObject WHERE PartID = ' + Id + ')',
          'DELETE FROM ModelTerminal WHERE ObjectID IN (SELECT ObjectID FROM PartObject WHERE PartID = ' + Id + ')',
          'DELETE FROM Link WHERE PartID = ' + Id,
          'DELETE FROM Part WHERE PartID = ' + Id]);
end;

{ ===========================================================================
  TPartsLibrary.DuplicatePart  (function)
  Parameters:
    PartID: Int64 - the part to copy
    const NewName: String - the copy's name (unique within the class)
  Returns:
    Int64 - the copy's PartID
  Notes:
    Copies the part and everything of it in one transaction: its row (new GUID, revision '1', Modified now, same class, reference letters, description and
    status), field values, child objects (the parent links and their values follow the copy), requirements (ratings of the part, on the copied objects), links,
    symbols with their pins (the default symbol is the copied one), icons, tags, rules and suggested products. Raises EPartsError for an empty or taken name.
  =========================================================================== }
function TPartsLibrary.DuplicatePart(PartID: Int64; const NewName: String): Int64;
  function IdList(const SQL: String): TInt64Array;
  var
    St: Psqlite3_stmt;
    n: Integer;
  begin
    SetLength(Result, 0);
    St := Prepare(SQL);
    try
      while sqlite3_step(St) = SQLITE_ROW do
      begin
        n := Length(Result);
        SetLength(Result, n + 1);
        Result[n] := sqlite3_column_int64(St, 0);
      end;
    finally
      sqlite3_finalize(St);
    end;
  end;
var
  Old, New: String;
  OldIds, NewIds, OldSyms, NewSyms: TInt64Array;
  i, n: Integer;
  Def: Int64;
begin
  if Trim(NewName) = '' then
    raise EPartsError.Create(rsThePartNeedsAName);
  if PartIndexOfID(PartID) < 0 then
    raise EPartsError.Create(rsThePartIsNotIn);
  Old := IntToStr(PartID);
  BeginTx;
  try
    Exec('INSERT INTO Part(UID, ClassID, Name, Description, RefPrefix, Status, Revision, Modified) SELECT ' + SqlQ(NewGuidText) + ', ClassID, ' + SqlQ(Trim(NewName)) +
      ', Description, RefPrefix, Status, ''1'', datetime(''now'') FROM Part WHERE PartID = ' + Old);
    Result := sqlite3_last_insert_rowid(FDb);
    New := IntToStr(Result);
    Exec('INSERT INTO PartValue(PartID, FieldID, ValueNum, ValueText) SELECT ' + New + ', FieldID, ValueNum, ValueText FROM PartValue WHERE PartID = ' + Old);
    { child objects: copied one by one so that the new numbers are known; the parent links are set once all exist }
    OldIds := IdList('select ObjectID from PartObject where PartID = ' + Old + ' order by ObjectID');
    SetLength(NewIds, Length(OldIds));
    for i := 0 to High(OldIds) do
    begin
      Exec('INSERT INTO PartObject(PartID, ParentObjectID, KindID, Name, Designator, Sort, Description) SELECT ' + New + ', NULL, KindID, Name, Designator, Sort, Description ' +
        'FROM PartObject WHERE ObjectID = ' + IntToStr(OldIds[i]));
      NewIds[i] := sqlite3_last_insert_rowid(FDb);
      Exec('INSERT INTO ObjectValue(ObjectID, FieldID, ValueNum, ValueText) SELECT ' + IntToStr(NewIds[i]) + ', FieldID, ValueNum, ValueText FROM ObjectValue WHERE ObjectID = ' +
        IntToStr(OldIds[i]));
    end;
    for i := 0 to High(OldIds) do
      for n := 0 to High(OldIds) do
        Exec('UPDATE PartObject SET ParentObjectID = ' + IntToStr(NewIds[n]) + ' WHERE ObjectID = ' + IntToStr(NewIds[i]) +
          ' AND (SELECT ParentObjectID FROM PartObject WHERE ObjectID = ' + IntToStr(OldIds[i]) + ') = ' + IntToStr(OldIds[n]));
    { requirements and links name child objects: the new numbers go with the old ones }
    for i := 0 to High(OldIds) do
      Exec('INSERT INTO Rating(PartID, ObjectID, Quantity, Min, Typ, Max, Unit, Condition) SELECT ' + New + ', ' + IntToStr(NewIds[i]) + ', Quantity, Min, Typ, Max, Unit, Condition ' +
        'FROM Rating WHERE PartID = ' + Old + ' AND ObjectID = ' + IntToStr(OldIds[i]));
    Exec('INSERT INTO Rating(PartID, ObjectID, Quantity, Min, Typ, Max, Unit, Condition) SELECT ' + New + ', NULL, Quantity, Min, Typ, Max, Unit, Condition FROM Rating ' +
      'WHERE PartID = ' + Old + ' AND ObjectID IS NULL');
    for i := 0 to High(OldIds) do
      for n := 0 to High(OldIds) do
        Exec('INSERT INTO Link(PartID, FromObject, ToObject, Relation) SELECT ' + New + ', ' + IntToStr(NewIds[i]) + ', ' + IntToStr(NewIds[n]) + ', Relation FROM Link WHERE PartID = ' +
          Old + ' AND FromObject = ' + IntToStr(OldIds[i]) + ' AND ToObject = ' + IntToStr(OldIds[n]));
    { symbols with their pins }
    Def := QueryInt('select coalesce(BaseDefault, 0) from Part where PartID = ' + Old);
    OldSyms := IdList('select SymbolID from Symbol where PartID = ' + Old + ' order by SymbolID');
    SetLength(NewSyms, Length(OldSyms));
    for i := 0 to High(OldSyms) do
    begin
      Exec('INSERT INTO Symbol(PartID, Standard, Purpose, PartNo, Name, Drawing, OriginX, OriginY) SELECT ' + New + ', Standard, Purpose, PartNo, Name, Drawing, OriginX, OriginY ' +
        'FROM Symbol WHERE SymbolID = ' + IntToStr(OldSyms[i]));
      NewSyms[i] := sqlite3_last_insert_rowid(FDb);
      if OldSyms[i] = Def then
        Exec('UPDATE Part SET BaseDefault = ' + IntToStr(NewSyms[i]) + ' WHERE PartID = ' + New);
      for n := 0 to High(OldIds) do
        Exec('UPDATE Symbol SET ShowsObject = ' + IntToStr(NewIds[n]) + ' WHERE SymbolID = ' + IntToStr(NewSyms[i]) + ' AND EXISTS (SELECT 1 FROM Symbol WHERE SymbolID = ' +
          IntToStr(OldSyms[i]) + ' AND ShowsObject = ' + IntToStr(OldIds[n]) + ')');
      for n := 0 to High(OldIds) do
        Exec('INSERT INTO SymbolPin(SymbolID, ObjectID, X, Y, Direction) SELECT ' + IntToStr(NewSyms[i]) + ', ' + IntToStr(NewIds[n]) + ', X, Y, Direction FROM SymbolPin WHERE SymbolID = ' +
          IntToStr(OldSyms[i]) + ' AND ObjectID = ' + IntToStr(OldIds[n]));
    end;
    Exec('INSERT INTO PartGlyph(PartID, Size, Png) SELECT ' + New + ', Size, Png FROM PartGlyph WHERE PartID = ' + Old);
    Exec('INSERT INTO PartTag(PartID, Tag) SELECT ' + New + ', Tag FROM PartTag WHERE PartID = ' + Old);
    Exec('INSERT INTO PartRule(PartID, Kind, TargetClassID, TargetPartID, Note) SELECT ' + New + ', Kind, TargetClassID, TargetPartID, Note FROM PartRule WHERE PartID = ' + Old);
    Exec('INSERT INTO PartProduct(PartID, ProductID, Preferred, Note) SELECT ' + New + ', ProductID, Preferred, Note FROM PartProduct WHERE PartID = ' + Old);
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      if Pos('UNIQUE constraint failed: Part.ClassID, Part.Name', E.Message) > 0 then
        raise EPartsError.Create(rsTheClassAlreadyHasA);
      raise EPartsError.Create(E.Message);
    end;
  end;
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.SetLibraryInfo  (procedure)
  Parameters:
    const AName, ADescription, AAuthor: String - the new values
  Notes:
    Changes the library's name, description and author (LibraryInfo) and stamps it modified. The name cannot be empty.
  =========================================================================== }
procedure TPartsLibrary.SetLibraryInfo(const AName, ADescription, AAuthor: String);
begin
  if Trim(AName) = '' then
    raise EPartsError.Create(rsTheLibraryNeedsAName);
  Mutate(['UPDATE LibraryInfo SET Name = ' + SqlQ(Trim(AName)) + ', Description = ' + SqlQ(ADescription) + ', Author = ' + SqlQ(AAuthor)]);
end;

{ ===========================================================================
  TPartsLibrary.ClassIndexOfID  (function)
  Parameters:
    ClassID: Int64 - a class's row number in the file
  Returns:
    Integer - the index in Classes, -1 when there is none
  Notes:
    Finds a class by its ClassID.
  =========================================================================== }
function TPartsLibrary.ClassIndexOfID(ClassID: Int64): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to High(FClasses) do
    if FClasses[i].ID = ClassID then
      Exit(i);
end;

{ ===========================================================================
  TPartsLibrary.ClassPartCount  (function)
  Parameters:
    ClassID: Int64 - the class
  Returns:
    Integer - how many parts are of exactly this class
  Notes:
    Parts of the class itself (not of its subclasses).
  =========================================================================== }
function TPartsLibrary.ClassPartCount(ClassID: Int64): Integer;
begin
  Result := QueryInt('select count(*) from Part where ClassID = ' + IntToStr(ClassID));
end;

{ ===========================================================================
  TPartsLibrary.ClassProductCount  (function)
  Parameters:
    ClassID: Int64 - the class
  Returns:
    Integer - how many products are of exactly this class
  Notes:
    Products of the class itself (a product can be chosen for any part of its class).
  =========================================================================== }
function TPartsLibrary.ClassProductCount(ClassID: Int64): Integer;
begin
  Result := QueryInt('select count(*) from Product where ClassID = ' + IntToStr(ClassID));
end;

{ ===========================================================================
  TPartsLibrary.ClassFieldList  (function)
  Parameters:
    ClassID: Int64 - the class
  Returns:
    TFieldInfoArray - the fields of the class: those of its ancestors from the root down (FromParent = True), then its own
  Notes:
    The whole field set of a class (view ClassFields of the schema), each with the class that declares it.
  =========================================================================== }
function TPartsLibrary.ClassFieldList(ClassID: Int64): TFieldInfoArray;
var
  St: Psqlite3_stmt;
  N: Integer;
begin
  SetLength(Result, 0);
  St := Prepare('select f.FieldID, f.ClassID, c.Name, f.Name, f.Type, coalesce(f.Unit, ''''), coalesce(f.EnumValues, ''''), f.Required, coalesce(f.Description, '''') ' +
    'from ClassAncestors a join FieldDef f on f.ClassID = a.AncestorID join PartClass c on c.ClassID = f.ClassID where a.ClassID = ' + IntToStr(ClassID) +
    ' order by a.Depth desc, f.FieldID');
  try
    while sqlite3_step(St) = SQLITE_ROW do
    begin
      N := Length(Result);
      SetLength(Result, N + 1);
      Result[N].ID := sqlite3_column_int64(St, 0);
      Result[N].ClassID := sqlite3_column_int64(St, 1);
      Result[N].DeclaredBy := ColText(St, 2);
      Result[N].Name := ColText(St, 3);
      Result[N].FieldType := ColText(St, 4);
      Result[N].Unit_ := ColText(St, 5);
      Result[N].EnumValues := ColText(St, 6);
      Result[N].Required := sqlite3_column_int(St, 7) <> 0;
      Result[N].Description := ColText(St, 8);
      Result[N].FromParent := Result[N].ClassID <> ClassID;
    end;
  finally
    sqlite3_finalize(St);
  end;
end;

{ ===========================================================================
  TPartsLibrary.FieldValueCount  (function)
  Parameters:
    FieldID: Int64 - the field
  Returns:
    Integer - how many parts have a value for it
  Notes:
    PartValue rows of the field.
  =========================================================================== }
function TPartsLibrary.FieldValueCount(FieldID: Int64): Integer;
begin
  Result := QueryInt('select count(*) from PartValue where FieldID = ' + IntToStr(FieldID));
end;

{ ===========================================================================
  TPartsLibrary.BadInheritance  (function)
  Returns:
    Int64 - how many things in the file break the inheritance rules
  Notes:
    Counts (1) classes that get two fields of the same name from their own and their ancestors' declarations, (2) part values for fields the part's class does not
    have, (3) child objects of a kind the part's class does not allow. A class edit that raises the count is undone.
  =========================================================================== }
function TPartsLibrary.BadInheritance: Int64;
begin
  Result := QueryInt('select (select count(*) from ClassFields a join ClassFields b on a.ClassID = b.ClassID and a.Name = b.Name and a.FieldID < b.FieldID)' +
    ' + (select count(*) from PartValue v join Part p using(PartID) where not exists (select 1 from ClassFields cf where cf.ClassID = p.ClassID and cf.FieldID = v.FieldID))' +
    ' + (select count(*) from PartObject o join Part p using(PartID) where not exists (select 1 from ClassKinds ck where ck.ClassID = p.ClassID and ck.KindID = o.KindID))');
end;

{ ===========================================================================
  TPartsLibrary.ClassTransaction  (procedure)
  Parameters:
    const Steps: array of String - statements
  Notes:
    Like Mutate, and afterwards checks BadInheritance: when the statements made the file break the inheritance rules (a moved class leaves its parts with values or
    children the new ancestors do not give, or two fields of a class get the same name) everything is undone and EPartsError says so.
  =========================================================================== }
procedure TPartsLibrary.ClassTransaction(const Steps: array of String);
var
  Before: Int64;
  i: Integer;
  Msg: String;
begin
  if FDb = nil then
    raise EPartsError.Create(rsNoPartsLibraryIsOpen);
  Before := BadInheritance;
  BeginTx;
  try
    for i := Low(Steps) to High(Steps) do
      Exec(Steps[i]);
    if BadInheritance > Before then
      raise EPartsError.Create(rsThatChangeWouldLeaveFields);
    Touch;
    CommitTx;
  except
    on E: Exception do
    begin
      RollbackTx;
      Msg := E.Message;
      if Pos('UNIQUE constraint failed: PartClass.Name', Msg) > 0 then
        Msg := rsAClassWithThatName
      else if Pos('UNIQUE constraint failed: FieldDef.ClassID, FieldDef.Name', Msg) > 0 then
        Msg := rsTheClassHasAField
      else if Pos('readonly', Msg) > 0 then
        Msg := rsThePartsFileCannotBe
      else if Pos('locked', Msg) > 0 then
        Msg := rsPartsFileBusy;
      raise EPartsError.Create(Msg);
    end;
  end;
  LoadAll;
end;

{ ===========================================================================
  TPartsLibrary.AddEnclosureClasses  (function)
  Returns:
    Boolean - True when anything was added
  Notes:
    Runs PARTS_ENCLOSURE_SQL in one class transaction (each statement adds its piece only when missing); the counts before and after tell whether it did.
  =========================================================================== }
function TPartsLibrary.AddEnclosureClasses: Boolean;
var
  Before: Int64;
begin
  Before := QueryInt('SELECT (SELECT count(*) FROM PartClass) + (SELECT count(*) FROM FieldDef) + (SELECT count(*) FROM ObjectKind) + ' +
    '(SELECT count(*) FROM KindFieldDef) + (SELECT count(*) FROM ClassAllowsKind)');
  ClassTransaction(PARTS_ENCLOSURE_SQL);
  Result := QueryInt('SELECT (SELECT count(*) FROM PartClass) + (SELECT count(*) FROM FieldDef) + (SELECT count(*) FROM ObjectKind) + ' +
    '(SELECT count(*) FROM KindFieldDef) + (SELECT count(*) FROM ClassAllowsKind)') <> Before;
end;

{ ===========================================================================
  TPartsLibrary.AddClass  (function)
  Parameters:
    const AName: String - the class name (unique in the library)
    AParentID: Int64 - the parent class, 0 for a new root
    AAbstract: Boolean - an abstract class holds no parts, only gives its fields to its subclasses
    const ADescription: String - what the class is
  Returns:
    Int64 - the new class's ClassID
  Notes:
    Adds a class under its parent. Raises EPartsError for an empty or taken name or an unknown parent.
  =========================================================================== }
function TPartsLibrary.AddClass(const AName: String; AParentID: Int64; AAbstract: Boolean; const ADescription: String): Int64;
var
  Par: String;
begin
  if Trim(AName) = '' then
    raise EPartsError.Create(rsTheClassNeedsAName);
  if (AParentID <> 0) and (ClassIndexOfID(AParentID) < 0) then
    raise EPartsError.Create(rsTheParentClassIsNot);
  if AParentID = 0 then
    Par := 'NULL'
  else
    Par := IntToStr(AParentID);
  ClassTransaction(['INSERT INTO PartClass(ParentID, Name, Abstract, Description) VALUES (' + Par + ', ' + SqlQ(Trim(AName)) + ', ' + IntToStr(Ord(AAbstract)) + ', ' + SqlQ(ADescription) + ')']);
  Result := QueryInt('select ClassID from PartClass where Name = ' + SqlQ(Trim(AName)));
end;

{ ===========================================================================
  TPartsLibrary.UpdateClass  (procedure)
  Parameters:
    AClassID: Int64 - the class
    const AName: String - the new name
    AParentID: Int64 - the new parent, 0 for a root
    AAbstract: Boolean - whether it is abstract
    const ADescription: String - the description
  Notes:
    Changes name, parent (a move of the class with its subclasses), abstract flag and description. Refused: an empty or taken name, a parent that is the class itself or
    one of its subclasses, making a class abstract while it has parts or products, and a move that would leave parts with values or child objects their new ancestors
    do not give, or two fields of one class with the same name (undone, nothing changes).
  =========================================================================== }
procedure TPartsLibrary.UpdateClass(AClassID: Int64; const AName: String; AParentID: Int64; AAbstract: Boolean; const ADescription: String);
var
  Par, Id: String;
begin
  if ClassIndexOfID(AClassID) < 0 then
    raise EPartsError.Create(rsTheClassIsNotIn);
  if Trim(AName) = '' then
    raise EPartsError.Create(rsTheClassNeedsAName);
  Id := IntToStr(AClassID);
  if AParentID <> 0 then
  begin
    if ClassIndexOfID(AParentID) < 0 then
      raise EPartsError.Create(rsTheParentClassIsNot);
    if QueryInt('select count(*) from ClassAncestors where ClassID = ' + IntToStr(AParentID) + ' and AncestorID = ' + Id) > 0 then
      raise EPartsError.Create(rsAClassCannotBeMoved);
    Par := IntToStr(AParentID);
  end
  else
    Par := 'NULL';
  if AAbstract and ((ClassPartCount(AClassID) > 0) or (ClassProductCount(AClassID) > 0)) then
    raise EPartsError.Create(rsTheClassHasPartsOr);
  ClassTransaction(['UPDATE PartClass SET Name = ' + SqlQ(Trim(AName)) + ', ParentID = ' + Par + ', Abstract = ' + IntToStr(Ord(AAbstract)) + ', Description = ' + SqlQ(ADescription) +
    ' WHERE ClassID = ' + Id]);
end;

{ ===========================================================================
  TPartsLibrary.DeleteClass  (procedure)
  Parameters:
    AClassID: Int64 - the class
  Notes:
    Deletes a class with its own field declarations and the kinds it allows. Refused while it has subclasses, parts or products, or a part rule names it, or a product
    option changes one of its fields.
  =========================================================================== }
procedure TPartsLibrary.DeleteClass(AClassID: Int64);
var
  Id: String;
begin
  if ClassIndexOfID(AClassID) < 0 then
    raise EPartsError.Create(rsTheClassIsNotIn);
  Id := IntToStr(AClassID);
  if QueryInt('select count(*) from PartClass where ParentID = ' + Id) > 0 then
    raise EPartsError.Create(rsTheClassHasSubclassesDelete);
  if ClassPartCount(AClassID) > 0 then
    raise EPartsError.Create(rsTheClassHasPartsDelete);
  if ClassProductCount(AClassID) > 0 then
    raise EPartsError.Create(rsTheClassHasProducts);
  if QueryInt('select count(*) from PartRule where TargetClassID = ' + Id) > 0 then
    raise EPartsError.Create(rsAPartRuleRefersTo);
  if QueryInt('select count(*) from ProductOption where ChangesField in (select FieldID from FieldDef where ClassID = ' + Id + ')') > 0 then
    raise EPartsError.Create(rsAProductOptionChangesOne);
  ClassTransaction(['DELETE FROM FieldDef WHERE ClassID = ' + Id, 'DELETE FROM ClassAllowsKind WHERE ClassID = ' + Id, 'DELETE FROM PartClass WHERE ClassID = ' + Id]);
end;

{ ===========================================================================
  CheckFieldEntries  (procedure)
  Parameters:
    const AName, AType, AEnum: String - name, type and the values of an enum
  Notes:
    The rules of a field declaration: a name, a type of text, int, real, bool, enum or ref, and for an enum its comma separated values.
  =========================================================================== }
procedure CheckFieldEntries(const AName, AType, AEnum: String);
begin
  if Trim(AName) = '' then
    raise EPartsError.Create(rsTheFieldNeedsAName);
  if (AType <> 'text') and (AType <> 'int') and (AType <> 'real') and (AType <> 'bool') and (AType <> 'enum') and (AType <> 'ref') then
    raise EPartsError.Create(rsTheTypeMustBeText);
  if (AType = 'enum') and (Trim(AEnum) = '') then
    raise EPartsError.Create(rsAnEnumFieldNeedsIts);
end;

{ ===========================================================================
  TPartsLibrary.FieldNameTaken  (function)
  Parameters:
    AClassID: Int64 - the class that declares (or declares already) the field
    const AName: String - the field name
    AExceptField: Int64 - a field to leave out (the one being changed), 0 for none
  Returns:
    Boolean - True when a field of that name exists in the class, its ancestors or its subclasses
  Notes:
    A field name must be unique along the whole line of a class (parents above, subclasses below), or a class would inherit two fields of one name.
  =========================================================================== }
function TPartsLibrary.FieldNameTaken(AClassID: Int64; const AName: String; AExceptField: Int64): Boolean;
begin
  Result := QueryInt('select count(*) from FieldDef f where lower(f.Name) = lower(' + SqlQ(Trim(AName)) + ') and f.FieldID <> ' + IntToStr(AExceptField) +
    ' and (f.ClassID in (select AncestorID from ClassAncestors where ClassID = ' + IntToStr(AClassID) + ')' +
    ' or f.ClassID in (select ClassID from ClassAncestors where AncestorID = ' + IntToStr(AClassID) + '))') > 0;
end;

{ ===========================================================================
  TPartsLibrary.AddField  (function)
  Parameters:
    AClassID: Int64 - the class that declares the field
    const AName, AType, AUnit, AEnum: String - name, type (text, int, real, bool, enum, ref), unit, enum values
    ARequired: Boolean - whether parts must have a value
    const ADescription: String - what the field is
  Returns:
    Int64 - the new field's FieldID
  Notes:
    Declares a field on a class; its subclasses inherit it. Refused: no name, a bad type, an enum without values, a name already used along the class's line.
  =========================================================================== }
function TPartsLibrary.AddField(AClassID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADescription: String): Int64;
begin
  if ClassIndexOfID(AClassID) < 0 then
    raise EPartsError.Create(rsTheClassIsNotIn);
  CheckFieldEntries(AName, AType, AEnum);
  if FieldNameTaken(AClassID, AName, 0) then
    raise EPartsError.Create(rsAFieldOfThatName);
  ClassTransaction(['INSERT INTO FieldDef(ClassID, Name, Type, Unit, EnumValues, Required, Description) VALUES (' + IntToStr(AClassID) + ', ' + SqlQ(Trim(AName)) + ', ' + SqlQ(AType) + ', ' +
    SqlQ(AUnit) + ', ' + SqlQ(AEnum) + ', ' + IntToStr(Ord(ARequired)) + ', ' + SqlQ(ADescription) + ')']);
  Result := QueryInt('select FieldID from FieldDef where ClassID = ' + IntToStr(AClassID) + ' and Name = ' + SqlQ(Trim(AName)));
end;

{ ===========================================================================
  TPartsLibrary.UpdateField  (procedure)
  Parameters:
    AFieldID: Int64 - the field
    const AName, AType, AUnit, AEnum: String - the new entries
    ARequired: Boolean - whether parts must have a value
    const ADescription: String - the description
  Notes:
    Changes a field of a class. The type cannot change while parts have values for the field.
  =========================================================================== }
procedure TPartsLibrary.UpdateField(AFieldID: Int64; const AName, AType, AUnit, AEnum: String; ARequired: Boolean; const ADescription: String);
var
  Cls: Int64;
  OldType: String;
  St: Psqlite3_stmt;
begin
  Cls := 0;
  OldType := '';
  St := Prepare('select ClassID, Type from FieldDef where FieldID = ' + IntToStr(AFieldID));
  try
    if sqlite3_step(St) = SQLITE_ROW then
    begin
      Cls := sqlite3_column_int64(St, 0);
      OldType := ColText(St, 1);
    end;
  finally
    sqlite3_finalize(St);
  end;
  if Cls = 0 then
    raise EPartsError.Create(rsTheFieldIsNotIn);
  CheckFieldEntries(AName, AType, AEnum);
  if FieldNameTaken(Cls, AName, AFieldID) then
    raise EPartsError.Create(rsAFieldOfThatName);
  if (AType <> OldType) and (FieldValueCount(AFieldID) > 0) then
    raise EPartsError.Create(rsPartsHaveValuesForThis);
  ClassTransaction(['UPDATE FieldDef SET Name = ' + SqlQ(Trim(AName)) + ', Type = ' + SqlQ(AType) + ', Unit = ' + SqlQ(AUnit) + ', EnumValues = ' + SqlQ(AEnum) + ', Required = ' +
    IntToStr(Ord(ARequired)) + ', Description = ' + SqlQ(ADescription) + ' WHERE FieldID = ' + IntToStr(AFieldID)]);
end;

{ ===========================================================================
  TPartsLibrary.DeleteField  (procedure)
  Parameters:
    AFieldID: Int64 - the field
  Notes:
    Deletes a field declaration. Refused while parts have values for it or a product option changes it.
  =========================================================================== }
procedure TPartsLibrary.DeleteField(AFieldID: Int64);
var
  Id: String;
begin
  Id := IntToStr(AFieldID);
  if QueryInt('select count(*) from FieldDef where FieldID = ' + Id) = 0 then
    raise EPartsError.Create(rsTheFieldIsNotIn);
  if FieldValueCount(AFieldID) > 0 then
    raise EPartsError.Create(Format(rsPartSHaveAValue, [FieldValueCount(AFieldID)]));
  if QueryInt('select count(*) from ProductOption where ChangesField = ' + Id) > 0 then
    raise EPartsError.Create(rsAProductOptionChangesThis);
  ClassTransaction(['DELETE FROM FieldDef WHERE FieldID = ' + Id]);
end;

{ ===========================================================================
  CreatePartsFile  (procedure)
  Parameters:
    const Path: String - the new file (must not exist)
    const LibName: String - the library's name (LibraryInfo.Name)
    const Description: String - its description (may be empty)
    const Author: String - who made it (may be empty)
  Notes:
    Makes a new TyCAD parts file in one transaction: the tables, views and triggers of UPartsSchema, the starting taxonomy (classes with their fields, child
    kinds, which kinds a class allows, rating quantities), FormatInfo (current schema version, Generator 'TyCAD'), and LibraryInfo with a fresh GUID. It holds no
    parts and no products. If anything fails the half-made file is deleted and EPartsError says why. An existing file is never overwritten (the caller asks the
    person and deletes it first).
  =========================================================================== }
procedure CreatePartsFile(const Path, LibName, Description, Author: String);
var
  Db: Psqlite3;
  i: Integer;
  G: TGuid;
  function Q(const S: String): String;
  begin
    Result := '''' + StringReplace(S, '''', '''''', [rfReplaceAll]) + '''';
  end;
begin
  EnsureSqlite;
  if FileExists(Path) then
    raise EPartsError.Create(Format(rsTheFileAlreadyExists, [Path]));
  Db := nil;
  if sqlite3_open_v2(PChar(Path), @Db, SQLITE_OPEN_READWRITE or SQLITE_OPEN_CREATE, nil) <> SQLITE_OK then
  begin
    sqlite3_close(Db);
    raise EPartsError.Create(Format(rsCannotCreateThePartsFile, [Path]));
  end;
  try
    try
      DbExec(Db, 'PRAGMA foreign_keys=ON');
      DbExec(Db, 'BEGIN');
      for i := Low(PARTS_SCHEMA_SQL) to High(PARTS_SCHEMA_SQL) do
        DbExec(Db, PARTS_SCHEMA_SQL[i]);
      for i := Low(PARTS_STARTER_SQL) to High(PARTS_STARTER_SQL) do
        DbExec(Db, PARTS_STARTER_SQL[i]);
      for i := Low(PARTS_ENCLOSURE_SQL) to High(PARTS_ENCLOSURE_SQL) do
        DbExec(Db, PARTS_ENCLOSURE_SQL[i]);
      CreateGUID(G);
      DbExec(Db, 'INSERT INTO FormatInfo(Format, SchemaVersion, TinyCADCompatible, Created, Generator) VALUES (''TyCAD-Parts'', ' + IntToStr(PARTS_SCHEMA_CURRENT) +
        ', 0, datetime(''now''), ''TyCAD'')');
      DbExec(Db, 'INSERT INTO LibraryInfo(LibraryUID, Name, Description, Author, Created, Modified) VALUES (' + Q(LowerCase(Copy(GUIDToString(G), 2, 36))) + ', ' +
        Q(LibName) + ', ' + Q(Description) + ', ' + Q(Author) + ', datetime(''now''), datetime(''now''))');
      DbExec(Db, 'COMMIT');
    except
      on E: Exception do
      begin
        sqlite3_close(Db);
        Db := nil;
        DeleteFile(Path);
        if E is EPartsError then
          raise
        else
          raise EPartsError.Create(E.Message);
      end;
    end;
  finally
    if Db <> nil then
      sqlite3_close(Db);
  end;
end;

end.
