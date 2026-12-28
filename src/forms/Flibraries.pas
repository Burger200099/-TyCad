// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Library Setup dialog (TinyCAD's CDlgLibraryBox; Symbols > Libraries... and Parts > Libraries...): two lists, each with its own buttons under it.
  - Symbol libraries (the libraries in use, sorted by name, with the symbol library picture, ilDocTabs image 3): Add (several .TCLib files at once), Remove, New (an
    empty library file), Rename (the file, in its folder), Cleanup (compacts the file) and Upgrade (the old .mdb and .idx formats: dimmed, not ported).
  - Parts libraries (those open in the Parts tab, sorted by name, with the parts library picture, image 4): Add (a .TCParts file), Remove (closes it in the Parts tab),
    New (an empty parts library), Rename (the file, and the library's own name) and Edit (the parts library editor; the dialog closes).
  Everything acts at once on the library panel, as in TinyCAD, where OK only closes the window (the lists are kept by the main form each time the panel changes).
  Remove, Rename and Cleanup are refused while a library is being edited; the owner says which are (OnInUse). Problems are reported through OnProblem so the owner
  decides how they are shown.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Flibraries;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, LCLType, ImgList, FDlgBase, QLibPanel, ULibrary, ULibManager, UPartsDb;

const
  { the pictures of the lists in frmSharedControls.ilDocTabs }
  LIBIMG_SYMBOLS = 3;
  LIBIMG_PARTS = 4;

type
  TLibraryInUseEvent = function(const FileName: String): Boolean of object;
  TLibraryProblemEvent = procedure(const Msg: String) of object;
  TLibraryFileEvent = procedure(const FileName: String) of object;

  { TfrmLibraries }

  TfrmLibraries = class(TfrmDialogBase)
    btnAdd: TButton;
    btnCleanup: TButton;
    btnNew: TButton;
    btnRemove: TButton;
    btnRename: TButton;
    btnUpgrade: TButton;
    btnPartsAdd: TButton;
    btnPartsEdit: TButton;
    btnPartsNew: TButton;
    btnPartsRemove: TButton;
    btnPartsRename: TButton;
    lbLibs: TListBox;
    lbParts: TListBox;
    lblLibs: TLabel;
    lblParts: TLabel;
    procedure AddClick(Sender: TObject);
    procedure CleanupClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure ListDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure ListSelect(Sender: TObject; User: Boolean);
    procedure NewClick(Sender: TObject);
    procedure PartsAddClick(Sender: TObject);
    procedure PartsEditClick(Sender: TObject);
    procedure PartsNewClick(Sender: TObject);
    procedure PartsRemoveClick(Sender: TObject);
    procedure PartsRenameClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure RenameClick(Sender: TObject);
  private
    FPanel: TfrLibraryPanel;
    FOnInUse: TLibraryInUseEvent;
    FOnProblem: TLibraryProblemEvent;
    FOnEditParts: TLibraryFileEvent;
    procedure LibrariesActivate(Sender: TObject);
    procedure Problem(const Msg: String);
    function InUse(const FileName: String): Boolean;
    function CheckNewName(const Old, Nm: String; out New_: String): Boolean;
    procedure SelectSymbolFile(const FileName: String);
    procedure SelectPartsFile(const FileName: String);
  public
    { what Add does with a parts file that is not there: -1 asks whether to make it (the default), 0 does not, 1 makes it (scripts) }
    CreateMissing: Integer;
    { the panel whose libraries the dialog edits; the lists are filled from it }
    procedure Attach(APanel: TfrLibraryPanel);
    procedure RefreshList;
    procedure UpdateButtons;
    { what the symbol library buttons do, with the files given (the buttons ask for them with the file dialogs) }
    procedure AddFiles(Files: TStrings);
    function NewLibrary(const Chosen: String): Boolean;
    procedure RemoveSelected;
    procedure CleanupSelected;
    { Rename with the name typed (no folder, no extension): True when the file was renamed }
    function RenameSelected(const NewName: String): Boolean;
    { what the parts library buttons do }
    function AddPartsFile(const FileName: String): Boolean;
    function NewPartsLibrary(const FileName: String): Boolean;
    procedure RemoveSelectedParts;
    function RenameSelectedParts(const NewName: String): Boolean;
    { choose a library in a list by name (the first of that name); False when there is none }
    function SelectByName(const AName: String): Boolean;
    function SelectPartsByName(const AName: String): Boolean;
    function ItemCount: Integer;
    function ItemText(Index: Integer): String;
    { the symbol library chosen (its place in the panel), -1 when none is }
    function SelectedIndex: Integer;
    { the parts library chosen (its place in the Parts tab's list), -1 when none is }
    function SelectedPartsIndex: Integer;
    { the file of the symbol library / parts library chosen, '' for none }
    function SelectedFile: String;
    function SelectedPartsFile: String;
    property OnInUse: TLibraryInUseEvent read FOnInUse write FOnInUse;
    property OnProblem: TLibraryProblemEvent read FOnProblem write FOnProblem;
    { Edit of a parts library: the owner opens the parts library editor for the file (the dialog closes) }
    property OnEditParts: TLibraryFileEvent read FOnEditParts write FOnEditParts;
  end;

var
  frmLibraries: TfrmLibraries;

implementation

uses UStrings, FSharedCtls;

{$R *.lfm}

{ ===========================================================================
  TfrmLibraries.FormCreate  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    The window only has OK (TinyCAD's has no Cancel: its changes are made as they are asked for); Upgrade is dimmed with the reason in its hint.
  =========================================================================== }
procedure TfrmLibraries.FormCreate(Sender: TObject);
begin
  OnActivate := @LibrariesActivate;
  CreateMissing := -1;
  SetButtons([fcbOK]);
  btnUpgrade.Enabled := False;
  UpdateButtons;
end;

{ ===========================================================================
  TfrmLibraries.LibrariesActivate  (procedure)
  Parameters:
    Sender: TObject - the component that raised the event
  Notes:
    Shows OK alone (the base form's handler would show OK and Cancel).
  =========================================================================== }
procedure TfrmLibraries.LibrariesActivate(Sender: TObject);
begin
  SetButtons([fcbOK]);
end;

{ ===========================================================================
  TfrmLibraries.Problem  (procedure)
  Parameters:
    const Msg: String - the message
  Notes:
    Passes a problem to the owner, or shows it when there is no owner handler.
  =========================================================================== }
procedure TfrmLibraries.Problem(const Msg: String);
begin
  if Assigned(FOnProblem) then
    FOnProblem(Msg)
  else
    MessageDlg(Caption, Msg, mtWarning, [mbOK], 0);
end;

{ ===========================================================================
  TfrmLibraries.InUse  (function)
  Parameters:
    const FileName: String - a library file
  Returns:
    Boolean - True when the owner says it is being edited
  =========================================================================== }
function TfrmLibraries.InUse(const FileName: String): Boolean;
begin
  Result := Assigned(FOnInUse) and FOnInUse(FileName);
end;

{ ===========================================================================
  TfrmLibraries.Attach  (procedure)
  Parameters:
    APanel: TfrLibraryPanel - the library panel
  Notes:
    Takes the panel whose libraries are edited and lists them.
  =========================================================================== }
procedure TfrmLibraries.Attach(APanel: TfrLibraryPanel);
begin
  FPanel := APanel;
  RefreshList;
end;

{ ===========================================================================
  TfrmLibraries.RefreshList  (procedure)
  Parameters:  none
  Notes:
    Fills both lists, sorted by name (TinyCAD's list is sorted): the symbol libraries in use and the parts libraries open in the Parts tab (by the name of their
    file). Each line remembers its library's place in the panel. Nothing is chosen afterwards, so the buttons that need a library are dimmed.
  =========================================================================== }
procedure TfrmLibraries.RefreshList;
var
  i: Integer;
begin
  lbLibs.Items.BeginUpdate;
  lbParts.Items.BeginUpdate;
  try
    lbLibs.Items.Clear;
    lbParts.Items.Clear;
    if FPanel <> nil then
    begin
      for i := 0 to FPanel.LibCount - 1 do
        lbLibs.Items.AddObject(LibraryName(FPanel.LibFileName(i)), TObject(PtrInt(i)));
      for i := 0 to FPanel.PartsLibraryCount - 1 do
        lbParts.Items.AddObject(ChangeFileExt(ExtractFileName(FPanel.PartsLibraryAt(i).FileName), ''), TObject(PtrInt(i)));
    end;
  finally
    lbLibs.Items.EndUpdate;
    lbParts.Items.EndUpdate;
  end;
  lbLibs.ItemIndex := -1;
  lbParts.ItemIndex := -1;
  UpdateButtons;
end;

{ ===========================================================================
  TfrmLibraries.ListDrawItem  (procedure)
  Parameters:
    Control: TWinControl - the list; Index: Integer - the line; ARect: TRect - where it is; State: TOwnerDrawState
  Notes:
    OnDrawItem of both lists: the picture of the list (the symbol or the parts library picture of ilDocTabs, when the image list has it) and the name.
  =========================================================================== }
procedure TfrmLibraries.ListDrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
var
  LB: TListBox;
  C: TCanvas;
  Img, X: Integer;
  IL: TCustomImageList;
begin
  LB := Control as TListBox;
  C := LB.Canvas;
  if odSelected in State then
  begin
    C.Brush.Color := clHighlight;
    C.Font.Color := clHighlightText;
  end
  else
  begin
    C.Brush.Color := LB.Color;
    C.Font.Color := clWindowText;
  end;
  C.FillRect(ARect);
  IL := frmSharedControls.ilDocTabs;
  if LB = lbParts then
    Img := LIBIMG_PARTS
  else
    Img := LIBIMG_SYMBOLS;
  X := ARect.Left + Scale96ToForm(4);
  if Img < IL.Count then
    IL.Draw(C, X, (ARect.Top + ARect.Bottom - IL.Height) div 2, Img);
  X := X + IL.Width + Scale96ToForm(6);
  C.TextOut(X, (ARect.Top + ARect.Bottom - C.TextHeight('Ag')) div 2, LB.Items[Index]);
end;

{ ===========================================================================
  TfrmLibraries.UpdateButtons  (procedure)
  Parameters:  none
  Notes:
    The buttons under each list that need a chosen library are dimmed while none is; each list's hint is the chosen file.
  =========================================================================== }
procedure TfrmLibraries.UpdateButtons;
var
  Sym, Parts: Boolean;
begin
  Sym := SelectedIndex >= 0;
  Parts := SelectedPartsIndex >= 0;
  btnRemove.Enabled := Sym;
  btnRename.Enabled := Sym;
  btnCleanup.Enabled := Sym;
  btnPartsRemove.Enabled := Parts;
  btnPartsRename.Enabled := Parts;
  btnPartsEdit.Enabled := Parts and Assigned(FOnEditParts);
  if Sym then
    lbLibs.Hint := SelectedFile
  else
    lbLibs.Hint := rsTheSymbolLibrariesInUse;
  if Parts then
    lbParts.Hint := SelectedPartsFile
  else
    lbParts.Hint := rsThePartsLibrariesInUse;
end;

{ ===========================================================================
  TfrmLibraries.SelectedIndex / SelectedPartsIndex  (functions)
  Returns:
    Integer - the symbol library chosen (its place in the panel) / the parts library chosen (its place in the Parts tab's list); -1 when none is
  =========================================================================== }
function TfrmLibraries.SelectedIndex: Integer;
begin
  if (FPanel = nil) or (lbLibs.ItemIndex < 0) then
    Result := -1
  else
    Result := PtrInt(lbLibs.Items.Objects[lbLibs.ItemIndex]);
end;

function TfrmLibraries.SelectedPartsIndex: Integer;
begin
  if (FPanel = nil) or (lbParts.ItemIndex < 0) then
    Result := -1
  else
    Result := PtrInt(lbParts.Items.Objects[lbParts.ItemIndex]);
end;

{ ===========================================================================
  TfrmLibraries.SelectedFile / SelectedPartsFile  (functions)
  Returns:
    String - the file of the symbol library / parts library chosen, '' for none
  =========================================================================== }
function TfrmLibraries.SelectedFile: String;
begin
  if SelectedIndex >= 0 then
    Result := FPanel.LibFileName(SelectedIndex)
  else
    Result := '';
end;

function TfrmLibraries.SelectedPartsFile: String;
begin
  if SelectedPartsIndex >= 0 then
    Result := FPanel.PartsLibraryAt(SelectedPartsIndex).FileName
  else
    Result := '';
end;

{ ===========================================================================
  TfrmLibraries.SelectSymbolFile / SelectPartsFile  (procedures)
  Parameters:
    const FileName: String - a library file
  Notes:
    Chooses the line of that library in its list (after the lists were filled again).
  =========================================================================== }
procedure TfrmLibraries.SelectSymbolFile(const FileName: String);
var
  i: Integer;
begin
  for i := 0 to lbLibs.Items.Count - 1 do
    if SameFileName(FPanel.LibFileName(PtrInt(lbLibs.Items.Objects[i])), FileName) then
      lbLibs.ItemIndex := i;
  UpdateButtons;
end;

procedure TfrmLibraries.SelectPartsFile(const FileName: String);
var
  i: Integer;
begin
  for i := 0 to lbParts.Items.Count - 1 do
    if SameFileName(FPanel.PartsLibraryAt(PtrInt(lbParts.Items.Objects[i])).FileName, FileName) then
      lbParts.ItemIndex := i;
  UpdateButtons;
end;

{ ===========================================================================
  TfrmLibraries.ItemCount / ItemText  (functions)
  Parameters:
    Index: Integer - position in the symbol library list
  Returns:
    how many symbol libraries the list shows; the name on a line ('' when out of range)
  =========================================================================== }
function TfrmLibraries.ItemCount: Integer;
begin
  Result := lbLibs.Items.Count;
end;

function TfrmLibraries.ItemText(Index: Integer): String;
begin
  if (Index >= 0) and (Index < lbLibs.Items.Count) then
    Result := lbLibs.Items[Index]
  else
    Result := '';
end;

{ ===========================================================================
  TfrmLibraries.SelectByName / SelectPartsByName  (functions)
  Parameters:
    const AName: String - the name
  Returns:
    Boolean - True when there was one
  Notes:
    Selects the first library of that name in the symbol / parts list, as clicking it does.
  =========================================================================== }
function TfrmLibraries.SelectByName(const AName: String): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to lbLibs.Items.Count - 1 do
    if (not Result) and SameText(lbLibs.Items[i], AName) then
    begin
      lbLibs.ItemIndex := i;
      Result := True;
    end;
  UpdateButtons;
end;

function TfrmLibraries.SelectPartsByName(const AName: String): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to lbParts.Items.Count - 1 do
    if (not Result) and SameText(lbParts.Items[i], AName) then
    begin
      lbParts.ItemIndex := i;
      Result := True;
    end;
  UpdateButtons;
end;

{ ===========================================================================
  TfrmLibraries.ListSelect  (procedure)
  Parameters:
    Sender: TObject - the list
    User: Boolean - True when the person chose
  Notes:
    A click on a list: the buttons are dimmed or not.
  =========================================================================== }
procedure TfrmLibraries.ListSelect(Sender: TObject; User: Boolean);
begin
  UpdateButtons;
end;

{ ===========================================================================
  TfrmLibraries.CheckNewName  (function)
  Parameters:
    const Old: String - the library's file
    const Nm: String - the new name typed (trimmed)
    out New_: String - the new file: the same folder and extension
  Returns:
    Boolean - True when the file can be renamed to it; False with a message (empty name, a character a file name cannot have, the library being edited, a file of
    that name there already). The same name is False without a message (nothing to do).
  =========================================================================== }
function TfrmLibraries.CheckNewName(const Old, Nm: String; out New_: String): Boolean;
begin
  Result := False;
  New_ := ExtractFilePath(Old) + Nm + ExtractFileExt(Old);
  if (Nm = '') or (LastDelimiter('\/:*?"<>|', Nm) > 0) then
    Problem(rsLibRenameBadName)
  else if InUse(Old) then
    Problem(rsLibRenameInUse)
  else if Nm = ChangeFileExt(ExtractFileName(Old), '') then
    Result := False       { (the same name: nothing to do) }
  else if (not SameFileName(Old, New_)) and FileExists(New_) then
    Problem(Format(rsLibRenameExists, [New_]))
  else
    Result := True;
end;

{ ===========================================================================
  Symbol libraries
  =========================================================================== }

{ ===========================================================================
  TfrmLibraries.AddFiles  (procedure)
  Parameters:
    Files: TStrings - paths of the files chosen
  Notes:
    TinyCAD's OnAdd: each file is checked and, if it is a library not in use already, added to the libraries in use. A file that is not a library gives a message
    and the others go on. A library that is already in use is left as it is.
  =========================================================================== }
procedure TfrmLibraries.AddFiles(Files: TStrings);
var
  i: Integer;
  Err: String;
begin
  if FPanel <> nil then
  begin
    for i := 0 to Files.Count - 1 do
    begin
      if FPanel.IndexOfFile(Files[i]) >= 0 then
        Continue;
      if not LibraryCheck(Files[i], Err) then
      begin
        Problem(Err);
        Continue;
      end;
      try
        FPanel.OpenLibrary(Files[i]);
      except
        on E: Exception do
          Problem(Format(rsCannotOpenLibrary2, [Files[i], E.Message]));
      end;
    end;
    RefreshList;
  end;
end;

{ ===========================================================================
  TfrmLibraries.AddClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Add (symbol libraries): asks for one or more .TCLib files and adds them.
  =========================================================================== }
procedure TfrmLibraries.AddClick(Sender: TObject);
begin
  if frmSharedControls.dlgLibAdd.Execute then
    AddFiles(frmSharedControls.dlgLibAdd.Files);
end;

{ ===========================================================================
  TfrmLibraries.NewLibrary  (function)
  Parameters:
    const Chosen: String - text
  Returns:
    Boolean - True when the library was made and added
  Notes:
    TinyCAD's OnNew: an empty library file (.TCLib) is made and added to the libraries in use. A file that is there already is not touched and a message says so.
  =========================================================================== }
function TfrmLibraries.NewLibrary(const Chosen: String): Boolean;
var
  F, Err: String;
begin
  Result := False;
  if FPanel <> nil then
  begin
    F := ExpandFileName(LibraryNewFileName(Chosen));
    if not LibraryCreate(F, Err) then
      Problem(Err)
    else
    begin
      try
        FPanel.OpenLibrary(F);
        Result := True;
      except
        on E: Exception do
          Problem(Format(rsCannotOpenLibrary2, [F, E.Message]));
      end;
      RefreshList;
    end;
  end;
end;

{ ===========================================================================
  TfrmLibraries.NewClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    New (symbol libraries): asks for the name of the library file and makes it.
  =========================================================================== }
procedure TfrmLibraries.NewClick(Sender: TObject);
begin
  if frmSharedControls.dlgLibNew.Execute then
    NewLibrary(frmSharedControls.dlgLibNew.FileName);
end;

{ ===========================================================================
  TfrmLibraries.RemoveSelected  (procedure)
  Parameters:  none
  Notes:
    TinyCAD's OnRemove: takes the chosen symbol library out of the libraries in use (the file is not deleted), unless it is in use, which gives IDS_NODELETE and
    changes nothing.
  =========================================================================== }
procedure TfrmLibraries.RemoveSelected;
var
  I: Integer;
begin
  I := SelectedIndex;
  if I >= 0 then
  begin
    if InUse(FPanel.LibFileName(I)) then
      Problem(MSG_LIB_NODELETE)
    else
    begin
      FPanel.CloseLibrary(I);
      RefreshList;
    end;
  end;
end;

{ ===========================================================================
  TfrmLibraries.RemoveClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Remove (symbol libraries).
  =========================================================================== }
procedure TfrmLibraries.RemoveClick(Sender: TObject);
begin
  RemoveSelected;
end;

{ ===========================================================================
  TfrmLibraries.RenameSelected  (function)
  Parameters:
    const NewName: String - the new name of the library (the file's name without folder and extension)
  Returns:
    Boolean - True when the file was renamed (the library stays in use under its new name and stays chosen); False with a message (CheckNewName)
  Notes:
    The library is closed, its file renamed in its folder (keeping the extension) and opened again.
  =========================================================================== }
function TfrmLibraries.RenameSelected(const NewName: String): Boolean;
var
  I: Integer;
  Old, New_: String;
begin
  Result := False;
  I := SelectedIndex;
  if I >= 0 then
  begin
    Old := FPanel.LibFileName(I);
    if CheckNewName(Old, Trim(NewName), New_) then
    begin
      FPanel.CloseLibrary(I);
      Result := RenameFile(Old, New_);
      if not Result then
      begin
        Problem(Format(rsLibRenameFailed, [Old]));
        New_ := Old;
      end;
      try
        FPanel.OpenLibrary(New_);
      except
        on E: Exception do
          Problem(Format(rsCannotOpenLibrary2, [New_, E.Message]));
      end;
      RefreshList;
      SelectSymbolFile(New_);
    end;
  end;
end;

{ ===========================================================================
  TfrmLibraries.RenameClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Rename (symbol libraries): asks for the new name (the old one to start with) and renames.
  =========================================================================== }
procedure TfrmLibraries.RenameClick(Sender: TObject);
var
  S: String;
begin
  S := ChangeFileExt(ExtractFileName(SelectedFile), '');
  if (S <> '') and InputQuery(rsLibRenameTitle, rsLibRenamePrompt, S) then
    RenameSelected(S);
end;

{ ===========================================================================
  TfrmLibraries.CleanupSelected  (procedure)
  Parameters:  none
  Notes:
    TinyCAD's OnCleanup: compacts the chosen symbol library's file, unless it is in use, which gives IDS_NOCLEANUP. The selection stays.
  =========================================================================== }
procedure TfrmLibraries.CleanupSelected;
var
  I: Integer;
  Err: String;
begin
  I := SelectedIndex;
  if I >= 0 then
  begin
    if InUse(FPanel.LibFileName(I)) then
      Problem(MSG_LIB_NOCLEANUP)
    else if not LibraryCleanup(FPanel.LibAt(I), Err) then
      Problem(Err);
  end;
end;

{ ===========================================================================
  TfrmLibraries.CleanupClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Cleanup.
  =========================================================================== }
procedure TfrmLibraries.CleanupClick(Sender: TObject);
begin
  CleanupSelected;
end;

{ ===========================================================================
  Parts libraries
  =========================================================================== }

{ ===========================================================================
  TfrmLibraries.AddPartsFile  (function)
  Parameters:
    const FileName: String - a .TCParts file
  Returns:
    Boolean - True when it is open in the Parts tab afterwards (it was already, or it opened, or it was not there and was made); False with a message,
    or when the person did not want a missing file made
  =========================================================================== }
function TfrmLibraries.AddPartsFile(const FileName: String): Boolean;
var
  Make: Boolean;
begin
  Result := False;
  if FPanel <> nil then
  begin
    Result := FPanel.PartsLibraryOfFile(FileName) <> nil;
    if (not Result) and not FileExists(FileName) then
    begin
      { a name typed in the Add dialog that is not a file yet: the person may want a new parts library (New... makes one); ask, rather than failing }
      if CreateMissing < 0 then
        Make := MessageDlg(Caption, Format(rsPartsFileMissingMake, [FileName]), mtConfirmation, [mbYes, mbNo], 0) = mrYes
      else
        Make := CreateMissing = 1;
      if Make then
        Result := NewPartsLibrary(FileName);
    end
    else if not Result then
    begin
      Result := FPanel.OpenPartsFile(FileName);
      if not Result then
        Problem(Format(rsCannotOpenLibrary2, [FileName, FPanel.PartsError]));
    end;
    RefreshList;
    SelectPartsFile(FileName);
  end;
end;

{ ===========================================================================
  TfrmLibraries.PartsAddClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Add (parts libraries): asks for a .TCParts file (the Parts tab's open dialog) and opens it in the Parts tab.
  =========================================================================== }
procedure TfrmLibraries.PartsAddClick(Sender: TObject);
begin
  if (FPanel <> nil) and FPanel.dlgPartsOpen.Execute then
    AddPartsFile(FPanel.dlgPartsOpen.FileName);
end;

{ ===========================================================================
  TfrmLibraries.NewPartsLibrary  (function)
  Parameters:
    const FileName: String - where the new parts library goes
  Returns:
    Boolean - True when it was made and is open in the Parts tab; False with a message
  =========================================================================== }
function TfrmLibraries.NewPartsLibrary(const FileName: String): Boolean;
begin
  Result := False;
  if FPanel <> nil then
  begin
    Result := FPanel.NewPartsFile(FileName);
    if not Result then
      Problem(FPanel.PartsError);
    RefreshList;
    SelectPartsFile(FileName);
  end;
end;

{ ===========================================================================
  TfrmLibraries.PartsNewClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    New (parts libraries): asks where to save it (the Parts tab's save dialog; an existing file is replaced only after the person agreed there) and makes it.
  =========================================================================== }
procedure TfrmLibraries.PartsNewClick(Sender: TObject);
begin
  if (FPanel <> nil) and FPanel.dlgPartsNew.Execute then
    NewPartsLibrary(FPanel.dlgPartsNew.FileName);
end;

{ ===========================================================================
  TfrmLibraries.RemoveSelectedParts  (procedure)
  Parameters:  none
  Notes:
    Closes the chosen parts library in the Parts tab (the file is kept), unless it is being edited (IDS_NODELETE).
  =========================================================================== }
procedure TfrmLibraries.RemoveSelectedParts;
var
  P: Integer;
begin
  P := SelectedPartsIndex;
  if P >= 0 then
  begin
    if InUse(SelectedPartsFile) then
      Problem(MSG_LIB_NODELETE)
    else
    begin
      FPanel.ActivatePartsLibrary(P);
      FPanel.ClosePartsFile;
      RefreshList;
    end;
  end;
end;

{ ===========================================================================
  TfrmLibraries.PartsRemoveClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Remove (parts libraries).
  =========================================================================== }
procedure TfrmLibraries.PartsRemoveClick(Sender: TObject);
begin
  RemoveSelectedParts;
end;

{ ===========================================================================
  TfrmLibraries.RenameSelectedParts  (function)
  Parameters:
    const NewName: String - the new name (the file's name without folder and extension)
  Returns:
    Boolean - True when the file was renamed; False with a message (CheckNewName)
  Notes:
    The library is closed in the Parts tab, its file renamed in its folder, its own name (the one the Parts tab's drop-down shows; the parts library editor can
    change it again) set to the new name through a connection of its own (the Parts tab reads the file only), and it is opened again. The recent list names the
    new file instead of the old one.
  =========================================================================== }
function TfrmLibraries.RenameSelectedParts(const NewName: String): Boolean;
var
  P, k: Integer;
  Old, New_, Nm: String;
  PL: TPartsLibrary;
  Recent: TStringList;
begin
  Result := False;
  P := SelectedPartsIndex;
  if P >= 0 then
  begin
    Old := SelectedPartsFile;
    Nm := Trim(NewName);
    if CheckNewName(Old, Nm, New_) then
    begin
      Recent := TStringList.Create;
      try
        Recent.Delimiter := '|';
        Recent.StrictDelimiter := True;
        Recent.DelimitedText := FPanel.RecentFilesText;
        FPanel.ActivatePartsLibrary(P);
        FPanel.ClosePartsFile;
        Result := RenameFile(Old, New_);
        if not Result then
        begin
          Problem(Format(rsLibRenameFailed, [Old]));
          New_ := Old;
        end
        else
        begin
          for k := Recent.Count - 1 downto 0 do
            if SameFileName(Recent[k], Old) then
              Recent.Delete(k);
          FPanel.SetRecentFiles(Recent.DelimitedText);
          PL := TPartsLibrary.Create;
          try
            try
              PL.OpenForEdit(New_);
              PL.SetLibraryInfo(Nm, PL.LibraryDescription, PL.LibraryAuthor);
            except
              on E: Exception do
                Problem(E.Message);
            end;
          finally
            PL.Free;
          end;
        end;
        if not FPanel.OpenPartsFile(New_) then
          Problem(Format(rsCannotOpenLibrary2, [New_, FPanel.PartsError]));
      finally
        Recent.Free;
      end;
      RefreshList;
      SelectPartsFile(New_);
    end;
  end;
end;

{ ===========================================================================
  TfrmLibraries.PartsRenameClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Rename (parts libraries): asks for the new name (the old one to start with) and renames.
  =========================================================================== }
procedure TfrmLibraries.PartsRenameClick(Sender: TObject);
var
  S: String;
begin
  S := ChangeFileExt(ExtractFileName(SelectedPartsFile), '');
  if (S <> '') and InputQuery(rsLibRenameTitle, rsLibRenamePrompt, S) then
    RenameSelectedParts(S);
end;

{ ===========================================================================
  TfrmLibraries.PartsEditClick  (procedure)
  Parameters:
    Sender: TObject - the button
  Notes:
    Edit (parts libraries): the owner opens the parts library editor for the chosen one, and the dialog closes so the editor is seen.
  =========================================================================== }
procedure TfrmLibraries.PartsEditClick(Sender: TObject);
begin
  if (SelectedPartsIndex >= 0) and Assigned(FOnEditParts) then
  begin
    FOnEditParts(SelectedPartsFile);
    ModalResult := mrOK;
  end;
end;

end.
