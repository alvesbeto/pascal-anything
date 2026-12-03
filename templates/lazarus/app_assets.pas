unit app_assets;

{ Lazarus app branding helpers (any port source). Copy into lazarus/ and rename unit if needed. }

{$mode objfpc}{$H+}

interface

uses
  Classes, ImgList, Forms;

function AppToolbarAssetsDir: string;
function AppIconAssetsDir: string;
function AppIconFilePath: string;

procedure LoadToolbarFromManifest(AList: TCustomImageList; const AssetsDir: string;
  const OrderFileName: string);
procedure ApplyApplicationIcon(AForm: TCustomForm = nil);

implementation

uses
  SysUtils, pa_png_imagelist;

function AppToolbarAssetsDir: string;
begin
  Result := PaResolveExecutableAssetsDir('assets' + PathDelim + 'toolbar', '');
end;

function AppIconAssetsDir: string;
begin
  Result := PaResolveExecutableAssetsDir('assets' + PathDelim + 'app', '');
end;

function AppIconFilePath: string;
var
  Name: string;
begin
  Name := PaAppIconFileName;
  Result := IncludeTrailingPathDelimiter(AppIconAssetsDir) + Name;
  if (Name <> 'salao.ico') and (not FileExists(Result)) then
  begin
    Name := 'salao.ico';
    Result := IncludeTrailingPathDelimiter(AppIconAssetsDir) + Name;
  end;
end;

procedure LoadToolbarFromManifest(AList: TCustomImageList; const AssetsDir: string;
  const OrderFileName: string);
begin
  if AList = nil then
    Exit;
  PaImageListClearSized(AList, 48, 48);
  PaImageListLoadOrderFile(AList, AssetsDir, OrderFileName, PaPngChromaOfficeRibbon);
end;

procedure ApplyApplicationIcon(AForm: TCustomForm);
begin
  if not FileExists(AppIconFilePath) then
    Exit;
  try
    Application.Icon.LoadFromFile(AppIconFilePath);
    if AForm <> nil then
      AForm.Icon.LoadFromFile(AppIconFilePath);
  except
  end;
end;

end.