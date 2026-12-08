# LCL fidelity (Delphi `.dfm` → `.lfm`)

Layout **and** streamed properties/events must match the original unless `known-diffs.jsonl` says otherwise.

**English** · [Português (Brasil)](lcl-layout-fidelity.pt-BR.md) · [lcl-delphi-mapping.md](lcl-delphi-mapping.md)

Agents must keep **positions and sizes as close as possible** to the original VCL form. Behavioral gates do not catch overlapping labels or giant grids; use this doc and `dfm_lfm_layout_audit.py` after each form lift.

## Application and form metrics

| Delphi `.dfm` | Lazarus `.lfm` / `.lpr` |
| --- | --- |
| `PixelsPerInch = 96` | `DesignTimePPI = 96` on the form |
| (implicit VCL scaling) | `Application.Scaled := False` in the program `.lpr` when design is at 96 DPI |
| `ClientHeight` / `ClientWidth` | Same values on the form object unless a `known-diffs.jsonl` entry explains a resize |
| `Font.Height = -11`, `Font.Name = 'Tahoma'` | Copy; GTK may render slightly taller — see label gap below |

Do **not** shrink or stretch the client area “for modern UI” unless the original did.

## Properties and events (not optional)

The early BelaOffice lift often kept **coordinates** partially aligned while **dropping** most of what makes a VCL form work:

| Area | Delphi `.dfm` | Port must keep |
| --- | --- | --- |
| Data-aware | `DataSource = Dm1.dsCli`, `DataField = 'NOME'` | Same fields; wire `DataSource := Dm.DsCli` in `.pas` if not in `.lfm` |
| Events | `OnClick = PngSpeedButton1Click`, `OnShow`, `OnChange` | Same handler **names** on the form class; same assignments in `.lfm` |
| Navigator | `DataSource`, `Hints`, `ShowHint` | Port hint strings; do not drop `OnClick` chains |
| DB pickers | `KeyField`, `ListField`, `ListSource` | Same on `TDBLookupComboBox` |
| Form | `OnCreate`, `OnShow`, `OnClose`, `OnKeyDown`, `BorderStyle`, `KeyPreview` | Copy from `.dfm`; `{$R *.lfm}` loads them |

**Wrong pattern:** stub `.lfm` with generic edits, wire only `FormShow` in code, rename every control, map `TPngSpeedButton` → `TButton` but **lose** `OnClick` names and `DataField`s.

**Right pattern:** delphi2laz or manual copy of the **object tree**; then replace **class types** only where documented (commercial → LCL/CCR); keep property names and events.

```bash
python3 scripts/dfm_lfm_property_event_audit.py <delphi-root> <lazarus-root>
python3 scripts/dfm_lfm_property_event_audit.py <delphi-root> <lazarus-root> --stem uAgenda
```

Rename map (if unavoidable): maintain a one-line table in the crate `TASK.md` (`DBEdit1` → `EdNome`) and still port **every** `DataField` / event.

## Copy coordinates from the `.dfm` first

1. Lift `Left`, `Top`, `Width`, `Height`, `Align`, `Anchors`, `ClientHeight`, `ClientWidth` from the Delphi form.
2. Keep **absolute** placement when the original used it (e.g. `TDBNavigator` at `Left = 7`, `Top = 7`, not `Align = alTop` with different metrics) unless you adjust **all** children consistently.
3. If you switch the navigator to `Align = alTop`, either shift every control down by the delta from the original navigator footprint or use a panel whose client area matches the original content rectangle.

**Preferred for fidelity:** match the `.dfm` tree and numbers; fix GTK issues with small deltas, not new layout paradigms.

## GTK / Linux: labels vs edits

On Windows VCL, a `TLabel` with `Height = 13` above a `TDBEdit` with `Top = label.Top + 16` is enough.

On **GTK**, labels often need more vertical space. Symptoms: caption drawn **on top of** the edit border.

| Pattern | Recommendation |
| --- | --- |
| Original `Label.Top = 48`, `Edit.Top = 64` | Use the same `Left`/`Width`; set `Edit.Top = 66` (+2 px) or ensure **≥ 18 px** from label top to edit top |
| Many stacked label+edit rows | Optional `TPanel` rows: label `Top = 4 + 40*n`, edit `Top = 20 + 40*n` **only if** overlap remains after +2 px; prefer dfm coords when possible |
| Do not | Move labels **up** toward the navigator without moving edits — that causes overlap |

Run the layout audit after changes on Linux CI or a GTK desktop.

## `TDBNavigator`

