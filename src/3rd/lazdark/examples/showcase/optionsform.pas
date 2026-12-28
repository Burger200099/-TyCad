{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit OptionsForm;

{$mode objfpc}{$H+}

interface

uses Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ComCtrls, Grids, Buttons,
  ExtCtrls, Menus, CheckLst, Spin, ColorBox, Dialogs, LCLType, LazDark, LazDarkComponent;

type
  TAppearanceSnapshot = record
    Mode: TDarkMode;
    Renderer: TDarkRenderer;
    Families: TNativeControls;
    Options: TDarkOptions;
    Corners: TDarkCorners;
    Border, Caption, Text: TColor;
    Windows10, Teal: Boolean;
  end;

  TOptionsWindow = class(TForm)
    ProjectPage: TTabSheet;
    ProjectTools, ProjectSummary: TPanel;
    StageTree: TTreeView;
    ProjectSplit: TSplitter;
    Chapters: TStringGrid;
    SearchBox: TEdit;
    ClearSearch: TSpeedButton;
    NewChapter: TBitBtn;
    EditChapter: TButton;
    Totals: TLabel;
    Completion: TProgressBar;
    CompareMenu, CaptureItem, SwapItem: TMenuItem;
    DialogPage: TTabSheet;
    TaskGroup, MessageGroup, PickerGroup: TGroupBox;
    InfoTaskButton, WarningTaskButton, ErrorTaskButton, ExportTaskButton: TButton;
    InfoMessageButton, WarningMessageButton, ErrorMessageButton, ConfirmMessageButton: TButton;
    OpenButton, SaveButton, FolderButton, FontButton, ColorButton: TButton;
    InfoTask, WarningTask, ErrorTask, ExportTask: TTaskDialog;
    OpenDialog: TOpenDialog;
    SaveDialog: TSaveDialog;
    FolderDialog: TSelectDirectoryDialog;
    FontDialog: TFontDialog;
    ColorDialog: TColorDialog;
    TabAccent, GrayTabs, EditAccent, RoundedTools: TCheckBox;
    FlatBevels, BoldMark, OriginalColors, DoneBox: TCheckBox;
    DisabledBox, HideDivider, MatchMenu, NoFill: TCheckBox;
    MainCustom, PopupCustom, Compatibility, TealText: TCheckBox;
    ControlHint, BarHint, MenuState, MenuHint: TLabel;
    NativeHint, ActiveStylesLabel, CornerLabel, BorderLabel: TLabel;
    CaptionLabel, TextLabel, FrameHint, PropertyLabel: TLabel;
    CodeHint, ModeLabel, PresetLabel: TLabel;
    RendererLabel: TLabel;
    FocusButton, PopupButton, ClearOverrides, SampleButton: TButton;
    RestoreColors, CopyButton, ResetButton: TButton;
    DetailGroup, EditorGroup, BarGroup, MenuGroup: TGroupBox;
    NativeGroup, SampleGroup, WindowGroup, InspectorGroup: TGroupBox;
    SystemGroup: TGroupBox;
    BoldTool, ItalicTool, ClearTool: TToolButton;
    Tools: TToolBar;
    TitleEdit, SampleEdit: TEdit;
    DraftRadio, FinalRadio: TRadioButton;
    Editor, CodeMemo: TMemo;
    DocumentTab, OutlineTab, HistoryTab, ControlPage: TTabSheet;
    BarsPage, RenderPage, WindowPage, CodePage: TTabSheet;
    Outline, History, MenuList: TListBox;
    EditorTabs, Pages: TPageControl;
    EditorFrame, InspectorSample: TPanel;
    NativeList: TCheckListBox;
    Quantity: TSpinEdit;
    SampleCombo, CornerBox, ModeBox, PresetBox: TComboBox;
    RendererBox: TComboBox;
    Report: TListView;
    ScrollSample: TScrollBar;
    BorderBox, CaptionBox, TextBox: TColorBox;
    Status: TStatusBar;
    MainSort, MainFirst, MainLast, MainGo: TMenuItem;
    MainSep, MainPrint, PreviewMenu, PopupSort: TMenuItem;
    PopupFirst, PopupLast, PopupGo, PopupSep: TMenuItem;
    PopupPrint: TMenuItem;
    MainMenu: TMainMenu;
    ContextMenu: TPopupMenu;
    procedure FormCreate(Sender: TObject);
    procedure CompareClick(Sender: TObject);
    procedure ChapterClick(Sender: TObject);
    procedure StageChange(Sender: TObject; Node: TTreeNode);
    procedure FilterChange(Sender: TObject);
    procedure ClearSearchClick(Sender: TObject);
    procedure DialogClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure ChangeSettings(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure RestoreFrame(Sender: TObject);
    procedure FormatClick(Sender: TObject);
    procedure FocusEditor(Sender: TObject);
    procedure OpenPopup(Sender: TObject);
    procedure SortClick(Sender: TObject);
    procedure Navigate(Sender: TObject);
    procedure AddRow(Sender: TObject);
    procedure ScrollChange(Sender: TObject);
    procedure CopyClick(Sender: TObject);
  private
    FBusy: Boolean;
    FRemembered: TAppearanceSnapshot;
    FRows: array of Integer;
    FDetails: array of record
      Percent: Integer;
      Notes: string;
    end;
    FChecks: array[TDarkOption] of TCheckBox;
    FOptions: TDarkOptions;
    FFamilies: TNativeControls;
    procedure RefreshProject(SelectIndex: Integer = -1);
    procedure ApplySettings(Sender: TObject);
    procedure RefreshPreview;
    procedure UpdateCode;
    procedure AppendChapter(const ATitle, Stage: string; PageCount: Integer);
  end;

var
  OptionsWindow: TOptionsWindow;

implementation

uses Math, TypInfo, Clipbrd, LazUTF8, ChapterForm, LazDarkControls, LazDarkNative;

{$R *.lfm}

procedure TOptionsWindow.FormCreate(Sender: TObject);
const
  Topics: array[0..11] of string = ('Getting started', 'Installation', 'First project',
    'Navigation', 'Editing', 'Keyboard shortcuts', 'Accessibility', 'Themes',
    'Sharing', 'Export formats', 'Troubleshooting', 'Reference');
var
  I: Integer;
  Root: TTreeNode;
begin
  FChecks[doTabAccent] := TabAccent;
  FChecks[doEditAccent] := EditAccent;
  FChecks[doRoundedTools] := RoundedTools;
  FChecks[doFlatBevels] := FlatBevels;
  FChecks[doOriginalColors] := OriginalColors;
  FChecks[doHideMenuDivider] := HideDivider;
  FChecks[doMatchMenuBar] := MatchMenu;
  FChecks[doNoStatusBarFill] := NoFill;
  FChecks[doBoldCheckBoxMark] := BoldMark;
  FChecks[doCustomMainMenus] := MainCustom;
  FChecks[doCustomContextMenus] := PopupCustom;
  FChecks[doLightGrayTabs] := GrayTabs;
  MenuList.ItemIndex := 0;
  SampleCombo.ItemIndex := 0;
  for I := 0 to High(Topics) do
  begin
    AppendChapter(Topics[I], 'Final', 2 + I mod 9);
    AppendChapter(Topics[I] + ' examples', 'Review', 3 + I mod 5);
    AppendChapter(Topics[I] + ' exercises', 'Draft', 2 + I mod 4);
  end;
  Root := StageTree.Items.Add(nil, 'All chapters');
  for I := 0 to SampleCombo.Items.Count - 1 do
    StageTree.Items.AddChild(Root, SampleCombo.Items[I]);
  Root.Expand(False);
  StageTree.Selected := Root;
  RefreshProject;
  ResetClick(nil);
end;

procedure TOptionsWindow.CompareClick(Sender: TObject);
var
  Saved: TAppearanceSnapshot;
  Option: TDarkOption;
  Family: TNativeControl;
begin
  Saved := FRemembered;
  FRemembered.Mode := TDarkMode(ModeBox.ItemIndex);
  FRemembered.Renderer := TDarkRenderer(RendererBox.ItemIndex);
  FRemembered.Families := FFamilies;
  FRemembered.Options := FOptions;
  FRemembered.Corners := TDarkCorners(CornerBox.ItemIndex);
  FRemembered.Border := BorderBox.Selected;
  FRemembered.Caption := CaptionBox.Selected;
  FRemembered.Text := TextBox.Selected;
  FRemembered.Windows10 := Compatibility.Checked;
  FRemembered.Teal := TealText.Checked;
  if Sender = CaptureItem then
  begin
    SwapItem.Enabled := True;
    Status.SimpleText := 'Settings remembered. Change the appearance, then press F7 to compare.';
    Exit;
  end;
  FBusy := True;
  try
    ModeBox.ItemIndex := Ord(Saved.Mode);
    RendererBox.ItemIndex := Ord(Saved.Renderer);
    for Option in TDarkOption do
      FChecks[Option].Checked := Option in Saved.Options;
    for Family in TNativeControl do
      NativeList.Checked[Ord(Family)] := Family in Saved.Families;
    CornerBox.ItemIndex := Ord(Saved.Corners);
    BorderBox.Selected := Saved.Border;
    CaptionBox.Selected := Saved.Caption;
    TextBox.Selected := Saved.Text;
    Compatibility.Checked := Saved.Windows10;
    TealText.Checked := Saved.Teal;
  finally
    FBusy := False;
  end;
  ChangeSettings(nil);
end;

procedure TOptionsWindow.RefreshProject(SelectIndex: Integer);
var
  I, N, SheetCount, TotalProgress, SelectedRow: Integer;
  Query, Stage: string;
  Item: TListItem;
begin
  if csLoading in ComponentState then Exit;
  Query := UTF8LowerCase(Trim(SearchBox.Text));
  Stage := '';
  if Assigned(StageTree.Selected) and (StageTree.Selected.Level > 0) then
    Stage := StageTree.Selected.Text;
  N := 0;
  SheetCount := 0;
  TotalProgress := 0;
  SelectedRow := 1;
  SetLength(FRows, Report.Items.Count);
  for I := 0 to Report.Items.Count - 1 do
  begin
    Item := Report.Items[I];
    if (Stage <> '') and (Stage <> Item.SubItems[1]) then Continue;
    if (Query <> '') and (Pos(Query, UTF8LowerCase(Item.Caption)) = 0) then Continue;
    FRows[N] := I;
    Inc(N);
    if SelectIndex = I then SelectedRow := N;
    Inc(SheetCount, StrToInt(Item.SubItems[0]));
    Inc(TotalProgress, FDetails[I].Percent);
  end;
  SetLength(FRows, N);
  Chapters.BeginUpdate;
  try
    Chapters.RowCount := Max(2, N + 1);
    if N = 0 then
    begin
      for I := 0 to Chapters.ColCount - 1 do Chapters.Cells[I, 1] := '';
      Chapters.Cells[0, 1] := 'No matching chapters';
    end;
    for I := 0 to N - 1 do
    begin
      Item := Report.Items[FRows[I]];
      Chapters.Cells[0, I+1] := Item.Caption;
      Chapters.Cells[1, I+1] := Item.SubItems[0];
      Chapters.Cells[2, I+1] := Item.SubItems[1];
      Chapters.Cells[3, I+1] := IntToStr(FDetails[FRows[I]].Percent) + '%';
    end;
    Chapters.Row := SelectedRow;
  finally
    Chapters.EndUpdate;
  end;
  EditChapter.Enabled := N > 0;
  Completion.Position := Round(TotalProgress / Max(1, N));
  Totals.Caption := Format('Chapters: %d of %d     Pages: %d     Progress: %d%%',
    [N, Report.Items.Count, SheetCount, Completion.Position]);
end;

procedure TOptionsWindow.StageChange(Sender: TObject; Node: TTreeNode);
begin
  RefreshProject;
end;

procedure TOptionsWindow.FilterChange(Sender: TObject);
begin
  RefreshProject;
end;

procedure TOptionsWindow.ClearSearchClick(Sender: TObject);
begin
  SearchBox.Clear;
  StageTree.Selected := StageTree.Items[0];
end;

procedure TOptionsWindow.ChapterClick(Sender: TObject);
var
  Dialog: TChapterWindow;
  I: Integer;
  Item: TListItem;
begin
  if (Sender <> NewChapter) and (Length(FRows) = 0) then Exit;
  Dialog := TChapterWindow.Create(Self);
  try
    if Sender = NewChapter then
    begin
      Dialog.Caption := 'New chapter';
      I := Report.Items.Count;
    end
    else
    begin
      I := FRows[Chapters.Row - 1];
      Item := Report.Items[I];
      Dialog.ChapterName.Text := Item.Caption;
      Dialog.PageCount.Value := StrToInt(Item.SubItems[0]);
      Dialog.Progress.Position := FDetails[I].Percent;
      Dialog.Notes.Text := FDetails[I].Notes;
    end;
    if Dialog.ShowModal <> mrOK then Exit;
    if Sender = NewChapter then
      AppendChapter(Trim(Dialog.ChapterName.Text), ChapterStage(Dialog.Progress.Position),
        Dialog.PageCount.Value)
    else
    begin
      Item := Report.Items[I];
      Item.Caption := Trim(Dialog.ChapterName.Text);
      Item.SubItems[0] := IntToStr(Dialog.PageCount.Value);
      Item.SubItems[1] := ChapterStage(Dialog.Progress.Position);
    end;
    FDetails[I].Percent := Dialog.Progress.Position;
    FDetails[I].Notes := Dialog.Notes.Text;
    if Sender = NewChapter then ClearSearchClick(nil);
    RefreshProject(I);
    RefreshPreview;
  finally
    Dialog.Free;
  end;
end;

procedure TOptionsWindow.DialogClick(Sender: TObject);
var
  I, PageTotal: Integer;
begin
  if Sender = InfoTaskButton then
  begin
    PageTotal := 0;
    for I := 0 to Report.Items.Count - 1 do
      Inc(PageTotal, StrToInt(Report.Items[I].SubItems[0]));
    InfoTask.Text := Format('%d chapters in Release notes.pdf.', [Report.Items.Count]);
    InfoTask.ExpandedText := 'Format: PDF' + LineEnding + 'Pages: ' + IntToStr(PageTotal);
    InfoTask.Execute;
  end
  else if Sender = WarningTaskButton then WarningTask.Execute
  else if Sender = ErrorTaskButton then ErrorTask.Execute
  else if Sender = ExportTaskButton then ExportTask.Execute
  else if Sender = InfoMessageButton then
    Application.MessageBox('Export complete.', 'Export', MB_OK or MB_ICONINFORMATION)
  else if Sender = WarningMessageButton then
    Application.MessageBox('Replace the existing file?', 'Save as', MB_OKCANCEL or MB_ICONWARNING)
  else if Sender = ErrorMessageButton then
    Application.MessageBox('The file is in use.', 'Export', MB_RETRYCANCEL or MB_ICONERROR)
  else if Sender = ConfirmMessageButton then
    Application.MessageBox('Save changes before closing?', 'Release notes', MB_YESNOCANCEL)
  else if Sender = OpenButton then OpenDialog.Execute
  else if Sender = SaveButton then SaveDialog.Execute
  else if Sender = FolderButton then FolderDialog.Execute
  else if Sender = FontButton then FontDialog.Execute
  else if Sender = ColorButton then ColorDialog.Execute;
end;

procedure TOptionsWindow.ResetClick(Sender: TObject);
begin
  FBusy := True;
  try
    ModeBox.ItemIndex := Ord(dmDark);
    PresetBox.ItemIndex := 0;
    RendererBox.ItemIndex := Ord(drDefault);
    Compatibility.Checked := True;
    TealText.Checked := True;
    RestoreFrame(nil);
  finally
    FBusy := False;
  end;
  ChangeSettings(PresetBox);
end;

procedure TOptionsWindow.RestoreFrame(Sender: TObject);
var
  WasBusy: Boolean;
begin
  WasBusy := FBusy;
  FBusy := True;
  try
    CornerBox.ItemIndex := Ord(dcSystem);
    BorderBox.Selected := clDefault;
    CaptionBox.Selected := clDefault;
    TextBox.Selected := clDefault;
  finally
    FBusy := WasBusy;
  end;
  ChangeSettings(Sender);
end;

procedure TOptionsWindow.ClearClick(Sender: TObject);
begin
  PresetBox.ItemIndex := 2;
  ChangeSettings(PresetBox);
end;

procedure TOptionsWindow.ChangeSettings(Sender: TObject);
begin
  if FBusy or (csLoading in ComponentState) or (FChecks[doTabAccent] = nil) then Exit;
  FBusy := True;
  try
    ApplySettings(Sender);
    RefreshPreview;
    UpdateCode;
  finally
    FBusy := False;
  end;
end;

procedure TOptionsWindow.ApplySettings(Sender: TObject);
var
  Option: TDarkOption;
  Family: TNativeControl;
begin
  if (Sender = PresetBox) and (PresetBox.ItemIndex in [0..2]) then
  begin
    case PresetBox.ItemIndex of
      0: FOptions := WindowsOptions;
      1: FOptions := ClassicOptions;
      2: FOptions := [];
    end;
    for Option in TDarkOption do
      FChecks[Option].Checked := Option in FOptions;
  end
  else
  begin
    FOptions := [];
    for Option in TDarkOption do
      if FChecks[Option].Checked then Include(FOptions, Option);
  end;
  if FOptions = WindowsOptions then PresetBox.ItemIndex := 0
  else if FOptions = ClassicOptions then PresetBox.ItemIndex := 1
  else if FOptions = [] then PresetBox.ItemIndex := 2
  else PresetBox.ItemIndex := 3;

  if Sender = NativeList then RendererBox.ItemIndex := Ord(drCustom);
  FFamilies := [];
  for Family in TNativeControl do
    if NativeList.Checked[Ord(Family)] then Include(FFamilies, Family);
  FFamilies := RendererControls(TDarkRenderer(RendererBox.ItemIndex), FFamilies);
  for Family in TNativeControl do
    NativeList.Checked[Ord(Family)] := Family in FFamilies;

  LazDark.SetTealInspectorText(TealText.Checked);
  LazDark.Initialize(TDarkMode(ModeBox.ItemIndex), FFamilies, FOptions, Compatibility.Checked);
  LazDark.SetDarkFrame(TDarkCorners(CornerBox.ItemIndex), BorderBox.Selected,
    CaptionBox.Selected, TextBox.Selected);
end;

procedure TOptionsWindow.RefreshPreview;
var
  Styles: TWindowStyles;

  function StyleName(Style: TWindowStyle; Overridden: Boolean = False): string;
  begin
    if not LazDark.IsDark then Result := 'system'
    else if Overridden then Result := 'custom'
    else if Style in Styles then Result := 'native'
    else Result := 'fallback';
  end;

  function MenuStyle(Custom: Boolean): string;
  begin
    if not LazDark.IsDark then Result := 'system'
    else if Custom then Result := 'LazDark'
    else if NativePopupMenus then Result := 'native'
    else Result := 'LazDark fallback';
  end;

begin
  if not LazDark.IsSupported then Status.SimpleText := 'Dark rendering unavailable'
  else if LazDark.IsDark then Status.SimpleText := 'Dark mode'
  else Status.SimpleText := 'Light mode';
  Status.SimpleText := Status.SimpleText + '    |    ' + PresetBox.Text + '    |    ' +
    RendererBox.Text + '    |    ' + IntToStr(Report.Items.Count) + ' chapters';

  if not LazDark.IsDark then
    ControlHint.Caption := 'Choose Dark to preview LazDark styling. Windows high contrast takes priority.'
  else if GrayTabs.Checked then
    ControlHint.Caption := 'Light gray tabs hide the accent. Clear Light gray tabs to compare accent lines.'
  else
    ControlHint.Caption := 'Hover over Bold, focus the editor or switch document tabs. Compare the inner and outer edges of the editor frame.';

  MenuState.Caption := 'Preview menu: ' + MenuStyle(MainCustom.Checked) + LineEnding +
    'Right-click menu: ' + MenuStyle(PopupCustom.Checked);
  Styles := NativeStyles;
  ActiveStylesLabel.Caption :=
    'Buttons: ' + StyleName(wsButton) + '     Toolbar: ' + StyleName(wsToolBar, RoundedTools.Checked) +
    '     Edits: ' + StyleName(wsEdit, EditAccent.Checked) + LineEnding +
    'Dropdowns: ' + StyleName(wsCombo) + '     Lists: ' + StyleName(wsListBox) +
    '     Headers: ' + StyleName(wsHeader) + LineEnding +
    'Tabs: ' + StyleName(wsTab, GrayTabs.Checked or TabAccent.Checked) +
    '     Status bar: ' + StyleName(wsStatus, NoFill.Checked) + LineEnding +
    'Scroll bars: ' + StyleName(wsScrollBar) + '     Spin buttons: ' + StyleName(wsUpDown);
  NativeHint.Caption := 'Checks request native styles. Windows may fall back to another style. ' +
    'Tab styles, edit accents, rounded tools and transparent status bars can override requests.' +
    LineEnding + LineEnding + 'Clear visual overrides to compare renderers with the same controls.';

  InspectorSample.Font.Color := InspectorTextColor(clMaroon, ColorToRGB(clWindow));
end;

procedure TOptionsWindow.UpdateCode;
var
  Option: TDarkOption;
  Family: TNativeControl;
  NativeSet, OptionSet: string;

  procedure AppendName(var Names: string; const AName: string);
  begin
    if Names <> '' then Names := Names + ',' + LineEnding + '    ';
    Names := Names + AName;
  end;

  function ColorValue(Box: TColorBox): string;
  begin
    if Box.Selected = clDefault then Result := 'Graphics.clDefault'
    else Result := '$' + IntToHex(ColorToRGB(Box.Selected), 6);
  end;

begin
  NativeSet := '';
  OptionSet := '';
  for Family in TNativeControl do
    if Family in FFamilies then
      AppendName(NativeSet, GetEnumName(TypeInfo(TNativeControl), Ord(Family)));
  for Option in TDarkOption do
    if Option in FOptions then
      AppendName(OptionSet, GetEnumName(TypeInfo(TDarkOption), Ord(Option)));
  CodeMemo.Lines.BeginUpdate;
  try
    CodeMemo.Clear;
    CodeMemo.Lines.Add('LazDark.Initialize(');
    CodeMemo.Lines.Add('  ' + GetEnumName(TypeInfo(TDarkMode), ModeBox.ItemIndex) + ',');
    CodeMemo.Lines.Add('  [' + NativeSet + '],');
    CodeMemo.Lines.Add('  [' + OptionSet + '],');
    CodeMemo.Lines.Add('  ' + BoolToStr(Compatibility.Checked, True) + ');');
    CodeMemo.Lines.Add('LazDark.SetTealInspectorText(' + BoolToStr(TealText.Checked, True) + ');');
    CodeMemo.Lines.Add('LazDark.SetDarkFrame(' + GetEnumName(TypeInfo(TDarkCorners), CornerBox.ItemIndex) +
      ', ' + ColorValue(BorderBox) + ', ' + ColorValue(CaptionBox) + ', ' + ColorValue(TextBox) + ');');
  finally
    CodeMemo.Lines.EndUpdate;
  end;
  CodeMemo.SelStart := 0;
  CopyButton.Caption := 'Copy Pascal code';
end;

procedure TOptionsWindow.CopyClick(Sender: TObject);
begin
  Clipboard.AsText := CodeMemo.Text;
  CopyButton.Caption := 'Copied';
end;

procedure TOptionsWindow.FocusEditor(Sender: TObject);
begin
  EditorTabs.ActivePage := DocumentTab;
  Editor.SetFocus;
end;

procedure TOptionsWindow.FormatClick(Sender: TObject);
var
  Styles: TFontStyles;
begin
  if Sender = ClearTool then
  begin
    BoldTool.Down := False;
    ItalicTool.Down := False;
  end;
  Styles := [];
  if BoldTool.Down then Include(Styles, fsBold);
  if ItalicTool.Down then Include(Styles, fsItalic);
  Editor.Font.Style := Styles;
  FocusEditor(nil);
end;

procedure TOptionsWindow.OpenPopup(Sender: TObject);
var
  P: TPoint;
begin
  P := PopupButton.ClientToScreen(Point(0, PopupButton.Height));
  ContextMenu.PopUp(P.X, P.Y);
end;

procedure TOptionsWindow.SortClick(Sender: TObject);
var
  I: Integer;
  Saved: TStringList;
begin
  Pages.ActivePage := BarsPage;
  if not MenuList.Sorted then
  begin
    Saved := TStringList.Create;
    try
      Saved.Assign(MenuList.Items);
      MenuList.Sorted := True;
      MenuList.Items.Assign(Saved);
    finally
      Saved.Free;
    end;
  end
  else
  begin
    MenuList.Sorted := False;
    for I := 0 to MenuList.Items.Count div 2 - 1 do
      MenuList.Items.Exchange(I, MenuList.Items.Count - 1 - I);
  end;
  MainSort.Checked := MenuList.Sorted;
  PopupSort.Checked := MenuList.Sorted;
end;

procedure TOptionsWindow.Navigate(Sender: TObject);
begin
  Pages.ActivePage := BarsPage;
  if (Sender = MainFirst) or (Sender = PopupFirst) then MenuList.ItemIndex := 0
  else MenuList.ItemIndex := MenuList.Items.Count - 1;
  MenuList.SetFocus;
end;

procedure TOptionsWindow.AppendChapter(const ATitle, Stage: string; PageCount: Integer);
var
  Row: TListItem;
begin
  Row := Report.Items.Add;
  Row.Caption := ATitle;
  Row.SubItems.Add(IntToStr(PageCount));
  Row.SubItems.Add(Stage);
  SetLength(FDetails, Report.Items.Count);
  if Stage = 'Final' then FDetails[Row.Index].Percent := 100
  else if Stage = 'Review' then FDetails[Row.Index].Percent := 80
  else FDetails[Row.Index].Percent := 25;
end;

procedure TOptionsWindow.AddRow(Sender: TObject);
begin
  if Trim(SampleEdit.Text) <> '' then
  begin
    AppendChapter(Trim(SampleEdit.Text), SampleCombo.Text, Quantity.Value);
    RefreshProject;
    Report.ItemIndex := Report.Items.Count - 1;
    Report.Items[Report.ItemIndex].MakeVisible(False);
    RefreshPreview;
  end;
  SampleEdit.SetFocus;
  SampleEdit.SelectAll;
end;

procedure TOptionsWindow.ScrollChange(Sender: TObject);
begin
  if (csLoading in ComponentState) or (Report = nil) or (Report.Items.Count = 0) then Exit;
  Report.ItemIndex := Min(Report.Items.Count - 1, Round(ScrollSample.Position * (Report.Items.Count - 1) /
    (ScrollSample.Max - ScrollSample.PageSize + 1)));
  Report.Items[Report.ItemIndex].MakeVisible(False);
end;

end.
