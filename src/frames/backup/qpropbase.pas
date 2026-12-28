unit QPropBase;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls;

type

  { TfmPropertyBase }

  TfmPropertyBase = class(TFrame)
    lbCaption: TLabel;
  private

  public
    procedure AfterCreate; virtual;

  end;

implementation

{$R *.lfm}

{ TfmPropertyBase }

// call this after creation for frame specific setup.
procedure TfmPropertyBase.AfterCreate;
begin

end;

end.

