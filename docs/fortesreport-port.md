# FortesReport (RLReport) porting

**English** · [Português (Brasil)](fortesreport-port.pt-BR.md)

Delphi projects that use **`TRQLReport`** / **`RLReport`** (Fortes Report / Tecnos) must map to **[FortesReport for Lazarus](https://github.com/fortesinformatica/fortesreport-ce)** (FortesReport CE), not to a plain-text LazReport memo.

## Agent rules

1. Vendor or require `fortesreport-ce` in the Lazarus project (`.lpi` package dependency).
2. Recreate report layout in the Fortes designer (page size A4 = 794×1123 at 96 DPI unless the original `.dfm` states otherwise).
3. Port bands (`TRBand` → Fortes band), labels, draws, and data fields from the Delphi `.dfm` (`object RLReport1`).
4. Keep **interim** `ShowTextReport` / LazReport `.lrf` only until the Fortes `.fr3` passes visual review — document in `known-diffs.jsonl`.
5. Page setup: copy `Width`/`Height`/`Orientation`/`Margins` from the Delphi report component.

## BelaOffice

- **Diagnostics:** `udiagreport.lfm` lifted from `uCadDiag.dfm` `RLReport1`; `ShowDiagFortesReport` wires `DsDiagRl` and label captions before `Preview`. Regenerate: `scripts/extract_diag_report_lfm.py`.
- **Cash inquiry:** `uconscaixareport.lfm` converted from `uConsCaixa.dfm` `QuickRep1` (`scripts/extract_conscaixa_report_lfm.py`); `WireLabels` sets totals like Delphi `Button2Click`.
- **Fallback:** `bela_fortes_report.pas` line preview when Fortes preview fails; do not treat LazReport `.lrf` under `lazarus/reports/` as the target stack.
- **Build:** `packages/fortesreport-ce` + `scripts/build_fortes.sh`; `BelaOffice.lpi` depends on `Printer4Lazarus` + Fortes binary path.

## References

- [png-imagelist.md](png-imagelist.md) (toolbar — separate concern)
- [lcl-delphi-mapping.md](lcl-delphi-mapping.md)