| Original / goal | LCL |
| --- | --- |
| `DBNavigator1` at fixed rect | Same `Left`/`Top`/`Width`/`Height` when feasible |
| `Flat = True` (Delphi) | **Omit `Flat` or `Flat = False` on GTK** — flat style breaks glyphs |
| `Hints` / `ShowHint` | Port hint strings |
| Only navigator on form | **Do not** add a second `TToolBar` from `bela_cadactions` / duplicate action bars unless the Delphi form had them |

## Grids: `TDBGrid` vs `TDBCtrlGrid`

| Delphi | Lazarus |
| --- | --- |
| `TDBCtrlGrid` + `PanelHeight = 56` | Not 1:1 in base LCL; document in `known-diffs.jsonl` or port a CCR grid if required |
| **Do not** set `TDBGrid.DefaultRowHeight := 56` from panel height | Use ~**20 px** rows for tabular list data unless the original grid was explicitly tall-row |
| `FormResize` forcing row/panel height | Remove unless present in Delphi — caused “giant tables” in ports |

Preserve **column field names**, widths, and popups from the `.dfm`; do not inflate row height to mimic panel height.

## Date / calendar controls

| Delphi | LCL (free-first) |
| --- | --- |
| `TMonthCalendar` | `TCalendar` (`Calendar` unit), `OnDayChanged` / `OnMonthChanged` |
| `TDBEdit` + date field | Keep `TDBEdit` unless the original used a picker |
| `TDateTimePicker` (dropdown only) | Poor GTK substitute for month calendar — prefer `TCalendar` when Delphi had `TMonthCalendar` |

## Align and panels

- Prefer original `Align` / `Anchors` over new wrapper panels.
- Use `TPanel` (`BevelOuter = bvNone`) for grouped edits **only** when overlap or navigator alignment cannot be fixed with +2 px / row spacing.
- Cadastro pattern with **grid + top edit panel** (e.g. Produtos): `Nav` `alTop`, `PanelEd` `alTop` with **internal** label `Top = 4`, edit `Top = 20` — that is a **known LCL cad form pattern**, not a substitute for copying a flat Delphi dialog.

## Runtime database forms

Closing modals must **detach** data controls before `TSQLQuery.Close` to avoid Firebird `invalid statement handle` on GTK (see app datamodule helpers such as `CloseBrowseQuery`).

## Audit

```bash
# Full detail (skips TPopupMenu, dialogs, data modules on form)
python3 scripts/dfm_lfm_layout_audit.py <delphi-root-with-dfms> <lazarus-root-with-lfms>

# Prioritize which forms still use stub sizes
python3 scripts/dfm_lfm_layout_audit.py <delphi-root> <lazarus-root> --summary

# Bulk form ClientSize + DesignTimePPI from Delphi (not child coords)
python3 scripts/dfm_lfm_apply_form_metrics.py <delphi-root> <lazarus-root>
```

**Reading BelaOffice-style output:** many lines like `form ClientWidth Delphi=588 LCL=720` mean the `.lfm` is still a **generic stub** (wider/taller than the `.dfm`). `DesignTimePPI` warnings are fixed in bulk with `DesignTimePPI = 96` on each form. Renamed controls (`DBEdit1` → `EdNome`) are not compared until names match. `PopupMenu` / `OpenPictureDialog` positions are **ignored** by the audit (not on-screen layout).

The script:

- Pairs `.dfm` / `.lfm` by unit stem (same aliases as `dfm_lcl_gui_audit.py`).
- Compares form `ClientHeight` / `ClientWidth` and control `Left` / `Top` / `Width` / `Height` (with **+2 px** tolerance on edit `Top`).
- Flags LCL anti-patterns: `TDBNavigator.Flat = True`, `TDBGrid.DefaultRowHeight` > 32, missing `DesignTimePPI = 96`.
- Warns when label→edit vertical gap &lt; 16 px in the `.lfm`.

Run after `lfm_field_audit.py` and `dfm_lcl_gui_audit.py` in the Delphi GUI lift workflow ([lcl-delphi-mapping.md](lcl-delphi-mapping.md)).

## When to document `known-diffs.jsonl`

`gate` on a form crate runs this audit and writes each miss to `gaps.jsonl`. The form is done when behavior passes and that list has no open layout row.

Record intentional layout differences (e.g. `TDBCtrlGrid` → `TDBGrid`, ribbon → SpkToolbar) with `check`, `differs` (the audit line) and `reason`, so the row leaves the open list.

**`WindowState = wsMaximized` on the Delphi form:** design-time `ClientWidth`/`ClientHeight` are not runtime fidelity targets; set the same `WindowState` on the `.lfm` and do not shrink the Lazarus shell to the design canvas only.

## References

- [BelaOffice-style lessons](lcl-delphi-mapping.md) — PNG imagelist, menus, actions
- [Lazarus Wiki — Form files](https://wiki.lazarus.freepascal.org/index.php?title=Form_files)