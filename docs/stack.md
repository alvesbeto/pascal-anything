# Preferred Pascal / Lazarus stack

**English** · [Português (Brasil)](stack.pt-BR.md) · [Back to README](../README.md)

When porting with Pascal Anything, **prefer the official Lazarus / Free Pascal ecosystem** before inventing custom UI or reinventing libraries.

## Open source and free-first

**Default for every component or library decision:**

1. **Open source** (source available, license allows use in this workflow — RTL/FCL/LCL, LGPL/LGPL-with-linking-exception CCR packages, MIT/BSD/Apache where applicable).
2. If no matching OSS component exists, **free-as-in-no-cost** maintained FPC/Lazarus packages still count (same ecosystem rules below).
3. **Do not** port to or require **commercial / proprietary** Delphi stacks (TMS `Adv*`, DevExpress `cx*`/`dx*`, DevExpress skins, vendor ribbons that need a paid runtime) unless the user explicitly supplies a license and asks for that product.
4. **Do not** approximate a proprietary control with unrelated LCL widgets when a **free OSS equivalent** exists (e.g. Delphi `TAdvToolBarPager` → CCR **SpkToolbar**, not `TPageControl` tabs).
5. Document vendored `.lpk` paths, licenses, and any visual `known-diffs.jsonl` when the free replacement is not pixel-identical.

## Order of preference

