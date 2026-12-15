# How it works

```
analyze → bridge → record → port.pas → build → diff → gate
  what to   FPC      what the   you /       harness   cases
  port      package  original   agent       vs        match?
                     does       writes      Pascal
```

The original is ground truth. `record` stores returns from Python, TypeScript/JavaScript, Go and non-visual Delphi; `diff` / `gate` require the same from the Pascal port. `record --twice` writes fields that move to `gaps.jsonl`. `shadow` and `fuzz` write further gaps when a live run differs; `bench` only times both sides. `gate` fails while a gap stays open. For every `.dfm` beside the unit it fills layout gaps from `dfm_lfm_layout_audit.py`, and it fills a `coverage` gap for every original export that `cases.jsonl` never calls. An export list that is still all `TODO` is replaced with those listed names. A recorded name the original no longer exports is an `inventory` gap; an empty export list beside existing cases stays unknown, not empty. `report` marks each export seen or unknown. Accept a real difference in `known-diffs.jsonl` with `check`, `differs` and `reason`.

Target: **Free Pascal** (console/library) and **Lazarus** (LCL GUI). Default bridge: `pascal/<unit>_pas/` with `pascal-anything.json`, `src/port.pas`, `harness.lpr`. `analyze` marks that unit `gated` when `gate` has passed and `gaps.jsonl` has no open row. `go` skips it and, for a `bridged` crate, leaves `port.pas` and `cases.jsonl` in place. Folders named `pascal/` and `lazarus/` are the port, so they are not listed as source.

Delphi projects (`.dproj`, `.dpr`, `.dpk`, `.dfm`, `.fmx`) are a source language on this same loop. Non-visual units are recorded with `fpc -Mdelphi`. VCL is ported onto LCL in `port.pas`; the bridge does not paste converter output.
