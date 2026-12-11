program app;

{$mode objfpc}{$H+}

{$IFDEF MSWINDOWS}
  {$R *.res}
{$ENDIF}

uses
  {$IFDEF UNIX}{$IFDEF UseCThreads}cthreads,{$ENDIF}{$ENDIF}
  Interfaces,
  Forms, SysUtils,
  umain,
  unative;

procedure PrepareApplication;
begin
  Application.Initialize;
  Application.MainFormOnTaskBar := True;
  Application.Scaled := False;
  InitNativeApp;
end;

begin
  PrepareApplication;
  Application.CreateForm(TMainForm, MainForm);
  Application.Run;
end.