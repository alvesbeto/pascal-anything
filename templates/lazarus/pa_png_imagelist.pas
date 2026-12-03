unit pa_png_imagelist;

{$mode objfpc}{$H+}

{ Cross-platform PNG → TImageList for Lazarus GUI ports (Delphi TPngImageList lift).
  Primary: TPortableNetworkGraphic.Assign + Add(Bmp, nil) for correct alpha on GTK/Win32.
  Fallback: chroma-key AddMasked when Add fails (use a background color matching the toolbar).

  Copy this unit into each Lazarus app (e.g. lazarus/pa_png_imagelist.pas). Do not use
  TLazIntfImage.CreateBitmaps or LoadFromRawImage + Add on Linux (corrupt icons / noise). }

interface

uses
  Classes, SysUtils, Graphics, ImgList, LCLType;

type
  TPaPngChromaFallback = record
    UseChroma: Boolean;
    Color: TColor;
  end;

const
  { SpkToolbar Office-style Element.IdleGradientFromColor: rgb(200, 219, 238). }
  PA_PNG_CHROMA_OFFICE_RIBBON = TColor($00EEDBC8);

function PaPngChromaNone: TPaPngChromaFallback;

function PaPngChromaOfficeRibbon: TPaPngChromaFallback;

procedure PaImageListClearSized(AList: TCustomImageList; AWidth, AHeight: Integer);

function PaImageListAddPngFile(AList: TCustomImageList; const Path: string;
  const ChromaFallback: TPaPngChromaFallback): Integer;

procedure PaImageListLoadFiles(AList: TCustomImageList; const AssetsDir: string;
  const FileNames: array of string; const ChromaFallback: TPaPngChromaFallback);

function PaAppIconFileName: string;

function PaAppAssetsDirValid(const AbsDir: string): Boolean;

function PaResolveExecutableAssetsDir(const SubPath: string;
  const DevRelativeFromBin: string): string;

function PaLoadToolbarOrderTxt(const ManifestPath: string; out Names: TStringArray): Boolean;

procedure PaImageListLoadOrderFile(AList: TCustomImageList; const AssetsDir,
  OrderFileName: string; const ChromaFallback: TPaPngChromaFallback);

implementation

function PaPngChromaNone: TPaPngChromaFallback;
begin
  Result.UseChroma := False;
  Result.Color := clNone;
end;

function PaPngChromaOfficeRibbon: TPaPngChromaFallback;
begin
  Result.UseChroma := True;
  Result.Color := PA_PNG_CHROMA_OFFICE_RIBBON;
end;

procedure PaImageListClearSized(AList: TCustomImageList; AWidth, AHeight: Integer);
begin
  if AList = nil then
    Exit;
  AList.Clear;
  AList.Masked := False;
  AList.Width := AWidth;
  AList.Height := AHeight;
end;

function TryAssignPngAdd(AList: TCustomImageList; const Path: string): Boolean;
var
  Png: TPortableNetworkGraphic;
  Bmp: TBitmap;
begin
  Result := False;
  Png := TPortableNetworkGraphic.Create;
  try
    Png.LoadFromFile(Path);
    Bmp := TBitmap.Create;
    try
      if (Png.Width = AList.Width) and (Png.Height = AList.Height) then
      begin
        Bmp.Assign(Png);
        Bmp.Masked := False;
      end
      else
      begin
        Bmp.SetSize(AList.Width, AList.Height);
        Bmp.Canvas.StretchDraw(Rect(0, 0, AList.Width, AList.Height), Png);
        Bmp.Masked := False;
      end;
      if AList.Add(Bmp, nil) < 0 then
        Exit;
      Result := True;
    finally
      Bmp.Free;
    end;
  finally
    Png.Free;
  end;
end;

procedure AddPngChromaKeyed(AList: TCustomImageList; const Path: string;
  ChromaColor: TColor);
var
  Pic: TPicture;
  Bmp: TBitmap;
  R: TRect;
begin
  Pic := TPicture.Create;
  Bmp := TBitmap.Create;
  try
    Pic.LoadFromFile(Path);
    Bmp.SetSize(AList.Width, AList.Height);
    Bmp.Canvas.Brush.Color := ChromaColor;
    Bmp.Canvas.Brush.Style := bsSolid;
    Bmp.Canvas.FillRect(0, 0, Bmp.Width, Bmp.Height);
    R := Rect(0, 0, Bmp.Width, Bmp.Height);
    Bmp.Canvas.StretchDraw(R, Pic.Graphic);
    AList.AddMasked(Bmp, ChromaColor);
  finally
    Bmp.Free;
    Pic.Free;
  end;
end;

function PaImageListAddPngFile(AList: TCustomImageList; const Path: string;
  const ChromaFallback: TPaPngChromaFallback): Integer;
begin
  Result := -1;
  if (AList = nil) or (not FileExists(Path)) then
    Exit;
  try
    if TryAssignPngAdd(AList, Path) then
    begin
      Result := AList.Count - 1;
      Exit;
    end;
    if ChromaFallback.UseChroma then
    begin
      AddPngChromaKeyed(AList, Path, ChromaFallback.Color);
      Result := AList.Count - 1;
    end;
  except
    on E: Exception do
      WriteLn(StdErr, 'pa_png_imagelist: skip ', ExtractFileName(Path),
        ' (', E.Message, ')');
  end;
