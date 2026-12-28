{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit MainForm;

{$mode objfpc}{$H+}

interface

uses Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ComCtrls, ExtCtrls,
  Spin, CheckLst, Grids, Menus, Dialogs, Buttons;

type
  TMainWindow = class(TForm)
    TopBar: TPanel;
    Appearance: TComboBox;
    ModeLabel: TLabel;
    AddButton, RecreateButton, NotesButton: TButton;
    Pages: TPageControl;
    Overview, DataPage, Extra: TTabSheet;
    Options: TGroupBox;
    TaskName, ReadOnlyEdit: TEdit;
    Priority: TComboBox;
    Remind, Unavailable: TCheckBox;
    Personal, Shared: TRadioButton;
    DuePanel: TPanel;
    Count: TSpinEdit;
    Effort: TFloatSpinEdit;
    Notes: TMemo;
    Steps: TCheckListBox;
    Slider: TTrackBar;
    Progress: TProgressBar;
    Divider: TBevel;
    Browser: TTreeView;
    Split: TSplitter;
    Report: TListView;
    Toolbar: TToolBar;
    ViewButton, DetailsButton: TToolButton;
    Table: TStringGrid;
    ScrollArea: TScrollBox;
    Items: TListBox;
    Legend: TStaticText;
    EditNotes: TBitBtn;
    AddEntry: TSpeedButton;
    Marker: TShape;
    Status: TStatusBar;
    MainMenu: TMainMenu;
    FileMenu, OpenItem, SaveItem, Separator, QuitItem, DialogMenu,
      AppearanceItem, FontItem, ColorItem, MessageItem, TaskItem, UnavailableItem: TMenuItem;
    ContextMenu: TPopupMenu;
    NotesItem, CheckedItem: TMenuItem;
    OpenDialog: TOpenDialog;
    SaveDialog: TSaveDialog;
    FontDialog: TFontDialog;
    ColorDialog: TColorDialog;
    TaskDialog: TTaskDialog;
    procedure FormCreate(Sender: TObject);
    procedure ModeChange(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure RecreateClick(Sender: TObject);
    procedure NotesClick(Sender: TObject);
    procedure ViewClick(Sender: TObject);
    procedure SliderChange(Sender: TObject);
    procedure DialogClick(Sender: TObject);
  private
    EntryCount: Integer;
  end;

var
  MainWindow: TMainWindow;

implementation

uses LazDark, DetailForm, DateTimePicker;

{$R *.lfm}

procedure TMainWindow.FormCreate(Sender: TObject);
const
  Stages: array[0..2] of string = ('Planning', 'In progress', 'Review');
var
  I: Integer;
  Root: TTreeNode;
  Row: TListItem;
  Due: TDateTimePicker;
begin
  Root := Browser.Items.Add(nil, 'All projects');
  for I := 0 to High(Stages) do Browser.Items.AddChild(Root, Stages[I]);
  Root.Expand(False);
  for I := 1 to Table.RowCount - 1 do
  begin
    Row := Report.Items.Add;
    Row.Caption := 'Task ' + IntToStr(I);
    Row.SubItems.Add(Stages[I mod 3]);
    Row.Checked := I mod 3 = 0;
    Table.Cells[0, I] := Row.Caption;
    Table.Cells[1, I] := Row.SubItems[0];
    Table.Cells[2, I] := IntToStr(I mod 8 + 1);
    Items.Items.Add('Milestone ' + IntToStr(I));
  end;
  { Keep the form editable without DateTimeCtrlsDsgn. }
  Due := TDateTimePicker.Create(DuePanel);
  Due.Parent := DuePanel;
  Due.Align := alClient;
  Due.Date := Date;
  Appearance.ItemIndex := Ord(LazDark.GetMode);
  SliderChange(nil);
end;

procedure TMainWindow.ModeChange(Sender: TObject);
begin
  if Appearance.ItemIndex >= 0 then LazDark.SetMode(TDarkMode(Appearance.ItemIndex));
end;

procedure TMainWindow.AddClick(Sender: TObject);
var
  Entry: TEdit;
begin
  Pages.ActivePage := Extra;
  Inc(EntryCount);
  Entry := TEdit.Create(ScrollArea);
  Entry.Text := 'New entry ' + IntToStr(EntryCount);
  Entry.Align := alTop;
  Entry.BorderSpacing.Around := ScaleDesignToForm(6);
  Entry.Parent := ScrollArea;
  Entry.SetFocus;
end;

procedure TMainWindow.RecreateClick(Sender: TObject);
begin
  Pages.ActivePage := Overview;
  RecreateWnd(TaskName);
  TaskName.SetFocus;
end;

procedure TMainWindow.NotesClick(Sender: TObject);
var
  Editor: TDetailsWindow;
begin
  Editor := TDetailsWindow.Create(Self);
  try
    Editor.Description.Lines.Assign(Notes.Lines);
    if Editor.ShowModal = mrOK then Notes.Lines.Assign(Editor.Description.Lines);
  finally
    Editor.Free;
  end;
end;

procedure TMainWindow.ViewClick(Sender: TObject);
begin
  if Report.ViewStyle = vsReport then Report.ViewStyle := vsList
  else Report.ViewStyle := vsReport;
end;

procedure TMainWindow.SliderChange(Sender: TObject);
begin
  Progress.Position := Slider.Position;
  Status.Panels[1].Text := Format('%d%% complete', [Slider.Position]);
end;

procedure TMainWindow.DialogClick(Sender: TObject);
begin
  if Sender = OpenItem then OpenDialog.Execute
  else if Sender = SaveItem then SaveDialog.Execute
  else if Sender = FontItem then FontDialog.Execute
  else if Sender = ColorItem then ColorDialog.Execute
  else if Sender = MessageItem then MessageDlg('Project', TaskName.Text, mtInformation, [mbOK], 0)
  else if Sender = TaskItem then TaskDialog.Execute
  else if Sender = QuitItem then Close;
end;

end.
