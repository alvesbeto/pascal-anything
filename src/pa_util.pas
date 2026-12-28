unit pa_util;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Process;

const
  AppName = 'pascal-anything';
  AppVersion = '0.3.36';
  LargeFloatTolerance = 1.0e-6;
  McpMaxRequestBytes = 32 * 1024 * 1024;
  SchemaBridge = 'pascal-anything/bridge@1';
  SchemaAnalyze = 'pascal-anything/analyze@1';
  CasesFileName = 'cases.jsonl';
  ManifestFileName = 'pascal-anything.json';
  KnownDiffsFileName = 'known-diffs.jsonl';
  GapsFileName = 'gaps.jsonl';
  BenchFileName = 'bench.json';
  TaskFileName = 'TASK.md';
  AuditLogFileName = 'audit.jsonl';
  RulesFileName = 'RULES.md';
  PortMapFileName = 'PORT_MAP.md';

function AbsolutePath(const APath: string): string;
function PathJoin(const A, B: string): string;
function PathJoin3(const A, B, C: string): string;
function StripBOM(const S: string): string;
function ReadTextFile(const APath: string): string;
function ReadSourceFile(const APath: string): string;
function RecordingMissingMsg(const ACrate: string): string;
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
function DetectAppKind(const ARoot: string): string;
function MigrationTargetForAppKind(const AAppKind: string): string;
function HorseBackendRecommended(const ARoot: string; out AReason: string): Boolean;
function HorseEcosystemDocRel: string;
function HorseBackendSkillRel: string;
function AcbrEcosystemDocRel: string;
function AcbrReuseSkillRel: string;
function AcbrReuseRecommended(const ARoot: string; out AReason: string): Boolean;
procedure AcbrSuggestedPackages(const ARoot: string; AOut: TStringList);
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
function RatioNoun(AMatched, ATotal: Integer; const SingularNoun, PluralNoun: string): string;
function IsoUtcTimestamp: string;
function GetGitCommit(const ADir: string): string;
function ShellQuote(const S: string): string;
function CliRootArg(const ARoot: string): string;
function SuggestedPath(const APath: string): string;
function PortPasIsStub(const Content: string): Boolean;
function HarnessIsStub(const Content: string): Boolean;
function CompanionRecordUnit(const Root, UnitRel: string): string;
function NearFloat(A, B, Tolerance: Double): Boolean;
function CheckFloatTolerance(Tolerance: Double; out ErrMsg: string; AllowLarge: Boolean = False): Boolean;
function PathWithinRoot(const ARoot, APath: string): Boolean;
function DirHasExt(const ADir, AExt: string): Boolean;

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

function DecodeUtf16(const Buf: TBytes; Offset: Integer; LittleEndian: Boolean): string;
var
  I, ULen: Integer;
  U: UnicodeString;
  W: Word;
begin
  if (Length(Buf) - Offset) mod 2 <> 0 then
    Exit('');
  ULen := (Length(Buf) - Offset) div 2;
  SetLength(U, ULen);
  for I := 0 to ULen - 1 do
  begin
    if LittleEndian then
      W := Word(Buf[Offset + I * 2]) or (Word(Buf[Offset + I * 2 + 1]) shl 8)
    else
      W := (Word(Buf[Offset + I * 2]) shl 8) or Word(Buf[Offset + I * 2 + 1]);
    U[I + 1] := WideChar(W);
  end;
  Result := StripBOM(UTF8Encode(U));
end;

function ReadSourceFile(const APath: string): string;
var
  FS: TFileStream;
  Buf: TBytes;
  I: Integer;
  HasNull: Boolean;
begin
  Result := '';
  if not FileExists(APath) then
    Exit;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Buf, FS.Size);
    if Length(Buf) = 0 then
      Exit;
    FS.ReadBuffer(Buf[0], Length(Buf));
  finally
    FS.Free;
  end;
  if (Length(Buf) >= 2) and (Buf[0] = $FF) and (Buf[1] = $FE) then
    Exit(DecodeUtf16(Buf, 2, True));
  if (Length(Buf) >= 2) and (Buf[0] = $FE) and (Buf[1] = $FF) then
    Exit(DecodeUtf16(Buf, 2, False));
  HasNull := False;
  for I := 0 to High(Buf) do
    if Buf[I] = 0 then
    begin
      HasNull := True;
      Break;
    end;
  if HasNull then
    Exit('');
  Result := StripBOM(ReadTextFile(APath));
