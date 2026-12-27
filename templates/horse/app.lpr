program ApiBootstrap;

{$MODE DELPHI}{$H+}
{$APPTYPE CONSOLE}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  SysUtils,
  Horse;

procedure RegisterMiddlewares;
begin
  { After adding Boss packages, enable the baseline stack, outermost first: }
  { THorse.Use(Horse.HandleException.New); }
  { THorse.Use(Horse.Logger.New); }
  { THorse.Use(CORS); }
  { THorse.Use(Jhonson); }
end;

procedure RegisterRoutes;
begin
  THorse.Get('/health',
    procedure(Req: THorseRequest; Res: THorseResponse; Next: TNextProc)
    begin
      Res.Send('{"status":"ok"}');
    end);
end;

begin
  RegisterMiddlewares;
  RegisterRoutes;
  Writeln('Listening on :9000');
  THorse.Listen(9000);
end.