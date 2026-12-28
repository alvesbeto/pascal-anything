unit pa_mcp;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, fpjson, jsonparser, pa_util, pa_cmds;

function CmdMcp: Integer;

implementation

const
  OwnerDecidesMsg = 'goes past a check, and only the user decides that';
  ProtocolVersion = '2025-06-18';

var
  McpAllowLoosening: Boolean = False;
  SupportedProtocolVersions: array[0..2] of string =
    ('2025-06-18', '2025-03-26', '2024-11-05');

function NegotiateProtocolVersion(Request: TJSONObject): string;
var
  Params: TJSONObject;
  Asked: string;
  I: Integer;
begin
  Result := ProtocolVersion;
  if not (Request.Find('params') is TJSONObject) then
    Exit;
  Params := TJSONObject(Request.Find('params'));
  if not (Params.Find('protocolVersion') is TJSONString) then
    Exit;
  Asked := Params.Strings['protocolVersion'];
  for I := Low(SupportedProtocolVersions) to High(SupportedProtocolVersions) do
    if Asked = SupportedProtocolVersions[I] then
      Exit(SupportedProtocolVersions[I]);
end;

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

function NumberProp(Schema: TJSONObject; const Name, Desc: string; Required: Boolean): TJSONObject;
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
  Prop.Add('type', 'number');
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

function LoosensKey(const Key: string): Boolean;
begin
  Result := (Key = 'force') or (Key = 'dumped') or (Key = 'allow_large_tolerance') or
    (Copy(Key, 1, 7) = 'accept_');
end;

function ArgActivatesLoosening(const D: TJSONData): Boolean;
var
  Arr: TJSONArray;
begin
  Result := False;
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType = jtBoolean then
    Exit(D.AsBoolean);
  if D.JSONType = jtNumber then
    Exit(D.AsFloat <> 0);
  if D.JSONType = jtString then
    Exit(D.AsString <> '');
  if D is TJSONArray then
  begin
    Arr := TJSONArray(D);
    Result := Arr.Count > 0;
    Exit;
  end;
  if D is TJSONObject then
  begin
    Result := TJSONObject(D).Count > 0;
    Exit;
  end;
end;

function RefuseLoosening(const Tool: string; Args: TJSONObject): string;
var
  I: Integer;
  Key: string;
  Flags: TStringList;
  D: TJSONData;
