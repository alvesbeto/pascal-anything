---
name: pascal-anything
description: Port TypeScript/JavaScript, Python, C, Go, Ruby, Java, PHP, Rust, Swift, Delphi and more to Free Pascal/Lazarus with the pascal-anything CLI, from one hot function up to a whole app rewritten as a Pascal/Lazarus app - analyze, bridge one unit at a time, record the original's behavior, port, diff and gate. HTTP/REST backends target HashLoad Horse when analyze reports app_kind backend — see backend-horse.md. Use when asked to rewrite, port or migrate code or an app to Pascal, Free Pascal, Lazarus or Object Pascal, including Delphi (VCL/FMX) projects.
---

# Migration to Free Pascal / Lazarus with pascal-anything

pascal-anything gives you ground truth; you write the Pascal. Port one unit at a time, even when the
goal is the whole app, and call a port done only when `gate` passes.

**Whole app to a pure Pascal/Lazarus app** (the user wants the app rewritten in Pascal, with the
original kept only as reference): read [whole-app.md](whole-app.md) first and follow it.

**HTTP/API backend** (`analyze` → `app_kind: backend` or `horse.recommended`): read
[backend-horse.md](backend-horse.md) first — Horse framework, Boss middlewares from
`docs/horse-ecosystem.json`, MVC layout; do not use LCL for the server surface.

**Brazilian fiscal/banking/TEF/SPED** (`analyze` → `acbr.recommended`): read
[acbr-reuse.md](acbr-reuse.md) — reuse Projeto ACBr trunk2 packages from
`docs/acbr-ecosystem.json`; never hand-roll NF-e/SPED/CNAB when a catalogued `.lpk` exists.

**Lazarus/FPC pitfalls** (any GUI port, Horse server, or Delphi lift): read
[pitfalls-lazarus.md](pitfalls-lazarus.md) — `gate` fills `pitfall` gaps from
`pascal_lazarus_pitfall_audit.py` ([docs/pascal-lazarus-pitfalls.md](../../docs/pascal-lazarus-pitfalls.md)).
When the original prints prices or rounds to two decimals, also read the rounding section in that doc and record `0.125`, `1.005`, `1.115`, and `4.015`.

Languages detected: TypeScript/JavaScript, Python, Go, Rust, PHP, Ruby, Java, Swift, Delphi, Pascal. Override with
`--lang`. The steps are the same everywhere; the bridge scaffolds an FPC package under
`pascal/<name>_pas/` with `src/port.pas` stubs and a `harness.lpr` for replaying cases.

Tools: the `pascal-anything` CLI (including `pascal-anything mcp` for MCP stdio). If it is missing,
ask the user to build it (`fpc` in `src/`) and run `pascal-anything setup`, then restart the agent.
When a step fails because a runtime is missing, run `pascal-anything doctor`.

MCP server tools exposed via `pascal-anything mcp`: `analyze`, `bridge`, `record`, `build`, `diff`, `shadow`, `bench`, `fuzz`, `gate`, `log`, `doctor`, `rules`, `go`, `cases`, `next`, and `skill-eval`. Rust twin gap map: [docs/rust-anything-parity.md](../../docs/rust-anything-parity.md). Run `pascal-anything --version --json` to list machine-readable command schemas.


## Only the slow part: `go`

```sh
pascal-anything go -- python3 app.py
# port src/port.pas as TASK.md says, then:
pascal-anything build pascal/<unit>_pas
pascal-anything gate pascal/<unit>_pas
```

## The loop (one unit)

1. `pascal-anything analyze <repo>` — ranked units, each `candidate`, `bridged`, or `gated`. A `gated` unit already passed `gate` with no open gap. Leave it. `go` skips it and continues a `bridged` crate without replacing `port.pas` or `cases.jsonl`. The `lazarus/` tree is the lift, not another source unit.
2. `pascal-anything bridge <repo> <unit> [--end-state replace|bindings|scaffold] [--force] [--reset-stubs]` — package + `port.pas` + `TASK.md`. `--force` refreshes manifest/TASK without clobbering a wired `port.pas`, `harness.lpr`, or `cases.jsonl` unless you pass `--reset-stubs`.
3. `pascal-anything record <crate> [--inputs file.jsonl] [--sandbox] [--twice]` — write `cases.jsonl` from Python, TypeScript/JavaScript (node), Go (a temporary `go test` that is removed) or a non-visual Delphi unit (`fpc -Mdelphi`). Delphi **form** units with `--inputs` that name helpers in `\<stem\>_record.pas` auto-record via that companion unit when the form cannot execute.
4. You (the agent) implement `src/port.pas` and wire `harness.lpr` by function name.
5. `pascal-anything build <crate>` then `pascal-anything diff <crate>`. `shadow` reruns the original beside the harness, `fuzz` tries fresh inputs, and `bench` times both (`bench.json`). `shadow` and `fuzz` write `gaps.jsonl`. `gate` is still the done bar.
6. `pascal-anything gate <crate>` — definition of done (logs result to `pascal/audit.jsonl`).
7. `pascal-anything report <crate>` — generate reviewer report in `report/REPORT.md`.
8. `pascal-anything enable <crate>` only after gate passes.
9. `pascal-anything log <repo>` — inspect audit history of switches and gate runs.
10. Report to the user and **wait** before the next unit.

