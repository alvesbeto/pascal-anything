unit pa_util;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Process;

const
  AppName = 'pascal-anything';
  AppVersion = '0.3.16';
  SchemaBridge = 'pascal-anything/bridge@1';
  SchemaAnalyze = 'pascal-anything/analyze@1';
  CasesFileName = 'cases.jsonl';
  ManifestFileName = 'pascal-anything.json';
  KnownDiffsFileName = 'known-diffs.jsonl';
  TaskFileName = 'TASK.md';
  AuditLogFileName = 'audit.jsonl';
  RulesFileName = 'RULES.md';
  PortMapFileName = 'PORT_MAP.md';

function AbsolutePath(const APath: string): string;
function PathJoin(const A, B: string): string;
function PathJoin3(const A, B, C: string): string;
function StripBOM(const S: string): string;
function ReadTextFile(const APath: string): string;
procedure WriteTextFile(const APath, AContent: string);
procedure EnsureDir(const APath: string);
function FileExistsSafe(const APath: string): Boolean;
function DirExistsSafe(const APath: string): Boolean;
function Which(const ACmd: string): string;
function RunCapture(const AExe: string; const AArgs: array of string;
  out AStdout, AStderr: string; out AExit: Integer;
  const AWorkDir: string = ''): Boolean;
function RunOk(const AExe: string; const AArgs: array of string;
  const AWorkDir: string = ''): Boolean;
procedure Say(const AMsg: string);
procedure SayErr(const AMsg: string);
procedure BeginCapture;
function EndCapture: string;
function RelPath(const ARoot, APath: string): string;
function SanitizeIdent(const S: string): string;
function DetectLang(const ARoot: string): string;
function StartsWithPath(const AFull, APrefix: string): Boolean;
function SplitPathEnv(const APathEnv: string): TStringList;
function UserHomeDir: string;
function ExeSuffix: string;
function WithExeSuffix(const ABase: string): string;
function ResolveBinary(const APathOrName: string): string;
function PathHasSegment(const APath, ASegment: string): Boolean;
function FindPython: string;
function HostPlatform: string;
function Pluralize(Count: Integer; const SingularNoun, PluralNoun: string): string;
function CountNoun(Count: Integer; const SingularNoun, PluralNoun: string): string;
function IsoUtcTimestamp: string;
function GetGitCommit(const ADir: string): string;
function ShellQuote(const S: string): string;
function CliRootArg(const ARoot: string): string;
function SuggestedPath(const APath: string): string;
function NearFloat(A, B, Tolerance: Double): Boolean;
function CheckFloatTolerance(Tolerance: Double; out ErrMsg: string): Boolean;

implementation

uses
  DateUtils;

threadvar
  CaptureBuf: TStringList;

procedure BeginCapture;
begin
  if CaptureBuf = nil then
    CaptureBuf := TStringList.Create
  else
    CaptureBuf.Clear;
end;

function EndCapture: string;
begin
  if CaptureBuf = nil then
    Result := ''
  else
  begin
    Result := CaptureBuf.Text;
    FreeAndNil(CaptureBuf);
  end;
end;

function AbsolutePath(const APath: string): string;
begin
  if APath = '' then
    Result := GetCurrentDir
  else
    Result := ExpandFileName(APath);
end;

function PathJoin(const A, B: string): string;
begin
  Result := IncludeTrailingPathDelimiter(A) + B;
end;

function PathJoin3(const A, B, C: string): string;
begin
  Result := PathJoin(PathJoin(A, B), C);
end;