end;

procedure PaImageListLoadFiles(AList: TCustomImageList; const AssetsDir: string;
  const FileNames: array of string; const ChromaFallback: TPaPngChromaFallback);
var
  I: Integer;
  Path: string;
begin
  if AList = nil then
    Exit;
  for I := Low(FileNames) to High(FileNames) do
  begin
    if FileNames[I] = '' then
      Continue;
    Path := IncludeTrailingPathDelimiter(AssetsDir) + FileNames[I];
    PaImageListAddPngFile(AList, Path, ChromaFallback);
  end;
end;

function PaAssetDirExists(const AbsDir, MarkerFile: string): Boolean;
begin
  Result := DirectoryExists(AbsDir);
  if not Result then
    Exit;
  if MarkerFile = '' then
    Exit;
  Result := FileExists(IncludeTrailingPathDelimiter(AbsDir) + MarkerFile);
end;

function PaAssetsEnvRoot: string;
begin
  Result := GetEnvironmentVariable('PA_ASSETS_DIR');
  if Result = '' then
    Result := GetEnvironmentVariable('BELA_ASSETS_DIR');
end;

function PaAppIconFileName: string;
begin
  Result := GetEnvironmentVariable('PA_APP_ICON');
  if Result = '' then
    Result := 'app.ico';
end;

function PaAppAssetsDirValid(const AbsDir: string): Boolean;
var
  Prefix: string;
begin
  if not DirectoryExists(AbsDir) then
    Exit(False);
  Prefix := IncludeTrailingPathDelimiter(AbsDir);
  Result := FileExists(Prefix + PaAppIconFileName) or
    FileExists(Prefix + 'salao.ico');
end;

function PaSubPathAssetsValid(const AbsDir, SubPath: string): Boolean;
begin
  if Pos('app', LowerCase(SubPath)) > 0 then
    Exit(PaAppAssetsDirValid(AbsDir));
  if Pos('toolbar', LowerCase(SubPath)) > 0 then
    Exit(PaAssetDirExists(AbsDir, 'toolbar-order.txt'));
  Result := DirectoryExists(AbsDir);
end;

function PaResolveExecutableAssetsDir(const SubPath: string;
  const DevRelativeFromBin: string): string;
var
  Bin, EnvRoot, Abs: string;
  Rels: array[0..4] of string;
  I: Integer;
begin
  Bin := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));

  EnvRoot := PaAssetsEnvRoot;
  if EnvRoot <> '' then
  begin
    Abs := IncludeTrailingPathDelimiter(ExpandFileName(EnvRoot)) + SubPath;
    if PaSubPathAssetsValid(Abs, SubPath) then
      Exit(IncludeTrailingPathDelimiter(Abs));
  end;

  Rels[0] := SubPath;
  Rels[1] := '..' + PathDelim + SubPath;
  Rels[2] := '..' + PathDelim + '..' + PathDelim + SubPath;
  Rels[3] := '..' + PathDelim + '..' + PathDelim + '..' + PathDelim + SubPath;
  if DevRelativeFromBin <> '' then
    Rels[4] := DevRelativeFromBin
  else
    Rels[4] := '';

  for I := Low(Rels) to High(Rels) do
  begin
    if Rels[I] = '' then
      Continue;
    Abs := ExpandFileName(Bin + Rels[I]);
    if PaSubPathAssetsValid(Abs, SubPath) then
      Exit(IncludeTrailingPathDelimiter(Abs));
  end;

  Result := ExpandFileName(Bin + SubPath);
  if not DirectoryExists(Result) and (DevRelativeFromBin <> '') then
    Result := ExpandFileName(Bin + DevRelativeFromBin);
  Result := IncludeTrailingPathDelimiter(Result);
end;

function PaLoadToolbarOrderTxt(const ManifestPath: string;
  out Names: TStringArray): Boolean;
var
  Lines: TStringList;
  I, N: Integer;
  S: string;
begin
  Result := False;
  SetLength(Names, 0);
  if not FileExists(ManifestPath) then
    Exit;
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(ManifestPath);
    N := 0;
    for I := 0 to Lines.Count - 1 do
    begin
      S := Trim(Lines[I]);
      if S = '' then
        Continue;
      if S[1] = '#' then
        Continue;
      SetLength(Names, N + 1);
      Names[N] := S;
      Inc(N);
    end;
    Result := Length(Names) > 0;
  finally
    Lines.Free;
  end;
end;

procedure PaImageListLoadOrderFile(AList: TCustomImageList; const AssetsDir,
  OrderFileName: string; const ChromaFallback: TPaPngChromaFallback);
var
  Names: TStringArray;
  OrderPath: string;
begin
  OrderPath := IncludeTrailingPathDelimiter(AssetsDir) + OrderFileName;
  if not PaLoadToolbarOrderTxt(OrderPath, Names) then
    Exit;
  PaImageListLoadFiles(AList, AssetsDir, Names, ChromaFallback);
end;

end.