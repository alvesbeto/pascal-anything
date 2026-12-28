program pascalanything;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, fpjson, pa_util, pa_cmds, pa_mcp;

function HasFlag(const Flag: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if ParamStr(I) = Flag then
      Exit(True);
end;

function WantsJson: Boolean;
begin
  Result := HasFlag('--json');
end;

function UsageFailure(const ACmd, AMessage: string): Integer;
var
  Root, Err: TJSONObject;
begin
  if WantsJson then
  begin
    Root := TJSONObject.Create;
    try
      Root.Strings['schema'] := AppName + '/error@1';
      Err := TJSONObject.Create;
      Err.Strings['code'] := 'usage';
      Err.Strings['command'] := ACmd;
      Err.Strings['message'] := AMessage;
      Root.Add('error', Err);
      WriteLn(Root.AsJSON);
    finally
      Root.Free;
    end;
  end;
  SayErr(AMessage);
  Result := 2;
end;

function MissingNames(const AValues, ANames: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(AValues) do
    if AValues[I] = '' then
    begin
      if Result <> '' then
        Result := Result + ', ';
      Result := Result + ANames[I];
    end;
end;

function UsageMessage(const AUsage, AMissing: string): string;
begin
  if AMissing = '' then
    Result := AUsage
  else
    Result := 'the following required arguments were not provided: ' + AMissing +
      '; ' + AUsage;
end;

function OptValue(const Flag: string; const DefaultVal: string = ''): string;
var
  I: Integer;
begin
  Result := DefaultVal;
  for I := 1 to ParamCount - 1 do
    if ParamStr(I) = Flag then
      Exit(ParamStr(I + 1));
end;

function CollectAfterDashDash: TStringList;
var
  I: Integer;
  Seen: Boolean;
begin
  Result := TStringList.Create;
  Seen := False;
  for I := 1 to ParamCount do
  begin
    if Seen then
      Result.Add(ParamStr(I))
    else if ParamStr(I) = '--' then
      Seen := True;
  end;
end;

function NextPositional(var Idx: Integer): string;
var
  S: string;
begin
  Result := '';
  while Idx <= ParamCount do
  begin
    S := ParamStr(Idx);
    Inc(Idx);
    if S = '--' then
    begin
      Result := '';
      Exit;
    end;
    if (S = '--json') or (S = '--whole-app') or (S = '--force') or
       (S = '--reset-stubs') or (S = '--sandbox') or (S = '--twice') or
       (S = '--allow-large-tolerance') or (S = '--allow-loosening') then
      Continue;
    if (S = '--lang') or (S = '-o') or (S = '--out') or (S = '--name') or
       (S = '--count') or (S = '--inputs') or (S = '--end-state') or (S = '--add') or
       (S = '--float-tolerance') or (S = '--seed') or (S = '--rounds') then
    begin
      Inc(Idx); { skip value }
      Continue;
    end;
    if (Length(S) > 0) and (S[1] = '-') then
      Continue;
    Exit(S);
  end;
end;

var
  Cmd: string;
  Idx: Integer;
  Root, UnitId, OutDir, Name, Lang, OutFile, Inputs, TolStr: string;
  FloatTol: Double;
  Count, Parsed: Integer;
  Seed: Cardinal;
  Workload: TStringList;
  Code: Integer;
  RepoRoot: string;
begin
  if ParamCount < 1 then
  begin
    Halt(CmdHelp);
  end;

  Cmd := LowerCase(ParamStr(1));
  if HasFlag('--version') or HasFlag('-V') or (Cmd = 'version') or (Cmd = '-v') or (Cmd = '--version') then
  begin
    Halt(CmdVersion(HasFlag('--json')));
  end;

  Idx := 2;
  RepoRoot := AbsolutePath(PathJoin(ExtractFilePath(ParamStr(0)), '..'));
  if not DirectoryExists(PathJoin(RepoRoot, 'skills')) then
    RepoRoot := GetCurrentDir;

  case Cmd of
    'help', '-h', '--help':
      Code := CmdHelp;
    'version', '-V', '--version':
      Code := CmdVersion;
    'doctor':
      Code := CmdDoctor(HasFlag('--json'));
    'rules':
      begin
        Root := NextPositional(Idx);
        Code := CmdRules(Root, OptValue('--add', ''));
      end;
    'setup':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := RepoRoot;
        Code := CmdSetup(AbsolutePath(Root));
      end;
    'analyze':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Lang := OptValue('--lang', '');
        OutFile := OptValue('-o', OptValue('--out', ''));
        Code := CmdAnalyze(Root, HasFlag('--json'), HasFlag('--whole-app'),
          OutFile, Lang);
      end;
    'bridge':
      begin
        Root := NextPositional(Idx);
        UnitId := NextPositional(Idx);
        if (Root = '') or (UnitId = '') then
          Code := UsageFailure('bridge', UsageMessage(
            'usage: pascal-anything bridge <root> <unit> [--end-state replace|bindings|scaffold]',
            MissingNames([Root, UnitId], ['<root>', '<unit>'])))
        else
        begin
          OutDir := OptValue('--out', '');
          Name := OptValue('--name', '');
          Code := CmdBridge(Root, UnitId, OutDir, Name, HasFlag('--force'),
            HasFlag('--reset-stubs'), OptValue('--end-state', 'replace'));
        end;
      end;
    'record':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Count := StrToIntDef(OptValue('--count', '200'), 200);
        Inputs := OptValue('--inputs', '');
        Code := CmdRecord(Root, Count, Inputs, HasFlag('--sandbox'), HasFlag('--twice'));
      end;
    'build':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdBuild(Root);
      end;
    'diff':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        TolStr := OptValue('--float-tolerance', '');
        FloatTol := 0.0;
        if TolStr <> '' then
        begin
          Val(TolStr, FloatTol, Code);
          if (Code <> 0) or (not CheckFloatTolerance(FloatTol, TolStr, HasFlag('--allow-large-tolerance'))) then
            Halt(UsageFailure('diff', TolStr));
        end;
        Code := CmdDiff(Root, FloatTol, HasFlag('--sandbox'));
      end;
    'shadow':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdShadow(Root, HasFlag('--sandbox'));
      end;
    'bench':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Count := StrToIntDef(OptValue('--rounds', '3'), -1);
        if Count < 1 then
          Code := UsageFailure('bench', '--rounds must be at least 1, not ' +
            OptValue('--rounds', '3'))
        else
          Code := CmdBench(Root, Count);
      end;
    'fuzz':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        TolStr := OptValue('--seed', '1');
        Val(TolStr, Parsed, Code);
        if (Code <> 0) or (Parsed < 0) then
          Halt(UsageFailure('fuzz', '--seed must be at least 0, not ' + TolStr));
        Seed := Cardinal(Parsed);
        TolStr := OptValue('--count', '20');
        Val(TolStr, Parsed, Code);
        if (Code <> 0) or (Parsed < 1) then
          Halt(UsageFailure('fuzz', '--count must be at least 1, not ' + TolStr));
        Code := CmdFuzz(Root, Seed, Parsed, HasFlag('--sandbox'));
      end;
    'cases':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdCases(Root, HasFlag('--json'));
      end;
    'next':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdNext(Root, HasFlag('--json'));
      end;
    'skill-eval':
      Code := CmdSkillEval;
    'gate':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdGate(Root);
      end;
    'go':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Workload := CollectAfterDashDash;
        try
          Code := CmdGo(Root, Workload);
        finally
          Workload.Free;
        end;
      end;
    'enable':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdEnable(Root, True);
      end;
    'disable':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdEnable(Root, False);
      end;
    'report':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdReport(Root);
      end;
    'log':
      begin
        Root := NextPositional(Idx);
        if Root = '' then
          Root := '.';
        Code := CmdLog(Root, HasFlag('--json'));
      end;
    'mcp':
      Code := CmdMcp;
  else
  begin
    if WantsJson then
      Halt(UsageFailure(Cmd, 'unknown command: ' + Cmd));
    SayErr('unknown command: ' + Cmd);
    Code := CmdHelp;
    if Code = 0 then
      Code := 2;
  end;
  end;

  Halt(Code);
end.
