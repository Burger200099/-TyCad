// SPDX-License-Identifier: LGPL-2.1-or-later
unit FEnclDetailsDropDown;

{$mode ObjFPC}{$H+}

{ The panel that drops down from the Details button of the Cover pane (Enclosures ribbon): the penetration chosen on the cover, its name, where its centre is
  (X and Y from the top left corner, cover units), its cutout (a hole or a rectangle of any size, mm) and its colour in the layout.

  The Cover pane (TfrEnclCover) owns it, fills its boxes (UpdateFromView) and takes what is typed: a box's value is stored when Enter is pressed in it or it
  is left (OnFieldDone, the box as Sender), the colour when it is chosen (OnColorPick). It stays open while the boxes are used and closes when something
  else is clicked, or on Esc.

  Licence: LGPL 2.1 or later, as the rest of this port. }

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls,
  FDropDownBase;

type

  { TfrmEnclDetailsDropDown }

  TfrmEnclDetailsDropDown = class(TfrmDropDownBase)
    cbColor: TComboBox;
    edCh: TEdit;
    edCw: TEdit;
    edName: TEdit;
    edX: TEdit;
    edY: TEdit;
    lbCut: TLabel;
    lbName: TLabel;
    lbPen: TLabel;
    lbX: TLabel;
    lbY: TLabel;
    plMain: TPanel;
    procedure ColorChange(Sender: TObject);
    procedure FieldDone(Sender: TObject);
    procedure FieldKey(Sender: TObject; var Key: Char);
    procedure FormShow(Sender: TObject);
  private
    FOnFieldDone: TNotifyEvent;
    FOnColorPick: TNotifyEvent;
  public
    { a box's value was finished (Sender: the box) }
    property OnFieldDone: TNotifyEvent read FOnFieldDone write FOnFieldDone;
    { a colour was chosen in cbColor }
    property OnColorPick: TNotifyEvent read FOnColorPick write FOnColorPick;
  end;

var
  frmEnclDetailsDropDown: TfrmEnclDetailsDropDown;

implementation

{$R *.lfm}

{ ===========================================================================
  TfrmEnclDetailsDropDown.FieldDone  (event handler)
  Parameters:
    Sender: TObject - the box (edName, edX, edY, edCw, edCh)
  Notes:
    OnEditingDone of the boxes (Enter, or leaving the box): passed on to the Cover pane, which stores the value or puts the old one back.
  =========================================================================== }
procedure TfrmEnclDetailsDropDown.FieldDone(Sender: TObject);
begin
  if Assigned(FOnFieldDone) then
    FOnFieldDone(Sender);
end;

{ ===========================================================================
  TfrmEnclDetailsDropDown.FieldKey  (event handler)
  Parameters:
    Sender: TObject - the box; var Key: Char - the key typed (Enter is used here)
  Notes:
    Enter in a box ends its edit (FieldDone) without a beep; the panel stays open.
  =========================================================================== }
procedure TfrmEnclDetailsDropDown.FieldKey(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    FieldDone(Sender);
  end;
end;

procedure TfrmEnclDetailsDropDown.FormShow(Sender: TObject);
begin
  Width := plMain.Width;
  Height := plMain.Height;
end;

{ ===========================================================================
  TfrmEnclDetailsDropDown.ColorChange  (event handler)
  Parameters:
    Sender: TObject - cbColor
  Notes:
    The colour chosen goes to the Cover pane.
  =========================================================================== }
procedure TfrmEnclDetailsDropDown.ColorChange(Sender: TObject);
begin
  if Assigned(FOnColorPick) then
    FOnColorPick(Sender);
end;

end.
