program harness;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, fpjson, jsonparser, port;

var
  SL: TStringList;
  I: Integer;
  Line: string;
  Data: TJSONData;
  Obj: TJSONObject;
  Args: TJSONArray;
  OutObj: TJSONObject;
  Fn, Arg0: string;
begin
  if ParamCount < 1 then
  begin
    WriteLn(StdErr, 'usage: harness <cases.jsonl>');
    Halt(2);
  end;
  SL := TStringList.Create;
  try
    SL.LoadFromFile(ParamStr(1));
    for I := 0 to SL.Count - 1 do
    begin
      Line := Trim(SL[I]);
      if Line = '' then Continue;
      Data := GetJSON(Line);
      try
        Obj := TJSONObject(Data);
        Fn := Obj.Strings['fn'];
        Args := TJSONArray(Obj.Find('args'));
        OutObj := TJSONObject.Create;
        try
          OutObj.Add('fn', Fn);
          if (Args = nil) or (Args.Count = 0) then
            OutObj.Add('err', 'missing args')
          else
          begin
            Arg0 := Args.Strings[0];
            if Fn = 'magnet_btih_hex' then
              OutObj.Add('ok', MagnetBtihHex(Arg0))
            else if Fn = 'magnet_valid' then
              OutObj.Add('ok', MagnetValid(Arg0))
            else
              OutObj.Add('err', 'unknown fn');
          end;
          WriteLn(OutObj.AsJSON);
        finally
          OutObj.Free;
        end;
      finally
        Data.Free;
      end;
    end;
  finally
    SL.Free;
  end;
end.