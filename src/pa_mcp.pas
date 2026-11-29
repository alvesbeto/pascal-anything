unit pa_mcp;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, pa_util, pa_cmds;

function CmdMcp: Integer;

implementation

const
  ProtocolVersion = '2025-06-18';

procedure WriteLine(const S: string);
begin
  WriteLn(S);
  Flush(Output);
end;

function OkResult(Id: TJSONData; ResultObj: TJSONData): string;
var
  Resp: TJSONObject;
begin
  Resp := TJSONObject.Create;
  try
    Resp.Add('jsonrpc', '2.0');
    if Id <> nil then
      Resp.Add('id', Id.Clone);
    Resp.Add('result', ResultObj);
    Result := Resp.AsJSON;
  finally
    Resp.Free;
  end;
end;

function ErrResult(Id: TJSONData; Code: Integer; const Msg: string): string;
var
  Resp, Err: TJSONObject;
begin
  Resp := TJSONObject.Create;
  Err := TJSONObject.Create;
  try
    Resp.Add('jsonrpc', '2.0');
    if Id <> nil then
      Resp.Add('id', Id.Clone)
    else
      Resp.Add('id', TJSONNull.Create);
    Err.Add('code', Code);
    Err.Add('message', Msg);
    Resp.Add('error', Err);
    Result := Resp.AsJSON;
  finally
    Resp.Free;
  end;
end;

function ToolDef(const Name, Desc: string; Schema: TJSONObject): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('name', Name);
  Result.Add('description', Desc);
  Result.Add('inputSchema', Schema);
end;

function StringProp(Schema: TJSONObject; const Name, Desc: string; Required: Boolean): TJSONObject;
var
  Props, Prop: TJSONObject;
  Req: TJSONArray;
begin
  Props := TJSONObject(Schema.Find('properties'));
  if Props = nil then
  begin
    Props := TJSONObject.Create;
    Schema.Add('properties', Props);
  end;
  Prop := TJSONObject.Create;
  Prop.Add('type', 'string');
  Prop.Add('description', Desc);
  Props.Add(Name, Prop);
  if Required then
  begin
    Req := TJSONArray(Schema.Find('required'));
    if Req = nil then
    begin
      Req := TJSONArray.Create;
      Schema.Add('required', Req);
    end;
    Req.Add(Name);
  end;
  Result := Schema;
end;

function BoolProp(Schema: TJSONObject; const Name, Desc: string; Required: Boolean): TJSONObject;
var
  Props, Prop: TJSONObject;
  Req: TJSONArray;
begin
  Props := TJSONObject(Schema.Find('properties'));
  if Props = nil then
  begin
    Props := TJSONObject.Create;
    Schema.Add('properties', Props);
  end;
  Prop := TJSONObject.Create;
  Prop.Add('type', 'boolean');
  Prop.Add('description', Desc);
  Props.Add(Name, Prop);
  if Required then
  begin
    Req := TJSONArray(Schema.Find('required'));
    if Req = nil then
    begin
      Req := TJSONArray.Create;
      Schema.Add('required', Req);
    end;
    Req.Add(Name);
  end;
  Result := Schema;
end;

function EmptySchema: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.Add('type', 'object');
  Result.Add('properties', TJSONObject.Create);
end;

function CrateSchema: TJSONObject;
begin
  Result := EmptySchema;
  StringProp(Result, 'crate', 'Bridge crate folder', True);
end;

function ToolsList: TJSONArray;
var
  S: TJSONObject;
begin
  Result := TJSONArray.Create;
  S := EmptySchema;
  StringProp(S, 'root', 'Repository root', False);
  Result.Add(ToolDef('analyze', 'Map a repository for Pascal/Lazarus migration', S));

  S := EmptySchema;
  StringProp(S, 'root', 'Repository root', True);
  StringProp(S, 'unit', 'Unit path from analyze', True);
  StringProp(S, 'end_state', 'End state: replace (default), bindings or scaffold', False);
  Result.Add(ToolDef('bridge', 'Scaffold FPC package for one unit', S));

  S := EmptySchema;
  StringProp(S, 'crate', 'Bridge crate folder', True);
  StringProp(S, 'inputs', 'Optional JSONL of cases (supports "args", "kwargs", "stdin", "env", "files", "remove")', False);
  BoolProp(S, 'sandbox', 'Run original in sandbox (bubblewrap on Linux, sandbox-exec on macOS)', False);
  Result.Add(ToolDef('record', 'Record original behavior into cases.jsonl', S));

  Result.Add(ToolDef('build', 'Compile harness with fpc', CrateSchema));
  Result.Add(ToolDef('diff', 'Replay cases against Pascal harness', CrateSchema));
  Result.Add(ToolDef('gate', 'Definition of done for one port', CrateSchema));

  S := EmptySchema;
  StringProp(S, 'repo', 'Repository root or bridge crate folder', True);
  Result.Add(ToolDef('log', 'Read the audit log of every gate, enable and disable', S));

  Result.Add(ToolDef('doctor', 'Check toolchains', EmptySchema));
  S := EmptySchema;
  StringProp(S, 'repo', 'Optional repository root folder', False);
  StringProp(S, 'add', 'Optional rule text to add to repository rules', False);
  Result.Add(ToolDef('rules', 'Porting rules', S));

  S := EmptySchema;
  StringProp(S, 'root', 'Repository root', True);
  Result.Add(ToolDef('go', 'End-to-end hot unit migration: profile, bridge and record', S));
