# rust-anything parity (pascal-anything)

**English** · [Português (Brasil)](rust-anything-parity.pt-BR.md) · upstream [erkamyaman/rust-anything](https://github.com/erkamyaman/rust-anything) · runbook [upstream-sync-playbook.md](upstream-sync-playbook.md)

This document is the **agent-facing gap map**: what the Rust CLI does, what Pascal implements, and what stays out of scope. Refresh with:

```bash
python3 scripts/rust_anything_parity_audit.py
```

## Core loop (implemented)

| rust-anything | pascal-anything | Notes |
|---------------|-----------------|-------|
| analyze | analyze | Pascal adds Lazarus `whole-app`, Delphi ordering |
| bridge | bridge | FPC package + `port.pas`, not napi/PyO3 |
| record | record | `--sandbox`, `--twice`, `--inputs` |
| build | build | `fpc` harness, not cargo native modules |
| diff | diff | **`--sandbox`** replays harness under bubblewrap (Linux) |
| gate | gate | Layout/pitfall/coverage gaps (Pascal-specific) |
| shadow | shadow | **`--sandbox`** on original + harness |
| bench | bench | Simpler timing model (`bench.json`) |
| fuzz | fuzz | **`--sandbox`** optional |
| go | go | No `--agent` auto-port; continues bridged crate |
| enable / disable | enable / disable | Manifest flag, not source rebind blocks |
| report | report | Markdown report; no card.svg |
| log | log | `pascal/audit.jsonl` |
| rules | rules | `pascal/RULES.md` |
| doctor | doctor | fpc/lazbuild + AtomCode/Cursor MCP merge |
| setup | setup | Skill + MCP for Cursor/AtomCode |
| mcp | mcp | Subset of tools (see below) |
| skill-eval | skill-eval | CLI ↔ skill parity script |

## Recently aligned (v0.3.37+)

| rust-anything | pascal-anything | Notes |
|---------------|-----------------|-------|
| cases | **cases** | Read-only `cases.jsonl` summary (`--json`) |
| next | **next** | Suggests next step; never executes (`--json`) |
| diff `--sandbox` | **diff `--sandbox`** | Harness replay isolation (Linux bwrap) |

## MCP tools (pascal-anything)

`analyze`, `bridge`, `record`, `build`, `diff`, `shadow`, `bench`, `fuzz`, `gate`, `log`, `doctor`, `rules`, `go`, `cases`, `next`, `skill-eval`.

No MCP twins for Rust-only product commands (`obligations`, `app`, `profile`, `mutate`, …).

## Explicit SKIP (do not port)

Rust-only surface: **napi/wasm**, **Android JNI**, **obligations** product, **app** whole-CLI replay, **package** npm/PyPI layout, **profile** / **worth-it** / **projects**, **mutate** / **equiv** / **explore**, **contract**, **refresh** bindings, **clean** cargo cache, **selftest** planted bugs harness, **new** / **spec** greenfield, **drift** / **map** / **brief** / **explain** / **result** delivery, **Pro/site** plugin, per-language bridge churn, **gate --junit-from**, **gate --base** trust baseline (DEFER).

## DEFER (documented, not blocking core loop)

| Feature | Reason |
|---------|--------|
| gate JUnit export | CI adapter; add when Pascal gate `--json` consumers ask |
| gate `--base` | Git baseline trust; needs spec + audit |
| analyze `--sarif` | Planning export; low priority for Pascal ports |
| analyze `--detail` / `result` id | Large JSON delivery budget |
| MCP concurrent calls | Pascal MCP is synchronous stdio |
| record `--pin-clock` / state explore | TS/Python class semantics; Delphi uses different record paths |
| shadow drop-in module files | Pascal uses side-by-side replay in `shadow` command only |
| Whole-repo fingerprint ignores `audit.jsonl` / port map / rules (#2223) | Needs `recorded-from.json` + digest walk parity first |
| Record driver tolerates repeated same stderr exit (#3320) | Harness/recorder scripts; align when unifying record drivers |
| Browser port checker marks rounding lines (#9c8d5f08e4) | Website-only checker. Pascal documents measured FPC rounding in `pascal-lazarus-pitfalls.md`; a source-language scan stays deferred |

## Pascal-only (keep)

- `lazarus/` lift, `dfm_lfm_*` audits, FortesReport CE policy, ACBr/Horse catalogs, `pascal_lazarus_pitfall_audit.py`, LCL docs (`lcl-components-reference.md`, `lcl-greenfield-layout.md`, `lfm_responsive_layout_audit.py`).

## Upstream sync

Track `docs/upstream-rust-anything.json` `lastSeenSha`. **PORT** only items in the core loop table or this doc marked **Recently aligned**. Everything in SKIP/DEFER stays reference-only.