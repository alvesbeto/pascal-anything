unit pa_cmds;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, StrUtils, fpjson, jsonparser, pa_util;

function CmdDoctor(AsJson: Boolean = False): Integer;
function CmdSetup(const ARoot: string): Integer;
function CmdAnalyze(const ARoot: string; AsJson, WholeApp: Boolean;
  const OutFile, LangOverride: string): Integer;
function CmdBridge(const ARoot, AUnit, OutDir, PkgName: string;
  Force, ResetStubs: Boolean; const EndState: string = 'replace'): Integer;
function CmdRecord(const ACrate: string; Count: Integer;
  const InputsFile: string; Sandbox: Boolean = False;
  Twice: Boolean = False): Integer;
function CmdBuild(const ACrate: string): Integer;
function CmdDiff(const ACrate: string; FloatTolerance: Double = 0.0;
  Sandbox: Boolean = False): Integer;
function CmdShadow(const ACrate: string; Sandbox: Boolean = False): Integer;
function CmdBench(const ACrate: string; Rounds: Integer): Integer;
function CmdFuzz(const ACrate: string; Seed: Cardinal; Count: Integer;
  Sandbox: Boolean = False): Integer;
function CmdCases(const ACrate: string; AsJson: Boolean = False): Integer;
function CmdNext(const ARoot: string; AsJson: Boolean = False): Integer;
function CmdSkillEval: Integer;
function CmdGate(const ACrate: string): Integer;
function CmdGo(const ARoot: string; const Workload: TStringList): Integer;
function CmdReport(const ACrate: string): Integer;
function CmdEnable(const ACrate: string; Enable: Boolean): Integer;
function CmdLog(const ATarget: string; AsJson: Boolean): Integer;
function CmdRules(const ARoot: string = ''; const AddRule: string = ''): Integer;
function CmdVersion(AsJson: Boolean = False): Integer;
function CmdHelp: Integer;

implementation

type
  TCheck = record
    Name: string;
    Passed: Boolean;
    Detail: string;
    Fix: string;
  end;

function LoadManifest(const ACrate: string; out Obj: TJSONObject): Boolean;
var
  Path, Raw: string;
  Data: TJSONData;
begin
  Result := False;
  Obj := nil;
  Path := PathJoin(ACrate, ManifestFileName);
  if not FileExists(Path) then
    Exit;
  Raw := ReadTextFile(Path);
  Data := GetJSON(Raw);
  if not (Data is TJSONObject) then
  begin
    Data.Free;
    Exit;
  end;
  Obj := TJSONObject(Data);
  Result := True;
end;

function CratePreflight(const ACrate: string): Integer;
var
  Path: string;
begin
  if not DirectoryExists(ACrate) then
  begin
    SayErr('no folder ' + ACrate + ' (run ' + AppName + ' bridge first)');
    Exit(2);
  end;
  Path := PathJoin(ACrate, ManifestFileName);
  if not FileExists(Path) then
  begin
    SayErr('no ' + ManifestFileName + ' in ' + ACrate + ' (run ' + AppName + ' bridge first)');
    Exit(2);
  end;
  Result := 0;
end;

function WriteManifest(const ACrate: string; Obj: TJSONObject): Boolean;
begin
  WriteTextFile(PathJoin(ACrate, ManifestFileName), Obj.FormatJSON);
  Result := True;
end;

function JsonStr(Obj: TJSONObject; const Key, DefaultVal: string): string;
var
  D: TJSONData;
begin
  D := Obj.Find(Key);
  if D = nil then
    Result := DefaultVal
  else
    Result := D.AsString;
end;

function JsonBool(Obj: TJSONObject; const Key: string; DefaultVal: Boolean): Boolean;
var
  D: TJSONData;
begin
  D := Obj.Find(Key);
  if D = nil then
    Result := DefaultVal
  else
    Result := D.AsBoolean;
end;

function JsonInt(Obj: TJSONObject; const Key: string; DefaultVal: Integer): Integer;
var
  D: TJSONData;
begin
  D := Obj.Find(Key);
  if D = nil then
    Result := DefaultVal
  else
    Result := D.AsInteger;
end;