function StripBOM(const S: string): string;
begin
  if (Length(S) >= 3) and (S[1] = #$EF) and (S[2] = #$BB) and (S[3] = #$BF) then
    Result := Copy(S, 4, MaxInt)
  else
    Result := S;
end;

function ReadTextFile(const APath: string): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.LoadFromFile(APath);
    Result := StripBOM(SL.Text);
  finally
    SL.Free;
  end;
end;

procedure WriteTextFile(const APath, AContent: string);
var
  SL: TStringList;
  Dir: string;
begin
  Dir := ExtractFilePath(APath);
  EnsureDir(Dir);
  SL := TStringList.Create;
  try
    SL.Text := AContent;
    SL.SaveToFile(APath);
  finally
    SL.Free;
  end;
end;

procedure EnsureDir(const APath: string);
begin
  if (APath <> '') and (not DirectoryExists(APath)) then
    ForceDirectories(APath);
end;

function FileExistsSafe(const APath: string): Boolean;
begin
  Result := FileExists(APath);
end;

function DirExistsSafe(const APath: string): Boolean;
begin
  Result := DirectoryExists(APath);
end;

function UserHomeDir: string;
begin
  Result := GetEnvironmentVariable('HOME');
  if Result = '' then
    Result := GetEnvironmentVariable('USERPROFILE');
  if Result = '' then
    Result := GetUserDir;
end;

function ExeSuffix: string;
begin
{$IFDEF WINDOWS}
  Result := '.exe';
{$ELSE}
  Result := '';
{$ENDIF}
end;

function WithExeSuffix(const ABase: string): string;
begin
  if (ExeSuffix <> '') and
     (LowerCase(ExtractFileExt(ABase)) <> ExeSuffix) then
    Result := ABase + ExeSuffix
  else
    Result := ABase;
end;

function HostPlatform: string;
begin
{$IFDEF WINDOWS}
  Result := 'windows';
{$ELSE}
  {$IFDEF DARWIN}
  Result := 'macos';
  {$ELSE}
  Result := 'linux';
  {$ENDIF}
{$ENDIF}
end;

function SplitPathEnv(const APathEnv: string): TStringList;
var
  I, Start: Integer;
  S: string;
begin
  Result := TStringList.Create;
  S := APathEnv;
  Start := 1;
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = PathSeparator) then
    begin
      if I > Start then
        Result.Add(Copy(S, Start, I - Start));
      Start := I + 1;
    end;
  end;
end;

function FileExistsOnPath(const ADir, AName: string): string;
var
  Candidate: string;
{$IFDEF WINDOWS}
  Exts: TStringList;
  I: Integer;
  Base, Ext: string;
{$ENDIF}
begin
  Result := '';
  Candidate := PathJoin(ADir, AName);
  if FileExists(Candidate) then
    Exit(Candidate);
{$IFDEF WINDOWS}
  if ExtractFileExt(AName) <> '' then
    Exit;
  Exts := TStringList.Create;
  try
    Exts.Delimiter := ';';
    Exts.StrictDelimiter := True;
    Exts.DelimitedText := GetEnvironmentVariable('PATHEXT');
    if Exts.Count = 0 then
    begin
      Exts.Add('.EXE');
      Exts.Add('.CMD');
      Exts.Add('.BAT');
      Exts.Add('.COM');
    end;
    Base := AName;
    for I := 0 to Exts.Count - 1 do
    begin
      Ext := Exts[I];
      if Ext = '' then
        Continue;
      if Ext[1] <> '.' then
        Ext := '.' + Ext;
      Candidate := PathJoin(ADir, Base + Ext);
      if FileExists(Candidate) then
        Exit(Candidate);
    end;
  finally
    Exts.Free;
  end;
{$ELSE}
  Candidate := PathJoin(ADir, AName);
  if FileExists(Candidate) then
    Result := Candidate;
{$ENDIF}
end;

function Which(const ACmd: string): string;
var
  Parts: TStringList;
  I: Integer;
  Found: string;