begin
  Result := '';
  if McpAllowLoosening or (Args = nil) then
    Exit;
  Flags := TStringList.Create;
  try
    for I := 0 to Args.Count - 1 do
    begin
      Key := Args.Names[I];
      if not LoosensKey(Key) then
        Continue;
      D := Args.Find(Key);
      if ArgActivatesLoosening(D) then
        Flags.Add('`--' + StringReplace(Key, '_', '-', [rfReplaceAll]) + '`');
    end;
    if Flags.Count = 0 then
      Exit;
    Result := Flags[0];
    for I := 1 to Flags.Count - 1 do
      Result := Result + ', ' + Flags[I];
    Result := Result + ' ' + OwnerDecidesMsg + '. Ask the user first, and say what it covers. ' +
      'If they agree, `' + AppName + ' ' + StringReplace(Tool, '_', ' ', []) + '` takes those flags ' +
      'in a terminal, or start this server as `' + AppName + ' mcp --allow-loosening`';
  finally
    Flags.Free;
  end;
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
  StringProp(S, 'lang', 'Optional source language name', False);
  Result.Add(ToolDef('analyze',
    'Map a repository. Each unit is candidate, bridged, or gated', S));

  S := EmptySchema;
  StringProp(S, 'root', 'Repository root', True);
  StringProp(S, 'unit', 'Unit path from analyze', True);
  StringProp(S, 'end_state', 'End state: replace (default), bindings or scaffold', False);
  StringProp(S, 'kind', 'Target kind: fpc (default), lazarus or standalone', False);
  BoolProp(S, 'force', 'Replace an existing bridge folder', False);
  Result.Add(ToolDef('bridge', 'Scaffold FPC package for one unit', S));

  S := EmptySchema;
  StringProp(S, 'crate', 'Bridge crate folder', True);
  StringProp(S, 'inputs', 'Optional JSONL of cases (supports "args", "kwargs", "stdin", "env", "files", "remove")', False);
  BoolProp(S, 'sandbox', 'Run original in sandbox (bubblewrap on Linux, sandbox-exec on macOS)', False);
  BoolProp(S, 'twice', 'Capture the original twice and record fields that moved in gaps.jsonl', False);
  Result.Add(ToolDef('record', 'Record original behavior into cases.jsonl', S));

  Result.Add(ToolDef('build', 'Compile harness with fpc', CrateSchema));

  S := EmptySchema;
  StringProp(S, 'crate', 'Bridge crate folder', True);
  NumberProp(S, 'float_tolerance', 'Float comparison tolerance (0.0 to <1.0, e.g. 1e-9). Above 1e-6 needs allow_large_tolerance', False);
  BoolProp(S, 'allow_large_tolerance', 'Allow a float_tolerance above 1e-6 (user-only unless mcp --allow-loosening)', False);
  BoolProp(S, 'sandbox', 'Run harness replay under bubblewrap (Linux)', False);
  Result.Add(ToolDef('diff', 'Replay cases against Pascal harness', S));

  S := CrateSchema;
  BoolProp(S, 'sandbox', 'Sandbox original capture and harness replay (Linux)', False);
  Result.Add(ToolDef('shadow',
    'Rerun the original beside the harness and write differences to gaps.jsonl', S));

  S := EmptySchema;
  StringProp(S, 'crate', 'Bridge crate folder', True);
  NumberProp(S, 'rounds', 'Timing rounds (default 3)', False);
  Result.Add(ToolDef('bench', 'Time the original and the Pascal port; writes bench.json', S));

  S := EmptySchema;
  StringProp(S, 'crate', 'Bridge crate folder', True);
  NumberProp(S, 'seed', 'Fresh-input seed (default 1)', False);
  NumberProp(S, 'count', 'How many fresh inputs (default 20)', False);
  BoolProp(S, 'sandbox', 'Sandbox original capture and harness replay (Linux)', False);
  Result.Add(ToolDef('fuzz',
    'Run fresh inputs on the original and the harness; differences go to gaps.jsonl', S));

  S := CrateSchema;
  BoolProp(S, 'json', 'Print machine-readable cases summary', False);
  Result.Add(ToolDef('cases', 'Summarize cases.jsonl per function (read-only)', S));

  S := EmptySchema;
  StringProp(S, 'root', 'Repository root or bridge crate folder', False);
  BoolProp(S, 'json', 'Print machine-readable next-step suggestion', False);
  Result.Add(ToolDef('next',
    'Diagnose the next migration step without running it', S));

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
  StringProp(S, 'lang', 'Optional source language name', False);
  NumberProp(S, 'timeout', 'Command execution timeout in seconds', False);
  Result.Add(ToolDef('go',
    'Next unit that is not gated. A bridged crate is continued, not replaced', S));
  Result.Add(ToolDef('skill-eval', 'Check the skill against the CLI help', EmptySchema));
end;

function TextContent(const Text: string; IsError: Boolean; Args: TJSONObject = nil): TJSONObject;
var
  Arr: TJSONArray;
  Item, Struct: TJSONObject;
  Code, TargetPath: string;
