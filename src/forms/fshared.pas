// SPDX-License-Identifier: LGPL-2.1-or-later
unit FShared;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, FTyBase;

type

  { TfrmSharedControls }

  TfrmSharedControls = class(TfrmBase)
    ColorDialog1: TColorDialog;
  private

  public

  end;

var
  frmSharedControls: TfrmSharedControls;

implementation

{$R *.lfm}

end.

