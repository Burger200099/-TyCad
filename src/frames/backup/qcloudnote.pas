unit QCloudNote;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, Spin, QPropWire, FSharedCtls;

type

  { TfmCloudRect }

  TfmCloudRect = class(TfmPropRibbonWire)
    fseScallop: TFloatSpinEdit;
    lbScallop: TLabel;
  private

  public

  end;

implementation

{$R *.lfm}

end.

