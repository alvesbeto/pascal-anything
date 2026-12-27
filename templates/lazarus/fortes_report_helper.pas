unit fortes_report_helper;

{$mode objfpc}{$H+}

{ FortesReport CE preview helper for pascal-anything ports.
  Requires packages frce + Printer4Lazarus in the .lpi.
  See docs/fortesreport-ce-reference.md }

interface

uses
  Classes, SysUtils, RLReport;

function ShowFortesReportPreview(AReport: TRLReport; AModal: Boolean = True): Boolean;

implementation

function ShowFortesReportPreview(AReport: TRLReport; AModal: Boolean): Boolean;
begin
  Result := False;
  if AReport = nil then
    Exit;
  if AModal then
    Result := AReport.PreviewModal
  else
    Result := AReport.Preview;
end;

end.