## Hard rules

- The original is the source of truth.
- Do not paste recorded results into the port.
- Do not weaken tests or edit `cases.jsonl` to force a pass.
- A port preserves original behavior, bugs included; fixes land in a separate change after `gate` passes.
- Intended behavior differences must be documented in `known-diffs.jsonl` with an explicit reason (`{"fn": "...", "args": [...], "reason": "..."}`).
- Open mismatches live in `gaps.jsonl` (`check`, `differs`, `evidence`). `gate` fails while any row is open. Accept one by copying `check` and `differs` into `known-diffs.jsonl` with a `reason`. `record --twice` fills `stability` rows from two captures; `diff` skips those fields. For every `.dfm` beside the unit, `gate` fills `layout` rows from `dfm_lfm_layout_audit.py`. `gate` runs `pascal_lazarus_pitfall_audit.py` on the repo (`pitfall`: String mode, LFM class case, `cthreads`, `Application.Scaled`, SQL concat heuristics, LFM field parity under `lazarus/`). When a `lazarus/` tree exists, `gate` also fills `windows_res_linked` (`.lpr` must include `{$R *.res}` — [docs/windows-lazarus-manifest.md](../../docs/windows-lazarus-manifest.md)) and `ui_action` rows from `source_ui_action_audit.py` for non-Delphi or `.dfm`-less whole-app shells ([docs/ui-event-fidelity.md](../../docs/ui-event-fidelity.md)). `gate` also fills a `coverage` row for each original export that `cases.jsonl` does not call, and replaces an export list that is still all `TODO` with the listed names. A recorded name the original no longer exports is an `inventory` row: re-record, do not edit `cases.jsonl`. Accepting that row does not make a wrong return pass. A name you did not record is unknown, not absent. Reading the source is not a recorded case.
- Reviewer reporting: run `pascal-anything report <crate>` to write `report/REPORT.md` documenting end state, metrics, intended differences from `known-diffs.jsonl`, open gaps, and kept exports.
- Prefer Free Pascal style: `{$mode objfpc}{$H+}`, clear units, no unnecessary LCL for CLI ports.
- **Open source / free-first:** map Delphi commercial controls (TMS, DevExpress, …) to LCL or **Lazarus CCR** OSS packages—not to ad-hoc LCL stand-ins when a free equivalent exists. No proprietary runtimes unless the user provides a license and explicitly requests them. See [docs/stack.md](../../docs/stack.md).
- **Always prefer official Lazarus/FPC components** (RTL/FCL, LCL) and relevant maintained Lazarus packages/frameworks (CCR, domain libs) over custom widgets or foreign GUI toolkits.
- GUI ports use Lazarus LCL; keep business logic in non-visual units.
- **Delphi source** (`.dproj`, `.dpr`, `.dpk`, `.dfm`, `.fmx`, `Vcl.*` / `FMX.*`): same loop. Do not treat it as an existing Lazarus port and do not paste the unit into `port.pas`. `record` characterizes non-visual interface functions with `fpc -Mdelphi`. Map VCL onto LCL (`Winapi.Windows` → `LCLIntf, LCLType, LMessages`). FireMonkey has no LCL twin; rebuild that UI with LCL controls. See [docs/stack.md](../../docs/stack.md).
- **Canonical LCL GUI patterns**: bind `TForm.Menu := MainMenu` for native OS menu bars; preserve full cascaded submenu hierarchies and child `TMenuItem`s with separators (never flatten); wire commands through `TActionList` (`Action := act...`); use `TStatusBar` with `TStatusPanels`; attach native `TPopupMenu` directly to controls; use canonical components (`TSynEdit`, `TSplitter`, etc.). See [docs/stack.md](../../docs/stack.md) and [docs/lazarus-gui-patterns.md](../../docs/lazarus-gui-patterns.md) (any source language — assets, Fortes, `app_assets.pas`).
- **LFM ↔ Pascal parity**: every child `object` in a `.lfm` must appear as a field on the form/datamodule class in the matching `.pas` (FPC smart-linking drops unreferenced classes → runtime `Class "T…" not found`). Pull toolbox units into the `.lpr` `uses` when needed (`ComCtrls` for `TToolButton`, etc.). Audit: `python3 scripts/lfm_field_audit.py path/to/lazarus`.
- **Greenfield LCL layout** (new screens without `.dfm`): master–detail split panels, flat row `TPanel`s, careful `Anchors` — [docs/lcl-greenfield-layout.md](../../docs/lcl-greenfield-layout.md). Audit: `python3 scripts/lfm_responsive_layout_audit.py`; `gate` → `pitfall` / `lfm_responsive`.
- **Delphi GUI lift**: follow [docs/lcl-delphi-mapping.md](../../docs/lcl-delphi-mapping.md) — menus, popups, `TActionList` + `TImageList`, events/properties. **LCL component choice and fichas:** [docs/lcl-components-reference.md](../../docs/lcl-components-reference.md) (wiki [LCL](https://wiki.freepascal.org/LCL) coverage). **Layout fidelity:** copy `.dfm` `Left`/`Top`/`ClientWidth`/`ClientHeight`; `DesignTimePPI = 96`; `Application.Scaled := False`; +2 px on edit `Top` for GTK label gap; no `TDBNavigator.Flat` on GTK; do not map `DBCtrlGrid.PanelHeight` to `TDBGrid.DefaultRowHeight` — [docs/lcl-layout-fidelity.md](../../docs/lcl-layout-fidelity.md). Run `dfm_lfm_layout_audit.py`, `dfm_lfm_property_event_audit.py`, `dfm_lcl_gui_audit.py`, `delphi_oss_component_audit.py`, `extract_dfm_pnglist.py`, `extract_dfm_app_icon.py` (splash/login logo, not toolbar PNGs), `verify_png_imagelist_assets.py`, and vendor `templates/lazarus/pa_png_imagelist.pas` into the app (`scripts/vendor_pa_png_imagelist.sh lazarus/`). Load PNGs only via `pa_png_imagelist` — see [docs/png-imagelist.md](../../docs/png-imagelist.md).
- **Reports (any banded/printable UI):** mandatory [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) — [fortesreport-ce-reference.md](../../docs/fortesreport-ce-reference.md), [fortesreport-port.md](../../docs/fortesreport-port.md). Packages `frce` + `Printer4Lazarus`; never ship LazReport/QuickReport/memo as final (`gate` → `lazreport_stack`). Interim text preview only with `known-diffs.jsonl`.

## Design policy

Load these rules on every port. Open [docs/playbook/index.md](../../docs/playbook/index.md) only when a rule is not enough.

1. Read the request and the recorded signature. Search this crate and RTL/FCL/LCL before writing.
2. Public routines go in the unit `interface`. Everything else stays in the `implementation`.
3. Logic stays off the form. The form binds `TActionList`, nested `TMenuItem`s, `TPopupMenu`, and `TStatusBar`, then calls the logic unit.
4. Prefer a `record`, an enumeration, a `case`, a guard `Exit`, and `const` parameters. Add a class when the value owns memory. Add an interface or a base class only when this request contains a second implementation.
5. Leave unused: singleton, abstract factory, prototype, flyweight, visitor, and any hierarchy built for a hypothetical variant.
6. Do not change a recorded name or arity. Do not paste cases into source. Run `gate` before any cleanup that touches behavior, then run `gate` again.
7. Open `docs/playbook/index.md` only when a trigger in this policy fires and the short rule is not enough.
8. A unit `analyze` marks `gated` stays as it is. Do not bridge it again because this policy would write `port.pas` differently.

## Install

Linux/macOS: `./scripts/build.sh` then `pascal-anything setup` and `pascal-anything doctor`.  
Windows: `.\scripts\build.ps1` (produces `bin/pascalanything.exe`).  
Requires Free Pascal on PATH; works on Windows, Linux, and macOS (`docs/platforms.md`).