end;

function TextContent(const Text: string; IsError: Boolean): TJSONObject;
var
  Arr: TJSONArray;
  Item: TJSONObject;
begin
  Result := TJSONObject.Create;
  Arr := TJSONArray.Create;
  Item := TJSONObject.Create;
  Item.Add('type', 'text');
  Item.Add('text', Text);
  Arr.Add(Item);
  Result.Add('content', Arr);
  Result.Add('isError', IsError);
end;

function CheckStr(Args: TJSONObject; const Key: string; out Val: string; out ErrMsg: string; const DefaultVal: string = ''): Boolean;
var
  D: TJSONData;
begin
  Result := True;
  Val := DefaultVal;
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find(Key);
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtString then
  begin
    ErrMsg := '`' + Key + '` must be a string';
    Exit(False);
  end;
  Val := D.AsString;
end;

function CheckBool(Args: TJSONObject; const Key: string; out Val: Boolean; out ErrMsg: string; DefaultVal: Boolean = False): Boolean;
var
  D: TJSONData;
begin
  Result := True;
  Val := DefaultVal;
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find(Key);
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtBoolean then
  begin
    ErrMsg := '`' + Key + '` must be a boolean';
    Exit(False);
  end;
  Val := D.AsBoolean;
end;

function CheckStrList(Args: TJSONObject; const Key: string; out List: TStringList; out ErrMsg: string): Boolean;
var
  D, Item: TJSONData;
  Arr: TJSONArray;
  I: Integer;
begin
  Result := True;
  List := nil;
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find(Key);
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtArray then
  begin
    ErrMsg := '`' + Key + '` must be an array of strings';
    Exit(False);
  end;
  Arr := TJSONArray(D);
  List := TStringList.Create;
  for I := 0 to Arr.Count - 1 do
  begin
    Item := Arr.Items[I];
    if (Item = nil) or (Item.JSONType <> jtString) then
    begin
      ErrMsg := '`' + Key + '` must be an array of strings';
      FreeAndNil(List);
      Exit(False);
    end;
    List.Add(Item.AsString);
  end;
end;

function CallTool(const Name: string; Args: TJSONObject): TJSONObject;
var
  Code: Integer;
  Root, UnitId, Crate, Inputs, EndState, Repo, AddRule, Dummy, ErrMsg, OutText: string;
  Sandbox: Boolean;
  CmdList: TStringList;
