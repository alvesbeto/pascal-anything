# FortesReport CE — component reference

**English** · [Português (Brasil)](fortesreport-ce-reference.pt-BR.md)

Canonical reporting stack for **all pascal-anything ports**: [fortesinformatica/fortesreport-ce](https://github.com/fortesinformatica/fortesreport-ce). Do **not** ship LazReport, QuickReport clones, or memo-only “reports” as the final solution.

## Lazarus packages

| Package | Path in repo | Notes |
|--------|----------------|-------|
| **frce** | `Packages/frce.lpk` | Runtime + design (`RunAndDesignTime`); palette **Fortes Report CE** |
| **Printer4Lazarus** | Lazarus CCR / IDE | Required dependency of `frce` (see `RequiredPkgs` in `frce.lpk`) |

Add both to the app `.lpi` (`RequiredPackages`). Build output: `Binary/libLaz/$(TargetCPU)-$(TargetOS)` after compiling `frce.lpk`.

## Registered components (`Source/RLReg.pas`)

| Component | Role |
|-----------|------|
| `TRLReport` | Report controller (page setup, `Prepare`, `Preview`, `PreviewModal`, print) |
| `TRLBand` | Bands (title, detail, footer, group, …) |
| `TRLDetailGrid` | Tabular detail |
| `TRLGroup` / `TRLSubDetail` | Grouping / master-detail bands |
| `TRLLabel`, `TRLAngleLabel` | Static text |
| `TRLDBText`, `TRLDBMemo`, `TRLDBRichText`, `TRLDBImage`, `TRLDBBarcode`, `TRLDBResult` | Data-bound controls (`DataField`, `DataSet`) |
| `TRLMemo`, `TRLRichText`, `TRLImage`, `TRLDraw`, `TRLPanel` | Static / drawing |
| `TRLSystemInfo` | Page number, date/time, title (`itTitle`, `itPageNumber`, …) |
| `TRLBarcode` / `TRLDBBarcode` | Barcodes |
| `TRLPreview` | Embedded preview surface (optional; often use `TRLReport.Preview`) |
| `TRLExpressionParser` | Expressions on bands |
| Filters: `TRLDraftFilter`, `TRLRichFilter`, `TRLHTMLFilter`, `TRLPDFFilter`, `TRLXLSFilter`, `TRLXLSXFilter` | Export pipelines |
| `TRLPreviewSetup` | Preview dialog options |

Delphi **RLReport / QuickReport** bands map to `TRLBand.BandType` (`TRLBandType` in `RLReport.pas`):

| Delphi habit | Fortes CE |
|--------------|-----------|
| Title / ReportTitle | `btTitle` |
| Page header | `btHeader` |
| Column header | `btColumnHeader` |
| Detail | `btDetail` |
| Group header/footer | `TRLGroup` + `btHeader` / footer bands |
| Summary / ReportFooter | `btSummary` / `btFooter` |

Recreate layout in the Fortes designer and save **`.fr3`**.

## Typical units in application code

```pascal
uses
  RLReport, RLTypes, RLPrinters, RLPreview;  // as needed
```

- Wire datasets before `Prepare`: set `DataSet` on `TDataSource` and each `TRLDB*`.
- Assign captions in code (totals, headers) then call `Report.Prepare` or `Report.Preview` / `Report.PreviewModal` (`TRLReport` in `RLReport.pas`).
- Page setup: `TRLReport` margins, `Orientation`, `PageSetup` (mirror Delphi `RLReport1` / `QuickRep1` from `.dfm`).

## File formats

- Design: **`.fr3`** (FortesReport CE), not `.lrf` (LazReport).
- Delphi legacy: lift geometry from `.dfm` `object RLReport1` / `QuickRep1`, then save as `.fr3`.

## Policy (pascal-anything)

1. Any printable / banded report → **FortesReport CE** only.
2. `gate` runs `pascal_lazarus_pitfall_audit.py` → `pitfall` / `lazreport_stack` if LazReport/QuickReport units or components appear under `lazarus/`.
3. Temporary line preview (`TMemo`, plain text) is allowed only with a row in `known-diffs.jsonl` until `.fr3` passes review — see [fortesreport-port.md](fortesreport-port.md).

## Template helper

Copy [`templates/lazarus/fortes_report_helper.pas`](../templates/lazarus/fortes_report_helper.pas) for a small `ShowFortesReportPreview` wrapper around `TRLReport`.

## See also

- [fortesreport-port.md](fortesreport-port.md) · [lazarus-gui-patterns.md](lazarus-gui-patterns.md) · [lcl-delphi-mapping.md](lcl-delphi-mapping.md)