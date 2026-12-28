<p align="center">
  <img src="docs/assets/logo.svg" width="140" height="140" alt="Pascal Anything">
</p>

<h1 align="center">Pascal Anything</h1>

<p align="center">
<a href="https://github.com/alvesbeto/pascal-anything/stargazers"><img src="https://img.shields.io/github/stars/alvesbeto/pascal-anything?style=flat&colorA=111111&colorB=005A9C&label=stars" alt="GitHub stars"></a>
<a href="#license"><img src="https://img.shields.io/badge/license-MIT%20OR%20Apache--2.0-111111?style=flat&colorA=111111&colorB=005A9C" alt="MIT or Apache-2.0 license"></a>
<a href="https://www.freepascal.org/"><img src="https://img.shields.io/badge/Free%20Pascal-3.2%2B-111111?style=flat&colorA=111111&colorB=005A9C" alt="Free Pascal 3.2+"></a>
<a href="https://www.lazarus-ide.org/"><img src="https://img.shields.io/badge/Lazarus-optional-111111?style=flat&colorA=111111&colorB=005A9C" alt="Lazarus optional"></a>
</p>

<p align="center">
Rewrite your app in Free Pascal / Lazarus, and prove it still behaves the same.
</p>

<p align="center">
<b>Docs:</b> <a href="docs/how-it-works.md">how it works</a> · <a href="docs/stack.md">stack</a> · <a href="docs/faq.md">FAQ</a> · <a href="docs/showcase.md">showcase</a> · <a href="docs/SDD.md">SDD</a> · <a href="llms.txt">llms.txt</a> · <a href="CONTRIBUTING.md">contributing</a>

</p>


<p align="center"><a href="docs/translations.md">🌐 Other languages</a> · <a href="README.pt-BR.md">Português (Brasil)</a></p>

<p align="center"><sub>Conceptual counterpart of <a href="https://github.com/erkamyaman/rust-anything">rust-anything</a> — same verified loop, Pascal/Lazarus target. Not affiliated.</sub></p>

> [!IMPORTANT]
> **No crypto token.** This project has no coin or token, and will never issue one. Any token using the Pascal Anything name or branding is not from this repository: it was not created here, is not endorsed, and this project receives no money from it. Do not buy it.

## Quick start

Paste this into your coding agent:

```text
Install Pascal Anything: build with fpc under src/, put bin/pascalanything on PATH as pascal-anything, then run pascal-anything setup. Run pascal-anything go -- <slow command of this app> and finish the port until pascal-anything gate passes.
```

Or install it yourself:

**Linux / macOS**

```sh
./scripts/build.sh
pascal-anything doctor
pascal-anything setup           # skill + MCP snippet for Claude Code, Cursor, OpenCode, AtomCode, …
```

**Windows (PowerShell)**

```powershell
.\scripts\build.ps1
pascal-anything doctor
pascal-anything setup
```

Needs Free Pascal on `PATH`. Details: [`docs/platforms.md`](docs/platforms.md).

> [!TIP]
> **Agents:** read [`llms.txt`](llms.txt) for install steps, every command, and the porting workflow.

## The loop

```
analyze → bridge → record → port.pas → build → diff → gate → report → enable
```

> [!WARNING]
> Recording runs the original's real code. Work on a copy, and point a server at a test database.
> `record --sandbox` runs it with no network, the repository read-only and CPU and memory limits
> (bubblewrap on Linux, sandbox-exec on macOS; `doctor` checks for it).

