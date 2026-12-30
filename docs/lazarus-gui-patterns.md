# Lazarus GUI patterns (any source language)

**English** · [Português (Brasil)](lazarus-gui-patterns.pt-BR.md) · [stack.md](stack.md)

Use this for **every** Lazarus application port—Delphi VCL, Python desktop, Java Swing, C# WinForms, web UI recreated in LCL, or greenfield Pascal. The goal is one **native LCL** stack, not re-hosting foreign toolkits.

## Three port shapes (same rules)

| Source | Logic (`pascal-anything gate`) | UI lift |
| --- | --- | --- |
| CLI / library (any language) | `port.pas` + harness | None (FPC only) |
| Desktop app (non-Delphi) | Record behaviour per unit; rewrite UI in LCL | [lazarus-gui-patterns](#patterns) + `lazbuild` |
| Delphi VCL / FMX | Same loop + `fpc -Mdelphi` record | Above **plus** [lcl-delphi-mapping.md](lcl-delphi-mapping.md), `.dfm` audits |

**Done** for a GUI screen means: `lazbuild` succeeds, behaviour matches recordings, and the UI follows the patterns below—not “compiles with stubs.”

## Patterns

### 1. Layering

- **Business rules** in non-visual units under `pascal/<unit>_pas/` (gate-testable).
- **Forms** only wire controls, `TAction`s, and datasets; handlers call ported logic.
- **Program** (`.lpr`): `Application.Scaled := False` on GTK when matching fixed layouts; set `Application.Title` and icon before `CreateForm`.
- **Greenfield layout** (lista + cadastro, master–detail, anchored rows): flat `TPanel` rows, split `pnlLista` / `pnlEd` — [lcl-greenfield-layout.md](lcl-greenfield-layout.md). Run `lfm_responsive_layout_audit.py`; `gate` reports `lfm_responsive`.

### 2. Commands and menus

- `TActionList` + `TAction` for every command shared by menu, toolbar, ribbon, popup, shortcut.
- `TForm.Menu := MainMenu` for the menu bar; **never** flatten submenu trees; separators `Caption = '-'`.
- `TPopupMenu` on grids, trees, `TPageControl`, `TStringGrid`; items use `Action := act...` when possible.
- `TStatusBar` + `TStatusPanels` for footer state—not ad-hoc `TPanel` labels.

See [stack.md](stack.md#canonical-lcl-gui-guidelines).

### 3. Toolbar and ribbon images

- Vendor [`templates/lazarus/pa_png_imagelist.pas`](../templates/lazarus/pa_png_imagelist.pas) (`scripts/vendor_pa_png_imagelist.sh lazarus/`).
- Ship PNGs under `assets/toolbar/` with `toolbar-order.txt` (manifest = `ImageIndex` order).
- Load in `FormCreate`: `PaImageListLoadOrderFile` + assign `ActionList.Images`, toolbar `Images` / `LargeImages` (SpkToolbar: both + `ForceRepaint`).
- Resolve paths with `PaResolveExecutableAssetsDir` (works from `bin/` and IDE `lib/cpu-os`); optional `PA_ASSETS_DIR` or `BELA_ASSETS_DIR`.
- Details: [png-imagelist.md](png-imagelist.md).

### 4. Application icon

- Use **`assets/app/app.ico`** (or `PA_APP_ICON` filename)—**not** a toolbar PNG.
- Delphi: extract from project `.ico` or splash `TImage` via `scripts/extract_dfm_app_icon.py`.
- Other sources: place your branded `.ico`/PNG there; call `Application.Icon.LoadFromFile` after resolving `assets/app`.
- Template helpers: [`templates/lazarus/app_assets.pas`](../templates/lazarus/app_assets.pas).

### 5. Data and reports

- **Database:** FPC SQLDB (`TIBConnection`, `TSQLTransaction`, `TSQLQuery`) or Zeos—set `Transaction` on connection and each query before `Open`.
- **Banded / printable reports (mandatory):** [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) only — [fortesreport-ce-reference.md](fortesreport-ce-reference.md), [fortesreport-port.md](fortesreport-port.md). Packages `frce` + `Printer4Lazarus`; components `TRLReport`, `TRLBand`, `TRLDBText`, etc. `gate` flags LazReport/QuickReport under `lazarus/` (`lazreport_stack`).
- **Interim:** line preview or `TMemo` only until `.fr3` passes review; document in `known-diffs.jsonl`. Helper: `templates/lazarus/fortes_report_helper.pas`.

### 6. Build and packages

- `.lpi` lists required packages (`SQLDBLaz`, `DateTimeCtrls`, `fortesreport-ce`, SpkToolbar, …).
- Every streamed `.lfm` control needs a field on the form class; audit: `scripts/lfm_field_audit.py`.
- Prefer `lazbuild -B`; smoke-run copies `assets/` next to the binary in dev scripts.
- **Windows:** `{$R *.res}` in `app.lpr` — [windows-lazarus-manifest.md](windows-lazarus-manifest.md); validate with `scripts/validate_lazarus_lpr.py`.
- **Program templates:** [`templates/lazarus/app.lpr`](../templates/lazarus/app.lpr), [`umain.pas`](../templates/lazarus/umain.pas) (`UpdateActions` stub), [`unative.pas`](../templates/lazarus/unative.pas).

### 7. Non-Delphi action fidelity

When the original builds UI in code (C++/Qt/custom), run `scripts/source_ui_action_audit.py <original> lazarus/`. Same `TActionList` for menu, toolbar, and list `PopupMenu`. See [ui-event-fidelity.md](ui-event-fidelity.md).

## Delphi-only tooling

When the source is VCL, additionally run:

- `dfm_lfm_layout_audit.py`, `dfm_lfm_property_event_audit.py`, `dfm_lcl_gui_audit.py`, `delphi_oss_component_audit.py`
- `dfm_lfm_apply_form_metrics.py` for bulk form client size
- [lcl-layout-fidelity.md](lcl-layout-fidelity.md)

## References

- [lcl-components-reference.md](lcl-components-reference.md) — full LCL component fichas for any GUI screen
- [png-imagelist.md](png-imagelist.md) · [fortesreport-port.md](fortesreport-port.md) · [lcl-delphi-mapping.md](lcl-delphi-mapping.md)
- [whole-app.md](../skills/pascal-anything/whole-app.md)