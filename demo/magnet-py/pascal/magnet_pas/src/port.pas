unit port;

{$mode objfpc}{$H+}

interface

function MagnetBtihHex(const Link: string): string;
function MagnetValid(const Link: string): Boolean;

implementation

uses
  SysUtils;

function StripUtf8Bom(const S: string): string;
const
  Utf8Bom: array[0..2] of AnsiChar = (#$EF, #$BB, #$BF);
var
  T: string;
begin
  T := S;
  if (Length(T) >= 3) and (Copy(T, 1, 3) = string(Utf8Bom)) then
    Delete(T, 1, 3);
  Result := T;
end;

function IsHexChar(C: Char): Boolean;
begin
  Result := (C in ['0'..'9', 'a'..'f', 'A'..'F']);
end;

function MagnetBtihHex(const Link: string): string;
const
  Needles: array[0..1] of string = ('xt=urn:btih:', 'urn:btih:');
var
  S, HashPart: string;
  N, I: Integer;
  Idx: Integer;
begin
  S := StripUtf8Bom(Trim(Link));
  for N := Low(Needles) to High(Needles) do
  begin
    Idx := Pos(LowerCase(Needles[N]), LowerCase(S));
    if Idx = 0 then
      Continue;
    HashPart := Copy(S, Idx + Length(Needles[N]), MaxInt);
    Result := '';
    for I := 1 to Length(HashPart) do
    begin
      if IsHexChar(HashPart[I]) then
        Result := Result + HashPart[I]
      else
        Break;
    end;
    Exit(LowerCase(Result));
  end;
  Result := '';
end;

function MagnetValid(const Link: string): Boolean;
var
  H: string;
  L: Integer;
begin
  H := MagnetBtihHex(Link);
  L := Length(H);
  Result := (L = 32) or (L = 40);
end;

end.