function MarkdownCell(const S: string): string;
begin
  Result := StringReplace(StringReplace(S, '`', '''', [rfReplaceAll]), '|', '\|', [rfReplaceAll]);
end;

function FormSiblingName(const APasPath: string): string;
begin
  Result := '';
  if LowerCase(ExtractFileExt(APasPath)) <> '.pas' then
    Exit;
  if FileExists(ChangeFileExt(APasPath, '.dfm')) then
    Result := ExtractFileName(ChangeFileExt(APasPath, '.dfm'))
  else if FileExists(ChangeFileExt(APasPath, '.fmx')) then
    Result := ExtractFileName(ChangeFileExt(APasPath, '.fmx'));
end;

function DelphiSourceRank(const APath: string): Integer;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(APath));
  if Ext = '.dpr' then
    Exit(3);
  if Ext = '.dpk' then
    Exit(2);
  if Ext = '.pas' then
  begin
    if FormSiblingName(APath) <> '' then
      Exit(1);
    Exit(0);
  end;
  Result := 4;
end;

function CompareDelphiSources(List: TStringList; Index1, Index2: Integer): Integer;
begin
  Result := DelphiSourceRank(List[Index1]) - DelphiSourceRank(List[Index2]);
  if Result = 0 then
    Result := CompareText(List[Index1], List[Index2]);
end;

procedure OrderSources(const Lang: string; Files: TStringList);
begin
  if (Lang <> 'delphi') or (Files = nil) then
    Exit;
  Files.Sorted := False;
  Files.CustomSort(@CompareDelphiSources);
end;

function EndStateDescription(const State: string): string;
begin
  case LowerCase(State) of
    'replace': Result := 'replace: delete the original once callers use the Pascal';
    'bindings': Result := 'bindings: the bindings stay as public API: version and document them';
    'scaffold': Result := 'scaffold: delete the bindings at cut-over';
  else
    Result := 'not chosen';
  end;
end;

procedure FindAllFiles(List: TStringList; const ADir: string; Recursive: Boolean);
var
  Info: TSearchRec;
  Sub: string;
begin
  if FindFirst(PathJoin(ADir, '*'), faAnyFile, Info) = 0 then
  try
    repeat
      if (Info.Name = '.') or (Info.Name = '..') then
        Continue;
      Sub := PathJoin(ADir, Info.Name);
      if (Info.Attr and faDirectory) <> 0 then
      begin
        if Recursive then
          FindAllFiles(List, Sub, True);
      end
      else
        List.Add(Sub);
    until FindNext(Info) <> 0;
  finally
    FindClose(Info);
  end;
end;

function ListSourceFiles(const ARoot: string; Exts: TStringList): TStringList;
var
  All: TStringList;
  I: Integer;
  Ext: string;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  All := TStringList.Create;
  try
    FindAllFiles(All, ARoot, True);
    for I := 0 to All.Count - 1 do
    begin
      if PathHasSegment(All[I], '.git') or
         PathHasSegment(All[I], 'node_modules') or
         PathHasSegment(All[I], 'vendor') or
         PathHasSegment(All[I], 'pascal') or
         PathHasSegment(All[I], 'lazarus') then
        Continue;
      Ext := LowerCase(ExtractFileExt(All[I]));
      if Exts.IndexOf(Ext) >= 0 then
        Result.Add(All[I]);
    end;
  finally
    All.Free;
  end;
end;

procedure FillExts(const Lang: string; out Exts: TStringList);
begin
  Exts := TStringList.Create;
  case Lang of
    'typescript':
      begin
        Exts.Add('.ts'); Exts.Add('.tsx'); Exts.Add('.js');
        Exts.Add('.jsx'); Exts.Add('.mjs'); Exts.Add('.cjs');
      end;
    'python': Exts.Add('.py');
    'go': Exts.Add('.go');
    'rust': Exts.Add('.rs');
    'php': Exts.Add('.php');
    'ruby': Exts.Add('.rb');
    'java': Exts.Add('.java');
    'csharp': Exts.Add('.cs');
    'c':
      begin
        Exts.Add('.c'); Exts.Add('.h');
      end;
    'swift': Exts.Add('.swift');
    'delphi':
      begin
        Exts.Add('.pas'); Exts.Add('.dpr'); Exts.Add('.dpk');
      end;
    'pascal':
      begin
        Exts.Add('.pas'); Exts.Add('.pp'); Exts.Add('.lpr'); Exts.Add('.dpr');
      end;
  else
    begin
      Exts.Add('.ts'); Exts.Add('.js'); Exts.Add('.py'); Exts.Add('.go');
      Exts.Add('.rs'); Exts.Add('.php'); Exts.Add('.rb'); Exts.Add('.java');
      Exts.Add('.cs'); Exts.Add('.c'); Exts.Add('.h');
      Exts.Add('.swift'); Exts.Add('.pas'); Exts.Add('.dpr'); Exts.Add('.dpk');
    end;
  end;
end;

function CmdDoctor(AsJson: Boolean = False): Integer;
var
  Ok: Boolean;
  Py, Laz, MissingList: string;
  I: Integer;
  Checks: TJSONArray;
  Missing: TStringList;
  Root: TJSONObject;

  procedure AddCheck(const AName, AStatus, ADetail, AFix: string; ARequired: Boolean);
  var
    C: TJSONObject;
  begin
    if ARequired and (AStatus <> 'ok') then
    begin
      Ok := False;
      Missing.Add(AName);
    end;
    if AsJson then
    begin
      C := TJSONObject.Create;
      C.Strings['name'] := AName;
      C.Strings['status'] := AStatus;
      C.Add('required', ARequired);
      C.Strings['detail'] := ADetail;
      if AFix <> '' then
        C.Strings['fix'] := AFix;
      Checks.Add(C);
      Exit;
    end;
    if AStatus = 'ok' then
      Say(Format('[ok] %s: %s', [AName, ADetail]))
    else if AStatus = 'info' then
      Say(Format('[info] %s: %s', [AName, ADetail]))
    else if AStatus = 'warn' then
      Say(Format('[warn] %s — %s', [AName, ADetail]))
    else
      Say(Format('[missing] %s — %s', [AName, ADetail]));
  end;

  procedure Tool(const AName, ACmd, AHint: string; ARequired: Boolean);
  begin
    if Which(ACmd) <> '' then
      AddCheck(AName, 'ok', Which(ACmd), AHint, ARequired)
    else
      AddCheck(AName, 'missing', AHint, AHint, ARequired);
  end;

begin
  Ok := True;
  Checks := TJSONArray.Create;
  Missing := TStringList.Create;
  try
    if not AsJson then
      Say(AppName + ' doctor ' + AppVersion + ' (' + HostPlatform + ')');
    Tool('fpc', 'fpc', 'install Free Pascal for your OS (see README / docs/platforms.md)', True);
{$IFDEF CPUX86_64}
    Tool('ppcx64', 'ppcx64', 'ships with FPC; put the FPC bin dir on PATH', True);
{$ENDIF}
{$IFDEF CPUAARCH64}
    if Which('ppca64') <> '' then
      AddCheck('ppca64', 'ok', Which('ppca64'), 'install matching FPC', True)
    else if Which('ppcarm64') <> '' then
      AddCheck('ppcarm64', 'ok', Which('ppcarm64'), 'install matching FPC', True)
    else
      AddCheck('aarch64 code generator', 'missing', 'install matching FPC', 'install matching FPC', True);
{$ENDIF}
    Laz := Which('lazbuild');
    if Laz <> '' then
      AddCheck('lazbuild', 'ok', Laz, 'install Lazarus for your OS', False)
    else if FileExists(PathJoin3(PathJoin3(UserHomeDir, '.local', 'fpclaz'), 'lazarus',
              WithExeSuffix('lazbuild'))) then
      AddCheck('lazbuild', 'ok', 'fpclazup under ~/.local/fpclaz', 'install Lazarus for your OS', False)
    else
      AddCheck('lazbuild', 'warn', 'optional; install Lazarus for your OS', 'install Lazarus for your OS', False);
    if Which('node') <> '' then
      AddCheck('node', 'ok', Which('node'), 'install Node.js', False)
    else
      AddCheck('node', 'warn', 'useful when recording TypeScript/JavaScript apps', 'install Node.js', False);
    if Which('go') <> '' then
      AddCheck('go', 'ok', Which('go'), 'install Go', False)
    else
      AddCheck('go', 'warn', 'useful when recording Go packages', 'install Go', False);
    Py := FindPython;
    if Py <> '' then
      AddCheck('python', 'ok', Py, 'install Python 3', False)
    else
      AddCheck('python', 'warn', 'useful when recording Python apps (python3 or python)', 'install Python 3', False);
    if Which('dcc64') <> '' then
      AddCheck('dcc64', 'info', Which('dcc64') +
        ' (present; record still characterizes Delphi units with fpc -Mdelphi)', '', False)
    else if Which('dcc32') <> '' then
      AddCheck('dcc32', 'info', Which('dcc32') +
        ' (present; record still characterizes Delphi units with fpc -Mdelphi)', '', False)
    else
      AddCheck('dcc32', 'warn',
        'optional Embarcadero compiler; non-visual Delphi units are characterized with fpc -Mdelphi', '', False);
    if DirectoryExists(PathJoin(UserHomeDir, '.atomcode')) or (Which('atomcode') <> '') then
      AddCheck('atomcode', 'info', 'AtomCode folder or command found; run setup to merge MCP and install the skill', '', False);
{$IFDEF LINUX}
    if Which('bwrap') <> '' then
      AddCheck('sandbox', 'ok', Which('bwrap') + ' (bubblewrap; record --sandbox can run)', '', False)
    else
      AddCheck('sandbox', 'warn',
        'optional; install bubblewrap (bwrap) to run record --sandbox with network and filesystem isolation', '', False);
{$ENDIF}
{$IFDEF DARWIN}
    if Which('sandbox-exec') <> '' then
      AddCheck('sandbox', 'ok', Which('sandbox-exec') + ' (sandbox-exec; record --sandbox can run)', '', False)
    else
      AddCheck('sandbox', 'warn', 'sandbox-exec is missing', 'install sandbox-exec', False);
{$ENDIF}
{$IFDEF MSWINDOWS}
    AddCheck('sandbox', 'info', 'not applicable on Windows; record runs natively', '', False);
{$ENDIF}
{$IFDEF LINUX}
    if FileExists('/lib/x86_64-linux-gnu/libfbclient.so.2') or
       FileExists('/usr/lib/x86_64-linux-gnu/libfbclient.so.2') then
      AddCheck('firebird client', 'ok', 'libfbclient (system)', '', False)
    else
      AddCheck('firebird client', 'warn',
        'apt install libfbclient2 or use BelaOffice scripts/setup_local_deps.sh', '', False);
    if Which('isql-fb') <> '' then
      AddCheck('isql-fb', 'ok', Which('isql-fb'), 'firebird3.0-utils for SQL smoke', False)
    else
      AddCheck('isql-fb', 'warn', 'optional; firebird3.0-utils for SQL smoke', '', False);
{$ENDIF}
    if AsJson then
    begin
      Root := TJSONObject.Create;
      try
        Root.Add('ok', Ok);
        Root.Add('checks', Checks);
        Checks := nil;
        Say(Root.FormatJSON);
      finally
        Root.Free;
      end;
    end
    else if Ok then
      Say('Minimum CLI environment looks good.')
    else
    begin
      MissingList := '';
      for I := 0 to Missing.Count - 1 do
      begin
        if MissingList <> '' then
          MissingList := MissingList + ', ';
        MissingList := MissingList + Missing[I];
      end;
      Say('Required tool missing: ' + MissingList + '. Fix it and run doctor again.');
    end;
    if Ok then
      Result := 0
    else
      Result := 1;
  finally
    Checks.Free;
    Missing.Free;
  end;
end;

function AtomCodeMcpServersKey(Root: TJSONObject; out Key: string): Boolean;
begin
  Result := False;
  Key := 'mcpServers';
  if Root = nil then
    Exit(True);
  if (Root.Find('servers') <> nil) and (Root.Find('mcpServers') <> nil) then
  begin
    SayErr('AtomCode MCP settings have both `mcpServers` and `servers`; move every server into one key, then run setup again');
    Exit;
  end;
  if Root.Find('servers') <> nil then
    Key := 'servers';
  Result := True;
end;

procedure UpsertMcpServerEntry(Servers: TJSONObject; const Command: string; StripDisabled: Boolean);
var
  Entry, Existing: TJSONObject;
  Args: TJSONArray;
  Idx: Integer;
begin
  if (Servers.Find(AppName) <> nil) and not (Servers.Find(AppName) is TJSONObject) then
    raise Exception.Create('already has ' + AppName + ' in a shape that is not an object');
  Args := TJSONArray.Create;
  Args.Add('mcp');
  if Servers.Find(AppName) is TJSONObject then
  begin
    Existing := TJSONObject(Servers.Find(AppName));
    if (JsonStr(Existing, 'command', '') = Command) and
       (Existing.Find('args') is TJSONArray) and
       (TJSONArray(Existing.Find('args')).Count = 1) and
       (TJSONArray(Existing.Find('args')).Strings[0] = 'mcp') and
       ((not StripDisabled) or (Existing.Find('disabled') = nil)) then
    begin
      Args.Free;
      Exit;
    end;
    Idx := Existing.IndexOfName('command');
    if Idx >= 0 then
      Existing.Delete(Idx);
    Existing.Add('command', Command);
    Idx := Existing.IndexOfName('args');
    if Idx >= 0 then
      Existing.Delete(Idx);
    Existing.Add('args', Args);
    if StripDisabled then
    begin
      Idx := Existing.IndexOfName('disabled');
      if Idx >= 0 then
        Existing.Delete(Idx);
    end;
  end
  else
  begin
    Entry := TJSONObject.Create;
    Entry.Add('command', Command);
    Entry.Add('args', Args);
    Servers.Add(AppName, Entry);
  end;
end;

function MergeAgentMcpJson(const Path, Command: string; AtomCodeRules: Boolean; var Changed: Boolean): Boolean;
var
  Data: TJSONData;
  Root, Servers: TJSONObject;
  Key: string;
  BeforeWrite: string;
begin
  Result := True;
  if not FileExists(Path) or (Trim(ReadTextFile(Path)) = '') then
    Root := TJSONObject.Create
  else
  begin
    try
      Data := GetJSON(ReadTextFile(Path));
    except
      on E: Exception do
      begin
        SayErr(Path + ' is not valid JSON; left it unchanged');
        Exit(False);
      end;
    end;
    if not (Data is TJSONObject) then
    begin
      Data.Free;
      SayErr(Path + ' is not a JSON object; left it unchanged');
      Exit(False);
    end;
    Root := TJSONObject(Data);
  end;
  try
  try
    if AtomCodeRules then
    begin
      if not AtomCodeMcpServersKey(Root, Key) then
        Exit(False);
    end
    else
      Key := 'mcpServers';
    if not (Root.Find(Key) is TJSONObject) then
    begin
      if Root.Find(Key) <> nil then
      begin
        SayErr(Format('%s has `%s` that is not an object; left it unchanged', [Path, Key]));
        Exit(False);
      end;
      Servers := TJSONObject.Create;
      Root.Add(Key, Servers);
    end
    else
      Servers := TJSONObject(Root.Find(Key));
    BeforeWrite := Root.AsJSON;
    UpsertMcpServerEntry(Servers, Command, AtomCodeRules);
    if Root.AsJSON = BeforeWrite then
      Exit(True);
    Changed := True;
    WriteTextFile(Path, Root.FormatJSON + LineEnding);
    Say('Merged ' + AppName + ' into ' + Path);
  except
    on E: Exception do
    begin
      SayErr(Path + ': ' + E.Message + '; left it unchanged');
      Result := False;
    end;
  end;
  finally
    Root.Free;
  end;
end;

function MergeCursorMcp(const Home, Command: string; var Changed: Boolean): Boolean;
var
  Dir, Path: string;
begin
  Dir := PathJoin(Home, '.cursor');
  Path := PathJoin(Dir, 'mcp.json');
  EnsureDir(Dir);
  Result := MergeAgentMcpJson(Path, Command, False, Changed);
end;

function MergeAtomCodeMcp(const Home, Command: string; var Changed: Boolean): Boolean;
var
  Dir, Path: string;
begin
  Dir := PathJoin(Home, '.atomcode');
  Path := PathJoin(Dir, 'mcp.json');
  EnsureDir(Dir);
  Result := MergeAgentMcpJson(Path, Command, True, Changed);
end;

function CmdSetup(const ARoot: string): Integer;
var
  Home, AgentsDir, SkillDir, CursorSkillDir, AtomCodeSkillDir, ClaudeDir: string;
  SkillSrc, SkillMdDest, WholeAppDest, McpDest: string;
  SkillMdContent, WholeAppContent: string;
  SelfBin, McpJson: string;
  Changed: Boolean;

  procedure MaybeWrite(const APath, AContent: string);
  begin
    if FileExists(APath) and (Trim(ReadTextFile(APath)) = Trim(AContent)) then
      Exit;
    WriteTextFile(APath, AContent);
    Changed := True;
  end;

  procedure InstallSkillBundle(const DestDir: string);
  var
    Before: Boolean;
  begin
    Before := Changed;
    EnsureDir(DestDir);
    if FileExists(PathJoin(SkillSrc, 'SKILL.md')) then
    begin
      SkillMdDest := PathJoin(DestDir, 'SKILL.md');
      SkillMdContent := ReadTextFile(PathJoin(SkillSrc, 'SKILL.md'));
      MaybeWrite(SkillMdDest, SkillMdContent);
    end;
    if FileExists(PathJoin(SkillSrc, 'whole-app.md')) then
    begin
      WholeAppDest := PathJoin(DestDir, 'whole-app.md');
      WholeAppContent := ReadTextFile(PathJoin(SkillSrc, 'whole-app.md'));
      MaybeWrite(WholeAppDest, WholeAppContent);
    end;
    if FileExists(PathJoin(SkillSrc, 'backend-horse.md')) then
    begin
      WholeAppDest := PathJoin(DestDir, 'backend-horse.md');
      WholeAppContent := ReadTextFile(PathJoin(SkillSrc, 'backend-horse.md'));
      MaybeWrite(WholeAppDest, WholeAppContent);
    end;
    if FileExists(PathJoin(SkillSrc, 'acbr-reuse.md')) then
    begin
      WholeAppDest := PathJoin(DestDir, 'acbr-reuse.md');
      WholeAppContent := ReadTextFile(PathJoin(SkillSrc, 'acbr-reuse.md'));
      MaybeWrite(WholeAppDest, WholeAppContent);
    end;
    if Changed and not Before then
      Say('Skill installed at ' + DestDir);
  end;

begin
  Home := UserHomeDir;
  SelfBin := Which(AppName);
  if SelfBin = '' then
    SelfBin := Which(WithExeSuffix('pascalanything'));
  if SelfBin = '' then
    SelfBin := AbsolutePath(ParamStr(0));

  Changed := False;
  SkillSrc := PathJoin3(ARoot, 'skills', AppName);
  if DirectoryExists(SkillSrc) then
  begin
    AgentsDir := PathJoin(Home, '.agents');
    SkillDir := PathJoin3(AgentsDir, 'skills', AppName);
    InstallSkillBundle(SkillDir);
    CursorSkillDir := PathJoin(PathJoin3(Home, '.cursor', 'skills'), AppName);
    InstallSkillBundle(CursorSkillDir);
    AtomCodeSkillDir := PathJoin(PathJoin3(Home, '.atomcode', 'skills'), AppName);
    if DirectoryExists(PathJoin(Home, '.atomcode')) or FileExists(PathJoin(Home, '.atomcode/mcp.json')) or
       (Which('atomcode') <> '') then
      InstallSkillBundle(AtomCodeSkillDir);
  end
  else
    SayErr('skills/' + AppName + ' not found under ' + ARoot);

  ClaudeDir := PathJoin(Home, '.claude');
  EnsureDir(ClaudeDir);
  McpJson :=
    '{' + LineEnding +
    '  "mcpServers": {' + LineEnding +
    '    "pascal-anything": {' + LineEnding +
    '      "command": "' + StringReplace(SelfBin, '\', '/', [rfReplaceAll]) + '",' + LineEnding +
    '      "args": ["mcp"]' + LineEnding +
    '    }' + LineEnding +
    '  }' + LineEnding +
    '}' + LineEnding;
  McpDest := PathJoin(ClaudeDir, 'pascal-anything.mcp.json');
  MaybeWrite(McpDest, McpJson);
  MergeCursorMcp(Home, StringReplace(SelfBin, '\', '/', [rfReplaceAll]), Changed);
  if DirectoryExists(PathJoin(Home, '.atomcode')) or FileExists(PathJoin(Home, '.atomcode/mcp.json')) or
     (Which('atomcode') <> '') then
    MergeAtomCodeMcp(Home, StringReplace(SelfBin, '\', '/', [rfReplaceAll]), Changed);

  if not Changed then
    Say('pascal-anything is already set up')
  else
  begin
    Say('MCP snippet written to ' + McpDest);
    Say('Binary: ' + SelfBin);
    Say('Restart the agent after setup.');
  end;
  Result := 0;
end;

function CountOpenGaps(const Crate: string): Integer; forward;

function NormUnitKey(const S: string): string;
begin
  Result := LowerCase(StringReplace(Trim(S), '\', '/', [rfReplaceAll]));
  while (Result <> '') and ((Result[1] = '/') or (Copy(Result, 1, 2) = './')) do
  begin
    if Result[1] = '/' then
      Delete(Result, 1, 1)
    else
      Delete(Result, 1, 2);
  end;
end;

function UnitStatusPhrase(const Status, CrateRel: string): string;
begin
  if Status = 'gated' then
    Result := 'gated `' + CrateRel + '`'
  else if Status = 'bridged' then
    Result := 'bridged `' + CrateRel + '` (continue this crate; do not bridge again)'
  else
    Result := 'candidate';
end;

function LoadPortIndex(const Root: string): TJSONObject;
var
  PascalDir, CrateAbs, UnitName, Key, Status, CrateRel: string;
  Info: TSearchRec;
  Manifest: TJSONObject;
  Gaps, Existing: Integer;
  Prev: TJSONData;

  procedure Remember(const AKey, AStatus, ARel, AAbs: string);
  var
    Obj: TJSONObject;
  begin
    Existing := Result.IndexOfName(AKey);
    if Existing >= 0 then
    begin
      Prev := Result.Items[Existing];
      if (Prev is TJSONObject) and
         (JsonStr(TJSONObject(Prev), 'status', '') = 'gated') then
        Exit;
      Result.Delete(Existing);
    end;
    Obj := TJSONObject.Create;
    Obj.Add('status', AStatus);
    Obj.Add('crate_rel', ARel);
    Obj.Add('crate_abs', AAbs);
    Result.Add(AKey, Obj);
  end;

begin
  Result := TJSONObject.Create;
  PascalDir := PathJoin(Root, 'pascal');
  if not DirectoryExists(PascalDir) then
    Exit;
  if FindFirst(PathJoin(PascalDir, '*'), faAnyFile, Info) <> 0 then
    Exit;
  try
    repeat
      if (Info.Name = '.') or (Info.Name = '..') then
        Continue;
      if (Info.Attr and faDirectory) = 0 then
        Continue;
      CrateAbs := PathJoin(PascalDir, Info.Name);
      if not LoadManifest(CrateAbs, Manifest) then
        Continue;
      try
        UnitName := JsonStr(Manifest, 'unit', '');
        Key := NormUnitKey(UnitName);
        if Key = '' then
          Continue;
        Status := 'bridged';
        if JsonBool(Manifest, 'gate_passed', False) then
        begin
          Gaps := CountOpenGaps(CrateAbs);
          if Gaps = 0 then
            Status := 'gated';
        end;
        CrateRel := RelPath(Root, CrateAbs);
        Remember(Key, Status, CrateRel, CrateAbs);
      finally
        Manifest.Free;
      end;
    until FindNext(Info) <> 0;
  finally
    FindClose(Info);
  end;
end;

function CmdAnalyze(const ARoot: string; AsJson, WholeApp: Boolean;
  const OutFile, LangOverride: string): Integer;
var
  Root, Lang, UnitRel, Status, CrateRel, NextStatus, NextUnit, NextCrate, FormName: string;
  AppKind, MigTarget, HorseReason, AcbrReason: string;
  Files, Exts: TStringList;
  I: Integer;
  Plan, Ports, Entry, HorseObj, AcbrObj: TJSONObject;
  Arr, AcbrPkgs: TJSONArray;
  U: TJSONObject;
  Md: TStringList;
  AcbrList: TStringList;
  OutText: string;
  Found: TJSONData;
  HorseOk, AcbrOk: Boolean;
begin
  Root := AbsolutePath(ARoot);
  if not DirectoryExists(Root) then
  begin
    if FileExists(Root) then
    begin
      SayErr(Root + ' is a file; `analyze` takes the folder of the repository');
      Exit(1);
    end;
    SayErr('no folder ' + Root);
    Exit(1);
  end;
  if LangOverride <> '' then
    Lang := LowerCase(Trim(LangOverride))
  else
    Lang := DetectLang(Root);

  AppKind := DetectAppKind(Root);
  MigTarget := MigrationTargetForAppKind(AppKind);
  HorseOk := HorseBackendRecommended(Root, HorseReason);
  AcbrOk := AcbrReuseRecommended(Root, AcbrReason);
  AcbrList := TStringList.Create;

  FillExts(Lang, Exts);
  Files := ListSourceFiles(Root, Exts);
  Exts.Free;
  OrderSources(Lang, Files);
  try
    Plan := TJSONObject.Create;
    Arr := TJSONArray.Create;
    try
      Plan.Add('schema', SchemaAnalyze);
      Plan.Add('root', Root);
      Plan.Add('lang', Lang);
      Plan.Add('whole_app', WholeApp);
      Plan.Add('app_kind', AppKind);
      Plan.Add('target', MigTarget);
      HorseObj := TJSONObject.Create;
      HorseObj.Add('recommended', HorseOk);
      HorseObj.Add('reason', HorseReason);
      HorseObj.Add('skill', HorseBackendSkillRel);
      HorseObj.Add('ecosystem', HorseEcosystemDocRel);
      Plan.Add('horse', HorseObj);
      AcbrSuggestedPackages(Root, AcbrList);
      AcbrObj := TJSONObject.Create;
      AcbrObj.Add('recommended', AcbrOk);
      AcbrObj.Add('reason', AcbrReason);
      AcbrObj.Add('skill', AcbrReuseSkillRel);
      AcbrObj.Add('ecosystem', AcbrEcosystemDocRel);
      AcbrObj.Add('svnTrunk', 'https://svn.code.sf.net/p/acbr/code/trunk2');
      AcbrPkgs := TJSONArray.Create;
      for I := 0 to AcbrList.Count - 1 do
        AcbrPkgs.Add(AcbrList[I]);
      AcbrObj.Add('suggestedPackages', AcbrPkgs);
      Plan.Add('acbr', AcbrObj);
      if Lang = 'delphi' then
        Plan.Add('note',
          'Delphi source, not an existing Lazarus port. Bridge each .pas unit, ' +
          'characterize non-visual functions with fpc -Mdelphi, and map VCL onto LCL in port.pas.');
      Ports := LoadPortIndex(Root);
      if Files.Count = 0 then
        NextStatus := 'none'
      else
        NextStatus := 'gated';
      NextUnit := '';
      NextCrate := '';
      try
        for I := 0 to Files.Count - 1 do
        begin
          UnitRel := RelPath(Root, Files[I]);
          Status := 'candidate';
          CrateRel := '';
          Found := Ports.Find(NormUnitKey(UnitRel));
          if Found is TJSONObject then
          begin
            Entry := TJSONObject(Found);
            Status := JsonStr(Entry, 'status', 'candidate');
            CrateRel := JsonStr(Entry, 'crate_rel', '');
          end;
          U := TJSONObject.Create;
          U.Add('id', UnitRel);
          U.Add('path', UnitRel);
          U.Add('rank', I + 1);
          U.Add('bridge', 'fpc-package');
          U.Add('status', Status);
          if CrateRel <> '' then
            U.Add('crate', CrateRel);
          Arr.Add(U);
          if (Status <> 'gated') and (NextUnit = '') then
          begin
            NextStatus := Status;
            NextUnit := UnitRel;
            NextCrate := CrateRel;
          end;
        end;
      finally
        Ports.Free;
      end;
      Plan.Add('units', Arr);
      Plan.Add('next_status', NextStatus);
      Plan.Add('next_unit', NextUnit);
      if NextCrate <> '' then
        Plan.Add('next_crate', NextCrate);

      if AsJson then
        OutText := Plan.FormatJSON
      else
      begin
        Md := TStringList.Create;
        try
          Md.Add('# Migration plan → Free Pascal / Lazarus');
          Md.Add('');
          Md.Add('- root: `' + Root + '`');
          Md.Add('- detected language: **' + Lang + '**');
          Md.Add('- app kind: **' + AppKind + '**');
          if MigTarget = 'pascal-horse-backend' then
            Md.Add('- target: **Horse HTTP backend** (FPC console/Lazarus; MVC + middleware — [horse-backend.md](docs/horse-backend.md))')
          else if MigTarget = 'pascal-lazarus' then
            Md.Add('- target: **Pascal/Lazarus GUI** (FPC package + `port.pas`; official LCL/FCL first)')
          else
            Md.Add('- target: **Free Pascal / FCL** (no LCL unless the unit is UI)');
          if HorseOk then
            Md.Add('- Horse: **yes** — ' + HorseReason + '; skill `' + HorseBackendSkillRel + '`, catalog `' +
              HorseEcosystemDocRel + '`')
          else
            Md.Add('- Horse: **no** — ' + HorseReason);
          if AcbrOk then
            Md.Add('- ACBr: **yes** — ' + AcbrReason + '; packages `' + AcbrList.CommaText +
              '`; skill `' + AcbrReuseSkillRel + '`')
          else
            Md.Add('- ACBr: **no** — ' + AcbrReason);

          if WholeApp then
          begin
            Md.Add('- mode: whole app (unit by unit, then lift)');
            if MigTarget = 'pascal-horse-backend' then
            begin
              Md.Add('- Backend lift: `templates/horse/app.lpr`, MVC `src/{controllers,services,repositories,models}`');
              Md.Add('- Middleware: Jhonson + HandleException + CORS + Logger baseline; pick extras from `docs/horse-ecosystem.json` (Lazarus ✔ only unless user allows Delphi-only)');
              Md.Add('- Business logic stays Horse-free (gate via harness on services)');
            end
            else
            begin
              Md.Add('- GUI Windows: link `{$R *.res}` in `app.lpr` — [windows-lazarus-manifest.md](docs/windows-lazarus-manifest.md)');
              Md.Add('- Non-Delphi UI: inventory `act_*` / `on_action_id` → `TAction` + `OnUpdate` — [ui-event-fidelity.md](docs/ui-event-fidelity.md)');
              Md.Add('- Plan dependencies: TCP/UDP (Synapse/`blcksock`), SQL (SQLDB/Zeos), reports (Fortes CE) — [stack.md](docs/stack.md)');
              Md.Add('- Torrent/magnet ports: add golden magnet strings to bridge `TASK.md` and gate a non-visual parser unit first');
            end;
          end;
          if Lang = 'delphi' then
          begin
            Md.Add('- source: **Delphi** (`.dproj` / `.dpr` / `.dpk` / `.dfm` / `.fmx`)');
            Md.Add('- record: non-visual units via `fpc -Mdelphi` on the original source');
            Md.Add('- GUI: VCL → LCL; FireMonkey has no LCL twin and is rebuilt with LCL controls');
          end;
          Md.Add('');
          Md.Add('## Units (suggested order)');
          Md.Add('');
          Md.Add('A `gated` unit already passed `gate` with no open gap. Leave its `port.pas` alone.');
          Md.Add('');
          for I := 0 to Arr.Count - 1 do
          begin
            if not (Arr[I] is TJSONObject) then
              Continue;
            Entry := TJSONObject(Arr[I]);
            UnitRel := JsonStr(Entry, 'path', '');
            Status := JsonStr(Entry, 'status', 'candidate');
            CrateRel := JsonStr(Entry, 'crate', '');
            FormName := '';
            if (Lang = 'delphi') and (I < Files.Count) then
              FormName := FormSiblingName(Files[I]);
            if FormName <> '' then
              Md.Add(Format('%d. `%s` — form `%s` — %s',
                [I + 1, UnitRel, FormName, UnitStatusPhrase(Status, CrateRel)]))
            else
              Md.Add(Format('%d. `%s` — %s',
                [I + 1, UnitRel, UnitStatusPhrase(Status, CrateRel)]));
          end;
          if Files.Count = 0 then
            Md.Add('_No source files found for this language._');
          Md.Add('');
          if NextStatus = 'none' then
            Md.Add('Next: no source files for this language.')
          else if NextStatus = 'gated' then
            Md.Add('Next: every unit is gated. Do not bridge again.')
          else if NextStatus = 'bridged' then
            Md.Add('Next: continue `' + NextCrate + '` — do not bridge again. Then `build` and `gate`.')
          else
            Md.Add('Next: `pascal-anything bridge <root> ' + NextUnit + '`');
          OutText := Md.Text;
        finally
          Md.Free;
        end;
      end;

      if OutFile <> '' then
      begin
        WriteTextFile(OutFile, OutText);
        Say('Plan written to ' + OutFile);
      end
      else
        Say(OutText);
      Result := 0;
    finally
      Plan.Free;
    end;
  finally
    AcbrList.Free;
    Files.Free;
  end;
end;

function BridgeStubPort(const UnitName, SrcLang: string): string;
begin
  Result :=
    'unit port;' + LineEnding +
    LineEnding +
    '{ From: ' + UnitName + ' (' + SrcLang + ') }' + LineEnding +
    LineEnding +
    '{$mode objfpc}{$H+}' + LineEnding +
    LineEnding +
    'interface' + LineEnding +
    LineEnding +
    'implementation' + LineEnding +
    LineEnding +
    'end.' + LineEnding;
end;

function BridgeHarness(const PkgName: string): string;
begin
  Result :=
    'program harness;' + LineEnding +
    LineEnding +
    '{$mode objfpc}{$H+}' + LineEnding +
    LineEnding +
    'uses' + LineEnding +
    '  SysUtils, Classes, fpjson, jsonparser, port;' + LineEnding +
    LineEnding +
    'var' + LineEnding +
    '  SL: TStringList;' + LineEnding +
    '  I: Integer;' + LineEnding +
    '  Line: string;' + LineEnding +
    'begin' + LineEnding +
    '  if ParamCount < 1 then' + LineEnding +
    '  begin' + LineEnding +
    '    WriteLn(StdErr, ''usage: harness <cases.jsonl>'');' + LineEnding +
    '    Halt(2);' + LineEnding +
    '  end;' + LineEnding +
    '  SL := TStringList.Create;' + LineEnding +
    '  try' + LineEnding +
    '    SL.LoadFromFile(ParamStr(1));' + LineEnding +
    '    for I := 0 to SL.Count - 1 do' + LineEnding +
    '    begin' + LineEnding +
    '      Line := Trim(SL[I]);' + LineEnding +
    '      if Line = '''' then Continue;' + LineEnding +
    '      WriteLn(Line);' + LineEnding +
    '    end;' + LineEnding +
    '  finally' + LineEnding +
    '    SL.Free;' + LineEnding +
    '  end;' + LineEnding +
    'end.' + LineEnding;
end;

function CmdBridge(const ARoot, AUnit, OutDir, PkgName: string;
  Force, ResetStubs: Boolean; const EndState: string = 'replace'): Integer;
var
  Root, UnitPath, Dest, Name, Lang, NormEndState, PortPath, HarnessPath, CasesPath,
    PortBody, HarnessBody, MigTarget: string;
  Manifest: TJSONObject;
  ExportList: TJSONArray;
  Exp: TJSONObject;
  Task: string;
begin
  Root := AbsolutePath(ARoot);
  if not DirectoryExists(Root) then
  begin
    if FileExists(Root) then
    begin
      SayErr(Root + ' is a file; `bridge` takes the folder of the repository');
      Exit(1);
    end;
    SayErr('no folder ' + Root);
    Exit(1);
  end;
  UnitPath := AUnit;
  if not FileExists(PathJoin(Root, UnitPath)) and FileExists(UnitPath) then
    UnitPath := RelPath(Root, UnitPath);
  if (not Force) and (not FileExists(PathJoin(Root, UnitPath))) then
  begin
    SayErr('unit not found: ' + UnitPath);
    Exit(1);
  end;

  NormEndState := LowerCase(Trim(EndState));
  if (NormEndState <> 'replace') and (NormEndState <> 'bindings') and (NormEndState <> 'scaffold') then
    NormEndState := 'replace';

  Lang := DetectLang(Root);
  MigTarget := MigrationTargetForAppKind(DetectAppKind(Root));
  if PkgName <> '' then
    Name := SanitizeIdent(PkgName)
  else
    Name := SanitizeIdent(ChangeFileExt(ExtractFileName(UnitPath), '')) + '_pas';

  if OutDir <> '' then
  begin
    Dest := AbsolutePath(OutDir);
    if not PathWithinRoot(Root, Dest) then
    begin
      SayErr('bridge output must stay inside the repository (' + Root + ')');
      Exit(1);
    end;
  end
  else
    Dest := PathJoin3(Root, 'pascal', Name);

  if DirectoryExists(Dest) and (not Force) and
     FileExists(PathJoin(Dest, ManifestFileName)) then
  begin
    SayErr('bridge already exists at ' + Dest + ' (use --force)');
    Exit(1);
  end;

  EnsureDir(Dest);
  EnsureDir(PathJoin(Dest, 'src'));

  PortPath := PathJoin3(Dest, 'src', 'port.pas');
  HarnessPath := PathJoin(Dest, 'harness.lpr');
  CasesPath := PathJoin(Dest, CasesFileName);
  if ResetStubs or (not FileExists(PortPath)) then
    WriteTextFile(PortPath, BridgeStubPort(UnitPath, Lang))
  else if FileExists(PortPath) then
  begin
    PortBody := ReadTextFile(PortPath);
    if PortPasIsStub(PortBody) then
      WriteTextFile(PortPath, BridgeStubPort(UnitPath, Lang))
    else
      Say('keeping existing src/port.pas (use --reset-stubs to replace)');
  end;
  if ResetStubs or (not FileExists(HarnessPath)) then
    WriteTextFile(HarnessPath, BridgeHarness(Name))
  else if FileExists(HarnessPath) then
  begin
    HarnessBody := ReadTextFile(HarnessPath);
    if HarnessIsStub(HarnessBody) then
      WriteTextFile(HarnessPath, BridgeHarness(Name))
    else
      Say('keeping existing harness.lpr (use --reset-stubs to replace)');
  end;
  if FileExists(CasesPath) and (not ResetStubs) then
    Say('keeping existing cases.jsonl (use --reset-stubs to drop recorded cases)')
  else if ResetStubs and FileExists(CasesPath) then
    SysUtils.DeleteFile(CasesPath);
  WriteTextFile(PathJoin(Dest, Name + '.pas'),
    'unit ' + Name + ';' + LineEnding +
    LineEnding +
    '{$mode objfpc}{$H+}' + LineEnding +
    LineEnding +
    'interface' + LineEnding +
    LineEnding +
    'uses port;' + LineEnding +
    LineEnding +
    'implementation' + LineEnding +
    LineEnding +
    'end.' + LineEnding);

  Manifest := TJSONObject.Create;
  try
    Manifest.Add('schema', SchemaBridge);
    Manifest.Add('root', Root);
    Manifest.Add('unit', UnitPath);
    Manifest.Add('kind', 'fpc-package');
    Manifest.Add('package_name', Name);
    Manifest.Add('lang', Lang);
    Manifest.Add('target', MigTarget);
    Manifest.Add('enabled', False);
    Manifest.Add('end_state', NormEndState);
    ExportList := TJSONArray.Create;
    Exp := TJSONObject.Create;
    Exp.Add('name', 'TODO');
    Exp.Add('file', UnitPath);
    Exp.Add('note', 'fill after inspecting the unit');
    ExportList.Add(Exp);
    Manifest.Add('exports', ExportList);
    WriteManifest(Dest, Manifest);
  finally
    Manifest.Free;
  end;

  Task :=
    '# TASK — port `' + UnitPath + '` → Free Pascal' + LineEnding +
    LineEnding +
    '- End state: `' + NormEndState + '` (' + EndStateDescription(NormEndState) + ')' + LineEnding +
  LineEnding +
    '1. Read the original unit and fill `src/port.pas` with the same API.' + LineEnding;

  if MigTarget = 'pascal-horse-backend' then
    Task := Task +
      '2. Map HTTP handlers to thin controllers; port business rules into Horse-free units (record + gate). ' +
        'See `skills/pascal-anything/backend-horse.md` and `docs/horse-ecosystem.json`.' + LineEnding +
      '3. Install `boss install horse` and only Lazarus-compatible middleware from the catalog.' + LineEnding +
      '4. Middleware order: HandleException → Logger → CORS → Jhonson → auth (JWT/Basic) → routes.' + LineEnding
  else
    Task := Task +
      '2. Prefer official FPC RTL/FCL and Lazarus LCL; then Lazarus CCR / maintained ' +
        'domain frameworks. No ad-hoc or foreign GUI stacks unless the user asks.' + LineEnding +
      '3. For GUI units: apply canonical LCL guidelines (bind `TForm.Menu := MainMenu`, ' +
        'preserve full nested cascaded submenus and separators without flattening, wire `TActionList` ' +
        '(`Action := act...`), use `TStatusBar` with `TStatusPanels`, attach native `TPopupMenu`).' + LineEnding;

  Task := Task +
    '4. `pascal-anything record ' + SuggestedPath(Dest) + '`' + LineEnding +
    '5. Wire `harness.lpr` to dispatch each `fn` from `cases.jsonl`.' + LineEnding +
    '6. `pascal-anything build ' + SuggestedPath(Dest) + '` && `pascal-anything diff ' + SuggestedPath(Dest) + '`' + LineEnding +
    '7. Call it done only when `pascal-anything gate ' + SuggestedPath(Dest) + '` passes.' + LineEnding +
    LineEnding +
    'Do not paste recorded results into source. Do not weaken tests.' + LineEnding +
    LineEnding;

  if MigTarget = 'pascal-horse-backend' then
    Task := Task +
      'Whole-app backend: start from `templates/horse/app.lpr`; MVC folders under `src/`; ' +
      'SQL via FPC SQLDB unless the original requires FireDAC (document in TASK).' + LineEnding
  else
    Task := Task +
      'Whole-app GUI: copy `templates/lazarus/app.lpr` (`{$R *.res}`), `umain.*`, `unative.pas`; see docs/windows-lazarus-manifest.md and ui-event-fidelity.md. ' +
      'Torrent/magnet units: add golden magnet strings here and avoid shrinking `Result` in a hex-prefix loop.' + LineEnding;
  if Lang = 'delphi' then
    Task := Task +
      LineEnding +
      '## Delphi → Free Pascal / Lazarus' + LineEnding +
      LineEnding +
      'The original is Delphi. Rewrite the unit; do not paste it into `port.pas`.' + LineEnding +
      LineEnding +
      '- Keep `{$mode objfpc}{$H+}`. Rewrite Delphi-mode habits so the port matches the recording: ' +
        'default parameters, `PChar` width, and `string` as UTF-16 since Delphi 2009 ' +
        '(FPC `string` with `{$H+}` is an AnsiString; Lazarus code stores UTF-8 in it).' + LineEnding +
      '- Scoped units: `System.SysUtils` → `SysUtils`, `System.Classes` → `Classes`, ' +
        '`Vcl.Forms` → `Forms`, `Winapi.Windows` → `LCLIntf, LCLType, LMessages`, ' +
        '`Winapi.Messages` → `LMessages`.' + LineEnding +
      '- VCL forms become LCL. A sibling `.dfm` is the form resource, not another bridge unit. ' +
        'Express it as an `.lfm` with `TForm.Menu := MainMenu`, cascaded menus, `TActionList`, ' +
        '`TStatusBar` panels and `TPopupMenu`.' + LineEnding +
      '- FireMonkey (`.fmx`, `FMX.*`) has no LCL equivalent. Rebuild that UI with LCL controls.' + LineEnding +
      '- `.dpr`, `.dproj` and `.dpk` are the Delphi project. This crate is the unit under test; ' +
        'assemble an `.lpi` only after each unit gates.' + LineEnding +
      '- `record` compiles non-visual interface functions with `fpc -Mdelphi`. ' +
        'Visual units are not executed; record the logic you can call without a form.' + LineEnding +
      LineEnding +
      'See the Free Pascal wiki (Code Conversion Guide, Lazarus For Delphi Users) and the ' +
      'Lazarus Delphi converter. Those tools do not replace `gate`.' + LineEnding;

  WriteTextFile(PathJoin(Dest, TaskFileName), Task);

  Say('Bridge created at ' + Dest);
  Say('Edit src/port.pas per TASK.md, then: pascal-anything record ' + SuggestedPath(Dest));
  Result := 0;
end;

function SampleCasesForLang(const Lang: string; Count: Integer): TStringList;
var
  I: Integer;
  Obj: TJSONObject;
  Args: TJSONArray;
begin
  Result := TStringList.Create;
  for I := 0 to Count - 1 do
  begin
    Obj := TJSONObject.Create;
    Args := TJSONArray.Create;
    try
      Obj.Add('fn', 'TODO');
      case Lang of
        'python', 'typescript', 'javascript', 'go', 'delphi':
          begin
            Args.Add('case-' + IntToStr(I));
            Args.Add(I);
          end;
      else
        Args.Add(I);
      end;
      Obj.Add('args', Args);
      Args := nil;
      Obj.Add('ok', TJSONNull.Create);
      Obj.Add('note', 'replace by running the original; agent completes the recorder');
      Result.Add(Obj.AsJSON);
    finally
      Obj.Free;
    end;
  end;
end;

function FindRecordPythonScript: string;
var
  Candidates: array[0..3] of string;
  I: Integer;
  EnvHome: string;
begin
  EnvHome := GetEnvironmentVariable('PASCAL_ANYTHING_HOME');
  Candidates[0] := PathJoin(ExtractFilePath(ParamStr(0)), PathJoin('..', 'scripts/record_python.py'));
  Candidates[1] := PathJoin(GetCurrentDir, 'scripts/record_python.py');
  Candidates[2] := PathJoin(GetCurrentDir, PathJoin('..', 'scripts/record_python.py'));
  if EnvHome <> '' then
    Candidates[3] := PathJoin(EnvHome, 'scripts/record_python.py')
  else
    Candidates[3] := '';
  for I := 0 to High(Candidates) do
  begin
    if Candidates[I] = '' then
      Continue;
    Result := ExpandFileName(Candidates[I]);
    if FileExists(Result) then
      Exit;
  end;
  Result := '';
end;

const
  SECRET_NAME_PARTS: array[0..7] of string = (
    'SECRET', 'TOKEN', 'PASSWORD', 'PASSWD', 'PASSPHRASE',
    'CREDENTIAL', 'API_KEY', 'PRIVATE_KEY'
  );
  MIN_SECRET_CHARS = 8;

procedure RemoveOrEmptyFile(const APath: string);
var
  F: TextFile;
begin
  if not FileExists(APath) then
    Exit;
  if not DeleteFile(APath) then
  begin
    try
      AssignFile(F, APath);
      Rewrite(F);
      CloseFile(F);
    except
      { best effort empty }
    end;
  end;
end;

function FileHoldsSecret(const APath: string; out SecretVarName: string): Boolean;
var
  TotalEnv, I, J: Integer;
  EnvStr, VarName, VarVal, VarUpper, Content: string;
  CasesFile: TStringList;
begin
  Result := False;
  SecretVarName := '';
  if not FileExists(APath) then
    Exit;

  TotalEnv := GetEnvironmentVariableCount;
  CasesFile := TStringList.Create;
  try
    CasesFile.LoadFromFile(APath);
    Content := CasesFile.Text;
    if Content = '' then
      Exit;

    for I := 1 to TotalEnv do
    begin
      EnvStr := GetEnvironmentString(I);
      J := Pos('=', EnvStr);
      if J <= 1 then
        Continue;
      VarName := Copy(EnvStr, 1, J - 1);
      VarVal := Copy(EnvStr, J + 1, Length(EnvStr));
      if Length(VarVal) < MIN_SECRET_CHARS then
        Continue;
      VarUpper := UpperCase(VarName);
      for J := 0 to High(SECRET_NAME_PARTS) do
      begin
        if Pos(SECRET_NAME_PARTS[J], VarUpper) > 0 then
        begin
          if Pos(VarVal, Content) > 0 then
          begin
            SecretVarName := VarName;
            Result := True;
            Exit;
          end;
          Break;
        end;
      end;
    end;
  finally
    CasesFile.Free;
  end;
end;

function FindRecordScript(const AFileName: string): string;
var
  Candidates: array[0..3] of string;
  I: Integer;
  EnvHome: string;
begin
  EnvHome := GetEnvironmentVariable('PASCAL_ANYTHING_HOME');
  Candidates[0] := PathJoin(ExtractFilePath(ParamStr(0)), PathJoin('..', 'scripts/' + AFileName));
  Candidates[1] := PathJoin(GetCurrentDir, 'scripts/' + AFileName);
  Candidates[2] := PathJoin(GetCurrentDir, PathJoin('..', 'scripts/' + AFileName));
  if EnvHome <> '' then
    Candidates[3] := PathJoin(EnvHome, 'scripts/' + AFileName)
  else
    Candidates[3] := '';
  for I := 0 to High(Candidates) do
  begin
    if Candidates[I] = '' then
      Continue;
    Result := ExpandFileName(Candidates[I]);
    if FileExists(Result) then
      Exit;
  end;
  Result := '';
end;

function ResolveExistingRoot(const ManifestRoot, Crate, UnitPath: string): string;
var
  Cand: string;
begin
  if (ManifestRoot <> '') and DirectoryExists(ManifestRoot) and
     ((UnitPath = '') or FileExists(PathJoin(ManifestRoot, UnitPath))) then
    Exit(ManifestRoot);
  Cand := ExpandFileName(PathJoin(PathJoin(Crate, '..'), '..'));
  if (UnitPath <> '') and FileExists(PathJoin(Cand, UnitPath)) then
    Exit(Cand);
  Cand := ExpandFileName(PathJoin(Crate, '..'));
  if (UnitPath <> '') and FileExists(PathJoin(Cand, UnitPath)) then
    Exit(Cand);
  Result := ManifestRoot;
end;

function CaptureRecorder(const ACrate, AInterpreter, AScript, ARoot, AUnit,
  AOut, AInputs: string; ACount: Integer; ASandbox: Boolean;
  out AStdout, AStderr: string; out ACode: Integer): Boolean;
var
  Args: TStringList;
  Arr: array of string;
  I: Integer;
  Exe, InputsPath: string;
begin
  Args := TStringList.Create;
  try
    Exe := AInterpreter;
    if ASandbox then
    begin
{$IFDEF LINUX}
      Exe := Which('bwrap');
      Args.Add('--ro-bind');
      Args.Add('/');
      Args.Add('/');
      Args.Add('--dev');
      Args.Add('/dev');
      Args.Add('--proc');
      Args.Add('/proc');
      Args.Add('--bind');
      Args.Add(ACrate);
      Args.Add(ACrate);
      Args.Add('--unshare-net');
      Args.Add('--die-with-parent');
      Args.Add('--chdir');
      Args.Add(ARoot);
      Args.Add('--');
      Args.Add(AInterpreter);
{$ENDIF}
    end;
    Args.Add(AScript);
    Args.Add('--root');
    Args.Add(ARoot);
    Args.Add('--unit');
    Args.Add(AUnit);
    Args.Add('--out');
    Args.Add(AOut);
    Args.Add('--count');
    Args.Add(IntToStr(ACount));
    if (AInputs <> '') and FileExists(AInputs) then
    begin
      InputsPath := AbsolutePath(AInputs);
      Args.Add('--inputs');
      Args.Add(InputsPath);
    end;
    SetLength(Arr, Args.Count);
    for I := 0 to Args.Count - 1 do
      Arr[I] := Args[I];
    Result := RunCapture(Exe, Arr, AStdout, AStderr, ACode, ARoot);
  finally
    Args.Free;
  end;
end;

function RunHostedCapture(const Exe: string; const InnerArgs: array of string;
  const WorkDir, SandboxBind: string; UseSandbox: Boolean; out OutS, ErrS: string;
  out Code: Integer): Boolean;
var
  Args: TStringList;
  Arr: array of string;
  I: Integer;
  Wrap: string;
begin
  if not UseSandbox then
    Exit(RunCapture(Exe, InnerArgs, OutS, ErrS, Code, WorkDir));
{$IFDEF LINUX}
  Wrap := Which('bwrap');
  if Wrap = '' then
  begin
    ErrS := 'sandbox requires bubblewrap (bwrap) on Linux';
    Code := 1;
    Exit(False);
  end;
  Args := TStringList.Create;
  try
    Args.Add('--ro-bind');
    Args.Add('/');
    Args.Add('/');
    Args.Add('--dev');
    Args.Add('/dev');
    Args.Add('--proc');
    Args.Add('/proc');
    Args.Add('--bind');
    Args.Add(SandboxBind);
    Args.Add(SandboxBind);
    Args.Add('--unshare-net');
    Args.Add('--die-with-parent');
    Args.Add('--chdir');
    Args.Add(WorkDir);
    Args.Add('--');
    Args.Add(Exe);
    for I := 0 to High(InnerArgs) do
      Args.Add(InnerArgs[I]);
    SetLength(Arr, Args.Count);
    for I := 0 to Args.Count - 1 do
      Arr[I] := Args[I];
    Result := RunCapture(Wrap, Arr, OutS, ErrS, Code, WorkDir);
  finally
    Args.Free;
  end;
{$ELSE}
  ErrS := 'sandbox replay is supported on Linux (bubblewrap) only';
  Code := 1;
  Result := False;
{$ENDIF}
end;

function ClipText(const S: string; MaxLen: Integer): string;
begin
  if Length(S) <= MaxLen then
    Exit(S);
  Result := Copy(S, 1, MaxLen) + '...';
end;

function JsonPtrEscape(const S: string): string;
begin
  Result := StringReplace(S, '~', '~0', [rfReplaceAll]);
  Result := StringReplace(Result, '/', '~1', [rfReplaceAll]);
end;

function PtrJoin(const Parent, Child: string): string;
begin
  Result := Parent + '/' + JsonPtrEscape(Child);
end;

function GapLine(const CheckName, Differs, Evidence: string): string;
var
  Obj: TJSONObject;
begin
  Obj := TJSONObject.Create;
  try
    Obj.Add('check', CheckName);
    Obj.Add('differs', Differs);
    Obj.Add('evidence', Evidence);
    Result := Obj.AsJSON;
  finally
    Obj.Free;
  end;
end;

procedure ReplaceGapCheck(const Crate, CheckName: string; Fresh: TStringList);
var
  Path, Line: string;
  Lines, Kept: TStringList;
  I: Integer;
  Data: TJSONData;
  Keep: Boolean;
begin
  Path := PathJoin(Crate, GapsFileName);
  Kept := TStringList.Create;
  Lines := TStringList.Create;
  try
    if FileExists(Path) then
      Lines.Text := ReadTextFile(Path);
    for I := 0 to Lines.Count - 1 do
    begin
      Line := Trim(Lines[I]);
      if Line = '' then
        Continue;
      Keep := True;
      try
        Data := GetJSON(Line);
        try
          if (Data is TJSONObject) and
             (JsonStr(TJSONObject(Data), 'check', '') = CheckName) then
            Keep := False;
        finally
          Data.Free;
        end;
      except
        Keep := True;
      end;
      if Keep then
        Kept.Add(Line);
    end;
    if Fresh <> nil then
      for I := 0 to Fresh.Count - 1 do
        if Trim(Fresh[I]) <> '' then
          Kept.Add(Trim(Fresh[I]));
    if Kept.Count = 0 then
      RemoveOrEmptyFile(Path)
    else
      WriteTextFile(Path, Kept.Text);
  finally
    Lines.Free;
    Kept.Free;
  end;
end;

procedure CollectUnstable(E, G: TJSONData; const Path: string; Paths: TStringList);

  procedure Mark;
  begin
    Paths.Add(Path);
  end;

var
  I: Integer;
  Key: string;
  Child: TJSONData;
  Seen: TStringList;
begin
  if Paths = nil then
    Exit;
  if (E = nil) and (G = nil) then
    Exit;
  if (E = nil) or (G = nil) or (E.JSONType <> G.JSONType) then
  begin
    Mark;
    Exit;
  end;
  case E.JSONType of
    jtArray:
      begin
        if TJSONArray(E).Count <> TJSONArray(G).Count then
        begin
          Mark;
          Exit;
        end;
        for I := 0 to TJSONArray(E).Count - 1 do
          CollectUnstable(TJSONArray(E).Items[I], TJSONArray(G).Items[I],
            PtrJoin(Path, IntToStr(I)), Paths);
      end;
    jtObject:
      begin
        Seen := TStringList.Create;
        try
          for I := 0 to TJSONObject(E).Count - 1 do
          begin
            Key := TJSONObject(E).Names[I];
            Seen.Add(Key);
            Child := TJSONObject(G).Find(Key);
            if Child = nil then
              Paths.Add(PtrJoin(Path, Key))
            else
              CollectUnstable(TJSONObject(E).Items[I], Child, PtrJoin(Path, Key), Paths);
          end;
          for I := 0 to TJSONObject(G).Count - 1 do
          begin
            Key := TJSONObject(G).Names[I];
            if Seen.IndexOf(Key) < 0 then
              Paths.Add(PtrJoin(Path, Key));
          end;
        finally
          Seen.Free;
        end;
      end;
  else
    if E.AsJSON <> G.AsJSON then
      Mark;
  end;
end;

function SettleTwice(const Crate, FirstPath, SecondPath: string): Integer;
var
  ALines, BLines, Fresh, Rel: TStringList;
  I, J: Integer;
  AEmpty, BEmpty: Boolean;
  EA, EB: TJSONData;
  Differs, Evidence: string;
begin
  Result := 0;
  ALines := TStringList.Create;
  BLines := TStringList.Create;
  Fresh := TStringList.Create;
  try
    if FileExists(FirstPath) then
      ALines.Text := ReadTextFile(FirstPath);
    if FileExists(SecondPath) then
      BLines.Text := ReadTextFile(SecondPath);
    I := 0;
    while (I < ALines.Count) or (I < BLines.Count) do
    begin
      AEmpty := (I >= ALines.Count) or (Trim(ALines[I]) = '');
      BEmpty := (I >= BLines.Count) or (Trim(BLines[I]) = '');
      if AEmpty and BEmpty then
      begin
        Inc(I);
        Continue;
      end;
      if AEmpty or BEmpty then
      begin
        if AEmpty then
          Evidence := 'first=(none) second=' + ClipText(Trim(BLines[I]), 240)
        else
          Evidence := 'first=' + ClipText(Trim(ALines[I]), 240) + ' second=(none)';
        Fresh.Add(GapLine('stability', '/' + IntToStr(I), Evidence));
      end
      else
      begin
        try
          EA := GetJSON(Trim(ALines[I]));
          EB := GetJSON(Trim(BLines[I]));
          try
            Rel := TStringList.Create;
            try
              CollectUnstable(EA, EB, '', Rel);
              Evidence := 'first=' + ClipText(Trim(ALines[I]), 240) +
                ' second=' + ClipText(Trim(BLines[I]), 240);
              for J := 0 to Rel.Count - 1 do
              begin
                if Rel[J] = '' then
                  Differs := '/' + IntToStr(I)
                else
                  Differs := '/' + IntToStr(I) + Rel[J];
                Fresh.Add(GapLine('stability', Differs, Evidence));
              end;
            finally
              Rel.Free;
            end;
          finally
            EA.Free;
            EB.Free;
          end;
        except
          if Trim(ALines[I]) <> Trim(BLines[I]) then
            Fresh.Add(GapLine('stability', '/' + IntToStr(I),
              'first=' + ClipText(Trim(ALines[I]), 240) +
              ' second=' + ClipText(Trim(BLines[I]), 240)));
        end;
      end;
      Inc(I);
    end;
    ReplaceGapCheck(Crate, 'stability', Fresh);
    if FileExists(FirstPath) then
      WriteTextFile(SecondPath, ReadTextFile(FirstPath));
    Say('record --twice: ' + CountNoun(Fresh.Count, 'field moved', 'fields moved') +
      ' between two captures; stable cases stay in ' + CasesFileName +
      ', moved fields are in ' + GapsFileName);
  finally
    ALines.Free;
    BLines.Free;
    Fresh.Free;
  end;
end;

function FinishSecondRun(const Crate, OutPath, Side: string; SecondOk: Boolean;
  const FailText: string): Boolean;
var
  SecretVar: string;
begin
  Result := False;
  if not SecondOk then
  begin
    if FileExists(Side) then
      WriteTextFile(OutPath, ReadTextFile(Side));
    DeleteFile(Side);
    SayErr('record --twice: second capture failed: ' + FailText);
    Exit;
  end;
  if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
  begin
    if FileExists(Side) then
      WriteTextFile(OutPath, ReadTextFile(Side));
    DeleteFile(Side);
    SayErr('record refused: cases hold secret from environment variable ' +
      SecretVar + '. Record with env -u ' + SecretVar + ' or change inputs.');
    Exit;
  end;
  SettleTwice(Crate, Side, OutPath);
  DeleteFile(Side);
  Result := True;
end;

function RecordLive(Manifest: TJSONObject; const Crate, Interpreter, ScriptName,
  Root, UnitPath, OutPath, InputsFile, RecorderName, LabelText, MissingMsg: string;
  Count: Integer; Sandbox, Twice: Boolean): Integer;
var
  Script, OutS, ErrS, SecretVar, Side: string;
  Code: Integer;
  Cases: TStringList;
begin
  if Interpreter = '' then
  begin
    Say(MissingMsg);
    Exit(2);
  end;
  Script := FindRecordScript(ScriptName);
  if Script = '' then
  begin
    Say(ScriptName + ' not found; writing case skeletons.');
    Exit(2);
  end;
  if not CaptureRecorder(Crate, Interpreter, Script, Root, UnitPath, OutPath,
       InputsFile, Count, Sandbox, OutS, ErrS, Code) then
  begin
    SayErr(LabelText + ' recorder failed to start: ' + Trim(ErrS + OutS));
    Exit(1);
  end;
  if Code <> 0 then
  begin
    if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
      RemoveOrEmptyFile(OutPath);
    SayErr(LabelText + ' recorder failed: ' + Trim(ErrS + OutS));
    Exit(1);
  end;
  if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
  begin
    RemoveOrEmptyFile(OutPath);
    SayErr('record refused: cases hold secret from environment variable ' +
      SecretVar + '. Record with env -u ' + SecretVar + ' or change inputs.');
    Exit(1);
  end;
  if Twice then
  begin
    Side := PathJoin(Crate, '.cases-run1.jsonl');
    WriteTextFile(Side, ReadTextFile(OutPath));
    if not FinishSecondRun(Crate, OutPath, Side,
         CaptureRecorder(Crate, Interpreter, Script, Root, UnitPath, OutPath,
           InputsFile, Count, Sandbox, OutS, ErrS, Code) and (Code = 0),
         Trim(ErrS + OutS)) then
      Exit(1);
  end;
  Cases := TStringList.Create;
  try
    if FileExists(OutPath) then
      Cases.LoadFromFile(OutPath);
    Manifest.Strings['recorded_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
    Manifest.Integers['case_count'] := Cases.Count;
    Manifest.Strings['recorder'] := RecorderName;
    Manifest.Booleans['sandboxed'] := Sandbox;
    WriteManifest(Crate, Manifest);
    if Trim(ErrS) <> '' then
      Say(Trim(ErrS));
    if Sandbox then
      Say('Recording (' + LabelText + ', sandboxed) at ' + OutPath + ' (' +
        CountNoun(Cases.Count, 'case', 'cases') + ')')
    else
      Say('Recording (' + LabelText + ') at ' + OutPath + ' (' +
        CountNoun(Cases.Count, 'case', 'cases') + ')');
    Result := 0;
  finally
    Cases.Free;
  end;
end;

function CmdRecord(const ACrate: string; Count: Integer;
  const InputsFile: string; Sandbox: Boolean = False;
  Twice: Boolean = False): Integer;
var
  Crate, Root, UnitPath, Lang, OutPath, Script, OutS, ErrS, SecretVar, ExeToRun,
    DelphiRoot, Companion, Side, Ext: string;
  Manifest: TJSONObject;
  Cases: TStringList;
  Code: Integer;
  Args: array of string;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  if not LoadManifest(Crate, Manifest) then
  begin
    SayErr('cannot read ' + PathJoin(Crate, ManifestFileName));
    Exit(2);
  end;
  try
    Lang := JsonStr(Manifest, 'lang', 'unknown');
    Root := JsonStr(Manifest, 'root', '');
    UnitPath := JsonStr(Manifest, 'unit', '');
    OutPath := PathJoin(Crate, CasesFileName);
    if (Lang = 'unknown') and (Root <> '') then
    begin
      Lang := DetectLang(Root);
      Manifest.Strings['lang'] := Lang;
    end;
    Ext := LowerCase(ExtractFileExt(UnitPath));
    if Ext = '.py' then
      Lang := 'python'
    else if (Ext = '.ts') or (Ext = '.tsx') or (Ext = '.js') or (Ext = '.mjs') or (Ext = '.cjs') then
      Lang := 'typescript'
    else if Ext = '.go' then
      Lang := 'go';

    if Sandbox then
    begin
{$IFDEF LINUX}
      if Which('bwrap') = '' then
      begin
        SayErr('record --sandbox requires bubblewrap (bwrap) on Linux; install bubblewrap or record without --sandbox');
        Exit(1);
      end;
{$ENDIF}
{$IFDEF DARWIN}
      if Which('sandbox-exec') = '' then
      begin
        SayErr('record --sandbox requires sandbox-exec on macOS; tool missing');
        Exit(1);
      end;
{$ENDIF}
{$IFNDEF LINUX}
{$IFNDEF DARWIN}
      SayErr('record --sandbox runs on Linux (bubblewrap) and macOS (sandbox-exec), not on this system; record without it');
      Exit(1);
{$ENDIF}
{$ENDIF}
    end;

    if (Lang = 'python') and (Root <> '') and (UnitPath <> '') then
    begin
      Script := FindRecordPythonScript;
      if (Script <> '') and (FindPython <> '') then
      begin
        ExeToRun := FindPython;
        if Sandbox then
        begin
{$IFDEF LINUX}
          ExeToRun := Which('bwrap');
          SetLength(Args, 21);
          Args[0] := '--ro-bind';
          Args[1] := '/';
          Args[2] := '/';
          Args[3] := '--dev';
          Args[4] := '/dev';
          Args[5] := '--proc';
          Args[6] := '/proc';
          Args[7] := '--bind';
          Args[8] := Crate;
          Args[9] := Crate;
          Args[10] := '--unshare-net';
          Args[11] := '--die-with-parent';
          Args[12] := '--chdir';
          Args[13] := Root;
          Args[14] := '--';
          Args[15] := FindPython;
          Args[16] := Script;
          Args[17] := '--root';
          Args[18] := Root;
          Args[19] := '--unit';
          Args[20] := UnitPath;
          SetLength(Args, 25);
          Args[21] := '--out';
          Args[22] := OutPath;
          Args[23] := '--count';
          Args[24] := IntToStr(Count);
          if (InputsFile <> '') and FileExists(InputsFile) then
          begin
            SetLength(Args, 27);
            Args[25] := '--inputs';
            Args[26] := AbsolutePath(InputsFile);
          end;
{$ELSE}
          SetLength(Args, 9);
          Args[0] := Script;
          Args[1] := '--root';
          Args[2] := Root;
          Args[3] := '--unit';
          Args[4] := UnitPath;
          Args[5] := '--out';
          Args[6] := OutPath;
          Args[7] := '--count';
          Args[8] := IntToStr(Count);
          if (InputsFile <> '') and FileExists(InputsFile) then
          begin
            SetLength(Args, 11);
            Args[9] := '--inputs';
            Args[10] := AbsolutePath(InputsFile);
          end;
{$ENDIF}
        end
        else
        begin
          SetLength(Args, 9);
          Args[0] := Script;
          Args[1] := '--root';
          Args[2] := Root;
          Args[3] := '--unit';
          Args[4] := UnitPath;
          Args[5] := '--out';
          Args[6] := OutPath;
          Args[7] := '--count';
          Args[8] := IntToStr(Count);
          if (InputsFile <> '') and FileExists(InputsFile) then
          begin
            SetLength(Args, 11);
            Args[9] := '--inputs';
            Args[10] := AbsolutePath(InputsFile);
          end;
        end;
        if RunCapture(ExeToRun, Args, OutS, ErrS, Code, Root) and (Code = 0) then
        begin
          if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
          begin
            RemoveOrEmptyFile(OutPath);
            SayErr('record refused: cases hold secret from environment variable ' +
              SecretVar + '. Record with env -u ' + SecretVar + ' or change inputs.');
            Exit(1);
          end;
          if Twice then
          begin
            Side := PathJoin(Crate, '.cases-run1.jsonl');
            WriteTextFile(Side, ReadTextFile(OutPath));
            if not FinishSecondRun(Crate, OutPath, Side,
                 RunCapture(ExeToRun, Args, OutS, ErrS, Code, Root) and (Code = 0),
                 Trim(ErrS + OutS)) then
              Exit(1);
          end;
          Cases := TStringList.Create;
          try
            if FileExists(OutPath) then
              Cases.LoadFromFile(OutPath);
            Manifest.Strings['recorded_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
            Manifest.Integers['case_count'] := Cases.Count;
            Manifest.Strings['recorder'] := 'python';
            Manifest.Booleans['sandboxed'] := Sandbox;
            WriteManifest(Crate, Manifest);
            if ErrS <> '' then
              Say(Trim(ErrS));
            if Sandbox then
              Say('Recording (Python original, sandboxed) at ' + OutPath + ' (' +
                CountNoun(Cases.Count, 'case', 'cases') + ')')
            else
              Say('Recording (Python original) at ' + OutPath + ' (' +
                CountNoun(Cases.Count, 'case', 'cases') + ')');
            Exit(0);
          finally
            Cases.Free;
          end;
        end
        else
        begin
          if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
            RemoveOrEmptyFile(OutPath);
          SayErr('Python recorder failed: ' + ErrS + OutS);
        end;
      end;
    end;

    if (Lang = 'delphi') and (UnitPath <> '') then
    begin
      DelphiRoot := ResolveExistingRoot(Root, Crate, UnitPath);
      Script := FindRecordScript('record_delphi.py');
      if (Script <> '') and (FindPython <> '') and (DelphiRoot <> '') then
      begin
        if not CaptureRecorder(Crate, FindPython, Script, DelphiRoot, UnitPath,
             OutPath, InputsFile, Count, Sandbox, OutS, ErrS, Code) then
        begin
          SayErr('Delphi recorder failed: ' + ErrS + OutS);
          Exit(1);
        end;
        if Code = 0 then
        begin
          if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
          begin
            RemoveOrEmptyFile(OutPath);
            SayErr('record refused: cases hold secret from environment variable ' +
              SecretVar + '. Record with env -u ' + SecretVar + ' or change inputs.');
            Exit(1);
          end;
          if Twice then
          begin
            Side := PathJoin(Crate, '.cases-run1.jsonl');
            WriteTextFile(Side, ReadTextFile(OutPath));
            if not FinishSecondRun(Crate, OutPath, Side,
                 CaptureRecorder(Crate, FindPython, Script, DelphiRoot, UnitPath,
                   OutPath, InputsFile, Count, Sandbox, OutS, ErrS, Code) and (Code = 0),
                 Trim(ErrS + OutS)) then
              Exit(1);
          end;
          Cases := TStringList.Create;
          try
            if FileExists(OutPath) then
              Cases.LoadFromFile(OutPath);
            Manifest.Strings['recorded_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
            Manifest.Integers['case_count'] := Cases.Count;
            Manifest.Strings['recorder'] := 'delphi-fpc';
            Manifest.Booleans['sandboxed'] := Sandbox;
            WriteManifest(Crate, Manifest);
            if ErrS <> '' then
              Say(Trim(ErrS));
            if Sandbox then
              Say('Recording (Delphi unit via fpc -Mdelphi, sandboxed) at ' + OutPath + ' (' +
                CountNoun(Cases.Count, 'case', 'cases') + ')')
            else
              Say('Recording (Delphi unit via fpc -Mdelphi) at ' + OutPath + ' (' +
                CountNoun(Cases.Count, 'case', 'cases') + ')');
            Exit(0);
          finally
            Cases.Free;
          end;
        end;
        if Code = 3 then
        begin
          if Trim(ErrS + OutS) <> '' then
            Say(Trim(ErrS + OutS));
          if (InputsFile <> '') and FileExists(InputsFile) then
          begin
            Companion := CompanionRecordUnit(DelphiRoot, UnitPath);
            if (Companion <> '') and FileExists(Companion) then
            begin
              Say('form unit: retry record on companion ' + ExtractFileName(Companion));
              if CaptureRecorder(Crate, FindPython, Script, DelphiRoot, Companion,
                   OutPath, InputsFile, Count, Sandbox, OutS, ErrS, Code) and (Code = 0) then
              begin
                if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
                begin
                  RemoveOrEmptyFile(OutPath);
                  SayErr('record refused: cases hold secret from environment variable ' +
                    SecretVar + '. Record with env -u ' + SecretVar + ' or change inputs.');
                  Exit(1);
                end;
                if Twice then
                begin
                  Side := PathJoin(Crate, '.cases-run1.jsonl');
                  WriteTextFile(Side, ReadTextFile(OutPath));
                  if not FinishSecondRun(Crate, OutPath, Side,
                       CaptureRecorder(Crate, FindPython, Script, DelphiRoot, Companion,
                         OutPath, InputsFile, Count, Sandbox, OutS, ErrS, Code) and (Code = 0),
                       Trim(ErrS + OutS)) then
                    Exit(1);
                end;
                Cases := TStringList.Create;
                try
                  if FileExists(OutPath) then
                    Cases.LoadFromFile(OutPath);
                  Manifest.Strings['recorded_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
                  Manifest.Integers['case_count'] := Cases.Count;
                  Manifest.Strings['recorder'] := 'delphi-fpc';
                  Manifest.Strings['companion_unit'] := Companion;
                  Manifest.Booleans['sandboxed'] := Sandbox;
                  WriteManifest(Crate, Manifest);
                  if ErrS <> '' then
                    Say(Trim(ErrS));
                  Say('Recording (Delphi companion) at ' + OutPath + ' (' +
                    CountNoun(Cases.Count, 'case', 'cases') + ')');
                  Exit(0);
                finally
                  Cases.Free;
                end;
              end;
            end;
          end;
        end
        else if Code <> 0 then
        begin
          if FileExists(OutPath) and FileHoldsSecret(OutPath, SecretVar) then
            RemoveOrEmptyFile(OutPath);
          SayErr('Delphi recorder failed: ' + ErrS + OutS);
          Exit(1);
        end;
      end
      else if Script = '' then
        Say('Delphi recorder script not found; writing case skeletons.');
    end;

    if ((Lang = 'typescript') or (Lang = 'javascript')) and (Root <> '') and (UnitPath <> '') then
    begin
      Code := RecordLive(Manifest, Crate, Which('node'), 'record_node.mjs', Root, UnitPath,
        OutPath, InputsFile, 'node', 'TypeScript/JavaScript original',
        'node not found; writing case skeletons.', Count, Sandbox, Twice);
      if Code = 0 then
        Exit(0);
      if Code = 1 then
        Exit(1);
    end;
    if (Lang = 'go') and (Root <> '') and (UnitPath <> '') then
    begin
      Code := RecordLive(Manifest, Crate, FindPython, 'record_go.py', Root, UnitPath,
        OutPath, InputsFile, 'go', 'Go original',
        'python3 not found; writing case skeletons.', Count, Sandbox, Twice);
      if Code = 0 then
        Exit(0);
      if Code = 1 then
        Exit(1);
    end;

    Cases := TStringList.Create;
    try
      if (InputsFile <> '') and FileExists(InputsFile) then
        Cases.LoadFromFile(InputsFile)
      else
      begin
        if (Lang = 'delphi') and (Count > 0) then
        begin
          Cases.Free;
          Cases := TStringList.Create;
          Say('Delphi visual unit: no automatic cases. Add --inputs for implementation helpers or fill cases.jsonl after manual characterization.');
        end
        else
        begin
          Cases.Free;
          Cases := SampleCasesForLang(Lang, Count);
          Say('Generated ' + CountNoun(Count, 'case skeleton', 'case skeletons') +
            '. Replace ok with returns from the original.');
        end;
      end;
      if Twice then
        Say('record --twice applies to a Python, TypeScript, Go or Delphi capture; this run wrote skeletons once');
      Cases.SaveToFile(OutPath);
      if FileHoldsSecret(OutPath, SecretVar) then
      begin
        RemoveOrEmptyFile(OutPath);
        SayErr('record refused: cases hold secret from environment variable ' +
          SecretVar + '. Record with env -u ' + SecretVar + ' or change inputs.');
        Exit(1);
      end;
      Manifest.Strings['recorded_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
      Manifest.Integers['case_count'] := Cases.Count;
      WriteManifest(Crate, Manifest);
      Say('Recording at ' + OutPath + ' (' + CountNoun(Cases.Count, 'case', 'cases') + ')');
      Result := 0;
    finally
      Cases.Free;
    end;
  finally
    Manifest.Free;
  end;
end;

function CmdBuild(const ACrate: string): Integer;
var
  Crate, OutS, ErrS, Harness: string;
  Code: Integer;
  Manifest: TJSONObject;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  Harness := PathJoin(Crate, 'harness.lpr');
  if not FileExists(Harness) then
  begin
    SayErr('harness.lpr missing in ' + Crate);
    Exit(1);
  end;
  if Which('fpc') = '' then
  begin
    SayErr('fpc not found — run pascal-anything doctor');
    Exit(1);
  end;
  EnsureDir(PathJoin(Crate, 'bin'));
  if not RunCapture('fpc', ['-O2', '-Fusrc', '-FEbin', Harness], OutS, ErrS, Code, Crate) then
  begin
    SayErr(ErrS);
    Exit(1);
  end;
  if Code <> 0 then
  begin
    Say(OutS);
    SayErr(ErrS);
    SayErr('build failed (exit ' + IntToStr(Code) + ')');
    Exit(1);
  end;
  Say(OutS);
  if LoadManifest(Crate, Manifest) then
  try
    Manifest.Strings['built_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
    WriteManifest(Crate, Manifest);
  finally
    Manifest.Free;
  end;
  Say('Build ok → ' + PathJoin(Crate, 'bin'));
  Result := 0;
end;

function KnownDiffsEncodingProblem(const APath: string): string;
var
  FS: TFileStream;
  Buf: array[0..1023] of Byte;
  N, I: Integer;
begin
  Result := '';
  if not FileExists(APath) then
    Exit;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    N := FS.Read(Buf, SizeOf(Buf));
  finally
    FS.Free;
  end;
  Result := APath + ' is not UTF-8 (UTF-16 from PowerShell?): save it as UTF-8';
  if (N >= 2) and
     (((Buf[0] = $FF) and (Buf[1] = $FE)) or ((Buf[0] = $FE) and (Buf[1] = $FF))) then
    Exit;
  for I := 0 to N - 1 do
    if Buf[I] = 0 then
      Exit;
  Result := '';
end;

function LoadJsonl(const APath: string): TStringList;
var
  Raw: string;
begin
  Result := TStringList.Create;
  if FileExists(APath) then
  begin
    Raw := ReadTextFile(APath);
    Result.Text := Raw;
  end;
end;

function KnownDiffsParseProblem(const Crate: string): string;
var
  KnownPath: string;
  Lines: TStringList;
  I: Integer;
  Data: TJSONData;
begin
  Result := '';
  KnownPath := PathJoin(Crate, KnownDiffsFileName);
  if not FileExists(KnownPath) then
    Exit;
  Lines := LoadJsonl(KnownPath);
  try
    for I := 0 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      try
        Data := GetJSON(Trim(Lines[I]));
      except
        on E: Exception do
        begin
          Result := KnownPath + ':' + IntToStr(I + 1) + ': invalid JSON: ' + E.Message;
          Exit;
        end;
      end;
      try
        if not (Data is TJSONObject) then
        begin
          Result := KnownPath + ':' + IntToStr(I + 1) + ': expected a JSON object';
          Exit;
        end;
      finally
        Data.Free;
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function LoadKnownDiffs(const Crate: string): TJSONArray;
var
  KnownPath: string;
  Lines: TStringList;
  I: Integer;
  Data: TJSONData;
begin
  Result := TJSONArray.Create;
  KnownPath := PathJoin(Crate, KnownDiffsFileName);
  if not FileExists(KnownPath) then
    Exit;
  Lines := LoadJsonl(KnownPath);
  try
    for I := 0 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      try
        Data := GetJSON(Lines[I]);
        if Data is TJSONObject then
          Result.Add(Data)
        else
          Data.Free;
      except
        { ignore malformed json lines }
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function MatchKnownDiff(KnownList: TJSONArray; const FnName: string;
  ArgsData, GotOk: TJSONData; out Reason: string): Boolean;
var
  I: Integer;
  Item: TJSONObject;
  KFn: string;
  KArgs, KActual: TJSONData;
begin
  Result := False;
  Reason := '';
  if KnownList = nil then
    Exit;
  for I := 0 to KnownList.Count - 1 do
  begin
    if not (KnownList[I] is TJSONObject) then
      Continue;
    Item := TJSONObject(KnownList[I]);
    KFn := JsonStr(Item, 'fn', JsonStr(Item, 'function', ''));
    if (KFn = '') or (KFn <> FnName) then
      Continue;
    KArgs := Item.Find('args');
    if (KArgs <> nil) and (ArgsData <> nil) then
    begin
      if KArgs.AsJSON <> ArgsData.AsJSON then
        Continue;
    end;
    KActual := Item.Find('actual');
    if (KActual <> nil) and (GotOk <> nil) then
    begin
      if KActual.AsJSON <> GotOk.AsJSON then
        Continue;
    end;
    Reason := JsonStr(Item, 'reason', 'intended difference');
    Exit(True);
  end;
end;

function JsonValuesClose(Expected, Actual: TJSONData; Tolerance: Double): Boolean;
var
  I: Integer;
  EArr, AArr: TJSONArray;
  EObj, AObj: TJSONObject;
  Key: string;
  ValA: TJSONData;
begin
  if (Expected = nil) and (Actual = nil) then
    Exit(True);
  if (Expected = nil) or (Actual = nil) then
    Exit(False);

  if (Expected.JSONType = jtNumber) and (Actual.JSONType = jtNumber) then
  begin
    if Expected.AsJSON = Actual.AsJSON then
      Exit(True);
    Exit(NearFloat(Expected.AsFloat, Actual.AsFloat, Tolerance));
  end;

  if (Expected.JSONType = jtArray) and (Actual.JSONType = jtArray) then
  begin
    EArr := TJSONArray(Expected);
    AArr := TJSONArray(Actual);
    if EArr.Count <> AArr.Count then
      Exit(False);
    for I := 0 to EArr.Count - 1 do
      if not JsonValuesClose(EArr[I], AArr[I], Tolerance) then
        Exit(False);
    Exit(True);
  end;

  if (Expected.JSONType = jtObject) and (Actual.JSONType = jtObject) then
  begin
    EObj := TJSONObject(Expected);
    AObj := TJSONObject(Actual);
    if EObj.Count <> AObj.Count then
      Exit(False);
    for I := 0 to EObj.Count - 1 do
    begin
      Key := EObj.Names[I];
      ValA := AObj.Find(Key);
      if ValA = nil then
        Exit(False);
      if not JsonValuesClose(EObj.Items[I], ValA, Tolerance) then
        Exit(False);
    end;
    Exit(True);
  end;

  Result := Expected.AsJSON = Actual.AsJSON;
end;

function IgnoreHas(Ignore: TStringList; const Path: string): Boolean;
begin
  Result := (Ignore <> nil) and (Ignore.IndexOf(Path) >= 0);
end;

function ValuesMatch(E, G: TJSONData; Tolerance: Double; Ignore: TStringList;
  const Path: string): Boolean;
var
  I: Integer;
  Key: string;
  Child: TJSONData;
  Seen: TStringList;
begin
  if IgnoreHas(Ignore, Path) then
    Exit(True);
  if (E = nil) and (G = nil) then
    Exit(True);
  if (E = nil) or (G = nil) or (E.JSONType <> G.JSONType) then
    Exit(False);
  case E.JSONType of
    jtNumber:
      begin
        if E.AsJSON = G.AsJSON then
          Exit(True);
        if Tolerance > 0 then
          Exit(NearFloat(E.AsFloat, G.AsFloat, Tolerance));
        Exit(False);
      end;
    jtArray:
      begin
        if TJSONArray(E).Count <> TJSONArray(G).Count then
          Exit(False);
        for I := 0 to TJSONArray(E).Count - 1 do
          if not ValuesMatch(TJSONArray(E).Items[I], TJSONArray(G).Items[I],
               Tolerance, Ignore, PtrJoin(Path, IntToStr(I))) then
            Exit(False);
        Exit(True);
      end;
    jtObject:
      begin
        Seen := TStringList.Create;
        try
          for I := 0 to TJSONObject(E).Count - 1 do
          begin
            Key := TJSONObject(E).Names[I];
            Seen.Add(Key);
            Child := TJSONObject(G).Find(Key);
            if Child = nil then
            begin
              if not IgnoreHas(Ignore, PtrJoin(Path, Key)) then
                Exit(False);
            end
            else if not ValuesMatch(TJSONObject(E).Items[I], Child, Tolerance, Ignore,
                      PtrJoin(Path, Key)) then
              Exit(False);
          end;
          for I := 0 to TJSONObject(G).Count - 1 do
          begin
            Key := TJSONObject(G).Names[I];
            if (Seen.IndexOf(Key) < 0) and
               (not IgnoreHas(Ignore, PtrJoin(Path, Key))) then
              Exit(False);
          end;
          Result := True;
        finally
          Seen.Free;
        end;
      end;
  else
    Result := E.AsJSON = G.AsJSON;
  end;
end;

function StabilityIgnores(const Crate: string; CaseIndex: Integer): TStringList;
var
  Lines: TStringList;
  I: Integer;
  Data: TJSONData;
  Obj: TJSONObject;
  Differs, Prefix: string;
begin
  Result := TStringList.Create;
  Prefix := '/' + IntToStr(CaseIndex);
  Lines := TStringList.Create;
  try
    if FileExists(PathJoin(Crate, GapsFileName)) then
      Lines.Text := ReadTextFile(PathJoin(Crate, GapsFileName));
    for I := 0 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      try
        Data := GetJSON(Trim(Lines[I]));
        try
          if not (Data is TJSONObject) then
            Continue;
          Obj := TJSONObject(Data);
          if JsonStr(Obj, 'check', '') <> 'stability' then
            Continue;
          Differs := JsonStr(Obj, 'differs', '');
          if Differs = Prefix then
            Result.Add('')
          else if Copy(Differs, 1, Length(Prefix) + 1) = Prefix + '/' then
            Result.Add(Copy(Differs, Length(Prefix) + 1, MaxInt));
        finally
          Data.Free;
        end;
      except
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function CmdDiffInternal(const ACrate: string; out Matched, Total, Accepted, Mismatch: Integer; FloatTolerance: Double = 0.0; Sandbox: Boolean = False): Integer;
var
  Crate, CasesPath, BinHarness, OutS, ErrS, Line, Reason, FnName, Problem: string;
  Code, I: Integer;
  Expected, Got: TStringList;
  EObj, GObj, EOk, GOk, ArgsData: TJSONData;
  KnownList: TJSONArray;
  Ignore: TStringList;
  IsDiff: Boolean;
begin
  Matched := 0;
  Total := 0;
  Accepted := 0;
  Mismatch := 0;
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  Problem := KnownDiffsEncodingProblem(PathJoin(Crate, KnownDiffsFileName));
  if Problem = '' then
    Problem := KnownDiffsParseProblem(Crate);
  if Problem <> '' then
  begin
    SayErr(Problem);
    Exit(1);
  end;
  Problem := KnownDiffsEncodingProblem(PathJoin(Crate, GapsFileName));
  if Problem <> '' then
  begin
    SayErr(Problem);
    Exit(1);
  end;
  CasesPath := PathJoin(Crate, CasesFileName);
  if not FileExists(CasesPath) then
  begin
    SayErr(RecordingMissingMsg(Crate));
    Exit(1);
  end;
  BinHarness := ResolveBinary(PathJoin3(Crate, 'bin', 'harness'));
  if BinHarness = '' then
    BinHarness := ResolveBinary(PathJoin(Crate, 'harness'));
  if BinHarness = '' then
  begin
    SayErr('harness binary missing — run build');
    Exit(1);
  end;

  if not RunHostedCapture(BinHarness, [CasesPath], Crate, Crate, Sandbox, OutS, ErrS,
     Code) then
  begin
    SayErr(ErrS);
    Exit(1);
  end;
  if Code <> 0 then
  begin
    SayErr(Trim(ErrS + OutS));
    Exit(1);
  end;

  Problem := KnownDiffsParseProblem(Crate);
  if Problem <> '' then
  begin
    SayErr(Problem);
    Exit(1);
  end;
  KnownList := LoadKnownDiffs(Crate);
  Expected := LoadJsonl(CasesPath);
  Got := TStringList.Create;
  try
    Got.Text := OutS;
    for I := 0 to Expected.Count - 1 do
    begin
      Line := Trim(Expected[I]);
      if Line = '' then
        Continue;
      Inc(Total);
      Ignore := StabilityIgnores(Crate, I);
      try
      if (I >= Got.Count) or (Trim(Got[I]) = '') then
      begin
        if not IgnoreHas(Ignore, '') then
        begin
          Inc(Mismatch);
          Say(Format('[%d] missing output', [I]));
        end;
        Continue;
      end;
      try
        EObj := GetJSON(Line);
        GObj := GetJSON(Trim(Got[I]));
        try
          IsDiff := False;
          EOk := nil;
          GOk := nil;
          FnName := '';
          ArgsData := nil;

          if (EObj is TJSONObject) and (GObj is TJSONObject) then
          begin
            FnName := JsonStr(TJSONObject(EObj), 'fn', '');
            ArgsData := TJSONObject(EObj).Find('args');
            EOk := TJSONObject(EObj).Find('ok');
            GOk := TJSONObject(GObj).Find('ok');
          end;
          if IgnoreHas(Ignore, '') then
            IsDiff := False
          else if EOk <> nil then
            IsDiff := not ValuesMatch(EOk, GOk, FloatTolerance, Ignore, '/ok')
          else
            IsDiff := not ValuesMatch(EObj, GObj, FloatTolerance, Ignore, '');

          if IsDiff then
          begin
            if MatchKnownDiff(KnownList, FnName, ArgsData, GOk, Reason) then
            begin
              Inc(Accepted);
              Say(Format('[%d] accepted by %s (%s): %s', [I, KnownDiffsFileName, FnName, Reason]));
            end
            else
            begin
              Inc(Mismatch);
              if EOk <> nil then
                Say(Format('[%d] mismatch ok', [I]))
              else
                Say(Format('[%d] mismatch', [I]));
            end;
          end;
        finally
          EObj.Free;
          GObj.Free;
        end;
      except
        on E: Exception do
        begin
          Inc(Mismatch);
          Say(Format('[%d] parse error: %s', [I, E.Message]));
        end;
      end;
      finally
        Ignore.Free;
      end;
    end;
    Matched := Total - Mismatch;
    if Accepted > 0 then
      Say(Format('diff: %d/%d ok (%d by %s), %s', [Matched, Total, Accepted, KnownDiffsFileName, CountNoun(Mismatch, 'mismatch', 'mismatches')]))
    else
      Say(Format('diff: %d/%d ok, %s', [Matched, Total, CountNoun(Mismatch, 'mismatch', 'mismatches')]));
    if Mismatch = 0 then
      Result := 0
    else
      Result := 1;
  finally
    KnownList.Free;
    Expected.Free;
    Got.Free;
  end;
end;

function CmdDiff(const ACrate: string; FloatTolerance: Double = 0.0;
  Sandbox: Boolean = False): Integer;
var
  Matched, Total, Accepted, Mismatch: Integer;
begin
  Result := CmdDiffInternal(ACrate, Matched, Total, Accepted, Mismatch, FloatTolerance,
    Sandbox);
end;

function CaseRowsMatch(E, G: TJSONData; Ignore: TStringList): Boolean;
var
  EOk: TJSONData;
begin
  if IgnoreHas(Ignore, '') then
    Exit(True);
  if (E is TJSONObject) and (G is TJSONObject) then
  begin
    EOk := TJSONObject(E).Find('ok');
    if EOk <> nil then
      Exit(ValuesMatch(EOk, TJSONObject(G).Find('ok'), 0, Ignore, '/ok'));
  end;
  Result := ValuesMatch(E, G, 0, Ignore, '');
end;

function CaptureOriginal(const Crate, InputsPath, OutPath: string; ASandbox: Boolean;
  out ErrText: string): Boolean;
var
  Manifest: TJSONObject;
  Lang, Root, UnitPath, Script, Exe, OutS, ErrS, Ext: string;
  Code: Integer;
begin
  Result := False;
  ErrText := '';
  if not LoadManifest(Crate, Manifest) then
  begin
    ErrText := 'cannot read ' + ManifestFileName;
    Exit;
  end;
  try
    Lang := JsonStr(Manifest, 'lang', '');
    Root := JsonStr(Manifest, 'root', '');
    UnitPath := JsonStr(Manifest, 'unit', '');
    Root := ResolveExistingRoot(Root, Crate, UnitPath);
    Ext := LowerCase(ExtractFileExt(UnitPath));
    if Ext = '.py' then
      Lang := 'python'
    else if (Ext = '.ts') or (Ext = '.tsx') or (Ext = '.js') or
            (Ext = '.mjs') or (Ext = '.cjs') then
      Lang := 'typescript'
    else if Ext = '.go' then
      Lang := 'go';
    Exe := '';
    Script := '';
    if Lang = 'python' then
    begin
      Exe := FindPython;
      Script := FindRecordScript('record_python.py');
    end
    else if (Lang = 'typescript') or (Lang = 'javascript') then
    begin
      Exe := Which('node');
      Script := FindRecordScript('record_node.mjs');
    end
    else if Lang = 'go' then
    begin
      Exe := FindPython;
      Script := FindRecordScript('record_go.py');
    end
    else if Lang = 'delphi' then
    begin
      Exe := FindPython;
      Script := FindRecordScript('record_delphi.py');
    end
    else
    begin
      ErrText := 'needs a Python, TypeScript, Go or Delphi unit';
      Exit;
    end;
    if (Exe = '') or (Script = '') then
    begin
      ErrText := 'recorder runtime or script is missing';
      Exit;
    end;
    if not CaptureRecorder(Crate, Exe, Script, Root, UnitPath, OutPath, InputsPath,
         1, ASandbox, OutS, ErrS, Code) or (Code <> 0) then
    begin
      ErrText := Trim(ErrS + OutS);
      if ErrText = '' then
        ErrText := 'original capture failed';
      Exit;
    end;
    Result := FileExists(OutPath);
    if not Result then
      ErrText := 'original capture wrote no cases';
  finally
    Manifest.Free;
  end;
end;

function ReplayHarness(const Crate, CasesPath: string; ASandbox: Boolean;
  out OutText, ErrText: string): Boolean;
var
  Bin, ErrS: string;
  Code: Integer;
begin
  ErrText := '';
  OutText := '';
  Bin := ResolveBinary(PathJoin3(Crate, 'bin', 'harness'));
  if Bin = '' then
    Bin := ResolveBinary(PathJoin(Crate, 'harness'));
  if Bin = '' then
  begin
    ErrText := 'harness binary missing — run build';
    Exit(False);
  end;
  if not RunHostedCapture(Bin, [CasesPath], Crate, Crate, ASandbox, OutText, ErrS,
     Code) or (Code <> 0) then
  begin
    ErrText := Trim(ErrS + OutText);
    if ErrText = '' then
      ErrText := 'harness failed';
    Exit(False);
  end;
  Result := True;
end;

function StoreSideGaps(const OrigPath, HarnessText, Crate, CheckName: string;
  out Differ, Total: Integer): Integer;
var
  Orig, Got, Fresh, Ignore: TStringList;
  I: Integer;
  EObj, GObj: TJSONData;
  Line: string;
begin
  Differ := 0;
  Total := 0;
  Orig := LoadJsonl(OrigPath);
  Got := TStringList.Create;
  Fresh := TStringList.Create;
  try
    Got.Text := HarnessText;
    for I := 0 to Orig.Count - 1 do
    begin
      Line := Trim(Orig[I]);
      if Line = '' then
        Continue;
      Inc(Total);
      if CheckName = 'shadow' then
        Ignore := StabilityIgnores(Crate, I)
      else
        Ignore := TStringList.Create;
      try
        if (I >= Got.Count) or (Trim(Got[I]) = '') then
        begin
          if not IgnoreHas(Ignore, '') then
          begin
            Inc(Differ);
            Fresh.Add(GapLine(CheckName, '/' + IntToStr(I), 'missing harness output'));
          end;
          Continue;
        end;
        try
          EObj := GetJSON(Line);
          GObj := GetJSON(Trim(Got[I]));
          try
            if not CaseRowsMatch(EObj, GObj, Ignore) then
            begin
              Inc(Differ);
              Fresh.Add(GapLine(CheckName, '/' + IntToStr(I) + '/ok',
                ClipText('original=' + Line + ' port=' + Trim(Got[I]), 240)));
            end;
          finally
            EObj.Free;
            GObj.Free;
          end;
        except
          on E: Exception do
          begin
            Inc(Differ);
            Fresh.Add(GapLine(CheckName, '/' + IntToStr(I), 'parse error'));
          end;
        end;
      finally
        Ignore.Free;
      end;
    end;
    ReplaceGapCheck(Crate, CheckName, Fresh);
    if Differ = 0 then
      Result := 0
    else
      Result := 1;
  finally
    Orig.Free;
    Got.Free;
    Fresh.Free;
  end;
end;

function CmdShadow(const ACrate: string; Sandbox: Boolean = False): Integer;
var
  Crate, OutPath, ErrText, HarnessText: string;
  Differ, Total: Integer;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  if not FileExists(PathJoin(Crate, CasesFileName)) then
  begin
    SayErr(RecordingMissingMsg(Crate));
    Exit(1);
  end;
  OutPath := PathJoin(Crate, '.shadow-original.jsonl');
  try
    if not CaptureOriginal(Crate, PathJoin(Crate, CasesFileName), OutPath, Sandbox,
       ErrText) then
    begin
      SayErr('shadow: ' + ErrText);
      Exit(1);
    end;
    if not ReplayHarness(Crate, PathJoin(Crate, CasesFileName), Sandbox, HarnessText,
       ErrText) then
    begin
      SayErr('shadow: ' + ErrText);
      Exit(1);
    end;
    Result := StoreSideGaps(OutPath, HarnessText, Crate, 'shadow', Differ, Total);
    if Differ = 0 then
      Say(Format('shadow: %d/%d match', [Total, Total]))
    else
      Say('shadow: ' + CountNoun(Differ, 'difference', 'differences') +
        ' in ' + GapsFileName);
  finally
    if FileExists(OutPath) then
      DeleteFile(OutPath);
  end;
end;

function MedianMs(var Samples: array of Int64): Int64;
var
  I, J, N: Integer;
  Tmp: Int64;
begin
  N := Length(Samples);
  for I := 0 to N - 2 do
    for J := I + 1 to N - 1 do
      if Samples[J] < Samples[I] then
      begin
        Tmp := Samples[I];
        Samples[I] := Samples[J];
        Samples[J] := Tmp;
      end;
  if N = 0 then
    Exit(0);
  Result := Samples[N div 2];
end;

procedure WriteBenchFile(const Crate: string; Rounds: Integer; OrigMs, PortMs: Int64; OrigOk: Boolean);
var
  Obj: TJSONObject;
begin
  Obj := TJSONObject.Create;
  try
    Obj.Add('schema', AppName + '/bench@1');
    Obj.Add('rounds', Rounds);
    Obj.Add('port_ms', Integer(PortMs));
    if OrigOk then
    begin
      Obj.Add('original_ms', Integer(OrigMs));
      if OrigMs > 0 then
        Obj.Add('ratio', PortMs / OrigMs);
    end;
    WriteTextFile(PathJoin(Crate, BenchFileName), Obj.FormatJSON + LineEnding);
  finally
    Obj.Free;
  end;
end;

function CmdBench(const ACrate: string; Rounds: Integer): Integer;
var
  Crate, OutPath, ErrText, HarnessText, CasesPath: string;
  I: Integer;
  Start: QWord;
  PortSamples, OrigSamples: array of Int64;
  PortMs, OrigMs: Int64;
  OrigOk: Boolean;
begin
  if Rounds < 1 then
  begin
    SayErr('--rounds must be at least 1');
    Exit(2);
  end;
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  CasesPath := PathJoin(Crate, CasesFileName);
  if not FileExists(CasesPath) then
  begin
    SayErr(RecordingMissingMsg(Crate));
    Exit(1);
  end;
  SetLength(PortSamples, Rounds);
  for I := 0 to Rounds - 1 do
  begin
    Start := GetTickCount64;
    if not ReplayHarness(Crate, CasesPath, False, HarnessText, ErrText) then
    begin
      SayErr('bench: ' + ErrText);
      Exit(1);
    end;
    PortSamples[I] := Int64(GetTickCount64 - Start);
  end;
  PortMs := MedianMs(PortSamples);
  OrigOk := True;
  SetLength(OrigSamples, Rounds);
  OutPath := PathJoin(Crate, '.bench-original.jsonl');
  try
    for I := 0 to Rounds - 1 do
    begin
      Start := GetTickCount64;
      if not CaptureOriginal(Crate, CasesPath, OutPath, False, ErrText) then
      begin
        OrigOk := False;
        Break;
      end;
      OrigSamples[I] := Int64(GetTickCount64 - Start);
    end;
  finally
    if FileExists(OutPath) then
      DeleteFile(OutPath);
  end;
  if OrigOk then
  begin
    OrigMs := MedianMs(OrigSamples);
    WriteBenchFile(Crate, Rounds, OrigMs, PortMs, True);
    if OrigMs > 0 then
      Say(Format('bench: original %d ms, port %d ms, port/original %.2f (%d rounds)',
        [OrigMs, PortMs, PortMs / OrigMs, Rounds]))
    else
      Say(Format('bench: original %d ms, port %d ms (%d rounds)', [OrigMs, PortMs, Rounds]));
  end
  else
  begin
    WriteBenchFile(Crate, Rounds, 0, PortMs, False);
    Say(Format('bench: port %d ms (%d rounds); original was not timed: %s',
      [PortMs, Rounds, ErrText]));
  end;
  Result := 0;
end;

function NextFuzz(var State: Cardinal): Cardinal;
begin
  State := State * 1664525 + 1013904223;
  Result := State;
end;

function FuzzInputs(const CasesPath: string; Seed: Cardinal; Count: Integer): TStringList;
const
  Alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789- ';
var
  Lines, Seen: TStringList;
  Templates: TJSONObject;
  Names: TStringList;
  I, J, Attempts: Integer;
  Data: TJSONData;
  Obj: TJSONObject;
  Args, FreshArgs: TJSONArray;
  FnName, Key, Piece: string;
  State: Cardinal;
  Item: TJSONData;
begin
  Result := TStringList.Create;
  Lines := LoadJsonl(CasesPath);
  Templates := TJSONObject.Create;
  Names := TStringList.Create;
  Seen := TStringList.Create;
  try
    for I := 0 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      Data := GetJSON(Trim(Lines[I]));
      try
        if not (Data is TJSONObject) then
          Continue;
        Obj := TJSONObject(Data);
        FnName := JsonStr(Obj, 'fn', '');
        if (FnName = '') or (Templates.Find(FnName) <> nil) then
          Continue;
        if not (Obj.Find('args') is TJSONArray) then
          Continue;
        Templates.Add(FnName, Obj.Find('args').Clone);
        Names.Add(FnName);
        Seen.Add(FnName + ' ' + Obj.Find('args').AsJSON);
      finally
        Data.Free;
      end;
    end;
    if Names.Count = 0 then
      Exit;
    State := Seed;
    if State = 0 then
      State := 1;
    Attempts := 0;
    while (Result.Count < Count) and (Attempts < Count * 40) do
    begin
      Inc(Attempts);
      FnName := Names[NextFuzz(State) mod Cardinal(Names.Count)];
      Args := TJSONArray(Templates.Find(FnName));
      FreshArgs := TJSONArray.Create;
      for J := 0 to Args.Count - 1 do
      begin
        Item := Args.Items[J];
        if Item.JSONType = jtNumber then
          FreshArgs.Add(Integer(NextFuzz(State) mod 200) - 50)
        else if Item.JSONType = jtBoolean then
          FreshArgs.Add((NextFuzz(State) and 1) = 1)
        else
        begin
          State := NextFuzz(State);
          if State mod 11 = 0 then
            FreshArgs.Add('')
          else
          begin
            Piece := '';
            for I := 1 to Integer(State mod 12) + 1 do
            begin
              State := NextFuzz(State);
              Piece := Piece + Alphabet[(State mod Cardinal(Length(Alphabet))) + 1];
            end;
            FreshArgs.Add(Piece);
          end;
        end;
      end;
      Key := FnName + ' ' + FreshArgs.AsJSON;
      if Seen.IndexOf(Key) >= 0 then
      begin
        FreshArgs.Free;
        Continue;
      end;
      Seen.Add(Key);
      Obj := TJSONObject.Create;
      Obj.Add('fn', FnName);
      Obj.Add('args', FreshArgs);
      Result.Add(Obj.AsJSON);
      Obj.Free;
    end;
  finally
    Lines.Free;
    Templates.Free;
    Names.Free;
    Seen.Free;
  end;
end;

function CmdFuzz(const ACrate: string; Seed: Cardinal; Count: Integer;
  Sandbox: Boolean = False): Integer;
var
  Crate, InputsPath, OutPath, ErrText, HarnessText: string;
  Inputs: TStringList;
  Differ, Total: Integer;
begin
  if Count < 1 then
  begin
    SayErr('--count must be at least 1');
    Exit(2);
  end;
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  if not FileExists(PathJoin(Crate, CasesFileName)) then
  begin
    SayErr(RecordingMissingMsg(Crate));
    Exit(1);
  end;
  Inputs := FuzzInputs(PathJoin(Crate, CasesFileName), Seed, Count);
  InputsPath := PathJoin(Crate, '.fuzz-inputs.jsonl');
  OutPath := PathJoin(Crate, '.fuzz-original.jsonl');
  try
    if Inputs.Count = 0 then
    begin
      SayErr('fuzz: cases.jsonl has no function arguments to vary');
      Exit(1);
    end;
    Inputs.SaveToFile(InputsPath);
    if not CaptureOriginal(Crate, InputsPath, OutPath, Sandbox, ErrText) then
    begin
      SayErr('fuzz: ' + ErrText);
      Exit(1);
    end;
    if not ReplayHarness(Crate, InputsPath, Sandbox, HarnessText, ErrText) then
    begin
      SayErr('fuzz: ' + ErrText);
      Exit(1);
    end;
    Result := StoreSideGaps(OutPath, HarnessText, Crate, 'fuzz', Differ, Total);
    if Differ = 0 then
      Say(Format('fuzz: %d/%d fresh inputs match (seed %d)', [Total, Total, Seed]))
    else
      Say('fuzz: ' + CountNoun(Differ, 'difference', 'differences') +
        ' in ' + GapsFileName + ' (seed ' + IntToStr(Seed) + ')');
  finally
    Inputs.Free;
    if FileExists(InputsPath) then
      DeleteFile(InputsPath);
    if FileExists(OutPath) then
      DeleteFile(OutPath);
  end;
end;

function FnBucket(Root: TJSONObject; const FnName: string): TJSONObject;
var
  D: TJSONData;
begin
  D := Root.Find(FnName);
  if D is TJSONObject then
    Exit(TJSONObject(D));
  Result := TJSONObject.Create;
  Result.Add('cases', 0);
  Result.Add('throws', 0);
  Root.Add(FnName, Result);
end;

function CmdCases(const ACrate: string; AsJson: Boolean = False): Integer;
var
  Crate, CasesPath, Line, FnName: string;
  Lines: TStringList;
  I, Throws, Total: Integer;
  Root, FnObj: TJSONObject;
  CaseObj: TJSONData;
  OkVal: TJSONData;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  CasesPath := PathJoin(Crate, CasesFileName);
  if not FileExists(CasesPath) then
  begin
    SayErr(RecordingMissingMsg(Crate));
    Exit(1);
  end;
  Root := TJSONObject.Create;
  try
    Root.Add('schema', AppName + '/cases@1');
    Root.Add('crate', Crate);
    Root.Add('functions', TJSONObject.Create);
    Total := 0;
    Throws := 0;
    Lines := LoadJsonl(CasesPath);
    try
      for I := 0 to Lines.Count - 1 do
      begin
        Line := Trim(Lines[I]);
        if Line = '' then
          Continue;
        try
          CaseObj := GetJSON(Line);
          try
            if not (CaseObj is TJSONObject) then
              Continue;
            FnName := JsonStr(TJSONObject(CaseObj), 'fn', '(anonymous)');
            FnObj := FnBucket(TJSONObject(Root.Find('functions')), FnName);
            FnObj.Integers['cases'] := FnObj.Integers['cases'] + 1;
            Inc(Total);
            OkVal := TJSONObject(CaseObj).Find('ok');
            if (TJSONObject(CaseObj).Find('error') <> nil) or
               ((OkVal <> nil) and (OkVal.JSONType = jtBoolean) and
                (not OkVal.AsBoolean)) then
            begin
              Inc(Throws);
              FnObj.Integers['throws'] := FnObj.Integers['throws'] + 1;
            end;
          finally
            CaseObj.Free;
          end;
        except
        end;
      end;
    finally
      Lines.Free;
    end;
    Root.Add('total_cases', Total);
    Root.Add('throw_cases', Throws);
    if AsJson then
      Say(Root.FormatJSON)
    else
    begin
      Say(Format('cases: %d in %s (%d threw in the original)',
        [Total, CasesFileName, Throws]));
      for I := 0 to TJSONObject(Root.Find('functions')).Count - 1 do
      begin
        FnObj := TJSONObject(TJSONObject(Root.Find('functions')).Items[I]);
        Say('  ' + TJSONObject(Root.Find('functions')).Names[I] + ': ' +
          IntToStr(FnObj.Integers['cases']) + ' cases' +
          IfThen(FnObj.Integers['throws'] > 0,
            ', ' + IntToStr(FnObj.Integers['throws']) + ' throws', ''));
      end;
    end;
    Result := 0;
  finally
    Root.Free;
  end;
end;

function DiagnoseCrate(const Crate: string; out Step, Command, Detail: string): Boolean;
var
  PortPath, CasesPath, PortSrc: string;
  Bin: string;
  Gaps, Matched, Total, Accepted, Mismatch: Integer;
begin
  Step := '';
  Command := '';
  Detail := '';
  Result := False;
  if CratePreflight(Crate) <> 0 then
  begin
    Step := 'bridge';
    Detail := 'no bridge crate here';
    Exit(False);
  end;
  CasesPath := PathJoin(Crate, CasesFileName);
  if not FileExists(CasesPath) then
  begin
    Step := 'record';
    Command := AppName + ' record ' + SuggestedPath(Crate);
    Detail := CasesFileName + ' is missing';
    Exit(True);
  end;
  PortPath := PathJoin3(Crate, 'src', 'port.pas');
  if not FileExists(PortPath) then
  begin
    Step := 'port';
    Command := 'implement ' + PortPath + ' per TASK.md';
    Detail := 'port source is missing';
    Exit(True);
  end;
  PortSrc := ReadTextFile(PortPath);
  if Pos('TODO', PortSrc) > 0 then
  begin
    Step := 'port';
    Command := 'finish stubs in ' + PortPath + ', then build and gate';
    Detail := 'port.pas still has TODO markers';
    Exit(True);
  end;
  Bin := ResolveBinary(PathJoin3(Crate, 'bin', 'harness'));
  if Bin = '' then
    Bin := ResolveBinary(PathJoin(Crate, 'harness'));
  if Bin = '' then
  begin
    Step := 'build';
    Command := AppName + ' build ' + SuggestedPath(Crate);
    Detail := 'harness binary missing';
    Exit(True);
  end;
  if CmdDiffInternal(Crate, Matched, Total, Accepted, Mismatch, 0.0, False) <> 0 then
  begin
    Step := 'diff';
    Command := AppName + ' diff ' + SuggestedPath(Crate);
    Detail := Format('behavior: %d/%d cases match (%d differ)',
      [Matched, Total, Mismatch]);
    Exit(True);
  end;
  Gaps := CountOpenGaps(Crate);
  if Gaps > 0 then
  begin
    Step := 'gaps';
    Command := 'resolve open rows in ' + GapsFileName + ' or accept in ' +
      KnownDiffsFileName;
    Detail := CountNoun(Gaps, 'open gap', 'open gaps') + ' in ' + GapsFileName;
    Exit(True);
  end;
  Step := 'gate';
  Command := AppName + ' gate ' + SuggestedPath(Crate);
  Detail := 'recording replays; run the full done bar';
  Result := True;
end;

function CmdNext(const ARoot: string; AsJson: Boolean = False): Integer;
var
  Root, Lang, UnitId, Dest, Status, Step, Command, Detail: string;
  Files, Exts: TStringList;
  Ports, Entry: TJSONObject;
  Found: TJSONData;
  I, Chosen: Integer;
  OutObj: TJSONObject;
begin
  Root := AbsolutePath(ARoot);
  if FileExists(Root) and DirectoryExists(ExtractFileDir(Root)) then
  begin
    if DiagnoseCrate(Root, Step, Command, Detail) then
    begin
      if AsJson then
      begin
        OutObj := TJSONObject.Create;
        try
          OutObj.Add('schema', AppName + '/next@1');
          OutObj.Add('crate', Root);
          OutObj.Add('step', Step);
          OutObj.Add('command', Command);
          OutObj.Add('detail', Detail);
          Say(OutObj.FormatJSON);
        finally
          OutObj.Free;
        end;
      end
      else
      begin
        Say('next: ' + Step + ' — ' + Detail);
        if Command <> '' then
          Say('  ' + Command);
      end;
      Exit(0);
    end;
    SayErr('next: could not diagnose ' + Root);
    Exit(1);
  end;
  if not DirectoryExists(Root) then
  begin
    SayErr('no folder ' + Root);
    Exit(1);
  end;
  Lang := DetectLang(Root);
  FillExts(Lang, Exts);
  Files := ListSourceFiles(Root, Exts);
  Exts.Free;
  Ports := LoadPortIndex(Root);
  try
    Chosen := -1;
    for I := 0 to Files.Count - 1 do
    begin
      UnitId := RelPath(Root, Files[I]);
      Status := 'candidate';
      Dest := '';
      Found := Ports.Find(NormUnitKey(UnitId));
      if Found is TJSONObject then
      begin
        Entry := TJSONObject(Found);
        Status := JsonStr(Entry, 'status', 'candidate');
        Dest := JsonStr(Entry, 'crate_abs', '');
      end;
      if Status = 'gated' then
        Continue;
      Chosen := I;
      Break;
    end;
    if Chosen < 0 then
    begin
      Say('next: every unit is gated');
      Exit(0);
    end;
    UnitId := RelPath(Root, Files[Chosen]);
    if (Status = 'candidate') or (Dest = '') then
    begin
      Step := 'bridge';
      Command := AppName + ' bridge ' + SuggestedPath(Root) + ' ' + ShellQuote(UnitId);
      Detail := 'unit not bridged yet';
      if AsJson then
      begin
        OutObj := TJSONObject.Create;
        try
          OutObj.Add('schema', AppName + '/next@1');
          OutObj.Add('root', Root);
          OutObj.Add('unit', UnitId);
          OutObj.Add('step', Step);
          OutObj.Add('command', Command);
          OutObj.Add('detail', Detail);
          Say(OutObj.FormatJSON);
        finally
          OutObj.Free;
        end;
      end
      else
      begin
        Say('next: bridge ' + UnitId);
        Say('  ' + Command);
      end;
      Exit(0);
    end;
    Result := CmdNext(Dest, AsJson);
  finally
    Files.Free;
    Ports.Free;
  end;
end;

function CmdSkillEval: Integer;
var
  Script, Py, OutS, ErrS: string;
  Code: Integer;
begin
  Py := FindPython;
  Script := FindRecordScript('skill_eval.py');
  if (Py = '') or (Script = '') then
  begin
    SayErr('skill-eval needs python3 and scripts/skill_eval.py');
    Exit(1);
  end;
  if not RunCapture(Py, [Script], OutS, ErrS, Code) then
  begin
    SayErr(Trim(ErrS + OutS));
    Exit(1);
  end;
  if Trim(OutS) <> '' then
    Say(Trim(OutS));
  if (Code <> 0) and (Trim(ErrS) <> '') then
    SayErr(Trim(ErrS));
  Result := Code;
end;

function GateCheck(const Name: string; Passed: Boolean; const Detail, Fix: string;
  var Failures: Integer): TCheck;
begin
  Result.Name := Name;
  Result.Passed := Passed;
  Result.Detail := Detail;
  Result.Fix := Fix;
  if Passed then
    Say(Format('[pass] %s — %s', [Name, Detail]))
  else
  begin
    Inc(Failures);
    Say(Format('[fail] %s — %s', [Name, Detail]));
    if Fix <> '' then
      Say('       fix: ' + Fix);
  end;
end;

function FindAuditLogPath(const ACrateOrRepo: string): string;
var
  Target: string;
begin
  Target := AbsolutePath(ACrateOrRepo);
  if FileExists(PathJoin(Target, AuditLogFileName)) then
    Exit(PathJoin(Target, AuditLogFileName));
  if FileExists(PathJoin3(Target, 'pascal', AuditLogFileName)) then
    Exit(PathJoin3(Target, 'pascal', AuditLogFileName));
  if FileExists(PathJoin3(Target, '..', AuditLogFileName)) then
    Exit(PathJoin3(Target, '..', AuditLogFileName));
  if FileExists(PathJoin(ExtractFileDir(Target), AuditLogFileName)) then
    Exit(PathJoin(ExtractFileDir(Target), AuditLogFileName));
  if DirectoryExists(PathJoin(Target, 'pascal')) then
    Exit(PathJoin3(Target, 'pascal', AuditLogFileName));
  if (ExtractFileName(ExtractFileDir(Target)) = 'pascal') then
    Exit(PathJoin(ExtractFileDir(Target), AuditLogFileName));
  Result := PathJoin3(Target, 'pascal', AuditLogFileName);
end;

procedure AppendAuditEntry(const ACrateOrRepo: string; const ACommand, AChange, AUnit, APkg: string;
  APassed: Boolean; AChecksPassed, ATotalChecks: Integer;
  AMatched, ATotalCases: Integer; Forced: Boolean = False; Already: Boolean = False);
var
  LogPath, CommitHash, Line: string;
  Entry, GateObj, CasesObj: TJSONObject;
  LogFile: TextFile;
begin
  LogPath := FindAuditLogPath(ACrateOrRepo);
  EnsureDir(ExtractFileDir(LogPath));
  CommitHash := GetGitCommit(ExtractFileDir(ExtractFileDir(LogPath)));
  if CommitHash = '' then
    CommitHash := GetGitCommit(ExtractFileDir(LogPath));

  Entry := TJSONObject.Create;
  try
    Entry.Add('time', IsoUtcTimestamp);
    Entry.Add('command', ACommand);
    Entry.Add('change', AChange);
    if AUnit <> '' then
      Entry.Add('unit', AUnit);
    if APkg <> '' then
      Entry.Add('package', APkg);

    if ACommand = 'gate' then
    begin
      GateObj := TJSONObject.Create;
      GateObj.Add('passed', APassed);
      GateObj.Add('checks_passed', AChecksPassed);
      GateObj.Add('checks', ATotalChecks);
      Entry.Add('gate', GateObj);

      if ATotalCases > 0 then
      begin
        CasesObj := TJSONObject.Create;
        CasesObj.Add('matched', AMatched);
        CasesObj.Add('total', ATotalCases);
        Entry.Add('cases', CasesObj);
      end;
    end
    else if (ACommand = 'enable') or (ACommand = 'disable') then
    begin
      Entry.Add('forced', Forced);
      if Already then
        Entry.Add('already', True);
      if ATotalCases > 0 then
      begin
        CasesObj := TJSONObject.Create;
        CasesObj.Add('matched', AMatched);
        CasesObj.Add('total', ATotalCases);
        Entry.Add('cases', CasesObj);
      end;
    end;

    Entry.Add('version', AppVersion);
    if CommitHash <> '' then
      Entry.Add('commit', CommitHash);

    Line := Entry.AsJSON;
  finally
    Entry.Free;
  end;

  try
    AssignFile(LogFile, LogPath);
    if FileExists(LogPath) then
      Append(LogFile)
    else
      Rewrite(LogFile);
    WriteLn(LogFile, Line);
    CloseFile(LogFile);
  except
    on E: Exception do
      SayErr('warning: could not write audit log entry to ' + LogPath + ': ' + E.Message);
  end;
end;

function CmdLog(const ATarget: string; AsJson: Boolean): Integer;
var
  LogPath, Line, TimeStr, CmdStr, ChangeStr, UnitStr, PkgStr, CommitStr, Detail: string;
  LogList: TStringList;
  I: Integer;
  Data: TJSONData;
  Obj, GateObj, CasesObj: TJSONObject;
begin
  if (ATarget <> '') and (not DirectoryExists(AbsolutePath(ATarget))) and (not FileExists(AbsolutePath(ATarget))) then
  begin
    SayErr('no folder ' + AbsolutePath(ATarget));
    Exit(1);
  end;

  LogPath := FindAuditLogPath(ATarget);
  if not FileExists(LogPath) then
  begin
    Say('No audit log entries found in ' + LogPath);
    Exit(0);
  end;

  LogList := TStringList.Create;
  try
    LogList.LoadFromFile(LogPath);
    if AsJson then
    begin
      for I := 0 to LogList.Count - 1 do
        if Trim(LogList[I]) <> '' then
          Say(LogList[I]);
      Exit(0);
    end;

    Say('Audit log (' + LogPath + '): ' + CountNoun(LogList.Count, 'entry', 'entries'));
    for I := 0 to LogList.Count - 1 do
    begin
      Line := Trim(LogList[I]);
      if Line = '' then
        Continue;
      Data := nil;
      try
        Data := GetJSON(Line);
        if (Data <> nil) and (Data is TJSONObject) then
        begin
          Obj := TJSONObject(Data);
          TimeStr := JsonStr(Obj, 'time', '-');
          CmdStr := JsonStr(Obj, 'command', '-');
          ChangeStr := JsonStr(Obj, 'change', '-');
          UnitStr := JsonStr(Obj, 'unit', '');
          PkgStr := JsonStr(Obj, 'package', '');
          CommitStr := JsonStr(Obj, 'commit', '');

          if ChangeStr = 'lift' then
          begin
            if (Obj.Find('units') is TJSONArray) then
              ChangeStr := 'lifted to pure Pascal (' + CountNoun(TJSONArray(Obj.Find('units')).Count, 'unit', 'units') + ')'
            else
              ChangeStr := 'lifted to pure Pascal (1 unit)';
          end
          else if ChangeStr = 'on' then
          begin
            if JsonBool(Obj, 'already', False) then
              ChangeStr := 'switched on (it was already on)'
            else
              ChangeStr := 'switched on';
          end
          else if ChangeStr = 'off' then
          begin
            if JsonBool(Obj, 'already', False) then
              ChangeStr := 'switched off (it was already off)'
            else
              ChangeStr := 'switched off';
          end;

          Detail := '';
          GateObj := Obj.FindPath('gate') as TJSONObject;
          if GateObj <> nil then
          begin
            if JsonBool(GateObj, 'passed', False) then
              Detail := 'GATE PASS (' + RatioNoun(JsonInt(GateObj, 'checks_passed', 0),
                JsonInt(GateObj, 'checks', 0), 'check', 'checks') + ')'
            else
              Detail := 'GATE FAIL (' + RatioNoun(JsonInt(GateObj, 'checks_passed', 0),
                JsonInt(GateObj, 'checks', 0), 'check', 'checks') + ')';
          end;

          CasesObj := Obj.FindPath('cases') as TJSONObject;
          if CasesObj <> nil then
          begin
            if Detail <> '' then
              Detail := Detail + ', ';
            Detail := Detail + Format('%d/%d %s %s', [JsonInt(CasesObj, 'matched', 0), JsonInt(CasesObj, 'total', 0),
              Pluralize(JsonInt(CasesObj, 'total', 0), 'case', 'cases'),
              IfThen(JsonInt(CasesObj, 'total', 0) = 1, 'matches', 'match')]);
          end;

          if JsonBool(Obj, 'forced', False) then
            Detail := Detail + ' [FORCED]';

          if CommitStr <> '' then
            CommitStr := ' [' + CommitStr + ']';

          Say(Format('%-20s  %-8s %-8s  %-15s %-15s  %s%s',
            [TimeStr, CmdStr, ChangeStr, UnitStr, PkgStr, Detail, CommitStr]));
        end
        else
          Say(Line);
      finally
        Data.Free;
      end;
    end;
    Result := 0;
  finally
    LogList.Free;
  end;
end;

function GapAccepted(Known: TJSONArray; Gap: TJSONObject): Boolean;
var
  I: Integer;
  Item: TJSONObject;
  CheckName, Differs: string;
begin
  Result := False;
  if (Known = nil) or (Gap = nil) then
    Exit;
  CheckName := JsonStr(Gap, 'check', '');
  Differs := JsonStr(Gap, 'differs', '');
  if (CheckName = '') or (Differs = '') then
    Exit;
  for I := 0 to Known.Count - 1 do
  begin
    if not (Known[I] is TJSONObject) then
      Continue;
    Item := TJSONObject(Known[I]);
    if (JsonStr(Item, 'check', '') = CheckName) and
       (JsonStr(Item, 'differs', '') = Differs) and
       (JsonStr(Item, 'reason', '') <> '') then
      Exit(True);
  end;
end;

function CountOpenGaps(const Crate: string): Integer;
var
  Lines: TStringList;
  Known: TJSONArray;
  I: Integer;
  Data: TJSONData;
  Problem: string;
begin
  Result := 0;
  Problem := KnownDiffsParseProblem(Crate);
  if Problem <> '' then
  begin
    SayErr(Problem);
    Result := -1;
    Exit;
  end;
  Known := LoadKnownDiffs(Crate);
  Lines := TStringList.Create;
  try
    if FileExists(PathJoin(Crate, GapsFileName)) then
      Lines.Text := ReadTextFile(PathJoin(Crate, GapsFileName));
    for I := 0 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      try
        Data := GetJSON(Trim(Lines[I]));
        try
          if (Data is TJSONObject) and
             (not GapAccepted(Known, TJSONObject(Data))) then
            Inc(Result);
        finally
          Data.Free;
        end;
      except
        Inc(Result);
      end;
    end;
  finally
    Lines.Free;
    Known.Free;
  end;
end;

function FirstExistingFile(const Paths: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Paths) do
    if (Paths[I] <> '') and FileExists(Paths[I]) then
      Exit(Paths[I]);
end;

procedure RefreshLayoutGaps(const Crate: string);
var
  Manifest: TJSONObject;
  Root, UnitPath, UnitFile, Dir, Stem, Dfm, Lfm, Script, Py, OutS, ErrS: string;
  Fresh, Lines, Dfms: TStringList;
  Code, I, D: Integer;
  Data: TJSONData;
  Info: TSearchRec;
begin
  Fresh := TStringList.Create;
  Dfms := TStringList.Create;
  Dfms.Sorted := True;
  Dfms.Duplicates := dupIgnore;
  try
    if not LoadManifest(Crate, Manifest) then
    begin
      ReplaceGapCheck(Crate, 'layout', nil);
      Exit;
    end;
    try
      Root := JsonStr(Manifest, 'root', '');
      UnitPath := JsonStr(Manifest, 'unit', '');
    finally
      Manifest.Free;
    end;
    Root := ResolveExistingRoot(Root, Crate, UnitPath);
    UnitFile := PathJoin(Root, UnitPath);
    Dir := ExtractFileDir(UnitFile);
    if FindFirst(PathJoin(Dir, '*.dfm'), faAnyFile, Info) = 0 then
    begin
      try
        repeat
          if (Info.Attr and faDirectory) = 0 then
            Dfms.Add(PathJoin(Dir, Info.Name));
        until FindNext(Info) <> 0;
      finally
        FindClose(Info);
      end;
    end;
    if Dfms.Count = 0 then
    begin
      ReplaceGapCheck(Crate, 'layout', nil);
      Exit;
    end;
    Script := FindRecordScript('dfm_lfm_layout_audit.py');
    Py := FindPython;
    for D := 0 to Dfms.Count - 1 do
    begin
      Dfm := Dfms[D];
      Stem := ChangeFileExt(ExtractFileName(Dfm), '');
      Lfm := FirstExistingFile([
        PathJoin(Crate, Stem + '.lfm'),
        PathJoin3(Crate, 'src', Stem + '.lfm'),
        PathJoin3(Root, 'lazarus', Stem + '.lfm'),
        ChangeFileExt(Dfm, '.lfm')]);
      if Lfm = '' then
      begin
        Fresh.Add(GapLine('layout', Stem + ': no .lfm for the Delphi form', Dfm));
        Continue;
      end;
      if (Script = '') or (Py = '') then
      begin
        Fresh.Add(GapLine('layout', Stem + ': layout audit could not run',
          'python3 and scripts/dfm_lfm_layout_audit.py'));
        Continue;
      end;
      if (not RunCapture(Py, [Script, '--jsonl', '--stem', Stem,
           ExtractFileDir(Dfm), ExtractFileDir(Lfm)], OutS, ErrS, Code)) or (Code = 2) then
      begin
        Fresh.Add(GapLine('layout', Stem + ': layout audit could not run',
          ClipText(Trim(ErrS + OutS), 240)));
        Continue;
      end;
      Lines := TStringList.Create;
      try
        Lines.Text := OutS;
        for I := 0 to Lines.Count - 1 do
        begin
          if Trim(Lines[I]) = '' then
            Continue;
          try
            Data := GetJSON(Trim(Lines[I]));
            try
              if (Data is TJSONObject) and
                 (JsonStr(TJSONObject(Data), 'check', '') = 'layout') then
                Fresh.Add(Trim(Lines[I]));
            finally
              Data.Free;
            end;
          except
          end;
        end;
      finally
        Lines.Free;
      end;
    end;
    ReplaceGapCheck(Crate, 'layout', Fresh);
  finally
    Dfms.Free;
    Fresh.Free;
  end;
end;

function LazarusProjectDir(const Root: string): string;
begin
  Result := '';
  if (Root <> '') and DirHasExt(Root, '.lpi') then
    Exit(Root);
  if DirectoryExists(PathJoin(Root, 'lazarus')) and
     (DirHasExt(PathJoin(Root, 'lazarus'), '.lpi') or
      DirHasExt(PathJoin(Root, 'lazarus'), '.lpr')) then
    Exit(PathJoin(Root, 'lazarus'));
end;

function RepoHasAnyDfm(const Root: string): Boolean;
var
  Info: TSearchRec;
begin
  Result := False;
  if Root = '' then
    Exit;
  if FindFirst(PathJoin(Root, '*.dfm'), faAnyFile, Info) = 0 then
  begin
    try
      Result := (Info.Attr and faDirectory) = 0;
    finally
      FindClose(Info);
    end;
  end;
end;

function FirstSourceUiDir(const Root: string): string;
const
  Names: array[0..4] of string = (
    'original-ui', 'src', 'source', 'ui', 'client');
var
  I: Integer;
begin
  Result := '';
  for I := Low(Names) to High(Names) do
    if DirectoryExists(PathJoin(Root, Names[I])) then
      Exit(PathJoin(Root, Names[I]));
  if DirectoryExists(Root) then
    Result := Root;
end;

procedure AppendScriptJsonlGaps(const Crate, ScriptName: string;
  const Args: array of string; const CheckName: string; Fresh: TStringList);
var
  Py, Script, OutS, ErrS: string;
  Code, I: Integer;
  Lines: TStringList;
  Data: TJSONData;
begin
  if Fresh = nil then
    Exit;
  Py := FindPython;
  Script := FindRecordScript(ScriptName);
  if (Py = '') or (Script = '') then
  begin
    Fresh.Add(GapLine(CheckName, CheckName + ' audit could not run',
      'python3 and scripts/' + ScriptName));
    Exit;
  end;
  if (not RunCapture(Py, Args, OutS, ErrS, Code)) or (Code = 2) then
  begin
    Fresh.Add(GapLine(CheckName, CheckName + ' audit could not run',
      ClipText(Trim(ErrS + OutS), 240)));
    Exit;
  end;
  Lines := TStringList.Create;
  try
    Lines.Text := OutS;
    for I := 0 to Lines.Count - 1 do
    begin
      if Trim(Lines[I]) = '' then
        Continue;
      try
        Data := GetJSON(Trim(Lines[I]));
        try
          if (Data is TJSONObject) and
             (JsonStr(TJSONObject(Data), 'check', '') = CheckName) then
            Fresh.Add(Trim(Lines[I]));
        finally
          Data.Free;
        end;
      except
      end;
    end;
  finally
    Lines.Free;
  end;
end;

procedure RefreshWindowsResGaps(const Crate: string);
var
  Manifest: TJSONObject;
  Root, LazDir, Py, Script: string;
  Fresh: TStringList;
begin
  Fresh := TStringList.Create;
  try
    if not LoadManifest(Crate, Manifest) then
    begin
      ReplaceGapCheck(Crate, 'windows_res_linked', nil);
      Exit;
    end;
    try
      Root := JsonStr(Manifest, 'root', '');
    finally
      Manifest.Free;
    end;
    Root := ResolveExistingRoot(Root, Crate, '');
    LazDir := LazarusProjectDir(Root);
    if LazDir = '' then
    begin
      ReplaceGapCheck(Crate, 'windows_res_linked', nil);
      Exit;
    end;
    Py := FindPython;
    Script := FindRecordScript('validate_lazarus_lpr.py');
    AppendScriptJsonlGaps(Crate, 'validate_lazarus_lpr.py',
      [Py, Script, '--jsonl', LazDir], 'windows_res_linked', Fresh);
    ReplaceGapCheck(Crate, 'windows_res_linked', Fresh);
  finally
    Fresh.Free;
  end;
end;

procedure RefreshPitfallGaps(const Crate: string);
var
  Manifest: TJSONObject;
  Root, LazDir, UnitFile, Py, Script: string;
  Fresh: TStringList;
  Args: array of string;
begin
  Fresh := TStringList.Create;
  try
    if not LoadManifest(Crate, Manifest) then
    begin
      ReplaceGapCheck(Crate, 'pitfall', nil);
      Exit;
    end;
    try
      Root := JsonStr(Manifest, 'root', '');
      UnitFile := JsonStr(Manifest, 'unit', '');
    finally
      Manifest.Free;
    end;
    Root := ResolveExistingRoot(Root, Crate, UnitFile);
    LazDir := LazarusProjectDir(Root);
    Py := FindPython;
    Script := FindRecordScript('pascal_lazarus_pitfall_audit.py');
    if LazDir <> '' then
      Args := [Py, Script, '--jsonl', Crate, '--lazarus', LazDir]
    else
      Args := [Py, Script, '--jsonl', Crate];
    AppendScriptJsonlGaps(Crate, 'pascal_lazarus_pitfall_audit.py', Args, 'pitfall', Fresh);
    ReplaceGapCheck(Crate, 'pitfall', Fresh);
  finally
    Fresh.Free;
  end;
end;

procedure RefreshUiActionGaps(const Crate: string);
var
  Manifest: TJSONObject;
  Root, Lang, LazDir, OrigDir, UnitFile, Dir, Py, Script: string;
  Fresh: TStringList;
begin
  Fresh := TStringList.Create;
  try
    if not LoadManifest(Crate, Manifest) then
    begin
      ReplaceGapCheck(Crate, 'ui_action', nil);
      Exit;
    end;
    try
      Root := JsonStr(Manifest, 'root', '');
      Lang := JsonStr(Manifest, 'lang', '');
      UnitFile := JsonStr(Manifest, 'unit', '');
    finally
      Manifest.Free;
    end;
    Root := ResolveExistingRoot(Root, Crate, UnitFile);
    LazDir := LazarusProjectDir(Root);
    if LazDir = '' then
    begin
      ReplaceGapCheck(Crate, 'ui_action', nil);
      Exit;
    end;
    Dir := ExtractFileDir(PathJoin(Root, UnitFile));
    if (Lang = 'delphi') and RepoHasAnyDfm(Dir) then
    begin
      ReplaceGapCheck(Crate, 'ui_action', nil);
      Exit;
    end;
    if (Lang = 'delphi') and RepoHasAnyDfm(Root) then
    begin
      ReplaceGapCheck(Crate, 'ui_action', nil);
      Exit;
    end;
    OrigDir := FirstSourceUiDir(Root);
    Py := FindPython;
    Script := FindRecordScript('source_ui_action_audit.py');
    AppendScriptJsonlGaps(Crate, 'source_ui_action_audit.py',
      [Py, Script, '--jsonl', OrigDir, LazDir], 'ui_action', Fresh);
    ReplaceGapCheck(Crate, 'ui_action', Fresh);
  finally
    Fresh.Free;
  end;
end;

procedure ReplaceTodoExports(const Crate: string; Names: TStringList);
var
  Manifest: TJSONObject;
  Found: TJSONData;
  ExportList: TJSONArray;
  Item: TJSONObject;
  I, Idx: Integer;
  Name: string;
  Keep: Boolean;
begin
  if (Names = nil) or (Names.Count = 0) then
    Exit;
  if not LoadManifest(Crate, Manifest) then
    Exit;
  try
    Keep := False;
    Found := Manifest.Find('exports');
    if Found is TJSONArray then
    begin
      ExportList := TJSONArray(Found);
      for I := 0 to ExportList.Count - 1 do
        if ExportList[I] is TJSONObject then
        begin
          Name := JsonStr(TJSONObject(ExportList[I]), 'name', '');
          if (Name <> '') and (not SameText(Name, 'TODO')) then
            Keep := True;
        end;
    end;
    if Keep then
      Exit;
    Idx := Manifest.IndexOfName('exports');
    if Idx >= 0 then
      Manifest.Delete(Idx);
    ExportList := TJSONArray.Create;
    for I := 0 to Names.Count - 1 do
    begin
      Item := TJSONObject.Create;
      Item.Add('name', Names[I]);
      Item.Add('file', JsonStr(Manifest, 'unit', ''));
      Item.Add('note', 'listed from the original');
      ExportList.Add(Item);
    end;
    Manifest.Add('exports', ExportList);
    WriteManifest(Crate, Manifest);
  finally
    Manifest.Free;
  end;
end;

procedure RefreshCoverageGaps(const Crate: string);
var
  Manifest: TJSONObject;
  Lang, Root, UnitPath, Ext, Script, Exe, OutS, ErrS, Line, FnName, Evidence: string;
  Code, I: Integer;
  Recorded, Fresh, Inventory, Cases, Listed, ListedNames: TStringList;
  Data, FnData: TJSONData;
  Obj: TJSONObject;
  Callable: Boolean;
begin
  Fresh := TStringList.Create;
  Inventory := TStringList.Create;
  Recorded := TStringList.Create;
  Recorded.Sorted := True;
  Recorded.Duplicates := dupIgnore;
  Recorded.CaseSensitive := True;
  try
    if not LoadManifest(Crate, Manifest) then
    begin
      ReplaceGapCheck(Crate, 'coverage', nil);
      ReplaceGapCheck(Crate, 'inventory', nil);
      Exit;
    end;
    try
      Lang := JsonStr(Manifest, 'lang', '');
      Root := JsonStr(Manifest, 'root', '');
      UnitPath := JsonStr(Manifest, 'unit', '');
    finally
      Manifest.Free;
    end;
    Root := ResolveExistingRoot(Root, Crate, UnitPath);
    Ext := LowerCase(ExtractFileExt(UnitPath));
    if Ext = '.py' then
      Lang := 'python'
    else if (Ext = '.ts') or (Ext = '.tsx') or (Ext = '.js') or
            (Ext = '.mjs') or (Ext = '.cjs') then
      Lang := 'typescript'
    else if Ext = '.go' then
      Lang := 'go';
    Script := '';
    Exe := '';
    if Lang = 'python' then
    begin
      Exe := FindPython;
      Script := FindRecordScript('record_python.py');
    end
    else if (Lang = 'typescript') or (Lang = 'javascript') then
    begin
      Exe := Which('node');
      Script := FindRecordScript('record_node.mjs');
    end
    else if Lang = 'go' then
    begin
      Exe := FindPython;
      Script := FindRecordScript('record_go.py');
    end
    else if Lang = 'delphi' then
    begin
      Exe := FindPython;
      Script := FindRecordScript('record_delphi.py');
    end
    else
    begin
      ReplaceGapCheck(Crate, 'coverage', nil);
      ReplaceGapCheck(Crate, 'inventory', nil);
      Exit;
    end;
    if (Exe = '') or (Script = '') or
       (not RunCapture(Exe, [Script, '--root', Root, '--unit', UnitPath, '--list'],
         OutS, ErrS, Code, Root)) or ((Code <> 0) and (Code <> 3)) then
    begin
      Fresh.Add(GapLine('coverage', UnitPath, 'could not list the original exports'));
      ReplaceGapCheck(Crate, 'coverage', Fresh);
      ReplaceGapCheck(Crate, 'inventory', nil);
      Exit;
    end;
    if FileExists(PathJoin(Crate, CasesFileName)) then
    begin
      Cases := LoadJsonl(PathJoin(Crate, CasesFileName));
      try
        for I := 0 to Cases.Count - 1 do
        begin
          if Trim(Cases[I]) = '' then
            Continue;
          try
            FnData := GetJSON(Trim(Cases[I]));
            try
              if FnData is TJSONObject then
              begin
                FnName := JsonStr(TJSONObject(FnData), 'fn', '');
                if FnName <> '' then
                  Recorded.Add(FnName);
              end;
            finally
              FnData.Free;
            end;
          except
          end;
        end;
      finally
        Cases.Free;
      end;
    end;
    Listed := TStringList.Create;
    ListedNames := TStringList.Create;
    ListedNames.CaseSensitive := True;
    try
    Listed.Text := OutS;
    for I := 0 to Listed.Count - 1 do
    begin
      Line := Listed[I];
      if Trim(Line) = '' then
        Continue;
      try
        Data := GetJSON(Trim(Line));
      except
        Continue;
      end;
      try
        if not (Data is TJSONObject) then
          Continue;
        Obj := TJSONObject(Data);
        FnName := JsonStr(Obj, 'fn', '');
        if FnName = '' then
          Continue;
        if ListedNames.IndexOf(FnName) < 0 then
          ListedNames.Add(FnName);
        if Recorded.IndexOf(FnName) >= 0 then
          Continue;
        Callable := JsonBool(Obj, 'callable', True);
        if Callable then
          Evidence := 'exported by the original and absent from cases.jsonl'
        else
          Evidence := 'exported, but the recorder cannot call this signature';
        Fresh.Add(GapLine('coverage', FnName, Evidence));
      finally
        Data.Free;
      end;
    end;
    if ListedNames.Count = 0 then
    begin
      if Recorded.Count > 0 then
        Inventory.Add(GapLine('inventory', UnitPath,
          'the recorder listed no exports, so the recording is not known to match the original'));
    end
    else
      for I := 0 to Recorded.Count - 1 do
        if ListedNames.IndexOf(Recorded[I]) < 0 then
          Inventory.Add(GapLine('inventory', Recorded[I],
            'recorded in cases.jsonl, but the original export list does not include this name'));
    ReplaceTodoExports(Crate, ListedNames);
    finally
      ListedNames.Free;
      Listed.Free;
    end;
    ReplaceGapCheck(Crate, 'coverage', Fresh);
    ReplaceGapCheck(Crate, 'inventory', Inventory);
  finally
    Inventory.Free;
    Fresh.Free;
    Recorded.Free;
  end;
end;

function CmdGate(const ACrate: string): Integer;
var
  Crate, UnitName, PkgName, GapProblem: string;
  Failures, TotalChecks, OpenGaps: Integer;
  Manifest: TJSONObject;
  PortPath, CasesPath: string;
  PortSrc: string;
  HasTodo: Boolean;
  Matched, Total, Accepted, Mismatches, BaselineKnown, AddedKnown: Integer;
  Detail: string;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  Failures := 0;
  TotalChecks := 0;
  Matched := 0;
  Total := 0;
  Accepted := 0;
  Mismatches := 0;
  OpenGaps := 0;
  GapProblem := '';
  Say('gate ' + Crate);

  Inc(TotalChecks);
  GateCheck('manifest', FileExists(PathJoin(Crate, ManifestFileName)),
    ManifestFileName, 'pascal-anything bridge ...', Failures);

  PortPath := PathJoin3(Crate, 'src', 'port.pas');
  Inc(TotalChecks);
  GateCheck('port.pas', FileExists(PortPath), PortPath,
    'fill in ' + PortPath + ', then `pascal-anything gate ' + SuggestedPath(Crate) + '` again',
    Failures);

  if FileExists(PortPath) then
  begin
    PortSrc := ReadTextFile(PortPath);
    HasTodo := (Pos('TODO', PortSrc) > 0);
    Inc(TotalChecks);
    GateCheck('ported', not HasTodo, 'no TODO markers in port.pas',
      'implement the functions still stubbed in ' + PortPath +
      ', then `pascal-anything gate ' + SuggestedPath(Crate) + '` again', Failures);
  end;

  CasesPath := PathJoin(Crate, CasesFileName);
  Inc(TotalChecks);
  GateCheck('recording', FileExists(CasesPath), CasesFileName,
    'pascal-anything record ' + SuggestedPath(Crate), Failures);

  Inc(TotalChecks);
  GateCheck('build',
    ResolveBinary(PathJoin3(Crate, 'bin', 'harness')) <> '',
    'harness binary', 'pascal-anything build ' + SuggestedPath(Crate), Failures);

  if FileExists(CasesPath) and
     (ResolveBinary(PathJoin3(Crate, 'bin', 'harness')) <> '') then
  begin
    Inc(TotalChecks);
    if CmdDiffInternal(Crate, Matched, Total, Accepted, Mismatches) = 0 then
    begin
      BaselineKnown := 0;
      if LoadManifest(Crate, Manifest) then
      try
        BaselineKnown := JsonInt(Manifest, 'known_diffs', 0);
      finally
        Manifest.Free;
      end;

      AddedKnown := 0;
      if Accepted > BaselineKnown then
        AddedKnown := Accepted - BaselineKnown;

      Detail := Format('%d/%d %s %s', [Matched, Total,
        Pluralize(Total, 'recorded case', 'recorded cases'),
        IfThen(Total = 1, 'matches', 'match')]);
      if (Accepted > 0) and (AddedKnown > 0) then
        Detail := Format('%s (%d by %s, %s added since the last passing gate: land behavior changes apart from the port)',
          [Detail, Accepted, KnownDiffsFileName, CountNoun(AddedKnown, 'entry', 'entries')])
      else if Accepted > 0 then
        Detail := Format('%s (%d by %s)', [Detail, Accepted, KnownDiffsFileName]);

      GateCheck('behavior', True, Detail, '', Failures);
    end
    else
      GateCheck('behavior', False, 'mismatches remain',
        'pascal-anything diff ' + SuggestedPath(Crate), Failures);
  end;

  GapProblem := KnownDiffsEncodingProblem(PathJoin(Crate, GapsFileName));
  if GapProblem = '' then
    GapProblem := KnownDiffsParseProblem(Crate);
  Inc(TotalChecks);
  if GapProblem <> '' then
    GateCheck('gaps', False, GapProblem,
      'fix ' + KnownDiffsFileName + ' (one JSON object per line, with `reason`)', Failures)
  else
  begin
    RefreshLayoutGaps(Crate);
    RefreshCoverageGaps(Crate);
    RefreshPitfallGaps(Crate);
    RefreshWindowsResGaps(Crate);
    RefreshUiActionGaps(Crate);
    OpenGaps := CountOpenGaps(Crate);
    if OpenGaps = 0 then
      GateCheck('gaps', True, 'no open gaps', '', Failures)
    else if OpenGaps < 0 then
      GateCheck('gaps', False, KnownDiffsFileName + ' could not be read',
        'fix ' + KnownDiffsFileName, Failures)
    else
      GateCheck('gaps', False,
        CountNoun(OpenGaps, 'open gap', 'open gaps') + ' in ' + GapsFileName,
        'fix the port, or accept one in ' + KnownDiffsFileName +
        ' as {"check","differs","reason"}', Failures);
  end;

  UnitName := '';
  PkgName := ExtractFileName(Crate);
  if LoadManifest(Crate, Manifest) then
  try
    UnitName := JsonStr(Manifest, 'unit', '');
    PkgName := JsonStr(Manifest, 'package', ExtractFileName(Crate));
    Manifest.Booleans['gate_passed'] := Failures = 0;
    Manifest.Strings['gate_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
    if Failures = 0 then
      Manifest.Integers['known_diffs'] := Accepted;
    if GapProblem = '' then
      Manifest.Integers['open_gaps'] := CountOpenGaps(Crate);
    WriteManifest(Crate, Manifest);
  finally
    Manifest.Free;
  end;

  AppendAuditEntry(Crate, 'gate', 'gate', UnitName, PkgName,
    Failures = 0, TotalChecks - Failures, TotalChecks, Matched, Total);

  if Failures = 0 then
  begin
    Say('GATE PASS');
    Result := 0;
  end
  else
  begin
    Say(Format('GATE FAIL (%s)', [CountNoun(Failures, 'check fails', 'checks fail')]));
    Result := 1;
  end;
end;

function CmdGo(const ARoot: string; const Workload: TStringList): Integer;
var
  Root, Lang, UnitId, Dest, Status, CrateRel: string;
  Files, Exts: TStringList;
  Ports, Entry: TJSONObject;
  Found: TJSONData;
  I, Chosen: Integer;
begin
  Root := AbsolutePath(ARoot);
  if not DirectoryExists(Root) then
  begin
    if FileExists(Root) then
    begin
      SayErr(Root + ' is a file; `go` takes the folder of the repository');
      Exit(1);
    end;
    SayErr('no folder ' + Root);
    Exit(1);
  end;
  Lang := DetectLang(Root);
  FillExts(Lang, Exts);
  Files := ListSourceFiles(Root, Exts);
  Exts.Free;
  OrderSources(Lang, Files);
  Ports := LoadPortIndex(Root);
  try
    if Files.Count = 0 then
    begin
      SayErr('no candidate unit in ' + Root);
      Exit(1);
    end;
    Chosen := -1;
    Status := 'candidate';
    Dest := '';
    CrateRel := '';
    for I := 0 to Files.Count - 1 do
    begin
      UnitId := RelPath(Root, Files[I]);
      Status := 'candidate';
      Dest := '';
      CrateRel := '';
      Found := Ports.Find(NormUnitKey(UnitId));
      if Found is TJSONObject then
      begin
        Entry := TJSONObject(Found);
        Status := JsonStr(Entry, 'status', 'candidate');
        Dest := JsonStr(Entry, 'crate_abs', '');
        CrateRel := JsonStr(Entry, 'crate_rel', '');
      end;
      if Status = 'gated' then
      begin
        Say('go: skip ' + UnitId + ' — gated (' + CrateRel + ')');
        Continue;
      end;
      Chosen := I;
      Break;
    end;
    if Chosen < 0 then
    begin
      Say('go: every unit is gated; nothing to port');
      Exit(0);
    end;
    if Workload.Count > 0 then
      Say('workload: ' + Workload.CommaText);
    if Status = 'bridged' then
    begin
      Say('go: continue ' + UnitId + ' — crate ' + CrateRel +
        ' (port.pas and cases.jsonl stay)');
      if not FileExists(PathJoin(Dest, CasesFileName)) then
      begin
        Result := CmdRecord(Dest, 50, '');
        if Result <> 0 then
          Exit;
      end
      else
        Say('keeping existing cases.jsonl');
      Say('Port ' + PathJoin3(Dest, 'src', 'port.pas') + ' per TASK.md, then:');
      Say('  pascal-anything build ' + SuggestedPath(Dest));
      Say('  pascal-anything gate ' + SuggestedPath(Dest));
      Result := 0;
      Exit;
    end;
    Say('go: simple profile → candidate hot unit: ' + UnitId);
    Result := CmdBridge(Root, UnitId, '', '', False, False);
    if Result <> 0 then
      Exit;
    Dest := PathJoin3(Root, 'pascal',
      SanitizeIdent(ChangeFileExt(ExtractFileName(UnitId), '')) + '_pas');
    Result := CmdRecord(Dest, 50, '');
    if Result <> 0 then
      Exit;
    Say('Port ' + PathJoin(Dest, 'src/port.pas') + ' per TASK.md, then:');
    Say('  pascal-anything build ' + SuggestedPath(Dest));
    Say('  pascal-anything gate ' + SuggestedPath(Dest));
  finally
    Ports.Free;
    Files.Free;
  end;
end;

function CmdReport(const ACrate: string): Integer;
var
  Crate, ReportDir, KnownPath, Lang, KArgsStr, EndState: string;
  Manifest, KObj, ExpObj: TJSONObject;
  Md, KnownLines, CaseLines, SeenNames: TStringList;
  Cases, I: Integer;
  FnName, Surface: string;
  FnData: TJSONData;
  HasHeader, HasKeptHeader: Boolean;
  KData, KArgs: TJSONData;
  ExportArr, KnownList: TJSONArray;
  Problem: string;
  OpenGaps: Integer;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  if not LoadManifest(Crate, Manifest) then
  begin
    SayErr('cannot read ' + PathJoin(Crate, ManifestFileName));
    Exit(2);
  end;
  try
    Cases := JsonInt(Manifest, 'case_count', 0);
    Lang := JsonStr(Manifest, 'lang', 'original language');
    EndState := JsonStr(Manifest, 'end_state', '');
    ReportDir := PathJoin(Crate, 'report');
    EnsureDir(ReportDir);
    Md := TStringList.Create;
    try
      Md.Add('# pascal-anything report');
      Md.Add('');
      Md.Add('| Metric | Value |');
      Md.Add('| --- | --- |');
      Md.Add('| Package | `' + MarkdownCell(JsonStr(Manifest, 'package_name', '')) + '` |');
      Md.Add('| Unit | `' + MarkdownCell(JsonStr(Manifest, 'unit', '')) + '` |');
      Md.Add('| Cases | ' + IntToStr(Cases) + ' |');
      Md.Add('| End state | ' + EndStateDescription(EndState) + ' |');
      Md.Add('| Gate passed | ' + BoolToStr(JsonBool(Manifest, 'gate_passed', False), True) + ' |');
      OpenGaps := CountOpenGaps(Crate);
      if OpenGaps < 0 then
        Md.Add('| Open gaps | error reading ' + KnownDiffsFileName + ' |')
      else
        Md.Add('| Open gaps | ' + IntToStr(OpenGaps) + ' |');
      if LowerCase(EndState) = 'bindings' then
        Md.Add('| Switched on | n/a (bindings) |')
      else
        Md.Add('| Switched on | ' + BoolToStr(JsonBool(Manifest, 'enabled', False), True) + ' |');

      KnownPath := PathJoin(Crate, KnownDiffsFileName);
      if FileExists(KnownPath) then
      begin
        KnownLines := LoadJsonl(KnownPath);
        try
          HasHeader := False;
          for I := 0 to KnownLines.Count - 1 do
          begin
            if Trim(KnownLines[I]) = '' then
              Continue;
            try
              KData := GetJSON(KnownLines[I]);
              if KData is TJSONObject then
              begin
                KObj := TJSONObject(KData);
                if not HasHeader then
                begin
                  Md.Add('');
                  Md.Add('### Intended differences');
                  Md.Add('');
                  Md.Add('From `' + KnownDiffsFileName + '`: the port is meant to differ on these inputs.');
                  Md.Add('');
                  Md.Add('| Function | Input | Reason |');
                  Md.Add('| --- | --- | --- |');
                  HasHeader := True;
                end;
                KArgs := KObj.Find('args');
                KArgsStr := '';
                if KArgs <> nil then
                  KArgsStr := KArgs.AsJSON;
                Md.Add(Format('| `%s` | `%s` | %s |', [
                  MarkdownCell(JsonStr(KObj, 'fn', JsonStr(KObj, 'function', ''))),
                  MarkdownCell(KArgsStr),
                  MarkdownCell(JsonStr(KObj, 'reason', 'intended difference'))
                ]));
              end;
            finally
              KData.Free;
            end;
          end;
        finally
          KnownLines.Free;
        end;
      end;

      KnownLines := TStringList.Create;
      try
        if FileExists(PathJoin(Crate, GapsFileName)) then
          KnownLines.Text := ReadTextFile(PathJoin(Crate, GapsFileName));
        HasHeader := False;
        Problem := KnownDiffsParseProblem(Crate);
        if Problem <> '' then
          KnownList := TJSONArray.Create
        else
          KnownList := LoadKnownDiffs(Crate);
        try
          for I := 0 to KnownLines.Count - 1 do
          begin
            if Trim(KnownLines[I]) = '' then
              Continue;
            KData := nil;
            try
              KData := GetJSON(KnownLines[I]);
              if (KData is TJSONObject) and
                 (not GapAccepted(KnownList, TJSONObject(KData))) then
              begin
                KObj := TJSONObject(KData);
                if not HasHeader then
                begin
                  Md.Add('');
                  Md.Add('### Open gaps');
                  Md.Add('');
                  Md.Add('The app is done when this list is empty and gate has passed. An accepted difference stays in `' + KnownDiffsFileName + '`.');
                  Md.Add('');
                  Md.Add('| Check | What differs | Evidence |');
                  Md.Add('| --- | --- | --- |');
                  HasHeader := True;
                end;
                Md.Add(Format('| `%s` | %s | %s |', [
                  MarkdownCell(JsonStr(KObj, 'check', '')),
                  MarkdownCell(JsonStr(KObj, 'differs', '')),
                  MarkdownCell(JsonStr(KObj, 'evidence', ''))
                ]));
              end;
            finally
              if KData <> nil then
                KData.Free;
            end;
          end;
        finally
          KnownList.Free;
        end;
        if not HasHeader then
        begin
          Md.Add('');
          Md.Add('### Open gaps');
          Md.Add('');
          Md.Add('No open gaps.');
        end;
      finally
        KnownLines.Free;
      end;

      if Manifest.Find('exports') is TJSONArray then
      begin
        ExportArr := TJSONArray(Manifest.Find('exports'));
        SeenNames := TStringList.Create;
        SeenNames.Sorted := True;
        SeenNames.Duplicates := dupIgnore;
        SeenNames.CaseSensitive := True;
        try
          if FileExists(PathJoin(Crate, CasesFileName)) then
          begin
            CaseLines := LoadJsonl(PathJoin(Crate, CasesFileName));
            try
              for I := 0 to CaseLines.Count - 1 do
              begin
                if Trim(CaseLines[I]) = '' then
                  Continue;
                try
                  FnData := GetJSON(Trim(CaseLines[I]));
                except
                  Continue;
                end;
                try
                  if FnData is TJSONObject then
                  begin
                    FnName := JsonStr(TJSONObject(FnData), 'fn', '');
                    if FnName <> '' then
                      SeenNames.Add(FnName);
                  end;
                finally
                  FnData.Free;
                end;
              end;
            finally
              CaseLines.Free;
            end;
          end;
          if ExportArr.Count > 0 then
          begin
            Md.Add('');
            Md.Add('### Surface');
            Md.Add('');
            Md.Add('A name present in `cases.jsonl` was executed (seen). A name that was not recorded is unknown, not absent.');
            Md.Add('');
            Md.Add('| Export | Evidence |');
            Md.Add('| --- | --- |');
            for I := 0 to ExportArr.Count - 1 do
              if ExportArr[I] is TJSONObject then
              begin
                ExpObj := TJSONObject(ExportArr[I]);
                FnName := JsonStr(ExpObj, 'name', '');
                if FnName = '' then
                  Continue;
                if SeenNames.IndexOf(FnName) >= 0 then
                  Surface := 'seen in cases.jsonl'
                else
                  Surface := 'unknown, not recorded';
                Md.Add(Format('| `%s` | %s |', [
                  MarkdownCell(FnName), MarkdownCell(Surface)]));
              end;
          end;
        finally
          SeenNames.Free;
        end;
        HasKeptHeader := False;
        for I := 0 to ExportArr.Count - 1 do
        begin
          if ExportArr[I] is TJSONObject then
          begin
            ExpObj := TJSONObject(ExportArr[I]);
            if JsonBool(ExpObj, 'kept', False) or (JsonStr(ExpObj, 'reason', '') <> '') then
            begin
              if not HasKeptHeader then
              begin
                Md.Add('');
                Md.Add('### Kept in ' + Lang);
                Md.Add('');
                Md.Add('| Export | Where | Reason |');
                Md.Add('| --- | --- | --- |');
                HasKeptHeader := True;
              end;
              Md.Add(Format('| `%s` | `%s` | %s |', [
                MarkdownCell(JsonStr(ExpObj, 'name', '')),
                MarkdownCell(JsonStr(ExpObj, 'file', '')),
                MarkdownCell(JsonStr(ExpObj, 'reason', JsonStr(ExpObj, 'note', '')))
              ]));
            end;
          end;
        end;
      end;

      Md.Add('');
      Md.Add('Generated by ' + AppName + ' ' + AppVersion);
      WriteTextFile(PathJoin(ReportDir, 'REPORT.md'), Md.Text);
      Say('Report at ' + PathJoin(ReportDir, 'REPORT.md'));
      Result := 0;
    finally
      Md.Free;
    end;
  finally
    Manifest.Free;
  end;
end;

function CmdEnable(const ACrate: string; Enable: Boolean): Integer;
var
  Crate, UnitName, PkgName: string;
  Manifest: TJSONObject;
  CaseCount: Integer;
  WasEnabled: Boolean;
begin
  Crate := AbsolutePath(ACrate);
  if CratePreflight(Crate) <> 0 then
    Exit(2);
  if not LoadManifest(Crate, Manifest) then
  begin
    SayErr('cannot read ' + PathJoin(Crate, ManifestFileName));
    Exit(2);
  end;
  try
    WasEnabled := JsonBool(Manifest, 'enabled', False);
    UnitName := JsonStr(Manifest, 'unit', '');
    PkgName := JsonStr(Manifest, 'package', ExtractFileName(Crate));
    CaseCount := JsonInt(Manifest, 'case_count', 0);

    if Enable and WasEnabled then
    begin
      Say(PkgName + ' was already on; nothing changed');
      AppendAuditEntry(Crate, 'enable', 'on', UnitName, PkgName, True, 0, 0, CaseCount, CaseCount, False, True);
      Exit(0);
    end;

    if (not Enable) and (not WasEnabled) then
    begin
      Say(PkgName + ' was already off; nothing changed');
      AppendAuditEntry(Crate, 'disable', 'off', UnitName, PkgName, True, 0, 0, 0, 0, False, True);
      Exit(0);
    end;

    if Enable and (not JsonBool(Manifest, 'gate_passed', False)) then
    begin
      SayErr('gate has not passed — `pascal-anything gate ' + SuggestedPath(Crate) +
        '` and `pascal-anything diff ' + SuggestedPath(Crate) +
        '` show what is left, then enable again');
      Exit(1);
    end;
    Manifest.Booleans['enabled'] := Enable;
    WriteManifest(Crate, Manifest);
    if Enable then
    begin
      AppendAuditEntry(Crate, 'enable', 'on', UnitName, PkgName, True, 0, 0, CaseCount, CaseCount, False, False);
      Say('enabled');
    end
    else
    begin
      AppendAuditEntry(Crate, 'disable', 'off', UnitName, PkgName, True, 0, 0, 0, 0, False, False);
      Say('disabled');
    end;
    Result := 0;
  finally
    Manifest.Free;
  end;
end;

function CollapseWhitespace(const S: string): string;
var
  I: Integer;
  PendingSpace: Boolean;
begin
  Result := '';
  PendingSpace := False;
  for I := 1 to Length(S) do
  begin
    if S[I] in [' ', #9, #10, #13] then
      PendingSpace := Result <> ''
    else
    begin
      if PendingSpace then
        Result := Result + ' ';
      Result := Result + S[I];
      PendingSpace := False;
    end;
  end;
end;

function ParsePortRules(const AText: string): TStringList;
var
  Lines: TStringList;
  I, Current: Integer;
  Raw, Trimmed, Rule: string;
  InRule: Boolean;
begin
  Result := TStringList.Create;
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    InRule := False;
    Current := -1;
    for I := 0 to Lines.Count - 1 do
    begin
      Raw := Lines[I];
      Trimmed := TrimLeft(Raw);
      if StartsStr('- ', Trimmed) or StartsStr('* ', Trimmed) then
      begin
        Rule := CollapseWhitespace(Copy(Trimmed, 3, MaxInt));
        InRule := True;
        Current := -1;
        if Rule <> '' then
        begin
          Result.Add(Rule);
          Current := Result.Count - 1;
        end;
      end
      else if InRule and (Trimmed <> '') and (Trimmed <> Raw) and (Current >= 0) then
        Result[Current] := CollapseWhitespace(Result[Current] + ' ' + Trimmed)
      else
        InRule := False;
    end;
  finally
    Lines.Free;
  end;
end;

function CmdRules(const ARoot: string = ''; const AddRule: string = ''): Integer;
var
  Target, RepoRoot, RulesPath, CleanRule, Text, HorseHint: string;
  ExistingRules: TStringList;
  I: Integer;
  Found: Boolean;
  RulesHeader: string;
begin
  if ARoot <> '' then
  begin
    Target := AbsolutePath(ARoot);
    if not DirectoryExists(Target) then
    begin
      if FileExists(Target) then
      begin
        SayErr(Target + ' is a file; `rules` takes the folder of the repository');
        Exit(1);
      end;
      SayErr('no folder ' + Target);
      Exit(1);
    end;
    RepoRoot := ARoot;
  end
  else
    RepoRoot := '.';

  RulesPath := PathJoin3(RepoRoot, 'pascal', RulesFileName);

  CleanRule := CollapseWhitespace(AddRule);
  if AddRule <> '' then
  begin
    if CleanRule = '' then
    begin
      SayErr('a rule needs text');
      Exit(1);
    end;

    ExistingRules := TStringList.Create;
    try
      if FileExists(RulesPath) then
        ExistingRules.Assign(ParsePortRules(ReadSourceFile(RulesPath)));

      Found := ExistingRules.IndexOf(CleanRule) >= 0;

      if Found then
      begin
        Say('Added to ' + RulesPath + ':');
        Say('(already there) - ' + CleanRule);
      end
      else
      begin
        RulesHeader := '# Port rules' + LineEnding + LineEnding +
          'Behavior the port must keep exactly, learned from corrections. Every agent prompt pascal-anything ' +
          'writes includes these rules. Edit them by hand, or add one with `pascal-anything rules --add`.' + LineEnding + LineEnding;

        if not FileExists(RulesPath) then
        begin
          EnsureDir(ExtractFileDir(RulesPath));
          WriteTextFile(RulesPath, RulesHeader + '- ' + CleanRule + LineEnding);
        end
        else
        begin
          Text := ReadSourceFile(RulesPath);
          if (Text <> '') and not (Text[Length(Text)] in [#10, #13]) then
            Text := Text + LineEnding;
          WriteTextFile(RulesPath, Text + '- ' + CleanRule + LineEnding);
        end;
        Say('Added to ' + RulesPath + ':');
        Say('- ' + CleanRule);
      end;
    finally
      ExistingRules.Free;
    end;
    Exit(0);
  end;

  ExistingRules := TStringList.Create;
  try
    if FileExists(RulesPath) then
      ExistingRules.Assign(ParsePortRules(ReadSourceFile(RulesPath)));

    if ExistingRules.Count > 0 then
    begin
      Say(RulesPath + ':');
      for I := 0 to ExistingRules.Count - 1 do
        Say('- ' + ExistingRules[I]);
    end
    else
    begin
      Say(Format('No port rules yet in %s. Add one with `pascal-anything rules%s --add "..."`.',
        [RulesPath, CliRootArg(ARoot)]));
    end;
  finally
    ExistingRules.Free;
  end;

  Say('pascal-anything rules (rust-anything loop, Pascal/Lazarus target):');
  Say('1. The original is ground truth — record it, prove with diff/gate.');
  Say('2. One unit at a time. A gated unit is not a candidate; do not bridge it again.');
  Say('3. Do not paste cases.jsonl results into source.');
  Say('4. Do not weaken tests or edit cases to force a pass.');
  Say('5. Target: Free Pascal + Lazarus (.lpk/.pas; official LCL/FCL first, then CCR/frameworks).');
  Say('6. GUI ports: canonical LCL (bind TForm.Menu, preserve cascaded submenus/separators, wire TActionList, TStatusBar panels, native TPopupMenu).');
  Say('7. HTTP/API backends: HashLoad Horse — analyze `app_kind` + `horse` block; follow backend-horse.md; Lazarus middleware from docs/horse-ecosystem.json.');
  Say('8. Brazilian fiscal/banking/TEF/SPED: Projeto ACBr trunk2 — analyze `acbr` block; reuse packages from docs/acbr-ecosystem.json (never hand-roll NF-e/SPED XML).');
  Say('9. Callers keep a stable API until enable.');
  if (ARoot <> '') and DirectoryExists(AbsolutePath(ARoot)) then
  begin
    if HorseBackendRecommended(AbsolutePath(ARoot), HorseHint) then
      Say('Horse hint for this repo: ' + HorseHint);
  end;
  Result := 0;
end;

function CmdVersion(AsJson: Boolean = False): Integer;
var
  Obj, SchemasObj: TJSONObject;
begin
  if not AsJson then
  begin
    Say(AppName + ' ' + AppVersion);
    Exit(0);
  end;
  Obj := TJSONObject.Create;
  try
    Obj.Strings['name'] := AppName;
    Obj.Strings['version'] := AppVersion;
    SchemasObj := TJSONObject.Create;
    SchemasObj.Strings['map'] := AppName + '/map@1';
    SchemasObj.Strings['analyze'] := AppName + '/analyze@1';
    SchemasObj.Strings['bridge'] := AppName + '/bridge@1';
    SchemasObj.Strings['record'] := AppName + '/record@1';
    SchemasObj.Strings['diff'] := AppName + '/diff@1';
    SchemasObj.Strings['gate'] := AppName + '/gate@1';
    SchemasObj.Strings['report'] := AppName + '/report@1';
    SchemasObj.Strings['enable'] := AppName + '/enable@1';
    SchemasObj.Strings['disable'] := AppName + '/disable@1';
    SchemasObj.Strings['doctor'] := AppName + '/doctor@1';
    SchemasObj.Strings['log'] := AppName + '/log@1';
    SchemasObj.Strings['error'] := AppName + '/error@1';
    Obj.Add('schemas', SchemasObj);
    Say(Obj.FormatJSON);
    Result := 0;
  finally
    Obj.Free;
  end;
end;

function CmdHelp: Integer;
begin
  Say('Pascal Anything — rewrite any app in Free Pascal/Lazarus, one unit at a time.');
  Say('');
  Say('Usage: pascal-anything <command> [options]');
  Say('');
  Say('Commands:');
  Say('  doctor [--json]                check fpc/lazbuild/runtimes/sandbox');
  Say('  setup [repo]                   install skill + MCP snippet for agents');
  Say('  analyze [root] [--json] [--whole-app] [--lang L] [-o file]');
  Say('  bridge <root> <unit> [--out DIR] [--name NAME] [--end-state S] [--force] [--reset-stubs]');
  Say('  record [crate] [--count N] [--inputs file.jsonl] [--sandbox] [--twice]');
  Say('  build [crate]');
  Say('  diff [crate] [--float-tolerance <f>] [--allow-large-tolerance] [--sandbox]');
  Say('  shadow [crate] [--sandbox]     rerun the original beside the harness; differences go to gaps.jsonl');
  Say('  bench [crate] [--rounds N]     time the original and the port; writes bench.json');
  Say('  fuzz [crate] [--seed N] [--count N] [--sandbox]');
  Say('                                 fresh inputs on both sides; differences go to gaps.jsonl');
  Say('  cases [crate] [--json]         summarize cases.jsonl per function');
  Say('  next [root|crate] [--json]     suggest the next loop step (does not run it)');
  Say('  gate [crate]');
  Say('  go [root] [-- cmd...]            next unit that is not gated; a bridged crate stays');
  Say('  enable|disable [crate]');
  Say('  report [crate]');
  Say('  log [repo] [--json]            show audit log of switches and gate results');
  Say('  rules [root] [--add "..."]     show or add porting rules');
  Say('  skill-eval                     check the skill against this CLI');
  Say('  mcp                            MCP stdio server (JSON-RPC)');
  Say('  version | help');
  Say('');
  Say('Loop: analyze → bridge → record → port.pas → build → diff → gate');
  Say('Delphi (.dproj, .dpr, .dpk, .dfm, .fmx) is a source language. Non-visual units record via fpc -Mdelphi.');
  Result := 0;
end;


end.