begin
  if Name = '' then
    Exit(TextContent('unknown tool', True));

  Root := '.';
  UnitId := '';
  Crate := '.';
  Inputs := '';
  EndState := 'replace';
  Repo := '.';
  AddRule := '';
  Dummy := '';
  ErrMsg := '';
  Sandbox := False;
  CmdList := nil;

  case Name of
    'doctor': ;
    'rules':
      begin
        if not CheckStr(Args, 'repo', Repo, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'add', AddRule, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
      end;
    'analyze':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
      end;
    'bridge':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'unit', UnitId, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'end_state', EndState, ErrMsg, 'replace') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'out', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'name', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if (Root = '') or (UnitId = '') then
          Exit(TextContent('root and unit required', True));
      end;
    'record':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'inputs', Inputs, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckBool(Args, 'sandbox', Sandbox, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'device', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
      end;
    'build':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
      end;
    'diff':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'device', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'jni_libs', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
      end;
    'gate':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
      end;
    'log':
      begin
        if not CheckStr(Args, 'repo', Repo, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
      end;
    'go':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'agent', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStr(Args, 'function', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True));
        if not CheckStrList(Args, 'command', CmdList, ErrMsg) then
          Exit(TextContent(ErrMsg, True));
      end;
  else
    Exit(TextContent('unknown tool: ' + Name, True));
  end;

  Code := 1;
  BeginCapture;
  try
    case Name of
      'doctor': Code := CmdDoctor;
      'rules': Code := CmdRules(Repo, AddRule);
      'analyze': Code := CmdAnalyze(Root, False, False, '', '');
      'bridge': Code := CmdBridge(Root, UnitId, '', '', False, EndState);
      'record': Code := CmdRecord(Crate, 50, Inputs, Sandbox);
      'build': Code := CmdBuild(Crate);
      'diff': Code := CmdDiff(Crate);
      'gate': Code := CmdGate(Crate);
      'log': Code := CmdLog(Repo, False);
      'go':
        begin
          if CmdList = nil then
            CmdList := TStringList.Create;
          try
            Code := CmdGo(Root, CmdList);
          finally
            CmdList.Free;
          end;
        end;
    end;
  finally
    OutText := EndCapture;
  end;
  if Code = 0 then
    Result := TextContent(OutText, False)
  else
    Result := TextContent(OutText + LineEnding + Name + ' failed (exit ' +
      IntToStr(Code) + ')', True);
end;

function Handle(Request: TJSONObject): string;
var
  Method: string;
  Id: TJSONData;
  Params, ResultObj, Caps, Tools, ServerInfo: TJSONObject;
  Arr: TJSONArray;
  Name: string;
  Args: TJSONObject;
begin
  Result := '';
  Method := '';
  if Request.Find('method') <> nil then
    Method := Request.Strings['method'];
  Id := Request.Find('id');

  if Method = 'initialize' then
  begin
    ResultObj := TJSONObject.Create;
    Caps := TJSONObject.Create;
    Tools := TJSONObject.Create;
    ServerInfo := TJSONObject.Create;
    Caps.Add('tools', Tools);
    ServerInfo.Add('name', AppName);
    ServerInfo.Add('version', AppVersion);
    ResultObj.Add('protocolVersion', ProtocolVersion);
    ResultObj.Add('capabilities', Caps);
    ResultObj.Add('serverInfo', ServerInfo);
    ResultObj.Add('instructions',
      'Rewrite TypeScript/JavaScript, Python, C, Go, Ruby, Java, Kotlin, PHP, C#, ' +
      'PowerShell or Swift apps in Free Pascal/Lazarus, one verified piece at a time. Loop per unit: ' +
      'analyze -> bridge -> record -> (port src/port.pas) -> build -> diff -> gate. ' +
      'Never mark a port done before gate passes. Prefer official RTL/FCL and LCL.');
    Exit(OkResult(Id, ResultObj));
  end;

  if Method = 'notifications/initialized' then
    Exit('');

  if Method = 'ping' then
    Exit(OkResult(Id, TJSONObject.Create));

  if Method = 'tools/list' then
  begin
    ResultObj := TJSONObject.Create;
    Arr := ToolsList;
    ResultObj.Add('tools', Arr);
    Exit(OkResult(Id, ResultObj));
  end;

  if Method = 'tools/call' then
  begin
    Params := TJSONObject(Request.Find('params'));
    if Params = nil then
      Exit(ErrResult(Id, -32602, 'missing params'));
    Name := '';
    if Params.Find('name') <> nil then
      Name := Params.Strings['name'];
    Args := nil;
    if Params.Find('arguments') is TJSONObject then
      Args := TJSONObject(Params.Find('arguments'));
    Exit(OkResult(Id, CallTool(Name, Args)));
  end;

  if Method = 'prompts/list' then
  begin
    ResultObj := TJSONObject.Create;
    Arr := TJSONArray.Create;
    ResultObj.Add('prompts', Arr);
    Exit(OkResult(Id, ResultObj));
  end;

  if Id <> nil then
    Result := ErrResult(Id, -32601, 'method not found: ' + Method);
end;

function CmdMcp: Integer;
var
  Line, Resp: string;
  Data: TJSONData;
  Req: TJSONObject;
begin
  while not EOF(Input) do
  begin
    ReadLn(Line);
    if Trim(Line) = '' then
      Continue;
    try
      Data := GetJSON(Line);
    except
      on E: Exception do
      begin
        WriteLine(ErrResult(nil, -32700, 'parse error: ' + E.Message));
        Continue;
      end;
    end;
    try
      if not (Data is TJSONObject) then
      begin
        WriteLine(ErrResult(nil, -32600, 'request must be object'));
        Continue;
      end;
      Req := TJSONObject(Data);
      Resp := Handle(Req);
      if Resp <> '' then
        WriteLine(Resp);
    finally
      Data.Free;
    end;
  end;
  Result := 0;
end;

end.
