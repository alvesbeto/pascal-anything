# AGENTS.md

Instructions for coding agents working on Pascal Anything.

## What this project is

A **behaviour-checked rewrite toolkit**: record what the original program returns, port one unit to Free Pascal/Lazarus, replay every case, and call the unit done only when `pascal-anything gate` passes.

It is the Pascal/Lazarus counterpart of [rust-anything](https://github.com/erkamyaman/rust-anything). CLI/MCP gap map: [`docs/rust-anything-parity.md`](docs/rust-anything-parity.md). It is **not** reverse engineering of closed binaries. You rewrite code you already have source (and rights) for.

Inspiration for verification culture and bilingual docs also comes from the curated list [awesome-reverse-engineer-anything](https://github.com/AIshihzong/awesome-reverse-engineer-anything) (unofficial; not affiliated).

## The one rule that matters

**Do not claim a port is done unless `pascal-anything gate` passes on that crate**, with a recording that still matches the original. Do not paste `cases.jsonl` results into source. Do not edit cases to force a pass.

## Stack preference (always)

Prefer **official Lazarus / Free Pascal components and relevant FPC/Lazarus frameworks** over custom UI or foreign toolkits. **Open source or free-first:** no commercial TMS/DevExpress/etc. in ports unless the user supplies a license and asks for it. Order: RTL/FCL → official LCL → Lazarus CCR / maintained packages → domain frameworks → thin FFI. **HTTP/API backends:** HashLoad Horse when `analyze` reports `pascal-horse-backend` — [`docs/horse-backend.md`](docs/horse-backend.md), skill `skills/pascal-anything/backend-horse.md`, catalog [`docs/horse-ecosystem.json`](docs/horse-ecosystem.json). **Brazilian fiscal/banking:** Projeto ACBr trunk2 when `acbr.recommended` — [`docs/acbr-components.md`](docs/acbr-components.md), skill `acbr-reuse.md`, [`docs/acbr-ecosystem.json`](docs/acbr-ecosystem.json). Details: [`docs/stack.md`](docs/stack.md).

For GUI ports, follow canonical LCL guidelines:
- Bind `TMainMenu` via `TForm.Menu := MainMenu` for OS-native menu bars.
- Strictly preserve cascaded submenu hierarchies and child `TMenuItem` structures (never flatten menus; keep separators with `Caption = '-'`).
- Centralize actions in `TActionList` (`Action := act...`) across menus, toolbars, popups, and shortcuts.
- Toolbar/ribbon PNGs: vendor `templates/lazarus/pa_png_imagelist.pas`, verify with `scripts/verify_png_imagelist_assets.py`; see `docs/png-imagelist.md` (never `LoadFromRawImage`+`Add` on GTK).
- **Form layout:** match Delphi `.dfm` positions and client size; audit with `scripts/dfm_lfm_layout_audit.py`; see `docs/lcl-layout-fidelity.md` (GTK label gaps, `TDBNavigator`, grid row height).
- Use `TStatusBar` with dedicated `TStatusPanels`.
- Attach native `TPopupMenu` directly to controls (`TTreeView`, `TPageControl`, `TStringGrid`, etc.).
- Adopt canonical components (`TSynEdit`, `TSplitter`, `TPageControl`, `TCheckListBox`, `FPCUnit`).
- **Any source language (GUI):** same LCL stack; Delphi lifts use `lcl-delphi-mapping.md`, all desktop ports use `docs/lazarus-gui-patterns.md` (assets, `app_assets.pas` template). **LCL components:** `docs/lcl-components-reference.md` (when/how, properties, events, GTK — [wiki LCL](https://wiki.freepascal.org/LCL)). **Reports:** only FortesReport CE (`docs/fortesreport-ce-reference.md`); `gate` fails on LazReport/QuickReport in `lazarus/`.
- **Windows Lazarus `.exe`:** `{$R *.res}` in `app.lpr` — `docs/windows-lazarus-manifest.md`; non-Delphi UI actions — `docs/ui-event-fidelity.md` + `source_ui_action_audit.py`.
- **Pitfalls:** `gate` runs `scripts/pascal_lazarus_pitfall_audit.py` — [`docs/pascal-lazarus-pitfalls.md`](docs/pascal-lazarus-pitfalls.md), skill `pitfalls-lazarus.md`.


## Language

- English for code, commits, CLI messages, skills, and primary docs
- Comments rare and English-only
- Keep [`README.md`](README.md) and [`README.pt-BR.md`](README.pt-BR.md) in parity (same sections); see [`docs/translations.md`](docs/translations.md)

## Tags (for showcase / evidence notes)

| Tag | Means |
| --- | --- |
| `Gate` | `pascal-anything gate` passed; keep the command output or CI link |
| `Recorded` | `cases.jsonl` produced from the original (not hand-faked `ok` values) |
| `Rebuild` | Clean-room Pascal port of available source |
| `Claim?` | Asserted but not yet verified with gate |

## Loop

```
analyze → bridge → record → port.pas → build → diff → gate → enable
```

One unit at a time. Wait for the user before the next unit after a successful gate.

## Before you open a pull request

```bash
python3 scripts/validate_project.py
./scripts/build.sh   # or .\scripts\build.ps1 on Windows
pascal-anything doctor
```

If you touched record/diff/gate, re-run the slug demo gate when feasible.

## Upstream sync (OpenBot)

- Scheduled routine `pascal-anything-upstream-sync` follows `docs/upstream-sync-playbook.md`.
- **Pascal-first:** every ported behaviour lands in `src/pa_*.pas`; upstream Rust/REA are references only. Python scripts do not grow as a second toolkit implementation.

## Do not

- mark a unit done without a passing gate
- weaken tests or rewrite recordings to hide mismatches
- claim reverse-engineering of proprietary binaries as this project's purpose
- update only one of README.md / README.pt-BR.md for shared sections
- invent affiliation with rust-anything, REA, or awesome-REA beyond "inspired by" / citation
- replace LCL/FCL with ad-hoc or non-Lazarus GUI stacks unless the user explicitly asks
- flatten menu trees or omit cascaded submenus/separators when migrating GUI applications
- write manual event glue between toolbars and menus instead of binding `TActionList` actions

