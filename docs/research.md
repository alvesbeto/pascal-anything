# Research notes

## rust-anything (model)

- Repo: https://github.com/erkamyaman/rust-anything
- Agent pack: https://rustanything.ai/llms.txt
- Loop: analyze → bridge → record → port → build → diff → gate
- MCP: newline-delimited JSON-RPC 2.0 over stdio (`initialize`, `tools/list`, `tools/call`, protocol `2025-06-18`)
- Skill: one unit at a time; done = `gate`; never paste recorded results into source

## Free Pascal / Lazarus

- FPC user-local tarball: SourceForge `fpc-3.2.2.x86_64-linux.tar` → `~/.local`
- **fpclazup** (headless CLI, not the fpcupdeluxe GUI):  
  https://github.com/LongDirtyAnimAlf/Reiniero-fpcup  
  Example: `--fpcURL=stable --lazURL=stable --installdir=$HOME/.local/fpclaz --fpcsplit --noconfirm`  
  Refs: [Fpcupdeluxe wiki](https://wiki.freepascal.org/Fpcupdeluxe), [pascal.chat Ansible](https://pascal.chat/wiki/Installation_on_Linux_with_Ansible)
- Or system packages: `sudo apt install lazarus` → `/usr/bin/lazbuild`

## awesome-reverse-engineer-anything (inspiration)

- Repo: https://github.com/AIshihzong/awesome-reverse-engineer-anything
- Role: curated list; rust-anything appears under **Behaviour-checked rewrites** (source available), separate from REA/AI-RE
- Portable to Pascal Anything: AGENTS one-rule + tags, CONTRIBUTING checklist, bilingual section parity validator, FAQ (REA vs rewrite), showcase evidence table, PR templates
- Skip: REA/Craft binary tooling as product features; turning this README into an awesome-list

## Delphi → Lazarus / Free Pascal

Delphi is Object Pascal, but a `.pas` tree with `.dproj` / `.dpr` / `.dfm` is not already a Lazarus port. Official material used for the source-language support:

- [Lazarus For Delphi Users](https://wiki.freepascal.org/Lazarus_For_Delphi_Users) — start from the project converter; conversions are generally one-way. Dual Delphi+Lazarus maintenance is a different goal (the wiki points at external toolkits for that).
- [Code Conversion Guide](https://wiki.freepascal.org/Code_Conversion_Guide) — `.dpr` → `.lpr`, `.dfm` → `.lfm`, `{$mode delphi}` or `{$mode objfpc}`, `Windows` → `LCLIntf` / `LCLType`, `Messages` → `LMessages`. Syntax and component property fixes stay manual.
- [Delphi Converter in Lazarus](https://wiki.freepascal.org/Delphi_Converter_in_Lazarus) — unit, project and package conversion; default unit replace `Windows` → `LCLIntf, LCLType, LMessages`; `.dfm` to text `.lfm`; unknown properties dropped. Targets: cross-platform, dual-compile, or keep the DFM.
- [LCLIntf](https://wiki.freepascal.org/Lclintf) — WinAPI-shaped helpers for a port, not a Win32 emulator.
- [Porting Delphi components to Lazarus](https://www.freepascal.org/~michael/articles/lazport1/lazport1.pdf) (Michaël Van Canneyt) — `Windows` / `Messages` are not portable; types live in `LCLType`.
- [Lazarus forum: where to start](https://forum.lazarus.freepascal.org/index.php?topic=5050.0) — the converter rewrites `uses Windows`, then the remaining RTL/LCL mismatches are fixed by building.

What this project does with that: Delphi is one more source language on the rust-anything loop. `analyze` ranks `.pas`, then `.dpk`, then `.dpr`. `bridge` still scaffolds `port.pas` (objfpc) and writes the VCL→LCL checklist into `TASK.md`. `record` compiles **non-visual** interface functions with `fpc -Mdelphi` so the cases come from the original unit. Form units (VCL `{$R *.dfm}`, `Vcl.*` / `Winapi.*`, FireMonkey `FMX.*` / `.fmx`) are not executed; FMX has no LCL twin and is rebuilt with LCL controls. `dcc32` / `dcc64` are reported by `doctor` and are not the characterization compiler, so Linux CI and a machine without Embarcadero still record the same way.

String note from the same guides: Delphi 2009+ `string` is UTF-16. FPC `{$H+}` `string` is an AnsiString, and Lazarus code treats it as UTF-8. That difference is behavior to record, not something the bridge rewrites by itself.

## Gaps closed so far

| Gap | Action |
| --- | --- |
| Lazarus without a GUI installer | apt `lazbuild` and/or `fpclazup` → `~/.local/fpclaz` |
| Skeleton-only `record` | `scripts/record_python.py` runs the real module |
| Missing MCP | `pascal-anything mcp` |
| Agent discoverability | `llms.txt` |
| README parity with upstream | Centered header, badges, agent paste + TIP, dual-license blurb, `docs/translations.md`; skip sponsors/Discord/npm/crates branding |
| Verification culture (awesome-REA) | `AGENTS.md`, `CONTRIBUTING.md`, `scripts/validate_project.py`, FAQ, showcase, PR/issue templates |
| Delphi source not detected (`.pas` looked like a finished Pascal port) | `delphi` language: project/form markers, `fpc -Mdelphi` recorder, `demo/slug-delphi` |
| Whole-app done was only a unit `gate` | `gaps.jsonl`, `record --twice`, layout audit inside `gate` (D16–D18) |
| TS/JS and Go recorders were skeletons | node recorder and a temporary Go test (D19); demos `slug-js` and `slug-go` |
| No side-by-side check after diff | `shadow`, `bench`, `fuzz` (D20). `known-diffs.jsonl` was already D10 |
| Cursor MCP was a snippet to merge by hand | `setup` writes `~/.cursor/mcp.json` and keeps other servers (D21) |
| Skill and CLI could drift | `skill-eval` (D22) |
| A passing unit could hide sibling exports | `gate` lists the original's exports and writes a `coverage` gap for each name missing from `cases.jsonl` (D23). An export list that is still `TODO` is replaced with those names. Binary inspection from REA stays out of this toolkit |
| A form next to the unit never reached `gate` | `gate` audits every `.dfm` in the unit's directory (D18). `demo/slug-delphi` keeps `welcome` as `lazarus/welcome.lfm` |
| A stale `cases.jsonl` could still match after the original dropped a function | `gate` writes an `inventory` gap for each recorded name missing from the live export list (D24). An empty list beside existing cases is unknown, not "no exports". `report` labels each export seen or unknown. Binary recon from [leanrea](https://github.com/aicodeking/leanrea) (otool, asar, disassembly) stays out of this toolkit |

## Next

Comparing a live non-Delphi window is still out of scope; a form unit keeps the `.dfm` / `.lfm` audit.