end;

function RecordingMissingMsg(const ACrate: string): string;
begin
  Result := 'no ' + CasesFileName + ' in ' + SuggestedPath(ACrate) +
    ' (run ' + AppName + ' record first)';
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
      Found := FileExistsOnPath(ExpandFileName(Parts[I]), ACmd);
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

procedure PipeReadAll(ASrc: TStream; ADest: TStream);
var
  Buf: array[0..8191] of Byte;
  N: Integer;
begin
  repeat
    N := ASrc.Read(Buf[0], SizeOf(Buf));
    if N > 0 then
      ADest.Write(Buf[0], N);
  until N = 0;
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
      PipeReadAll(P.Output, OutS);
      PipeReadAll(P.Stderr, ErrS);
      AStdout := OutS.DataString;
      AStderr := ErrS.DataString;
      { On Unix, ExitCode applies WIFEXITED to a value FPC already decoded,
        so a non-zero status comes back as 0. ExitStatus is the process code. }
      AExit := P.ExitStatus;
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

function DirHasExt(const ADir, AExt: string): Boolean;
begin
  Result := DirectoryExists(ADir) and HasExt(ADir, AExt);
end;

function DirHasDelphiProjectFile(const ADir: string): Boolean;
begin
  Result := DirHasExt(ADir, '.dproj') or DirHasExt(ADir, '.groupproj') or
    DirHasExt(ADir, '.bdsproj') or DirHasExt(ADir, '.dpk') or
    DirHasExt(ADir, '.dpr') or DirHasExt(ADir, '.dfm') or
    DirHasExt(ADir, '.fmx');
end;

function DirHasLazarusProjectFile(const ADir: string): Boolean;
begin
  Result := DirHasExt(ADir, '.lpi') or DirHasExt(ADir, '.lpk') or
    DirHasExt(ADir, '.lpr') or DirHasExt(ADir, '.lfm');
end;

function TextHasDelphiCode(const Raw: string): Boolean;
var
  SL: TStringList;
  I: Integer;
  Low: string;
  InUses: Boolean;
begin
  { Match uses-clause units and form-resource directives, not mentions in strings. }
  Result := False;
  SL := TStringList.Create;
  try
    SL.Text := Raw;
    InUses := False;
    for I := 0 to SL.Count - 1 do
    begin
      Low := LowerCase(Trim(SL[I]));
      if (Low = '') or (Copy(Low, 1, 2) = '//') then
        Continue;
      if (Pos('{$r *.dfm}', Low) = 1) or (Pos('{$r *.fmx}', Low) = 1) or
         (Pos('{$r *.xfm}', Low) = 1) then
        Exit(True);
      if Copy(Low, 1, 4) = 'uses' then
        InUses := True;
      if InUses then
      begin
        if (Pos('vcl.', Low) > 0) or (Pos('fmx.', Low) > 0) or
           (Pos('winapi.', Low) > 0) or (Pos('system.', Low) > 0) then
          Exit(True);
        if Pos(';', Low) > 0 then
          InUses := False;
      end;
    end;
  finally
    SL.Free;
  end;
end;

function DirHasDelphiUses(const ADir: string): Boolean;
var
  Info: TSearchRec;
  Raw: string;
begin
  Result := False;
  if not DirectoryExists(ADir) then
    Exit;
  if FindFirst(PathJoin(ADir, '*.pas'), faAnyFile, Info) <> 0 then
    Exit;
  try
    repeat
      if (Info.Attr and faDirectory) <> 0 then
        Continue;
      Raw := ReadTextFile(PathJoin(ADir, Info.Name));
      if Length(Raw) > 65536 then
        SetLength(Raw, 65536);
      if TextHasDelphiCode(Raw) then
        Exit(True);
    until FindNext(Info) <> 0;
  finally
    FindClose(Info);
  end;
