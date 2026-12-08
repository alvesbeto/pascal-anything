# How it works

```
analyze → bridge → record → port.pas → build → diff → gate
  what to   FPC      what the   you /       harness   cases
  port      package  original   agent       vs        match?
                     does       writes      Pascal
```

The original is ground truth. `record` stores returns from Python, TypeScript/JavaScript, Go and non-visual Delphi; `diff` / `gate` require the same from the Pascal port. `record --twice` writes fields that move to `gaps.jsonl`. `shadow` and `fuzz` write further gaps when a live run differs; `bench` only times both sides. `gate` fails while a gap stays open, and on a form unit it fills layout gaps from `dfm_lfm_layout_audit.py`. Accept a real difference in `known-diffs.jsonl` with `check`, `differs` and `reason`.

Target: **Free Pascal** (console/library) and **Lazarus** (LCL GUI). Default bridge: `pascal/<unit>_pas/` with `pascal-anything.json`, `src/port.pas`, `harness.lpr`.

Delphi projects (`.dproj`, `.dpr`, `.dpk`, `.dfm`, `.fmx`) are a source language on this same loop. Non-visual units are recorded with `fpc -Mdelphi`. VCL is ported onto LCL in `port.pas`; the bridge does not paste converter output.
