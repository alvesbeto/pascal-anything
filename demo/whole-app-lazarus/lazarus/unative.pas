unit unative;

{ Windows taskbar / font helpers for whole-app LCL ports. Copy into lazarus/. }

{$mode objfpc}{$H+}

interface

procedure InitNativeApp;

implementation

uses
  Forms, Controls, Graphics, LCLType
  {$IFDEF MSWINDOWS}
  , Win32Proc, InterfaceBase
  {$ENDIF}
  ;

procedure InitNativeApp;
var
  F: TFont;
begin
  Application.MainFormOnTaskBar := True;
  F := Application.Font;
  if F = nil then
    Exit;
  {$IFDEF MSWINDOWS}
  F.Name := 'Segoe UI';
  {$ELSE}
  F.Name := 'Sans';
  {$ENDIF}
  if Screen.PixelsPerInch <> 96 then
    F.Size := Round(F.Size * Screen.PixelsPerInch / 96);
end;

end.