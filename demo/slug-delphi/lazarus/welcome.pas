unit welcome;

{$mode objfpc}{$H+}

interface

uses
  Forms, Controls, StdCtrls;

type
  TWelcomeForm = class(TForm)
    OkButton: TButton;
  end;

var
  WelcomeForm: TWelcomeForm;

implementation

{$R *.lfm}

end.