1. **RTL / FCL** — Free Pascal run-time and free-component library (`Classes`, `SysUtils`, `Generics.*`, `fpjson`, `fphttpclient`, `sqldb`, …).
2. **Official Lazarus LCL** — forms, frames, standard and common controls shipped with Lazarus (`StdCtrls`, `ExtCtrls`, `ComCtrls`, `Dialogs`, `Menus`, `Graphics`, `Controls`, …). Build with `lazbuild` when the unit needs LCL.
3. **Lazarus CCR / maintained packages** — components and packages from the [Lazarus Code and Component Repository](https://wiki.lazarus.freepascal.org/Lazarus_CCR) or other well-known, maintained Lazarus/FPC packages when LCL alone is not enough (charts, grids extras, networking helpers, etc.).
4. **Relevant domain frameworks** — established FPC/Lazarus frameworks that match the original app’s domain (for example database layers or REST routers). **Reporting:** always [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) (`frce`); never LazReport/QuickReport as the target stack — [fortesreport-ce-reference.md](fortesreport-ce-reference.md).
   - **HTTP/REST APIs and microservices:** [HashLoad Horse](https://github.com/HashLoad/horse) on FPC/Lazarus — see [horse-backend.md](horse-backend.md), skill `skills/pascal-anything/backend-horse.md`, catalog `horse-ecosystem.json`. Use when `pascal-anything analyze` sets `target` to `pascal-horse-backend`.
   - **Brazilian fiscal, banking, TEF, PIX, SPED, SAT:** [Projeto ACBr](https://projetoacbr.com.br/) trunk2 (`https://svn.code.sf.net/p/acbr/code/trunk2`) — [acbr-components.md](acbr-components.md), skill `acbr-reuse.md`, catalog `acbr-ecosystem.json`. Use when `analyze` sets `acbr.recommended`.
5. **Thin FFI / external process** — only when a dependency cannot be replaced reasonably; keep the boundary small and gate-tested.

## Blocking TCP/UDP (Synapse and friends)

Ports from download managers, agents, or legacy Delphi often `uses blcksock` / `ssockets` (Synapse). Lazarus does not infer those units from `uses` alone — add **search paths** or install the Synapse package and list it in the `.lpi` (`RequiredPackages` / `OtherUnitFiles`).

- Heuristic check: `python3 scripts/validate_lazarus_lpi.py lazarus/` (warnings only).
- Prefer **FCL** (`fphttpclient`, `ssockets` via Synapse only when you need blocking UDP/TCP exactly as the original).

## Rules for agents

- CLI / library ports: stay on **FPC + FCL**; do not pull LCL unless the unit is UI.
- GUI ports: use **LCL components** (and official packages) rather than custom-drawn widgets or foreign GUI toolkits.
- Do not introduce Electron, Qt-via-non-LCL bindings, or ad-hoc UI frameworks unless the user explicitly asks.
- Keep business logic in non-visual units so `harness` / `gate` stay usable.
- Document any third-party `.lpk` in the crate `TASK.md` and in the migration plan.

## From Delphi (VCL / FireMonkey)

Delphi code is a source, not the port. Rewrite it into this stack:

- RTL units lose the `System.` prefix (`System.SysUtils` → `SysUtils`).
- `Winapi.Windows` / `Windows` → `LCLIntf`, `LCLType`, `LMessages`. `Winapi.Messages` / `Messages` → `LMessages`. These units ease a port; they are not a Win32 emulator.
- `Vcl.*` forms and controls → the LCL units with the same short names (`Forms`, `StdCtrls`, `ComCtrls`, …), expressed as `.lfm` rather than `.dfm`. Every streamed child needs a matching field on the form class (FPC smart-linking); run `scripts/lfm_field_audit.py` on the Lazarus tree.
- Delphi DBX / `TClientDataSet` / FireDAC → FPC **SQLDB** (`TIBConnection`, `TSQLTransaction`, `TSQLQuery`). Set `TSQLConnection.Transaction` on the connection, wire each query’s `Transaction`, and start a transaction before opening datasets (avoids *Transaction of connection not set*).
- FireMonkey (`FMX.*`, `.fmx`) has no LCL twin. Rebuild the UI with LCL controls.
- Business logic stays in non-visual units so `record` can characterize it with `fpc -Mdelphi` and `gate` can replay it.

Follow the canonical LCL guidelines below for menus, actions and status bars. Detailed Delphi→LCL tables, properties, and events: [lcl-delphi-mapping.md](lcl-delphi-mapping.md). **Per-component when/how, properties, events, and GTK notes:** [lcl-components-reference.md](lcl-components-reference.md). Background: [research notes](research.md).

## From any language (desktop GUI)

Delphi is one common source, not the only one. When the original is Java, C#, Python, Rust, PHP, etc., still **record behaviour** and **rewrite the UI in LCL** using the same stack order above. Use [lazarus-gui-patterns.md](lazarus-gui-patterns.md) for assets (`pa_png_imagelist.pas`, optional `app_assets.pas`), reporting (FortesReport CE), and layout audits. Delphi-only helpers (`extract_dfm_*.py`) apply when `.dfm` exists; other stacks export PNG/ICO assets into `lazarus/assets/` by their own means.

## Canonical LCL GUI guidelines

When porting or generating graphical interfaces with Lazarus LCL:

1. **Native `TMainMenu` bound to Form**:
   Whenever a form defines a main menu, bind `TForm.Menu := MainMenu` in the `.lfm` and form declaration. This ensures native desktop menu bar integration across operating systems (macOS global menu bar, Windows native menus, Linux GTK/Qt).
2. **Preserve Complete Menu Hierarchies and Cascaded Submenus**:
   Never flatten menu trees into a single level. Strictly preserve nested submenus (e.g., `Query -> Explain -> Visual Explain`, `View -> Panels`, `Database -> Engineering -> Reverse Engineer`) by nesting child `TMenuItem` components with their respective separators (`Caption = '-'`). Never emit empty top-level menus (e.g., an `Edit` menu with no actions) or truncated menus.
3. **Centralized `TActionList` (`TAction`)**:
   For commands shared between main menus, cascaded submenus, context menus (`TPopupMenu`), toolbars (`TToolBar`), and keyboard shortcuts (`ShortCut`), create actions in a `TActionList`. Bind each functional menu item or tool button directly via `Action := act...` so captions, enabled/checked states, and shortcuts synchronize automatically. Avoid manual glue code between toolbar clicks and menu events.
4. **Native Status Bar (`TStatusBar`)**:
   Use `TStatusBar` with dedicated `TStatusPanels` for window footers and status reporting instead of ad-hoc panels (`TPanel`) or loose labels.
5. **Native Context Menus (`TPopupMenu`)**:
   Assign native `TPopupMenu` instances directly to the `PopupMenu` property of interactive controls (`TTreeView`, `TPageControl`, `TStringGrid`, etc.), preserving all context submenu hierarchies.
6. **Official Canonical Controls**:
   Prioritize standard LCL/FCL components (`TSynEdit`, `TSplitter`, `TPageControl`, `TCheckListBox`, `FPCUnit`) over ad-hoc custom widgets.

## References

- [Lazarus IDE](https://www.lazarus-ide.org/)
- [Free Pascal](https://www.freepascal.org/)
- [Lazarus Wiki — Components and Code](https://wiki.lazarus.freepascal.org/)
