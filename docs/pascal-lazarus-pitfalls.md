# Pascal / Lazarus pitfalls for ports

Catalog of recurring failures reported on forums, FPC wiki, GitLab/GitHub issues, and Delphi→Lazarus migrations. **pascal-anything** reduces risk with `gate` → `pitfall` gaps (`scripts/pascal_lazarus_pitfall_audit.py`), existing layout/LFM audits, and the practices below.

Research is **sampled** (not an exhaustive crawl). Sources are cited so you can dig deeper.

## Runtime and linking

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **LFM class not registered** (`EClassNotFound`) | `Class "TToolButton" not found` at form create | Every `.lfm` child needs a field on the form class; pull toolbox units into `.lpr` `uses` ([LFM field audit](../scripts/lfm_field_audit.py)). Wrong **case** in `.lfm` (`TDatasource` vs `TDataSource`) breaks FPC 3.2+ ([forum #61181](https://forum.lazarus.freepascal.org/index.php/topic,61181.0.html)) — `pitfall` / `lfm_class_case`. |
| **Smart linking drops units** | Missing class at runtime though compile succeeded | Reference types from `.lpr` or a central `uses`; do not rely on dead code elimination with unreferenced form fields. |
| **Missing `{$R *.res}` on Windows** | No icon/version manifest, odd Win32 behavior | `validate_lazarus_lpr.py` → `windows_res_linked` ([windows-lazarus-manifest.md](windows-lazarus-manifest.md)). |

## Strings, encoding, Delphi Unicode ports

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **`{$H-}` / ShortString** | Truncation, odd comparisons vs Delphi Unicode | Use `{$mode objfpc}{$H+}`; `pitfall` → `h_minus`. |
| **`{$codepage UTF8}` / `UTF8Encode`** | Deprecated patterns, double conversion | UTF-8 **source files** + `String`; [Better Unicode](https://wiki.freepascal.org/Better_Unicode_support). `pitfall` → `codepage_utf8`, `utf8encode`. |
| **AnsiString in ported UI** | Mojibake on Linux | Prefer `String`; `pitfall` → `explicit_ansistring` (heuristic). |
| **Wrong file encoding** | Compiler or IDE garbles literals | Save `.pas` as UTF-8; doctor/IDE defaults; avoid Latin-1 literals in cross-platform ports. |

## GTK / Linux desktop

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **ibus / IME duplicate input** | Each key appears twice | `GTK_IM_MODULE=ibus` or `fcitx` consistently; see [GTK IME notes](https://wiki.lazarus.freepascal.org/GTK2_Interface#IME). Optional launcher: [templates/lazarus/run-linux.sh](../templates/lazarus/run-linux.sh). |
| **Global menu / overlay** | Broken menus on Ubuntu | `UBUNTU_MENUPROXY=0` when debugging menu issues. |
| **`Application.Scaled := True`** | DPI mismatch vs Delphi 96 PPI | Prefer `False` + explicit metrics ([lcl-layout-fidelity.md](lcl-layout-fidelity.md)); `pitfall` → `application_scaled`. |
| **DBNavigator.Flat, DBCtrlGrid heights** | Layout drift vs VCL | Follow layout fidelity doc; run `dfm_lfm_layout_audit.py`. |

## Threading and servers (Horse / HTTP)

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **No `cthreads` on Unix** | `cannot load library "libpthread"` / AV in threaded server | `cthreads` in `uses` under `{$IFDEF UNIX}` in `.lpr`; `pitfall` → `missing_cthreads`. See [Horse on Linux](https://github.com/HashLoad/horse) and [cthreads wiki](https://wiki.freepascal.org/CThreads). |
| **UI thread blocking** | Frozen LCL form | Keep DB/HTTP work off the main thread; use `TThread.Queue` / `Synchronize` correctly. |

## Data access and SQL

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **SQL string concatenation** | Injection, locale bugs | `Params` / `ParamByName`; `pitfall` → `sql_concat` (heuristic). |
| **Global `TFDConnection` on forms** | Leaks, lifetime races | Data modules or explicit ownership; prefer ACBr/catalog patterns ([acbr-components.md](acbr-components.md)). |

## Reports (FortesReport CE only)

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **LazReport / QuickReport stack** | Wrong preview, non-parity with Delphi RLReport | Use [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) (`frce`, `TRLReport`, `.fr3`); `pitfall` → `lazreport_stack`. |
| **Missing `frce` in `.lpi`** | Compile errors on `RLReport` | Add `frce` + `Printer4Lazarus` to `RequiredPackages`; `pitfall` → `fortes_lpi_missing`. See [fortesreport-ce-reference.md](fortesreport-ce-reference.md). |

## Memory and interfaces

| Problem | Typical symptom | Prevention |
| --- | --- | --- |
| **Interface refcount leaks** | Growing heap, `TComponent` cycles | Follow [Interfaces and reference counting](https://wiki.freepascal.org/Interfaces); break cycles with `:= nil` on form destroy. |
| **Event handlers capturing freed objects** | AV after close | Detach handlers in `OnDestroy`; avoid dangling `TNotifyEvent`. |

## Rounding and money (manual; `gate` catches mismatches)

Measured on Free Pascal 3.2.2, Linux, `{$mode objfpc}` and `{$mode delphi}`. A `Double` cannot hold `1.005` (stored value `1.0049999999999999`). The same decimal literal still formats as `Extended`.

| Call | Result for the price `1.005` |
| --- | --- |
| `Format('%.2f', [1.005])` literal | `1.01` |
| `D: Double; D := 1.005; Format('%.2f', [D])` | `1.00` |
| `FormatFloat('0.00', D)` | `1.00` |
| `FloatToStrF(D, ffFixed, 15, 2)` | `1.01` |
| `SimpleRoundTo(D, -2)` | `1.00` |
| `Round(2.5)`, `Round(3.5)`, `Round(-2.5)` | `2`, `4`, `-2` (half to even) |
| `Round(0.125 * 100) / 100` | `0.12` |

`0.125` is exact in binary, and `Format('%.2f', [0.125])` prints `0.13`. Python `format(0.125, '.2f')` prints `0.12`. JavaScript `toFixed(2)` prints `0.13` for `0.125` and `1.00` for `1.005`; `Intl.NumberFormat` with two fraction digits prints `1.01` for `1.005`.

Record the original on `0.125`, `1.005`, `1.115`, and `4.015`. Match the recorded answers. Keep money in `Currency` or integer cents when the original does. `gate` fails while a recorded price still differs.

## Layout and UI fidelity (existing gate checks)

- **`layout`**: `dfm_lfm_layout_audit.py` per `.dfm` beside the unit.
- **`ui_action`**: `source_ui_action_audit.py` when `lazarus/` exists without Delphi `.dfm` parity path.
- **`lfm_field` / smart linking**: folded into `pitfall` when auditing `lazarus/`.

## Agent workflow

1. Read [pitfalls-lazarus.md](../skills/pascal-anything/pitfalls-lazarus.md).
2. After GUI lift, run `python3 scripts/pascal_lazarus_pitfall_audit.py <repo> --lazarus <repo>/lazarus`.
3. `pascal-anything gate <crate>` — fix or accept `pitfall` rows in `known-diffs.jsonl` with a explicit `reason` (only for intentional legacy behavior).

## Automated `pitfall` differs keys

| `differs` | Meaning |
| --- | --- |
| `h_minus` | `{$H-}` enabled |
| `delphi_mode_strings` | `{$mode delphi}` without `{$H+}` in `lazarus/` |
| `codepage_utf8` | `{$codepage UTF8}` present |
| `utf8encode` | `UTF8Encode(` used |
| `explicit_ansistring` | `AnsiString` in non-Delphi-mode unit |
| `sql_concat` | suspicious SQL text concatenation |
| `lfm_class_case` | wrong registered class name in `.lfm` |
| `missing_cthreads` | threaded/Horse `.lpr` without `cthreads` on Unix |
| `application_scaled` | `Application.Scaled := True` |
| `lfm_field` | `.lfm` object missing on form class |
| `lfm_responsive` | greenfield layout risk (list+edits siblings, dual `akRight`, flat panel, bounds) — [lcl-greenfield-layout.md](lcl-greenfield-layout.md) |