begin
  Result := TJSONObject.Create;
  Arr := TJSONArray.Create;
  Item := TJSONObject.Create;
  Item.Add('type', 'text');
  Item.Add('text', Text);
  Arr.Add(Item);
  Result.Add('content', Arr);
  Result.Add('isError', IsError);

  Struct := TJSONObject.Create;
  if IsError then
  begin
    Code := 'failed';
    if Pos(OwnerDecidesMsg, Text) > 0 then
      Code := 'owner_decision_required'
    else if (Pos('` must be ', Text) > 0) or
       (Pos('` needs `', Text) > 0) or
       (Pos('missing `', Text) = 1) or
       (Pos('required arguments were not provided', Text) > 0) or
       (Pos('cannot be combined with', Text) > 0) or
       (Pos('forgives differences that are not rounding', Text) > 0) then
      Code := 'invalid_arguments'
    else if Pos('unknown tool', Text) = 1 then
      Code := 'unknown_tool'
    else if (Pos('run ' + AppName + ' bridge first', Text) > 0) and
            ((Pos('no folder ', Text) > 0) or
             (Pos('no ' + ManifestFileName + ' in ', Text) > 0)) then
      Code := 'not_bridged'
    else if (Pos('no ' + CasesFileName + ' in ', Text) = 1) or
            (Pos('run record first', Text) > 0) or
            (Pos('no recorded cases', Text) > 0) or
            (Pos('(run ' + AppName + ' record first)', Text) > 0) then
      Code := 'no_recording'
    else if Pos('changed since it was recorded', Text) > 0 then
      Code := 'stale_recording'
    else if (Pos('mismatches remain', Text) > 0) or
            ((Pos('diff: ', Text) > 0) and (Pos('mismatch', Text) > 0)) then
      Code := 'cases_mismatch'
    else if Pos('is older than', Text) > 0 then
      Code := 'stale_build'
    else if (Pos('no folder ', Text) > 0) or (Pos('No such file or directory', Text) > 0) then
      Code := 'not_found'
    else if (Pos('harness binary missing', Text) > 0) or (Pos('failed (exit ', Text) > 0) then
      Code := 'build_failed';

    Struct.Add('code', Code);
    Struct.Add('message', Text);
    Struct.Add('retryable', False);

    TargetPath := '<crate>';
    if Args <> nil then
    begin
      if Args.Find('crate') <> nil then TargetPath := Args.Strings['crate']
      else if Args.Find('repo') <> nil then TargetPath := Args.Strings['repo']
      else if Args.Find('root') <> nil then TargetPath := Args.Strings['root'];
    end;

    if Code = 'no_recording' then
      Struct.Add('next', 'pascal-anything record ' + TargetPath)
    else if Code = 'stale_recording' then
      Struct.Add('next', 'pascal-anything record ' + TargetPath)
    else if Code = 'not_bridged' then
      Struct.Add('next', AppName + ' bridge <root> <unit>')
    else if Code = 'cases_mismatch' then
      Struct.Add('next', 'pascal-anything diff ' + TargetPath)
    else if Code = 'stale_build' then
      Struct.Add('next', 'pascal-anything build ' + TargetPath)
    else if Code = 'build_failed' then
      Struct.Add('next', 'fix the compiler errors in the message, then ' +
        AppName + ' build ' + TargetPath)
    else if Code = 'unknown_tool' then
      Struct.Add('next', 'call tools/list for the tool names')
    else if Code = 'owner_decision_required' then
      Struct.Add('next', 'ask the user, and wait for their answer');
  end
  else
  begin
    Struct.Add('ok', True);
    Struct.Add('output', Text);
  end;
  Result.Add('structuredContent', Struct);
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

function CheckFloat(Args: TJSONObject; const Key: string; out Val: Double; out HasVal: Boolean; out ErrMsg: string): Boolean;
var
  D: TJSONData;
begin
  Result := True;
  Val := 0.0;
  HasVal := False;
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find(Key);
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtNumber then
  begin
    ErrMsg := '`' + Key + '` must be a number';
    Exit(False);
  end;
  Val := D.AsFloat;
  HasVal := True;
end;

function CheckTimeout(Args: TJSONObject; out Secs: Integer; out HasVal: Boolean; out ErrMsg: string): Boolean;
var
  D: TJSONData;
begin
  Result := True;
  Secs := 0;
  HasVal := False;
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find('timeout');
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if (D.JSONType <> jtNumber) or (Pos('.', D.AsString) > 0) then
  begin
    ErrMsg := '`timeout` must be a whole number of seconds, not ' + D.AsJSON;
    Exit(False);
  end;
  Secs := D.AsInteger;
  if Secs < 1 then
  begin
    ErrMsg := '`timeout` must be at least 1, not ' + IntToStr(Secs);
    Exit(False);
  end;
  HasVal := True;
end;

function CheckLang(Args: TJSONObject; out Lang: string; out ErrMsg: string): Boolean;
var
  D: TJSONData;
  S: string;
begin
  Result := True;
  Lang := '';
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find('lang');
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtString then
  begin
    ErrMsg := '`lang` must be a language name, not ' + D.AsJSON;
    Exit(False);
  end;
  S := LowerCase(Trim(D.AsString));
  if (S <> 'pascal') and (S <> 'typescript') and (S <> 'python') and
     (S <> 'go') and (S <> 'rust') and (S <> 'php') and (S <> 'ruby') and
     (S <> 'java') and (S <> 'csharp') and (S <> 'c') and (S <> 'swift') and
     (S <> 'delphi') then
  begin
    ErrMsg := '`lang` must be a language name, not ' + D.AsString;
    Exit(False);
  end;
  Lang := S;
end;

function CheckEndState(Args: TJSONObject; out EndState: string; out ErrMsg: string): Boolean;
var
  D: TJSONData;
  S: string;
