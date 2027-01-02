# SDD — Pascal Anything

## Spec

CLI + agent skills to migrate any codebase to Free Pascal/Lazarus with behavioral checks (`record` / `diff` / `gate`), following the rust-anything loop.

## Decisions

| ID | Decision | Why |
| --- | --- | --- |
| D1 | CLI implemented in Free Pascal | The destination stack is the toolkit itself |
| D2 | Bridge = FPC package + harness, not full auto-FFI in v0.1 | Delivers a verifiable loop; language parsers grow later |
| D3 | Skill/plugin for agents (Cursor, Claude, …) | Same distribution model as the original |
| D4 | FPC under `~/.local` without root | Installable without sudo; Lazarus IDE optional via apt/fpclazup |
| D5 | English as project language; `README.pt-BR.md` for Brazilian Portuguese | Shared engineering language; local docs stay reachable |
| D6 | First-class Windows / Linux / macOS | Same CLI surface; OS-specific build scripts + CI matrix |
| D7 | Evidence-first docs (awesome-REA patterns) | Gate claims need evidence; EN/PT README parity validated in CI |
| D8 | Official Lazarus/FPC stack first | Ports use RTL/FCL, LCL, then CCR/maintained frameworks — not ad-hoc UI toolkits ([docs/stack.md](stack.md)) |
| D28 | Horse for HTTP backends | `analyze` classifies `app_kind` and sets `pascal-horse-backend` when API signals dominate; agents load `backend-horse.md`, pick Boss middleware from `horse-ecosystem.json` (Lazarus-first), MVC without Horse in services ([docs/horse-backend.md](horse-backend.md)) |
| D29 | ACBr reuse (trunk2) | `analyze` adds `acbr` block with suggested Lazarus packages from keyword scan; agents load `acbr-reuse.md` and `acbr-ecosystem.json`; no hand-rolled NF-e/SPED/CNAB when catalogued ([docs/acbr-components.md](acbr-components.md)) |
| D30 | Pascal/Lazarus pitfalls gate | `gate` runs `pascal_lazarus_pitfall_audit.py` → `pitfall` gaps (UTF-8/String mode, LFM class case, cthreads, scaled app, SQL concat heuristics, LFM fields); agents load `pitfalls-lazarus.md` and [docs/pascal-lazarus-pitfalls.md](pascal-lazarus-pitfalls.md) |
| D9 | Canonical LCL GUI patterns (Issue #1) | Require native `TMainMenu` (`TForm.Menu`), strict preservation of cascaded submenus, `TActionList` integration, native `TStatusBar` with panels, and `TPopupMenu` over ad-hoc glue code |
| D10 | End-state modeling & reviewer report | Explicitly record port end state (`replace`, `bindings`, `scaffold`), list intended differences from `known-diffs.jsonl` and kept exports in `REPORT.md`, and track known diffs in gate |
| D11 | Python recorder parameter & Path fidelity | Record `pathlib.Path` as path strings and preserve required parameters (including `T | None`) without omitting required arguments, while honoring parameter defaults |
| D12 | Secret refusal in record & cases.jsonl | Refuse to leave secrets from environment variables (SECRET, TOKEN, PASSWORD, etc., >= 8 chars) in cases.jsonl; fail and remove/empty file without leaking values |
| D13 | Sandboxed recording & audit logging | Run original code with bubblewrap (Linux) or sandbox-exec (macOS) via `record --sandbox` (no network, FS isolation); record append-only production audit trail in `pascal/audit.jsonl` via `gate`, `enable`, `disable` and query with `pascal-anything log` |
| D14 | Delphi is a source language | Detect `.dproj`/`.dpr`/`.dpk`/`.dfm`/`.fmx` (and VCL/FMX/WinAPI units) as Delphi, not as an existing Lazarus port. Same loop: bridge `port.pas`, characterize non-visual functions with `fpc -Mdelphi`, map VCL onto LCL. The Lazarus IDE converter does not replace `gate`. |
| D15 | Machine-readable verdicts and failures | `doctor --json` returns an `ok` verdict plus every check, and a usage error under `--json` prints `pascal-anything/error@1` on stdout naming the missing arguments; agents never have to parse stderr or the help text |
| D16 | Open gap ledger beside known diffs | `gaps.jsonl` lists what still does not match (`check`, `differs`, `evidence`). `report` prints the open rows. A crate is done only when `gate` passes and no row is left open. An accepted difference stays in `known-diffs.jsonl` as `{"check","differs","reason"}` and drops off the open list. That row does not accept a behavior mismatch; a behavior acceptance still names `fn` |
| D17 | Two captures, compare what stayed still | `record --twice` runs the original twice, keeps the first capture in `cases.jsonl`, and writes each field that moved to `gaps.jsonl` (`check` = `stability`). `diff` requires equality everywhere else and skips the moved fields |
| D18 | Layout audit is a gate check on a form | `gate` runs `dfm_lfm_layout_audit.py` for every `.dfm` beside the bridged unit and writes each miss as a `layout` gap. A missing `.lfm` is itself a gap |
| D19 | TypeScript/JavaScript and Go recorders | `record` runs exported JS/TS functions with node, and exported Go functions through a temporary `go test` that is deleted afterwards. Both write `cases.jsonl` the same way Python and Delphi already do |
| D20 | shadow, bench and fuzz sit beside diff | `shadow` reruns the original and the harness and writes mismatches to `gaps.jsonl` (`check` = `shadow`). `fuzz` does that for fresh inputs (`check` = `fuzz`). `bench` times both and writes `bench.json`. `gate` stays the done bar |
| D21 | setup merges the Cursor MCP entry and Cursor skills | `setup` adds or updates the `pascal-anything` server in `~/.cursor/mcp.json`, installs the workflow skill under `~/.cursor/skills/pascal-anything` (`SKILL.md`, `whole-app.md`), and keeps the same bundle in `~/.agents/skills`. Invalid `mcp.json` is left unchanged |
| D22 | skill-eval checks the skill against the CLI | `skill-eval` fails when one of the loop commands is missing from `pascal-anything --help` or from `skills/pascal-anything/SKILL.md` |
| D23 | Unrecorded exports stay open | `gate` asks the original recorder to list exports. Each name absent from `cases.jsonl` is a `coverage` gap, including a Go function whose signature the recorder cannot call. When every manifest export is still `TODO`, `gate` replaces that list with the names it listed and leaves a hand-filled list alone. A real omission is accepted in `known-diffs.jsonl` with `check`, `differs` and `reason` |
| D24 | Diff the export inventory before trusting cases | `gate` writes an `inventory` gap for each `cases.jsonl` name the original no longer exports, so a stale recording cannot pass as current behavior. An empty export list beside existing cases is one gap: the surface is unknown, not empty. `report` marks each export seen or unknown. Re-record; do not edit cases to drop a name |
| D25 | Whole-app Lazarus GUI hygiene | When `lazarus/` exists, `gate` runs `validate_lazarus_lpr.py` (`windows_res_linked`) and, for non-Delphi or `.dfm`-less trees, `source_ui_action_audit.py` (`ui_action`). Templates and docs: `windows-lazarus-manifest`, `ui-event-fidelity`, `demo/magnet-py`, `demo/whole-app-lazarus` |
| D26 | Agent design playbook | Agents follow the Pascal/Lazarus rules in `skills/pascal-anything/SKILL.md` and open `docs/playbook/` (OKF v0.2) only when a trigger fires. Dispositions for the public Refactoring Guru catalogs are in `spec/SPEC-agent-playbook.md`. Patterns marked leave-unused are not generated. Structural cleanup waits until `gate` is green |
| D27 | A gated unit is not a candidate | `analyze` reads `pascal/*/pascal-anything.json` and marks each source unit `candidate`, `bridged`, or `gated`. `gated` means `gate_passed` and no open row in `gaps.jsonl`. `go` skips `gated` units and continues a `bridged` crate without replacing `port.pas` or `cases.jsonl`. `lazarus/` is the lift and is not listed as source |


## Status

- v0.1.0: base CLI + slug demo (gate pass)
- v0.2.0: real Python `record`, MCP stdio, `llms.txt`, research notes, Lazarus via apt/fpclazup
- v0.2.1: English-first docs/CLI; PT-BR README cross-link
- v0.3.0: cross-platform paths/executables, `build.ps1`, GitHub Actions on Ubuntu/macOS/Windows
- v0.3.1: AGENTS/CONTRIBUTING/FAQ/showcase, `validate_project.py` in CI; awesome-REA tracker
- v0.3.2: stack preference — official Lazarus/FCL/LCL (+ CCR/frameworks); `docs/stack.md`
- v0.3.3: upstream sync — LF line endings via `.gitattributes`, singular/plural CLI count formatting (diff, gate, record, report), report terminology fix
- v0.3.4: canonical LCL GUI patterns — TMainMenu form binding, nested cascaded submenu hierarchy preservation, TActionList wiring, TStatusBar panels, TPopupMenu control binding (Issue #1)
- v0.3.5: port end-state option (`--end-state replace|bindings|scaffold`), reviewer `REPORT.md` with intended differences and kept exports, `known-diffs.jsonl` behavior matching and gate tracking
- v0.3.6: Python recorder parity — bridge `pathlib.Path` as path strings and preserve required Python parameters (including `T | None`) without omitting required positional args
- v0.3.7: secret refusal in record (never commit env secrets to cases.jsonl), MCP initialize instructions naming all 10 supported languages
- v0.3.8: sandboxed recording via bubblewrap/sandbox-exec (`record --sandbox`), append-only audit log in `pascal/audit.jsonl` (`gate`/`enable`/`disable`) + `pascal-anything log` command, doctor sandbox checks, Swift language detection
- v0.3.9: upstream sync — singular count formatting for 1 recorded case in gate/log, directory validation on rules command, OpenCode in setup instructions and docs, MCP inputs schema documentation for kwargs/files/remove
- v0.3.10: upstream sync — setup.cfg detection in DetectLang for Python projects, enforce object kwargs in record --inputs with execution support, class/constructor secret scanning in record characterization
- v0.3.11: upstream sync — strip UTF-8 BOM in ReadTextFile and LoadJsonl (#954, #959), check root directory existence reporting 'no folder' in analyze/bridge/go/log (#966), detect C# (.csproj/.sln/.slnx/Directory.Build.props) and C source files in DetectLang (#952)
- v0.3.12: upstream sync — refuse workload root pointing to file in analyze/bridge/go reporting '<path> is a file; `<command>` takes the folder of the repository' (#985), strict MCP argument validation rejecting invalid string, boolean and array types with '`<key>` must be a ...' (#970, #972), singular unit formatting in audit log lift summary (#973)
- v0.3.13: upstream sync — include repository folder in rules hints via CliRootArg/ShellQuote (#986), validate rules root refusing files with '<path> is a file; `rules` takes the folder of the repository', support project-specific port rules in pascal/RULES.md with --add and MCP integration
- v0.3.14: upstream sync — classify invalid MCP argument types and values (kind, end_state, lang, timeout) as invalid_arguments with retryable: false (#988), check diff's float_tolerance before build or replay with early refusal (#998), and add --float-tolerance support to CLI and JSON tolerance comparison
- v0.3.15: upstream sync — say 'pascal-anything is already set up' and suppress restart hint when setup changes nothing (#1001), report '<crate> was already on/off; nothing changed' and record 'switched on/off (it was already on/off)' in audit log when enable/disable changes nothing (#1002)
- v0.3.16: upstream sync — read a hand-written port rule whole in `rules`/`--add` (indented continuation lines, `* ` bullets, collapsed whitespace) (#1225), refuse a `known-diffs.jsonl` that is not UTF-8 by name before diff/gate (#1221), answer MCP `initialize` with the client's protocolVersion only when it is supported (#1215), and quote paths in suggested commands (#1178)
- v0.3.17: Delphi source language — detect Delphi projects and VCL/FMX units, bridge them on the same loop, characterize non-visual interface functions with `fpc -Mdelphi` (`demo/slug-delphi`)
- v0.3.19: upstream sync — `doctor --json` reports an `ok` verdict with every check and names the required tools that failed (#1281), usage errors print as error JSON on stdout under `--json` (#1369), and every crate command names a missing folder or `pascal-anything.json` once (#1361)
- v0.3.20: upstream sync — usage errors name the missing required arguments (`bridge` names `<root>` / `<unit>`, #1459), and gate/enable guidance names the full `src/port.pas` path and the crate path for the retry command (#1487)
- v0.3.21: upstream sync — MCP failures use their own codes for a missing folder or file (`not_found`) and for remaining case mismatches (`cases_mismatch`, next names `pascal-anything diff <crate>`) (#1513, #1510), refused argument combinations stay `invalid_arguments` (#1516), and out-of-range `timeout` / `float_tolerance` name the JSON argument and the value as singular "must be at least 1, not 0" (#1520); MCP `bridge` names missing arguments like the CLI (#1459)
- v0.3.22: upstream sync — MCP names `not_bridged` when `bridge` never made the crate folder or its `pascal-anything.json`, with `pascal-anything bridge <root> <unit>` as the next step (#1561); a missing `cases.jsonl` stays `no_recording` even when the combined error text carries the CLI's `run record first` line, and it never overrides the missing-folder hint (#1631, #1645); `build_failed` says to fix the compiler errors in the message before rebuilding (#1552)
- v0.3.23: open `gaps.jsonl` (D16), `record --twice` stability (D17), layout audit inside `gate` for a form unit (D18)
- v0.3.24: TypeScript/JavaScript and Go recorders (D19), `shadow` / `bench` / `fuzz` (D20), Cursor `mcp.json` merge (D21), `skill-eval` (D22)
- v0.3.25: unrecorded exports are `coverage` gaps inside `gate` (D23)
- v0.3.26: `gate` audits every `.dfm` beside the unit (D18) and replaces an all-`TODO` export list with the listed names (D23)
- v0.3.27: `gate` flags a recorded name the original no longer exports, and `report` marks each export seen or unknown (D24). A `check`/`differs` acceptance does not close a behavior mismatch (D16)
- v0.3.28: upstream sync — `setup` installs the workflow skill for Cursor in `~/.cursor/skills/pascal-anything`, inspired by rust-anything #2132; MCP merge unchanged (D21)
- v0.3.29: upstream sync — audit `log` prints `1/1 check` for a single gate check (#2142); `Which` resolves relative `PATH` directories like `spawn` (#2139)
- v0.3.30: upstream sync — `rules` reads `RULES.md` saved with a byte-order mark or as UTF-16 (#2258); missing `cases.jsonl` names the crate path and MCP classifies the message as `no_recording` (#2209, #2252)
- Playbook: OKF catalog in `docs/playbook/`, policy in the skill (D26). No CLI version bump
- `analyze` / `go` keep a gated unit (D27). `scripts/check_port_status.py` covers the slug demos and a fresh bridged crate

- v0.3.35: Pascal/Lazarus pitfalls — `pitfall` gate audit, docs `pascal-lazarus-pitfalls`, skill `pitfalls-lazarus.md`, `templates/lazarus/run-linux.sh` (D30).
- v0.3.34: ACBr trunk2 reuse — `acbr` analyze block, `acbr-ecosystem.json`, `acbr-reuse.md`, `sync_acbr_ecosystem.py` (D29).
- v0.3.33: Horse backend — `DetectAppKind`, `pascal-horse-backend` target, `docs/horse-ecosystem.json`, `backend-horse.md`, `templates/horse/app.lpr`, `sync_horse_ecosystem.py` (D28).
- v0.3.32: fix FPC 3.2.2 build — `ArgActivatesLoosening` uses `jtNumber`/`AsFloat` (not `jtInt64`/`AsExtended`) so CI and local `fpc` compile.
- v0.3.37: rust-anything parity — **PORT** `cases`, `next`, `diff`/`shadow`/`fuzz` `--sandbox` (Linux bwrap); docs [rust-anything-parity.md](rust-anything-parity.md) + `rust_anything_parity_audit.py`
- v0.3.36: upstream sync — **PORT** AtomCode in `setup` and `doctor` (#c69c012): merge `~/.atomcode/mcp.json` (`servers` or `mcpServers`, not both; clear `disabled`), skill under `~/.atomcode/skills`. **SKIP** bulk 81 commits (Pro/plugin/site, per-language bridge). awesome-rea #72 list SKIP. morluto/rea history reset → HEAD tracked.
- Upstream sync 2026-12-27: rust-anything 54160af..2cf22c78 (418, v6.4.1) — **SKIP** language bridges/obligations/releases; **DEFER** `diff --sandbox`. morluto/rea +200 SKIP. awesome-rea unchanged. No CLI bump.
- v0.3.38: greenfield LCL layout — `docs/lcl-greenfield-layout.md`, `scripts/lfm_responsive_layout_audit.py` wired into `pascal_lazarus_pitfall_audit.py` (`lfm_responsive`); skills/docs updated (avoids lista+form sobreposição em apps portados).
- Upstream sync 2026-12-30 18:15: rust-anything 8e9283db..ebd2b283 (102) — **PORT 0**; whole-app/per-language/obligations/Pro **SKIP**. **DEFER** recording fingerprint excludes toolkit-written files (#2223) and record driver repeated same-exit heuristic (#3320) until Pascal `recorded-from` parity lands. morluto/rea 27275019..ec47190d (81) **SKIP**.
- Upstream sync 2026-12-30: rust-anything 26cadcd..8e9283db (214) — **PORT 0**; per-language/app/fresh-missing/obligations churn **SKIP** (BOM/setup/cases already via `StripBOM`/`ReadTextFile`). morluto/rea dc41725..27275019 (240) **SKIP**. No CLI bump.
- Upstream sync 2026-12-31 18:15: rust-anything 7b1be093..ce892587 (3) — **PORT** measured FPC rounding notes from the rust-anything price-rounding article and port-checker marks (#9c8d5f08e4); **SKIP** sponsor README and rewritten-in-Rust showcase list. **DEFER** browser port-checker twin. REA unchanged. awesome-rea #77 list-only **SKIP**. No CLI bump.
- Upstream sync 2027-01-01 18:15: rust-anything 73eee8bed5..4a2622a670 (65) — **PORT** LICENSE-MIT year 2026-2027 (#136cc330f5). **SKIP** company pack, lift/wrapper, JS whole-app servers, per-language shadow/bridge/AST, HTTP flow, card caveats, PII TOML. Replay JSON BOM already via `ReadTextFile`/`StripBOM`. REA and awesome-rea unchanged. No CLI bump.
- Upstream sync 2027-01-02 10:15: rust-anything 4a2622a670..ee81e047ff (1) — **PORT 0**; website Pro copy, blog Decimal wording, llms.txt link, npm bumps **SKIP**. REA unchanged at ec47190d. No CLI bump.
- Upstream sync 2027-01-01 10:15: rust-anything ce892587..73eee8bed5 (9) — **PORT 0**; README/site/evals/Blood/Pro/sponsors **SKIP**. REA unchanged at ec47190d. No CLI bump.
- Upstream sync 2026-12-31: rust-anything ebd2b283..7b1be093 (50) — **PORT** whole-app skill “How to check a change” (rust #1a041fbace); **DEFER** gate `port_build` whole-app replay (#10aa4cba77). REA unchanged. No CLI bump.
- v0.3.31: upstream sync (rust-anything c0f1d52..54160af, 1186 commits) — **PORT** security parity from #c3276c2: MCP refuses `force`, `accept_*` and `allow_large_tolerance` unless `mcp --allow-loosening`, caps JSON-RPC request lines at 32 MiB, bounded `--float-tolerance` above 1e-6 with `--allow-large-tolerance`, bridge `--out` must stay inside the repo, `SECURITY.md`. **SKIP** bulk: v6.4.0 site/Pro/Neon sponsors, per-language bridge fixes, obligations/cases product, gate JUnit/base/replay-process (no Pascal twin yet). **DEFER** rust gate JUnit export, gate `--base`, MCP concurrent call ceiling (stdio server is synchronous). morluto/rea: unchanged at 495a427. awesome-rea: SKIP list-only #71 WorldsAdrift.NET.
- OpenBot routine `pascal-anything-upstream-sync`: cron `15 10,18 * * *` (America/Sao_Paulo), thread; runbook `docs/upstream-sync-playbook.md` (**Pascal-first** mandatory); trackers `docs/upstream-rust-anything.json`, `docs/upstream-morluto-rea.json`, `docs/upstream-awesome-rea.json`