end;

function DirHasDelphiMarker(const ADir: string): Boolean;
begin
  Result := DirHasDelphiProjectFile(ADir) or DirHasDelphiUses(ADir);
end;

function SkipDetectDir(const AName: string): Boolean;
begin
  Result := (AName = '.git') or (AName = 'pascal') or (AName = 'node_modules') or
    (AName = 'lib') or (AName = 'backup') or (AName = '__history') or
    (AName = 'ConverterBackup');
end;

function TreeHasDelphiMarker(const ADir: string): Boolean;
var
  Info: TSearchRec;
  Sub: string;
begin
  if DirHasDelphiMarker(ADir) then
    Exit(True);
  Result := False;
  if FindFirst(PathJoin(ADir, '*'), faAnyFile, Info) <> 0 then
    Exit;
  try
    repeat
      if (Info.Name = '.') or (Info.Name = '..') then
        Continue;
      if (Info.Attr and faDirectory) = 0 then
        Continue;
      if SkipDetectDir(Info.Name) then
        Continue;
      Sub := PathJoin(ADir, Info.Name);
      if TreeHasDelphiMarker(Sub) then
        Exit(True);
    until FindNext(Info) <> 0;
  finally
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
  { Delphi shares .pas with Free Pascal. Project/form markers win over a Pascal port.
    A tree that already has src/*.pas (this toolkit, a Lazarus crate) stays Pascal
    unless that folder itself has Delphi markers. }
  if DirHasDelphiMarker(ARoot) or DirHasDelphiMarker(PathJoin(ARoot, 'src')) then
    Exit('delphi');
  if HasPasSources(ARoot) or FileExists(PathJoin(ARoot, 'pascal-anything.json')) or
     DirHasLazarusProjectFile(ARoot) then
    Exit('pascal');
  if TreeHasDelphiMarker(ARoot) then
    Exit('delphi');
  Result := 'unknown';
end;

function TextContainsAny(const AText: string; const Substrings: array of string): Boolean;
var
  Low, Sub: string;
  I: Integer;
begin
  Low := LowerCase(AText);
  for I := 0 to High(Substrings) do
  begin
    Sub := LowerCase(Substrings[I]);
    if Pos(Sub, Low) > 0 then
      Exit(True);
  end;
  Result := False;
end;

function PasFileUsesHorse(const AFile: string): Boolean;
var
  Body: string;
begin
  if not FileExists(AFile) then
    Exit(False);
  Body := ReadTextFile(AFile);
  Result := (Pos('THorse', Body) > 0) or TextContainsAny(LowerCase(Body),
    [', horse,', ' horse,', 'uses horse', 'horse.jhonson', 'horse.cors']);
end;

function PasDirMentionsHorse(const ADir: string): Boolean;
var
  Info: TSearchRec;
  Full: string;
begin
  Result := False;
  if not DirectoryExists(ADir) then
    Exit;
  if FindFirst(PathJoin(ADir, '*'), faAnyFile, Info) <> 0 then
    Exit;
  try
    repeat
      if (Info.Name = '.') or (Info.Name = '..') then
        Continue;
      Full := PathJoin(ADir, Info.Name);
      if ((Info.Attr and faDirectory) <> 0) then
        Continue;
      if not (SameText(ExtractFileExt(Info.Name), '.pas') or
              SameText(ExtractFileExt(Info.Name), '.dpr') or
              SameText(ExtractFileExt(Info.Name), '.lpr')) then
        Continue;
      if PasFileUsesHorse(Full) then
        Exit(True);
    until FindNext(Info) <> 0;
  finally
    FindClose(Info);
  end;
end;

function PasTreeMentionsHorse(const ARoot: string): Boolean;
begin
  Result := PasDirMentionsHorse(ARoot) or PasDirMentionsHorse(PathJoin(ARoot, 'src')) or
    PasDirMentionsHorse(PathJoin(ARoot, 'source'));
end;

function ScoreBackendSignals(const ARoot: string): Integer;
var
  Path, Body: string;
begin
  Result := 0;
  Path := PathJoin(ARoot, 'package.json');
  if FileExists(Path) then
  begin
    Body := ReadTextFile(Path);
    if TextContainsAny(Body, ['express', 'fastify', 'koa', 'hapi', '@nestjs', 'restify', 'fastify']) then
      Inc(Result, 12);
    if TextContainsAny(Body, ['electron', 'react-native', 'nwjs']) then
      Inc(Result, -6);
  end;
  Path := PathJoin(ARoot, 'pyproject.toml');
  if not FileExists(Path) then
    Path := PathJoin(ARoot, 'requirements.txt');
  if FileExists(Path) then
  begin
    Body := ReadTextFile(Path);
    if TextContainsAny(Body, ['fastapi', 'flask', 'starlette', 'django', 'uvicorn', 'gunicorn', 'sanic']) then
      Inc(Result, 10);
  end;
  Path := PathJoin(ARoot, 'go.mod');
  if FileExists(Path) then
  begin
    Body := ReadTextFile(Path);
    if TextContainsAny(Body, ['gin-gonic', 'labstack/echo', 'gofiber', 'chi/v5', 'gorilla/mux', 'net/http']) then
      Inc(Result, 10);
  end;
  Path := PathJoin(ARoot, 'Cargo.toml');
  if FileExists(Path) then
  begin
    Body := ReadTextFile(Path);
    if TextContainsAny(Body, ['actix-web', 'axum', 'rocket', 'warp', 'poem']) then
      Inc(Result, 10);
  end;
  Path := PathJoin(ARoot, 'composer.json');
  if FileExists(Path) then
  begin
    Body := ReadTextFile(Path);
    if TextContainsAny(Body, ['laravel/framework', 'slim/slim', 'symfony/http']) then
      Inc(Result, 8);
  end;
  if FileExists(PathJoin(ARoot, 'openapi.yaml')) or
     FileExists(PathJoin(ARoot, 'openapi.yml')) or
     FileExists(PathJoin(ARoot, 'swagger.json')) then
    Inc(Result, 6);
  if DirectoryExists(PathJoin(ARoot, 'routes')) or
     DirectoryExists(PathJoin(ARoot, 'controllers')) or
     DirectoryExists(PathJoin(ARoot, 'handlers')) or
     (DirectoryExists(PathJoin(ARoot, 'api')) and not DirectoryExists(PathJoin(ARoot, 'lazarus'))) then
    Inc(Result, 5);
  Path := PathJoin(ARoot, 'boss.json');
  if FileExists(Path) then
  begin
    Body := LowerCase(ReadTextFile(Path));
    if Pos('"horse"', Body) > 0 then
      Inc(Result, 20);
  end;
  if PasTreeMentionsHorse(ARoot) then
    Inc(Result, 18);
end;

function ScoreGuiSignals(const ARoot: string): Integer;
begin
  Result := 0;
  if DirHasExt(ARoot, '.dfm') or DirHasExt(ARoot, '.fmx') then
    Inc(Result, 15);
  if DirHasLazarusProjectFile(ARoot) then
    Inc(Result, 12);
  if DirectoryExists(PathJoin(ARoot, 'lazarus')) and
     (DirHasExt(PathJoin(ARoot, 'lazarus'), '.lpi') or DirHasExt(PathJoin(ARoot, 'lazarus'), '.lfm')) then
    Inc(Result, 10);
  if FileExists(PathJoin(ARoot, 'package.json')) then
  begin
    if TextContainsAny(ReadTextFile(PathJoin(ARoot, 'package.json')),
      ['electron', 'react-native', 'tauri']) then
      Inc(Result, 8);
  end;
end;

function DetectAppKind(const ARoot: string): string;
var
  BScore, GScore: Integer;
  Lang: string;
begin
  BScore := ScoreBackendSignals(ARoot);
  GScore := ScoreGuiSignals(ARoot);
  Lang := DetectLang(ARoot);
  if (Lang <> 'pascal') and (Lang <> 'delphi') and (BScore >= 8) and (BScore >= GScore) then
    Exit('backend');
  if (Lang = 'delphi') and DirHasExt(ARoot, '.dfm') and (BScore < 10) then
    Exit('gui');
  if GScore >= 8 then
    Exit('gui');
  if BScore >= 8 then
    Exit('backend');
  if FileExists(PathJoin(ARoot, 'package.json')) or FileExists(PathJoin(ARoot, 'pyproject.toml')) or
     FileExists(PathJoin(ARoot, 'go.mod')) then
    Exit('cli');
  if HasPasSources(ARoot) then
    Exit('library');
  Result := 'unknown';
end;

function MigrationTargetForAppKind(const AAppKind: string): string;
begin
  case LowerCase(Trim(AAppKind)) of
    'backend': Result := 'pascal-horse-backend';
    'gui': Result := 'pascal-lazarus';
  else
    Result := 'pascal-fpc';
  end;
end;

function HorseBackendRecommended(const ARoot: string; out AReason: string): Boolean;
var
  Kind: string;
begin
  Kind := DetectAppKind(ARoot);
  Result := Kind = 'backend';
  if PasTreeMentionsHorse(ARoot) then
  begin
    Result := True;
    AReason := 'Source already uses Horse (THorse)';
    Exit;
  end;
  if Kind = 'backend' then
    AReason := 'HTTP/API signals outweigh desktop GUI markers — prefer HashLoad Horse on FPC/Lazarus'
  else if Kind = 'gui' then
    AReason := 'Desktop GUI markers — use Lazarus LCL, not Horse'
  else
    AReason := 'Not classified as an HTTP backend — use FPC/FCL unless the user asks for Horse';
end;

function HorseEcosystemDocRel: string;
begin
  Result := 'docs/horse-ecosystem.json';
end;

function HorseBackendSkillRel: string;
begin
  Result := 'backend-horse.md';
end;

function AcbrEcosystemDocRel: string;
begin
  Result := 'docs/acbr-ecosystem.json';
end;

function AcbrReuseSkillRel: string;
begin
  Result := 'acbr-reuse.md';
end;

procedure AcbrMapKeyword(const AKeyword: string; AOut: TStringList);
begin
  if SameText(AKeyword, 'nfe') or SameText(AKeyword, 'nf-e') or SameText(AKeyword, 'danfe') or
     SameText(AKeyword, 'sefaz') then
  begin
    AOut.Add('ACBr_NFe');
    AOut.Add('ACBrDFeComum');
  end
  else if SameText(AKeyword, 'nfce') or SameText(AKeyword, 'nfc-e') then
  begin
    AOut.Add('ACBr_NFe');
    AOut.Add('ACBr_Integrador');
  end
  else if SameText(AKeyword, 'cte') or SameText(AKeyword, 'ct-e') then
    AOut.Add('ACBr_CTe')
  else if SameText(AKeyword, 'mdfe') or SameText(AKeyword, 'mdf-e') then
    AOut.Add('ACBr_MDFe')
  else if SameText(AKeyword, 'nfse') or SameText(AKeyword, 'nfs-e') then
    AOut.Add('ACBr_NFSe')
  else if (SameText(AKeyword, 'boleto')) or (Pos('febraban', LowerCase(AKeyword)) > 0) then
    AOut.Add('ACBr_Boleto')
  else if SameText(AKeyword, 'pix') then
    AOut.Add('ACBr_PIXCD')
  else if SameText(AKeyword, 'tef') or SameText(AKeyword, 'sitef') then
    AOut.Add('ACBr_TEFD')
  else if Pos('sped', LowerCase(AKeyword)) > 0 then
    AOut.Add('ACBr_SPED')
  else if SameText(AKeyword, 'sintegra') then
    AOut.Add('ACBr_Sintegra')
  else if (SameText(AKeyword, 'sat')) or (Pos('cfe-sat', LowerCase(AKeyword)) > 0) then
    AOut.Add('ACBr_SAT')
  else if Pos('esocial', LowerCase(AKeyword)) > 0 then
    AOut.Add('ACBre_Social')
  else if SameText(AKeyword, 'gnre') then
    AOut.Add('ACBr_GNRE')
  else if SameText(AKeyword, 'ofx') then
    AOut.Add('acbr_ofx')
  else if (SameText(AKeyword, 'paf')) or (Pos('paf-ecf', LowerCase(AKeyword)) > 0) then
    AOut.Add('ACBr_PAF')
  else if Pos('acbr', LowerCase(AKeyword)) > 0 then
    AOut.Add('ACBrComum');
end;

function RepoTextBlob(const ARoot: string): string;
var
  Names: array [0..8] of string;
  Exts: array [0..5] of string;
  Info: TSearchRec;
  Full, Chunk: string;
  I, J: Integer;
  SL: TStringList;
begin
  Result := '';
  Names[0] := 'package.json';
  Names[1] := 'pyproject.toml';
  Names[2] := 'requirements.txt';
  Names[3] := 'go.mod';
  Names[4] := 'Cargo.toml';
  Names[5] := 'composer.json';
  Names[6] := 'pom.xml';
  Names[7] := 'README.md';
  Names[8] := 'README.pt-BR.md';
  for I := 0 to High(Names) do
  begin
    Full := PathJoin(ARoot, Names[I]);
    if FileExists(Full) then
      Result := Result + ' ' + LowerCase(ReadTextFile(Full));
  end;
  Exts[0] := '.pas';
  Exts[1] := '.dpr';
  Exts[2] := '.py';
  Exts[3] := '.cs';
  Exts[4] := '.java';
  Exts[5] := '.php';
  SL := TStringList.Create;
  try
    for J := 0 to 1 do
    begin
      if J = 0 then
        Full := ARoot
      else
        Full := PathJoin(ARoot, 'src');
      if not DirectoryExists(Full) then
        Continue;
      if FindFirst(PathJoin(Full, '*'), faAnyFile, Info) <> 0 then
        Continue;
      try
        repeat
          if (Info.Attr and faDirectory) <> 0 then
            Continue;
          Chunk := LowerCase(ExtractFileExt(Info.Name));
          for I := 0 to High(Exts) do
          begin
            if Chunk = Exts[I] then
            begin
              SL.Add(LowerCase(ReadTextFile(PathJoin(Full, Info.Name))));
              Break;
            end;
          end;
        until (FindNext(Info) <> 0) or (Length(SL.Text) > 320000);
      finally
        FindClose(Info);
      end;
    end;
    Result := Result + ' ' + SL.Text;
  finally
    SL.Free;
  end;
end;

function PasFileMentionsAcbr(const AFile: string): Boolean;
begin
  if not FileExists(AFile) then
    Exit(False);
  Result := TextContainsAny(LowerCase(ReadTextFile(AFile)),
    ['acbr', 'acbrnfe', 'tacbr', ' tnfe', 'dacbr']);
end;

function PasTreeMentionsAcbr(const ARoot: string): Boolean;
var
  Info: TSearchRec;
  Full: string;
  Dirs: array [0..2] of string;
  I: Integer;
begin
  Result := False;
  Dirs[0] := ARoot;
  Dirs[1] := PathJoin(ARoot, 'src');
  Dirs[2] := PathJoin(ARoot, 'Fontes');
  for I := 0 to High(Dirs) do
  begin
    if not DirectoryExists(Dirs[I]) then
      Continue;
    if FindFirst(PathJoin(Dirs[I], '*.pas'), faAnyFile, Info) = 0 then
    try
      repeat
        Full := PathJoin(Dirs[I], Info.Name);
        if PasFileMentionsAcbr(Full) then
          Exit(True);
      until FindNext(Info) <> 0;
    finally
      FindClose(Info);
    end;
  end;
end;

procedure AcbrSuggestedPackages(const ARoot: string; AOut: TStringList);
const
  Keys: array [0..24] of string = (
    'nfe', 'nf-e', 'nfce', 'nfc-e', 'cte', 'ct-e', 'mdfe', 'mdf-e', 'nfse', 'nfs-e',
    'boleto', 'febraban', 'pix', 'sitef', 'tef', 'sped', 'sintegra',
    'sat', 'cfe-sat', 'esocial', 'gnre', 'ofx', 'paf', 'acbr', 'danfe');
var
  Blob, Low: string;
  I: Integer;
begin
  AOut.Sorted := True;
  AOut.Duplicates := dupIgnore;
  Blob := RepoTextBlob(ARoot);
  Low := LowerCase(Blob);
  for I := 0 to High(Keys) do
    if Pos(Keys[I], Low) > 0 then
      AcbrMapKeyword(Keys[I], AOut);
  if PasTreeMentionsAcbr(ARoot) then
    AOut.Add('ACBrComum');
end;

function AcbrReuseRecommended(const ARoot: string; out AReason: string): Boolean;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    AcbrSuggestedPackages(ARoot, SL);
    Result := SL.Count > 0;
    if PasTreeMentionsAcbr(ARoot) then
    begin
      Result := True;
      AReason := 'Source already references ACBr units — extend trunk2 packages, do not reimplement fiscal/XML.';
      Exit;
    end;
    if Result then
      AReason := 'Brazilian fiscal/banking/TEF/SPED keywords detected — reuse ACBr from trunk2 (' +
        AcbrEcosystemDocRel + ').'
    else
      AReason := 'No ACBr domain signals; use FCL/Horse/LCL first unless scope is BR electronic documents.';
  finally
    SL.Free;
  end;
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

function RatioNoun(AMatched, ATotal: Integer; const SingularNoun, PluralNoun: string): string;
begin
  Result := Format('%d/%d %s', [AMatched, ATotal, Pluralize(ATotal, SingularNoun, PluralNoun)]);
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

function PortPasIsStub(const Content: string): Boolean;
var
  L: string;
begin
  L := LowerCase(Content);
  Result := (Pos('function ', L) = 0) and (Pos('procedure ', L) = 0);
end;

function HarnessIsStub(const Content: string): Boolean;
begin
  Result := (Pos('DispatchCase', Content) = 0) and
    (Pos('port.', Content) = 0);
end;

function CompanionRecordUnit(const Root, UnitRel: string): string;
var
  Base, Cand: string;
begin
  Result := '';
  if Root = '' then
    Exit;
  Base := ChangeFileExt(ExtractFileName(UnitRel), '');
  if Base = '' then
    Exit;
  if (Length(Base) >= 2) and (LowerCase(Base[1]) = 'u') then
    Base := Copy(Base, 2, MaxInt);
  Cand := PathJoin(Root, LowerCase(Base) + '_record.pas');
  if FileExists(Cand) then
    Exit(Cand);
  Cand := PathJoin(Root, Base + '_record.pas');
  if FileExists(Cand) then
    Exit(Cand);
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

function PathWithinRoot(const ARoot, APath: string): Boolean;
var
  R, P: string;
begin
  R := IncludeTrailingPathDelimiter(AbsolutePath(ARoot));
  P := AbsolutePath(APath);
  Result := StartsWithPath(P, R);
end;

function CheckFloatTolerance(Tolerance: Double; out ErrMsg: string; AllowLarge: Boolean): Boolean;
begin
  if (Tolerance < 0.0) or (Tolerance >= 1.0) then
  begin
    ErrMsg := '--float-tolerance must be at least 0 and below 1 (e.g. 1e-9), not ' + FloatToStr(Tolerance);
    Exit(False);
  end;
  if (not AllowLarge) and (Tolerance > LargeFloatTolerance) then
  begin
    ErrMsg := '--float-tolerance ' + FloatToStr(Tolerance) +
      ' is above ' + FloatToStr(LargeFloatTolerance) +
      ', which forgives differences that are not rounding (every verdict then counts them as matches); ' +
      'use a smaller one such as 1e-9, or pass --allow-large-tolerance if you mean it';
    Exit(False);
  end;
  ErrMsg := '';
  Result := True;
end;

end.