begin
  Result := '';
  if ACmd = '' then
    Exit;
  if (Pos(PathDelim, ACmd) > 0) or (Pos('/', ACmd) > 0) or (Pos('\', ACmd) > 0) then
  begin
    if FileExists(ACmd) then
      Exit(ACmd);
    if FileExists(WithExeSuffix(ACmd)) then
      Exit(WithExeSuffix(ACmd));
    Exit;
  end;
  Parts := SplitPathEnv(GetEnvironmentVariable('PATH'));
  try
    for I := 0 to Parts.Count - 1 do
    begin
      if Parts[I] = '' then
        Continue;
      Found := FileExistsOnPath(Parts[I], ACmd);
      if Found <> '' then
        Exit(Found);
    end;
  finally
    Parts.Free;
  end;
end;

function ResolveBinary(const APathOrName: string): string;
begin
  Result := '';
  if APathOrName = '' then
    Exit;
  if FileExists(APathOrName) then
    Exit(APathOrName);
  if FileExists(WithExeSuffix(APathOrName)) then
    Exit(WithExeSuffix(APathOrName));
  Result := Which(APathOrName);
  if Result = '' then
    Result := Which(WithExeSuffix(APathOrName));
end;

function FindPython: string;
begin
  Result := Which('python3');
  if Result = '' then
    Result := Which('python');
{$IFDEF WINDOWS}
  if Result = '' then
    Result := Which('py');
{$ENDIF}
end;

function PathHasSegment(const APath, ASegment: string): Boolean;
var
  Norm, Needle: string;
begin
  Norm := StringReplace(APath, '\', '/', [rfReplaceAll]);
  Needle := '/' + ASegment + '/';
  Result := Pos(Needle, '/' + Norm + '/') > 0;
end;

function RunCapture(const AExe: string; const AArgs: array of string;
  out AStdout, AStderr: string; out AExit: Integer;
  const AWorkDir: string): Boolean;
var
  P: TProcess;
  I: Integer;
  OutS, ErrS: TStringStream;
  Resolved: string;
begin
  AStdout := '';
  AStderr := '';
  AExit := -1;
  Result := False;
  Resolved := ResolveBinary(AExe);
  if Resolved = '' then
  begin
    AStderr := 'command not found: ' + AExe;
    Exit;
  end;
  P := TProcess.Create(nil);
  OutS := TStringStream.Create('');
  ErrS := TStringStream.Create('');
  try
    P.Executable := Resolved;
    for I := 0 to High(AArgs) do
      P.Parameters.Add(AArgs[I]);
    if AWorkDir <> '' then
      P.CurrentDirectory := AWorkDir;
    P.Options := [poUsePipes, poWaitOnExit];
    try
      P.Execute;
      OutS.CopyFrom(P.Output, 0);
      ErrS.CopyFrom(P.Stderr, 0);
      AStdout := OutS.DataString;
      AStderr := ErrS.DataString;
      AExit := P.ExitCode;
      Result := True;
    except
      on E: Exception do
      begin
        AStderr := E.Message;
        Result := False;
      end;
    end;
  finally
    OutS.Free;
    ErrS.Free;
    P.Free;
  end;
end;

function RunOk(const AExe: string; const AArgs: array of string;
  const AWorkDir: string): Boolean;
var
  OutS, ErrS: string;
  Code: Integer;
begin
  Result := RunCapture(AExe, AArgs, OutS, ErrS, Code, AWorkDir) and (Code = 0);
end;

procedure Say(const AMsg: string);
begin
  if CaptureBuf <> nil then
    CaptureBuf.Add(AMsg)
  else
    WriteLn(AMsg);
end;

procedure SayErr(const AMsg: string);
begin
  if CaptureBuf <> nil then
    CaptureBuf.Add(AMsg)
  else
    WriteLn(StdErr, AMsg);
end;

function StartsWithPath(const AFull, APrefix: string): Boolean;
{$IFDEF WINDOWS}
var
  F, P: string;
begin
  F := LowerCase(StringReplace(AFull, '/', '\', [rfReplaceAll]));
  P := LowerCase(StringReplace(APrefix, '/', '\', [rfReplaceAll]));
  Result := (Length(F) >= Length(P)) and (Copy(F, 1, Length(P)) = P);
end;
{$ELSE}
begin
  Result := (Length(AFull) >= Length(APrefix)) and
    (Copy(AFull, 1, Length(APrefix)) = APrefix);
end;
{$ENDIF}

function RelPath(const ARoot, APath: string): string;
var
  R, P: string;
begin
  R := IncludeTrailingPathDelimiter(AbsolutePath(ARoot));
  P := AbsolutePath(APath);
  if StartsWithPath(P, R) then
    Result := Copy(P, Length(R) + 1, MaxInt)
  else
    Result := P;
end;

function SanitizeIdent(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C in ['a'..'z', 'A'..'Z', '0'..'9', '_'] then
      Result := Result + C
    else if C in ['-', '.', '/', '\', ' '] then
      Result := Result + '_';
  end;
  if (Result = '') or (Result[1] in ['0'..'9']) then
    Result := 'u_' + Result;
end;

function HasPasSources(const ARoot: string): Boolean;
var
  Info: TSearchRec;
  Src: string;
begin
  Result := False;
  Src := PathJoin(ARoot, 'src');
  if not DirectoryExists(Src) then
    Exit;
  if FindFirst(PathJoin(Src, '*.pas'), faAnyFile, Info) = 0 then
  begin
    Result := True;
    FindClose(Info);
  end;
end;

function HasExt(const ARoot, AExt: string): Boolean;
var
  Info: TSearchRec;
begin
  Result := False;
  if FindFirst(PathJoin(ARoot, '*' + AExt), faAnyFile, Info) = 0 then
  begin
    Result := True;
    FindClose(Info);
  end;
end;

function DetectLang(const ARoot: string): string;
begin
  if FileExists(PathJoin(ARoot, 'package.json')) then
    Exit('typescript');
  if FileExists(PathJoin(ARoot, 'pyproject.toml')) or
     FileExists(PathJoin(ARoot, 'setup.py')) or
     FileExists(PathJoin(ARoot, 'setup.cfg')) or
     FileExists(PathJoin(ARoot, 'requirements.txt')) or
     HasExt(ARoot, '.py') then
    Exit('python');
  if FileExists(PathJoin(ARoot, 'go.mod')) then
    Exit('go');
  if FileExists(PathJoin(ARoot, 'Cargo.toml')) then
    Exit('rust');
  if FileExists(PathJoin(ARoot, 'composer.json')) then
    Exit('php');
  if FileExists(PathJoin(ARoot, 'Gemfile')) then
    Exit('ruby');
  if FileExists(PathJoin(ARoot, 'pom.xml')) or
     FileExists(PathJoin(ARoot, 'build.gradle')) or
     FileExists(PathJoin(ARoot, 'build.gradle.kts')) then
    Exit('java');
  if FileExists(PathJoin(ARoot, 'Directory.Build.props')) or
     HasExt(ARoot, '.csproj') or
     HasExt(ARoot, '.sln') or
     HasExt(ARoot, '.slnx') or
     HasExt(ARoot, '.cs') then
    Exit('csharp');
  if HasExt(ARoot, '.c') or HasExt(ARoot, '.h') then
    Exit('c');
  if FileExists(PathJoin(ARoot, 'Package.swift')) or HasExt(ARoot, '.swift') then
    Exit('swift');
  if HasPasSources(ARoot) or FileExists(PathJoin(ARoot, 'pascal-anything.json')) then
    Exit('pascal');
  Result := 'unknown';
end;

function Pluralize(Count: Integer; const SingularNoun, PluralNoun: string): string;
begin
  if Count = 1 then
    Result := SingularNoun
  else
    Result := PluralNoun;
end;

function CountNoun(Count: Integer; const SingularNoun, PluralNoun: string): string;
begin
  Result := IntToStr(Count) + ' ' + Pluralize(Count, SingularNoun, PluralNoun);
end;

function IsoUtcTimestamp: string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss"Z"', LocalTimeToUniversal(Now));
end;

function GetGitCommit(const ADir: string): string;
var
  OutS, ErrS: string;
  Code: Integer;
begin
  Result := '';
  if RunCapture('git', ['-C', ADir, 'rev-parse', '--short', 'HEAD'], OutS, ErrS, Code) and (Code = 0) then
    Result := Trim(OutS);
end;

function ShellQuote(const S: string): string;
var
  I: Integer;
  Safe: Boolean;
begin
  if S = '' then
    Exit('''''');
  Safe := True;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      'a'..'z', 'A'..'Z', '0'..'9', '-', '_', '.', '/', ':', '=', '+', '@': ;
    else
      Safe := False;
      Break;
    end;
  end;
  if Safe then
    Result := S
  else
    Result := '''' + StringReplace(S, '''', '''\''''', [rfReplaceAll]) + '''';
end;

function CliRootArg(const ARoot: string): string;
begin
  if (ARoot = '') or (ARoot = '.') then
    Result := ''
  else
    Result := ' ' + ShellQuote(ARoot);
end;

function SuggestedPath(const APath: string): string;
begin
{$IFDEF MSWINDOWS}
  if (APath <> '') and ((Pos(' ', APath) > 0) or (Pos('&', APath) > 0)) and
     (Pos('"', APath) = 0) then
    Result := '"' + APath + '"'
  else
    Result := APath;
{$ELSE}
  Result := ShellQuote(APath);
{$ENDIF}
end;

function NearFloat(A, B, Tolerance: Double): Boolean;
var
  MaxMag: Double;
begin
  MaxMag := Abs(A);
  if Abs(B) > MaxMag then
    MaxMag := Abs(B);
  if MaxMag < 1.0 then
    MaxMag := 1.0;
  Result := Abs(A - B) <= Tolerance * MaxMag;
end;

function CheckFloatTolerance(Tolerance: Double; out ErrMsg: string): Boolean;
begin
  if (Tolerance < 0.0) or (Tolerance >= 1.0) then
  begin
    ErrMsg := '--float-tolerance must be at least 0 and below 1 (e.g. 1e-9), not ' + FloatToStr(Tolerance);
    Exit(False);
  end;
  ErrMsg := '';
  Result := True;
end;

end.