begin
  Result := True;
  EndState := 'replace';
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find('end_state');
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtString then
  begin
    ErrMsg := '`end_state` must be "replace", "bindings" or "scaffold", not ' + D.AsJSON;
    Exit(False);
  end;
  S := LowerCase(Trim(D.AsString));
  if (S <> 'replace') and (S <> 'bindings') and (S <> 'scaffold') then
  begin
    ErrMsg := '`end_state` must be "replace", "bindings" or "scaffold", not ' + D.AsString;
    Exit(False);
  end;
  EndState := S;
end;

function CheckKind(Args: TJSONObject; out Kind: string; out ErrMsg: string): Boolean;
var
  D: TJSONData;
  S: string;
begin
  Result := True;
  Kind := 'fpc';
  ErrMsg := '';
  if Args = nil then
    Exit;
  D := Args.Find('kind');
  if (D = nil) or (D.JSONType = jtNull) then
    Exit;
  if D.JSONType <> jtString then
  begin
    ErrMsg := '`kind` must be "fpc", "lazarus" or "standalone", not ' + D.AsJSON;
    Exit(False);
  end;
  S := LowerCase(Trim(D.AsString));
  if (S <> 'fpc') and (S <> 'lazarus') and (S <> 'standalone') then
  begin
    ErrMsg := '`kind` must be "fpc", "lazarus" or "standalone", not ' + D.AsString;
    Exit(False);
  end;
  Kind := S;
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
  Root, UnitId, Crate, Inputs, EndState, Repo, AddRule, Dummy, ErrMsg, OutText, Lang: string;
  Sandbox, Twice, BridgeForce, HasFloatTol, HasTimeout, HasNum, AllowLargeTol: Boolean;
  FloatTol: Double;
  LoosenMsg: string;
  TimeoutSecs, Rounds, FuzzCount: Integer;
  Seed: Cardinal;
  CmdList: TStringList;
  ToolJson: Boolean;
