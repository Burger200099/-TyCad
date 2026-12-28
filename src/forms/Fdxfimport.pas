// SPDX-License-Identifier: LGPL-2.1-or-later
{ Import DXF (B9c): the dialog the Footprint page of the parts library editor opens on a DXF file. It shows the drawing as it will be stored (TinyCAD symbol XML,
  UDxf.DxfToSymbolXml), the layers of the file (each one ticked or not), the units (as the file says, or millimetres, centimetres, metres, inches, feet, or a
  number of millimetres per unit typed in), the size of the footprint and what the file had that is not drawn (the skipped entities, the curves made of short
  lines). OK takes the footprint's name and drawing (Xml, WidthMm, HeightMm).

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit Fdxfimport;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, CheckLst, Math, StrUtils, FDlgBase, UDxf, UPartPreview;

const
  { the units of cbUnits: 0 as the file says, the fixed ones (mm per unit), the last one typed in (edMmPerUnit) }
  DXF_UNIT_FILE = 0;
  DXF_UNIT_OTHER = 6;
  DXF_UNIT_MM: array[1..5] of Double = (1, 10, 1000, 25.4, 304.8);

type

  { TfrmDxfImport }

  TfrmDxfImport = class(TfrmDialogBase)
    btnAll: TButton;
    btnNone: TButton;
    cbUnits: TComboBox;
    clbLayers: TCheckListBox;
    edMmPerUnit: TEdit;
    edName: TEdit;
    lbFile: TLabel;
    lbFileUnits: TLabel;
    lbLayers: TLabel;
    lbName: TLabel;
    lbSize: TLabel;
    lbSkipped: TLabel;
    lbUnits: TLabel;
    pbPreview: TPaintBox;
    procedure AllClick(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormDestroy(Sender: TObject);
    procedure LayerClick(Sender: TObject);
    procedure MmPerUnitChange(Sender: TObject);
    procedure NameChange(Sender: TObject);
    procedure NoneClick(Sender: TObject);
    procedure PreviewPaint(Sender: TObject);
    procedure UnitsChange(Sender: TObject);
  private
    FDxf: TDxfDrawing;
    FPreview: TSymbolPreview;
    FXml: String;
    FWidthMm, FHeightMm: Double;
    FLastError: String;
    FFilling: Boolean;
    function Options: TDxfImportOptions;
    function LayerText: String;
    procedure UpdateOK;
  public
    { reads the file and shows it (every layer ticked, the units as the file says, the name of the file as the footprint's name); False with LastError when
      the file is not a DXF the program reads }
    function LoadFile(const AFileName: String): Boolean;
    { the layers to take (comma separated, '' every one): the others are unticked }
    procedure SetLayers(const AList: String);
    { the units: an index of cbUnits, and for DXF_UNIT_OTHER the millimetres per unit }
    procedure SetUnits(AIndex: Integer; AMmPerUnit: Double);
    { the drawing made again from the file with the layers and units chosen }
    procedure Rebuild;
    { for the script: name=.. layers=<layer:0|1,..> units=<index> mmperunit=<the factor used> width= height= objects=<1 when there is a drawing> skipped=.. ok=<0|1> }
    function State: String;
    property Xml: String read FXml;
    property WidthMm: Double read FWidthMm;
    property HeightMm: Double read FHeightMm;
    property LastError: String read FLastError;
  end;

var
  frmDxfImport: TfrmDxfImport;

implementation

uses UStrings;

{$R *.lfm}

{ ===========================================================================
  TfrmDxfImport.FormDestroy  (procedure)
  Parameters:
    Sender: TObject - the form
  Notes:
    Frees the file read and the preview.
  =========================================================================== }
procedure TfrmDxfImport.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FDxf);
  FreeAndNil(FPreview);
end;

{ ===========================================================================
  TfrmDxfImport.LoadFile  (function)
  Parameters:
    const AFileName: String - an ASCII DXF file
  Returns:
    Boolean - True when it was read (the dialog shows it), False with LastError
  =========================================================================== }
function TfrmDxfImport.LoadFile(const AFileName: String): Boolean;
var
  i: Integer;
  FS: TFormatSettings;
begin
  Result := False;
  FLastError := '';
  FreeAndNil(FDxf);
  FDxf := TDxfDrawing.Create;
  try
    FDxf.LoadFromFile(AFileName);
    Result := True;
  except
    on E: Exception do
    begin
      FLastError := Format(rsDxfCannotBeRead, [E.Message]);
      FreeAndNil(FDxf);
    end;
  end;
  if Result then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    FFilling := True;
    try
      lbFile.Caption := AFileName;
      edName.Text := ChangeFileExt(ExtractFileName(AFileName), '');
      clbLayers.Items.Assign(FDxf.Layers);
      for i := 0 to clbLayers.Count - 1 do
        clbLayers.Checked[i] := True;
      cbUnits.ItemIndex := DXF_UNIT_FILE;
      edMmPerUnit.Text := FormatFloat('0.######', FDxf.MmPerUnit, FS);
      if FDxf.UnitsKnown then
        lbFileUnits.Caption := Format(rsDxfFileUnits, [FormatFloat('0.######', FDxf.MmPerUnit, FS)])
      else
        lbFileUnits.Caption := rsDxfFileNoUnits;
    finally
      FFilling := False;
    end;
    Rebuild;
  end;
end;

{ ===========================================================================
  TfrmDxfImport.LayerText  (function)
  Returns:
    String - the layers ticked, comma separated; '' when every one is (or the file names none)
  =========================================================================== }
function TfrmDxfImport.LayerText: String;
var
  i: Integer;
  All: Boolean;
begin
  Result := '';
  All := True;
  for i := 0 to clbLayers.Count - 1 do
    if clbLayers.Checked[i] then
      Result := Result + IfThen(Result <> '', ',', '') + clbLayers.Items[i]
    else
      All := False;
  if All then
    Result := '';
end;

{ ===========================================================================
  TfrmDxfImport.Options  (function)
  Returns:
    TDxfImportOptions - the layers and the units chosen (none ticked: a layer name no file has, so nothing is drawn)
  =========================================================================== }
function TfrmDxfImport.Options: TDxfImportOptions;
var
  V: Double;
  FS: TFormatSettings;
begin
  Result := DefaultDxfOptions;
  Result.Layers := LayerText;
  if (Result.Layers = '') and (clbLayers.Count > 0) and (clbLayers.Checked[0] = False) then
    Result.Layers := '|none|';
  if (cbUnits.ItemIndex >= Low(DXF_UNIT_MM)) and (cbUnits.ItemIndex <= High(DXF_UNIT_MM)) then
    Result.MmPerUnit := DXF_UNIT_MM[cbUnits.ItemIndex]
  else if cbUnits.ItemIndex = DXF_UNIT_OTHER then
  begin
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    if TryStrToFloat(StringReplace(Trim(edMmPerUnit.Text), ',', '.', []), V, FS) and (V > 0) then
      Result.MmPerUnit := V;
  end;
end;

{ ===========================================================================
  TfrmDxfImport.Rebuild  (procedure)
  Notes:
    The drawing, its size, the report of what is not drawn and the preview; OK is enabled when there is a drawing and a name.
  =========================================================================== }
procedure TfrmDxfImport.Rebuild;
var
  Opt: TDxfImportOptions;
  Sk: String;
  FS: TFormatSettings;
begin
  FXml := '';
  FWidthMm := 0;
  FHeightMm := 0;
  if FPreview = nil then
    FPreview := TSymbolPreview.Create;
  FPreview.Clear;
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  if FDxf <> nil then
  begin
    Opt := Options;
    FXml := DxfToSymbolXml(FDxf, Opt, FWidthMm, FHeightMm);
    if not FPreview.SetXml(FXml, edName.Text) then
      FXml := '';
    Sk := FDxf.SkippedText;
    if Sk = '' then
      Sk := rsDxfNothingSkipped
    else
      Sk := Format(rsDxfSkipped, [StringReplace(Sk, ',', ', ', [rfReplaceAll])]);
    if FDxf.Approximated > 0 then
      Sk := Sk + ' ' + Format(rsDxfApproximated, [FDxf.Approximated]);
    lbSkipped.Caption := Sk;
  end
  else
    lbSkipped.Caption := '';
  if FXml <> '' then
    lbSize.Caption := Format(rsDxfSize, [FormatFloat('0.##', FWidthMm, FS), FormatFloat('0.##', FHeightMm, FS)])
  else
    lbSize.Caption := rsDxfNothingDrawn;
  edMmPerUnit.Enabled := cbUnits.ItemIndex = DXF_UNIT_OTHER;
  pbPreview.Invalidate;
  UpdateOK;
end;

{ ===========================================================================
  TfrmDxfImport.UpdateOK  (procedure)
  Notes:
    OK is for a drawing with a name.
  =========================================================================== }
procedure TfrmDxfImport.UpdateOK;
begin
  btnOK.Enabled := (FXml <> '') and (Trim(edName.Text) <> '');
end;

{ ===========================================================================
  TfrmDxfImport.SetLayers  (procedure)
  Parameters:
    const AList: String - the layers to tick, comma separated ('' all of them)
  =========================================================================== }
procedure TfrmDxfImport.SetLayers(const AList: String);
var
  L: TStringList;
  i: Integer;
begin
  L := TStringList.Create;
  try
    L.Delimiter := ',';
    L.StrictDelimiter := True;
    L.DelimitedText := AList;
    for i := 0 to clbLayers.Count - 1 do
      clbLayers.Checked[i] := (AList = '') or (L.IndexOf(clbLayers.Items[i]) >= 0);
  finally
    L.Free;
  end;
  Rebuild;
end;

{ ===========================================================================
  TfrmDxfImport.SetUnits  (procedure)
  Parameters:
    AIndex: Integer - an item of cbUnits; AMmPerUnit: Double - the millimetres per unit for DXF_UNIT_OTHER (else not used)
  =========================================================================== }
procedure TfrmDxfImport.SetUnits(AIndex: Integer; AMmPerUnit: Double);
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FFilling := True;
  try
    cbUnits.ItemIndex := EnsureRange(AIndex, 0, cbUnits.Items.Count - 1);
    if AIndex = DXF_UNIT_OTHER then
      edMmPerUnit.Text := FormatFloat('0.######', AMmPerUnit, FS);
  finally
    FFilling := False;
  end;
  Rebuild;
end;

{ ===========================================================================
  TfrmDxfImport.State  (function)
  Returns:
    String - what the dialog shows, for the script
  =========================================================================== }
function TfrmDxfImport.State: String;
var
  i: Integer;
  V: Double;
  L: String;
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  L := '';
  for i := 0 to clbLayers.Count - 1 do
    L := L + IfThen(L <> '', ',', '') + clbLayers.Items[i] + ':' + IntToStr(Ord(clbLayers.Checked[i]));
  V := Options.MmPerUnit;
  if (V <= 0) and (FDxf <> nil) then
    V := FDxf.MmPerUnit;
  Result := 'name=' + edName.Text + ' layers=' + L + ' units=' + IntToStr(cbUnits.ItemIndex) + ' mmperunit=' + FormatFloat('0.######', V, FS) +
    ' width=' + FormatFloat('0.###', FWidthMm, FS) + ' height=' + FormatFloat('0.###', FHeightMm, FS) + ' drawing=' + IntToStr(Ord(FXml <> '')) +
    ' size=' + lbSize.Caption + ' report=' + lbSkipped.Caption + ' ok=' + IntToStr(Ord(btnOK.Enabled));
end;

{ ===========================================================================
  TfrmDxfImport.LayerClick / UnitsChange / MmPerUnitChange / NameChange  (procedures)
  Parameters:
    Sender: TObject - the control changed
  Notes:
    The drawing is made again (a name only decides OK).
  =========================================================================== }
procedure TfrmDxfImport.LayerClick(Sender: TObject);
begin
  if not FFilling then
    Rebuild;
end;

procedure TfrmDxfImport.UnitsChange(Sender: TObject);
begin
  if not FFilling then
    Rebuild;
end;

procedure TfrmDxfImport.MmPerUnitChange(Sender: TObject);
begin
  if (not FFilling) and (cbUnits.ItemIndex = DXF_UNIT_OTHER) then
    Rebuild;
end;

procedure TfrmDxfImport.NameChange(Sender: TObject);
begin
  UpdateOK;
end;

{ ===========================================================================
  TfrmDxfImport.AllClick / NoneClick  (procedures)
  Parameters:
    Sender: TObject - the button
  Notes:
    Every layer ticked, or none.
  =========================================================================== }
procedure TfrmDxfImport.AllClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to clbLayers.Count - 1 do
    clbLayers.Checked[i] := True;
  Rebuild;
end;

procedure TfrmDxfImport.NoneClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to clbLayers.Count - 1 do
    clbLayers.Checked[i] := False;
  Rebuild;
end;

{ ===========================================================================
  TfrmDxfImport.PreviewPaint  (procedure)
  Parameters:
    Sender: TObject - the paint box
  =========================================================================== }
procedure TfrmDxfImport.PreviewPaint(Sender: TObject);
begin
  if FPreview <> nil then
    FPreview.Paint(pbPreview.Canvas, pbPreview.ClientRect)
  else
  begin
    pbPreview.Canvas.Brush.Color := clWhite;
    pbPreview.Canvas.FillRect(pbPreview.ClientRect);
  end;
end;

{ ===========================================================================
  TfrmDxfImport.FormCloseQuery  (procedure)
  Parameters:
    Sender: TObject - the form; var CanClose: Boolean - False keeps it open
  Notes:
    OK without a drawing or a name is not taken.
  =========================================================================== }
procedure TfrmDxfImport.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if (ModalResult = mrOK) and ((FXml = '') or (Trim(edName.Text) = '')) then
    CanClose := False;
end;

end.
