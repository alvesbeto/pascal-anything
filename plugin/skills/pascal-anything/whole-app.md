# Whole app → Free Pascal / Lazarus

Use this when the user wants the **entire** application rewritten in Pascal/Lazarus, not only a hot function.

## Decisions to grill first

1. CLI, HTTP server (→ **Horse** if `analyze` says backend), library, or Lazarus GUI?
2. Keep the original as reference only, or dual-run (shadow) for a while?
3. Which entry points must stay byte-compatible for callers?
4. Dependencies: rewrite, bind via FFI, or keep as external process?

## Flow

```
analyze --whole-app → record app behavior → front door (Pascal owns entry) →
  for each unit: bridge → record → port → build → diff → gate →
  wire units → lift to standalone FPC/Lazarus binary
```

1. `pascal-anything analyze <repo> --whole-app -o PLAN.md`
2. Confirm the plan and dependency strategy with the user.
3. Port units in plan order. Skip a unit `analyze` marks `gated`. Continue a `bridged` crate; do not bridge it again. Never skip a failed `gate`.
4. After all units pass, assemble a Lazarus project (`.lpi`) or FPC program that links them.
5. Replay end-to-end cases against the Pascal front door before calling the migration done.

## How to check a change

After any edit to `src/port.pas`, the `lazarus/` tree, or the original you still compare against, run **`pascal-anything build <crate>`** then **`pascal-anything gate <crate>`** in that crate folder. Gate replays `cases.jsonl` through the harness binary that exists on disk — not an executable left over from an older build. The unit is done when gate passes and every row in `gaps.jsonl` is closed or accepted in `known-diffs.jsonl`.

For whole-app ports, put this block at the **top of each crate `TASK.md`** (or the repo `PLAN.md`) so the next session runs build+gate after its last edit without being reminded.

## GUI from any language

Whole-app migrations with a desktop UI (Delphi, Java Swing, C# WinForms, Python desktop, etc.) converge on **Lazarus LCL**: non-visual units gate first; forms are rewritten, not transpiled. Follow [docs/lazarus-gui-patterns.md](../../docs/lazarus-gui-patterns.md) for toolbar/app assets, FortesReport CE for printable views, and [docs/stack.md](../../docs/stack.md) for component choice. Copy `templates/lazarus/app_assets.pas` when you want shared icon/toolbar helpers without Delphi-specific names.

**Windows shell:** use [`templates/lazarus/app.lpr`](../../templates/lazarus/app.lpr) (`{$R *.res}`) and [docs/windows-lazarus-manifest.md](../../docs/windows-lazarus-manifest.md). **Non-Delphi UI:** there is no `.dfm`; grep `on_action_id` / `init_actions` in the original and match `TAction` + `OnUpdate` — [docs/ui-event-fidelity.md](../../docs/ui-event-fidelity.md), `scripts/source_ui_action_audit.py`. **Magnet/torrent helpers:** golden strings in `TASK.md`; avoid the hex-prefix loop anti-pattern documented there. Run `scripts/validate_lazarus_lpi.py` when `uses` mentions Synapse/`blcksock`.

## Delphi sources

A Delphi tree (`.dproj`, `.dpr`, `.dpk`, `.dfm`, `.fmx`) uses this same whole-app flow. It is not already a Lazarus project. Port one `.pas` unit at a time. `record` characterizes non-visual functions with `fpc -Mdelphi`. Map VCL onto LCL; rebuild FireMonkey with LCL controls. Assemble the `.lpi` only after each unit gates.

**Do not conflate a helper `gate` with “the form matches Delphi”.** Recorded cases prove helper behaviour only for names the original still exports. A stale `cases.jsonl` is an `inventory` gap; re-record it. For every `.dfm` beside the unit, `gate` also runs `dfm_lfm_layout_audit.py` and writes each miss to `gaps.jsonl`. The form is done when behaviour passes and no layout gap stays open. The `.dfm` is the source of truth for `ClientWidth`/`ClientHeight`, control positions, navigator placement, and grid row metrics — see [docs/lcl-layout-fidelity.md](../../docs/lcl-layout-fidelity.md). Stub `.lfm` files (generic sizes, invented panels, duplicate nav bars) stay open gaps. Accept a real substitution in `known-diffs.jsonl` with `check`, `differs` and `reason`.

## Lazarus notes

- Non-visual logic lives in units under `pascal/`.
- Forms/frames only for UI; business rules stay testable via `harness`.
- Use `lazbuild` when available; otherwise `fpc` for console packages.
- Prefer **official LCL controls and FCL/RTL units**, then Lazarus CCR / maintained packages, then relevant domain frameworks. Do not invent a parallel UI stack. See [docs/stack.md](../../docs/stack.md).
- **Canonical LCL GUI architecture**:
  1. Bind `TMainMenu` to `TForm.Menu` in `.lfm` / form declaration for native OS menu bar integration.
  2. Preserve complete menu hierarchies: never flatten menus; keep all nested cascaded submenus, child `TMenuItem`s, and separators (`Caption = '-'`).
  3. Centralize actions in `TActionList` (`TAction`) and bind via `Action := act...` to sync captions, shortcuts, and states across menus, popups, and toolbars.
  4. Use native `TStatusBar` with dedicated `TStatusPanels` for window footers.
  5. Assign native `TPopupMenu` directly to the `PopupMenu` property of controls.
  6. Favor canonical controls (`TSynEdit`, `TSplitter`, `TPageControl`, `TCheckListBox`, `FPCUnit`).