begin
  if Name = '' then
    Exit(TextContent('unknown tool', True, Args));

  LoosenMsg := RefuseLoosening(Name, Args);
  if LoosenMsg <> '' then
    Exit(TextContent(LoosenMsg, True, Args));

  Root := '.';
  UnitId := '';
  Crate := '.';
  Inputs := '';
  EndState := 'replace';
  Repo := '.';
  AddRule := '';
  Dummy := '';
  ErrMsg := '';
  Lang := '';
  Sandbox := False;
  Twice := False;
  BridgeForce := False;
  HasFloatTol := False;
  FloatTol := 0.0;
  HasTimeout := False;
  TimeoutSecs := 0;
  Rounds := 3;
  FuzzCount := 20;
  Seed := 1;
  CmdList := nil;
  ToolJson := False;

  case Name of
    'doctor': ;
    'rules':
      begin
        if not CheckStr(Args, 'repo', Repo, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'add', AddRule, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'analyze':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckLang(Args, Lang, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'bridge':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'unit', UnitId, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckEndState(Args, EndState, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckKind(Args, Dummy, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'out', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'name', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'force', BridgeForce, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
        if (Root = '') or (UnitId = '') then
        begin
          ErrMsg := '';
          if Root = '' then
            ErrMsg := '<root>';
          if UnitId = '' then
          begin
            if ErrMsg <> '' then
              ErrMsg := ErrMsg + ', ';
            ErrMsg := ErrMsg + '<unit>';
          end;
          Exit(TextContent('the following required arguments were not provided: ' + ErrMsg, True, Args));
        end;
      end;
    'record':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'inputs', Inputs, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'sandbox', Sandbox, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'twice', Twice, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'device', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'build':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'diff':
      begin
        if not CheckBool(Args, 'allow_large_tolerance', AllowLargeTol, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckFloat(Args, 'float_tolerance', FloatTol, HasFloatTol, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if HasFloatTol then
        begin
          AllowLargeTol := AllowLargeTol and McpAllowLoosening;
          if not CheckFloatTolerance(FloatTol, ErrMsg, AllowLargeTol) then
            Exit(TextContent(ErrMsg, True, Args));
        end;
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'device', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'jni_libs', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'sandbox', Sandbox, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'shadow':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'sandbox', Sandbox, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'bench':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckFloat(Args, 'rounds', FloatTol, HasNum, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if HasNum then
        begin
          if FloatTol < 1 then
            Exit(TextContent('`rounds` must be at least 1, not ' + FloatToStr(FloatTol), True, Args));
          Rounds := Trunc(FloatTol);
        end;
      end;
    'fuzz':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckFloat(Args, 'seed', FloatTol, HasNum, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if HasNum then
        begin
          if FloatTol < 0 then
            Exit(TextContent('`seed` must be at least 0, not ' + FloatToStr(FloatTol), True, Args));
          Seed := Cardinal(Trunc(FloatTol));
        end;
        if not CheckFloat(Args, 'count', FloatTol, HasNum, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if HasNum then
        begin
          if FloatTol < 1 then
            Exit(TextContent('`count` must be at least 1, not ' + FloatToStr(FloatTol), True, Args));
          FuzzCount := Trunc(FloatTol);
        end;
        if not CheckBool(Args, 'sandbox', Sandbox, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'cases':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'json', ToolJson, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'next':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckBool(Args, 'json', ToolJson, ErrMsg, False) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'skill-eval': ;
    'gate':
      begin
        if not CheckStr(Args, 'crate', Crate, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'log':
      begin
        if not CheckStr(Args, 'repo', Repo, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
      end;
    'go':
      begin
        if not CheckStr(Args, 'root', Root, ErrMsg, '.') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckLang(Args, Lang, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckTimeout(Args, TimeoutSecs, HasTimeout, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'agent', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStr(Args, 'function', Dummy, ErrMsg, '') then
          Exit(TextContent(ErrMsg, True, Args));
        if not CheckStrList(Args, 'command', CmdList, ErrMsg) then
          Exit(TextContent(ErrMsg, True, Args));
      end;
  else
    Exit(TextContent('unknown tool: ' + Name, True, Args));
  end;

  Code := 1;
  BeginCapture;
  try
    case Name of
      'doctor': Code := CmdDoctor;
      'rules': Code := CmdRules(Repo, AddRule);
      'analyze': Code := CmdAnalyze(Root, False, False, '', Lang);
      'bridge': Code := CmdBridge(Root, UnitId, '', '', BridgeForce, False, EndState);
      'record': Code := CmdRecord(Crate, 50, Inputs, Sandbox, Twice);
      'build': Code := CmdBuild(Crate);
      'diff': Code := CmdDiff(Crate, FloatTol, Sandbox);
      'shadow': Code := CmdShadow(Crate, Sandbox);
      'bench': Code := CmdBench(Crate, Rounds);
      'fuzz': Code := CmdFuzz(Crate, Seed, FuzzCount, Sandbox);
      'cases': Code := CmdCases(Crate, ToolJson);
      'next': Code := CmdNext(Root, ToolJson);
      'skill-eval': Code := CmdSkillEval;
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
    Result := TextContent(OutText, False, Args)
  else
    Result := TextContent(OutText + LineEnding + Name + ' failed (exit ' +
      IntToStr(Code) + ')', True, Args);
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
    ResultObj.Add('protocolVersion', NegotiateProtocolVersion(Request));
    ResultObj.Add('capabilities', Caps);
    ResultObj.Add('serverInfo', ServerInfo);
    ResultObj.Add('instructions',
      'Rewrite TypeScript/JavaScript, Python, C, Go, Ruby, Java, Kotlin, PHP, C#, ' +
      'PowerShell, Swift or Delphi apps in Free Pascal/Lazarus, one verified piece at a time. Loop per unit: ' +
      'analyze -> bridge -> record -> (port src/port.pas) -> build -> diff -> gate. ' +
      'shadow, bench and fuzz are extra checks; gate is still the done bar. ' +
      'A name that was not recorded is unknown, not absent. A recorded name the original no longer exports is an inventory gap; re-record instead of editing cases. ' +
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

function HasMcpFlag(const Flag: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to ParamCount do
    if ParamStr(I) = Flag then
      Exit(True);
  Result := False;
end;

function CmdMcp: Integer;
var
  Line, Resp: string;
  Data: TJSONData;
  Req: TJSONObject;
  LineBytes: Integer;
begin
  McpAllowLoosening := HasMcpFlag('--allow-loosening');
  while not EOF(Input) do
  begin
    ReadLn(Line);
    if Trim(Line) = '' then
      Continue;
    LineBytes := Length(Line);
    {$IFDEF FPC}
    LineBytes := Length(UTF8Encode(Line));
    {$ENDIF}
    if LineBytes > McpMaxRequestBytes then
    begin
      WriteLine(ErrResult(nil, -32600, 'request line exceeds 32 MiB'));
      Continue;
    end;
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
