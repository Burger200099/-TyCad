{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit DetailForm;

{$mode objfpc}{$H+}

interface

uses Forms, StdCtrls;

type
  TDetailsWindow = class(TForm)
    Description: TMemo;
    DoneButton: TButton;
  end;

implementation

{$R *.lfm}

end.