| Command | Role |
| --- | --- |
| `analyze` | Map the repo. Each unit is `candidate`, `bridged`, or `gated` (passed `gate`, no open gap) |
| `bridge` | FPC package with `src/port.pas`, `harness.lpr`, and `--end-state` |
| `record` | Write `cases.jsonl` from the original: Python, TypeScript/JavaScript, Go, and non-visual Delphi (`--sandbox` isolates network and files; `--twice` keeps fields that move in `gaps.jsonl`) |
| `build` / `diff` | Compile the harness and compare cases (honors `known-diffs.jsonl`; skips fields `record --twice` marked as moved) |
| `shadow` | Rerun the original beside the harness; differences land in `gaps.jsonl` |
| `bench` | Time the original and the port (`--rounds`, default 3) and write `bench.json` |
| `fuzz` | Fresh inputs from `--seed` on both sides; differences land in `gaps.jsonl` |
| `gate` | Definition of done for one unit (behavior, open `gaps.jsonl`, unrecorded exports, a recorded name the original no longer exports, and the `.dfm`/`.lfm` layout audit for every form beside the unit) |
| `report` | Reviewer report in `report/REPORT.md` (end-state, metrics, intended diffs, open gaps) |
| `log` | Read audit log of switches, gate runs and commits from `pascal/audit.jsonl` |
| `go` | Next unit that is not `gated`. A `bridged` crate is continued; `port.pas` and `cases.jsonl` stay |
| `setup` / `doctor` | Agent skill + toolchain checks (FPC, lazbuild, sandbox). `setup` writes the skill to `~/.agents/skills` and `~/.cursor/skills`, and merges this server into `~/.cursor/mcp.json` without touching other servers. `doctor --json` carries an `ok` verdict and every check |
| `skill-eval` | Check that the skill and `pascal-anything --help` name the same commands |
| `mcp` | MCP stdio tools for the same steps |

More detail: [`docs/how-it-works.md`](docs/how-it-works.md).

## Languages

| Language | Status | Checked on |
| --- | --- | --- |
| Python | Verified | CPython-compatible `colorsys`, `slug-py` demo |
| TypeScript/JavaScript | Verified | `demo/slug-js` recorded with node and gated |
| Go | Verified | `demo/slug-go` recorded with `go test` and gated |
| Ruby | Tested | `shellwords` analysis & CLI harness mapping |
| Java | Tested | JDK 21 classes analysis & CLI harness mapping |
| C | Tested | libavutil analysis & CLI harness mapping |
| C# | Tested | Protobuf analysis & CLI harness mapping |
| PHP | Tested | XML_Util analysis & CLI harness mapping |
| Kotlin | Tested | Android fixtures & CLI harness mapping |
| PowerShell | Tested | PowerShell scripts & CLI harness mapping |
| Swift | Tested | Package.swift & CLI harness mapping |
| Delphi | Verified | `demo/slug-delphi` gate; non-visual units characterized with `fpc -Mdelphi` |

**Verified** means ported end to end on real code; **Tested** means covered by analysis and harness test suites.

Desktop GUI ports (any language) should follow [docs/stack.md](docs/stack.md) and [docs/lazarus-gui-patterns.md](docs/lazarus-gui-patterns.md) — LCL-first, vendored `pa_png_imagelist.pas`, optional FortesReport CE for printable views.

## Requirements

- **OS:** Windows, Linux, or macOS
- **Free Pascal 3.2+** on `PATH` (see [`docs/platforms.md`](docs/platforms.md))
- **Lazarus / lazbuild** (optional for GUI)
- Original-app runtimes (`node`, `python3` / `python`, …) when recording behavior

CI builds all three OSes via GitHub Actions.

## Demo

```sh
pascal-anything analyze demo/slug-py
pascal-anything bridge demo/slug-py slug.py
pascal-anything record demo/slug-py/pascal/slug_pas --inputs demo/slug-py/inputs.jsonl
# implement src/port.pas and harness dispatch, then:
pascal-anything build demo/slug-py/pascal/slug_pas
pascal-anything gate  demo/slug-py/pascal/slug_pas
```

## License

Licensed under either of [MIT](./LICENSE-MIT) or [Apache-2.0](./LICENSE-APACHE), at your option. Ports and generated code in your repository are yours.

Unless you explicitly state otherwise, any contribution you intentionally submit for inclusion in pascal-anything, as defined in the Apache-2.0 license, is dual licensed as above, without any additional terms or conditions.

Inspired by [rust-anything](https://github.com/erkamyaman/rust-anything) © [Erkam Yaman](https://github.com/erkamyaman). Verification culture and bilingual checks also draw from [awesome-reverse-engineer-anything](https://github.com/AIshihzong/awesome-reverse-engineer-anything) (citation only; this project is a behaviour-checked source rewrite, not REA). Not officially affiliated with either.

