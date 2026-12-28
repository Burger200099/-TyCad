// SPDX-License-Identifier: LGPL-2.1-or-later
{ The Rung Text pane: the properties of a linked text (TDrawRefText, kind xRefText, tag XREF), the text that says the ladder line of a symbol (Add Symbol Rung
  Text, Add Symbol Rung Text On Sheet..., Add Rung Reference and the link tools make them). Shown on the Properties ribbon when one is chosen; its frame key is
  'reftext' (PropFrameKeyOfObject: the class name without TDraw). Its editors are linked by QPropFrameList (RefTextLinks): the font group (font.face,
  font.height, font.bold, font.italic, font.color), cbMode = xref.mode (Line number, Contact line numbers, Contact types and rungs), seTarget = xref.target
  (the id of the object followed), edPrefix = xref.prefix, edSuffix = xref.suffix.

  Licence: LGPL 2.1 or later, as the rest of this port. }
unit QRefText;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, ExtCtrls, StdCtrls, Buttons, Graphics, Dialogs, Spin, QPropBase, FSharedCtls, CFontNameCombo;

type

  { TfmPropRefText }

  TfmPropRefText = class(TfmPropertyBase)
    cbFont: TFontNameCombo;
    cbFontColor: TColorButton;
    cbFontSize: TComboBox;
    cbMode: TComboBox;
    edPrefix: TEdit;
    edSuffix: TEdit;
    lbFont: TLabel;
    lbLink: TLabel;
    lbMode: TLabel;
    lbPrefix: TLabel;
    lbSuffix: TLabel;
    lbTarget: TLabel;
    plFont: TPanel;
    plLink: TPanel;
    plSep1: TPanel;
    sbBold: TSpeedButton;
    sbItalic: TSpeedButton;
    seTarget: TSpinEdit;
  public
    procedure AfterCreate; override;
  end;

implementation

uses UStrings;

{$R *.lfm}

{ ===========================================================================
  TfmPropRefText.AfterCreate  (procedure)
  Notes:
    The two groups carry their own captions (Font, Rung Text), as the Measure pane does.
  =========================================================================== }
procedure TfmPropRefText.AfterCreate;
begin
  inherited AfterCreate;
  lbCaption.Visible := False;
  lbLink.Caption := rsRungText;
end;

end.
