---
name: pascal-anything
description: Port TypeScript/JavaScript, Python, C, Go, Ruby, Java, PHP, Rust, Swift, Delphi and more to Free Pascal/Lazarus with the pascal-anything CLI, from one hot function up to a whole app rewritten as a Pascal/Lazarus app - analyze, bridge one unit at a time, record the original's behavior, port, diff and gate. Use when asked to rewrite, port or migrate code or an app to Pascal, Free Pascal, Lazarus or Object Pascal, including Delphi (VCL/FMX) projects.
---

# Migration to Free Pascal / Lazarus with pascal-anything

pascal-anything gives you ground truth; you write the Pascal. Port one unit at a time, even when the
goal is the whole app, and call a port done only when `gate` passes.

**Whole app to a pure Pascal/Lazarus app** (the user wants the app rewritten in Pascal, with the
original kept only as reference): read [whole-app.md](whole-app.md) first and follow it.

Languages detected: TypeScript/JavaScript, Python, Go, Rust, PHP, Ruby, Java, Swift, Delphi, Pascal. Override with
`--lang`. The steps are the same everywhere; the bridge scaffolds an FPC package under
`pascal/<name>_pas/` with `src/port.pas` stubs and a `harness.lpr` for replaying cases.

Tools: the `pascal-anything` CLI. If it is missing, ask the user to build it (`fpc` in `src/`) and
run `pascal-anything setup`, then restart the agent. When a step fails because a runtime is missing,
run `pascal-anything doctor`.

## Only the slow part: `go`

```sh
pascal-anything go -- python3 app.py
# port src/port.pas as TASK.md says, then:
pascal-anything build pascal/<unit>_pas
pascal-anything gate pascal/<unit>_pas
```

## The loop (one unit)

1. `pascal-anything analyze <repo>` — ranked units, each `candidate`, `bridged`, or `gated`. Leave a `gated` unit. `go` skips it and does not replace a `bridged` `port.pas`.
2. `pascal-anything bridge <repo> <unit>` — package + `port.pas` + `TASK.md`.
3. `pascal-anything record <crate>` — write `cases.jsonl` (fill `ok` from the original).
4. You (the agent) implement `src/port.pas` and wire `harness.lpr` by function name.
5. `pascal-anything build <crate>` then `pascal-anything diff <crate>`.
6. `pascal-anything gate <crate>` — definition of done.
7. `pascal-anything enable <crate>` only after gate passes.
8. Report to the user and **wait** before the next unit.

## Hard rules

- The original is the source of truth.
- Do not paste recorded results into the port.
- Do not weaken tests or edit `cases.jsonl` to force a pass.
- Open mismatches live in `gaps.jsonl`. `gate` fails while a row is open. Accept one in `known-diffs.jsonl` with `check`, `differs` and `reason`. `record --twice` records fields that move. For every `.dfm` beside the unit, `gate` records layout misses from `dfm_lfm_layout_audit.py`. When `lazarus/` exists, `gate` also records `windows_res_linked` and (for non-Delphi / no `.dfm`) `ui_action` gaps — see `docs/windows-lazarus-manifest.md` and `docs/ui-event-fidelity.md`. `gate` also records each original export missing from `cases.jsonl`, and replaces an export list that is still all `TODO` with the listed names. A recorded name the original no longer exports is an `inventory` gap; re-record instead of editing `cases.jsonl`. Accepting that row does not make a wrong return pass. A name that was not recorded is unknown, not absent. `record` runs Python, TypeScript/JavaScript, Go and non-visual Delphi. `shadow` and `fuzz` add gaps; `bench` writes `bench.json`; `skill-eval` checks this skill against the CLI.
- Prefer Free Pascal style: `{$mode objfpc}{$H+}`, clear units, no unnecessary LCL for CLI ports.
- **Always prefer official Lazarus/FPC components** (RTL/FCL, LCL) and relevant maintained Lazarus packages/frameworks (CCR, domain libs) over custom widgets or foreign GUI toolkits. See [docs/stack.md](../../docs/stack.md).
- GUI ports use Lazarus LCL; keep business logic in non-visual units.
- **Delphi source** (`.dproj`, `.dpr`, `.dpk`, `.dfm`, `.fmx`, `Vcl.*` / `FMX.*`): same loop. Do not treat it as an existing Lazarus port and do not paste the unit into `port.pas`. `record` characterizes non-visual interface functions with `fpc -Mdelphi`. Map VCL onto LCL. FireMonkey has no LCL twin; rebuild that UI with LCL controls.
- **Toolbar PNGs / `TImageList`:** vendor `templates/lazarus/pa_png_imagelist.pas`, run `verify_png_imagelist_assets.py`; load only via `PaImageListAddPngFile` — [docs/png-imagelist.md](../../docs/png-imagelist.md).
- **Lazarus GUI (any language):** [docs/lazarus-gui-patterns.md](../../docs/lazarus-gui-patterns.md); optional `templates/lazarus/app_assets.pas`. Delphi-only: [docs/lcl-delphi-mapping.md](../../docs/lcl-delphi-mapping.md), `extract_dfm_*.py`.


## Install

Linux/macOS: `./scripts/build.sh` then `pascal-anything setup` and `pascal-anything doctor`.  
Windows: `.\scripts\build.ps1` (produces `bin/pascalanything.exe`).  
Requires Free Pascal on PATH; works on Windows, Linux, and macOS (`docs/platforms.md`).
