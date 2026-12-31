# Lazarus / FPC pitfalls (gate `pitfall`)

Load when porting **any** crate with `lazarus/`, a Horse `.lpr`, or Delphi-sourced Pascal. LCL control choice and GTK notes: [lcl-components-reference.md](../../docs/lcl-components-reference.md).

## Non-negotiables

- `{$mode objfpc}{$H+}` on new units; never ship `{$H-}` unless accepting a `pitfall` row.
- LFM: fields for every child object; correct **class name case** (`TDataSource`, not `TDatasource`).
- Linux GUI: copy [templates/lazarus/run-linux.sh](../../templates/lazarus/run-linux.sh) if users report duplicate keys or menu issues.
- Horse/threaded `.lpr` on Unix: `cthreads` in `uses` inside `{$IFDEF UNIX}`.
- Delph GUI lift: `Application.Scaled := False`; layout audits must pass before `gate`.
- **Reports:** FortesReport CE only (`frce`, `Printer4Lazarus`, `TRLReport`); `pitfall` → `lazreport_stack` / `fortes_lpi_missing`. See [fortesreport-ce-reference.md](../../docs/fortesreport-ce-reference.md).

## Gate

`pascal-anything gate` runs `pascal_lazarus_pitfall_audit.py` and writes open rows to `gaps.jsonl` with `check: pitfall`. Full catalog: [docs/pascal-lazarus-pitfalls.md](../../docs/pascal-lazarus-pitfalls.md).

## Manual checks (not all automated)

- Break interface cycles on long-lived forms.
- Verify IME and font rendering on target distro (GTK3 vs GTK2).
- After ACBr package add, open `.lpi` in Lazarus once so paths resolve.
- Money and `%.2f`: a `Double` and the decimal literal can print different cents. Record `0.125`, `1.005`, `1.115`, and `4.015`, then match those answers. See [pascal-lazarus-pitfalls.md](../../docs/pascal-lazarus-pitfalls.md).

Accept a `pitfall` only in `known-diffs.jsonl` when the original behavior **requires** the legacy pattern and you document `reason`.