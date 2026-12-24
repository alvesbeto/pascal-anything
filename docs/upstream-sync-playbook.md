# Upstream sync playbook (OpenBot)

Self-contained runbook for scheduled upstream checks. Goal: keep **pascal-anything** aligned with [rust-anything](https://github.com/erkamyaman/rust-anything) where it is the behavioural twin, and borrow only fitting ideas from [morluto/rea](https://github.com/morluto/rea) and [awesome-reverse-engineer-anything](https://github.com/AIshihzong/awesome-reverse-engineer-anything) without duplicating code or scope.

## Pascal-first (mandatory)

Upstream repos are **read-only references**. Every **PORT** becomes **Object Pascal** in this tree:

- **Product logic**: `src/pa_*.pas` (`{$mode objfpc}{$H+}`), shared via `pa_util` / `pa_cmds` / `pa_mcp` — never a second implementation in another language.
- **CLI and MCP** must call the same Pascal procedures; do not add parallel Python/Rust/Node command handlers for toolkit behaviour.
- **Python in `scripts/`** stays limited to: recording **foreign** source languages, existing doc/parity validators, and one-off audits. If upstream adds a rule that belongs in the toolkit, implement it in Pascal first; shrink or drop duplicate script logic instead of growing Python.
- **Do not commit** Rust, Go, TS, or Ruby runtime code as part of a PORT.
- **Verification**: prefer `pascal-anything gate` and FPC harnesses over new script-only tests for Pascal behaviour.

## Repository

- Path: `/home/beto/Documentos/dev/Repositorios/pascal-anything`
- Remote: `origin` → `git@github.com:alvesbeto/pascal-anything.git`
- Branch: `main` unless `git status` shows another tracking branch; push that branch.

## Trackers (update every run)

| File | Upstream |
| --- | --- |
| `docs/upstream-rust-anything.json` | `erkamyaman/rust-anything` |
| `docs/upstream-morluto-rea.json` | `morluto/rea` |
| `docs/upstream-awesome-rea.json` | `AIshihzong/awesome-reverse-engineer-anything` |

Each tracker holds `lastSeenSha`, `lastSeenMessage`, `lastCheckedAt` (ISO UTC), `notes`, and optional `ported` / `skip` / `defer` lists. Append new decisions; do not erase history without cause.

## Before coding

1. `git pull --rebase origin main` (or current branch).
2. Read `AGENTS.md`, `docs/research.md`, `docs/SDD.md` (tail for prior sync decisions), `skills/pascal-anything/SKILL.md`.
3. Ensure upstream mirrors exist under `/tmp/pascal-anything-upstream/` (shallow ok):

```bash
UP=/tmp/pascal-anything-upstream
mkdir -p "$UP"
for pair in rust-anything:https://github.com/erkamyaman/rust-anything.git \
            morluto-rea:https://github.com/morluto/rea.git \
            awesome-rea:https://github.com/AIshihzong/awesome-reverse-engineer-anything.git; do
  name="${pair%%:*}"; url="${pair#*:}"
  if [ -d "$UP/$name/.git" ]; then git -C "$UP/$name" fetch --depth=200 origin
  else git clone --depth=200 "$url" "$UP/$name"; fi
done
```

## Phase A — New upstream commits (rust-anything)

1. Read `lastSeenSha` from `docs/upstream-rust-anything.json`.
2. `git -C "$UP/rust-anything" log --oneline "${lastSeenSha}..origin/main"` (or `HEAD` after fetch). If empty, note “no new commits” and skip porting for this upstream.
3. For each new commit (oldest first), classify:
   - **PORT**: CLI behaviour, MCP, recorder, gate/diff/analyze/bridge/setup/doctor, agent skill parity, docs that describe the Pascal toolkit loop.
   - **SKIP**: Rust-only crates, npm/pypi publishers, website/Pro UI, other-language bridges without a Pascal analogue, marketing, sponsors, Discord, CI-only, benchmarks unrelated to Pascal CLI.
   - **DEFER**: valuable but blocked (missing harness piece, needs spec); record in tracker `defer` with reason.
4. Implement **PORT** items in `src/pa_*.pas`, `scripts/`, `skills/`, `plugin/skills/`, `docs/` as appropriate. Match existing style (`pa_util.pas`). One capability per function; no copy-paste duplication—extend shared helpers in `pa_util` / `pa_cmds` when two commands need the same logic.
5. Log the outcome in `docs/SDD.md` (decision log bullet, same style as prior upstream sync lines) and bump toolkit version in `src/pa_util.pas` / manifest only when user-facing CLI behaviour changed.

## Phase B — Feature gap scan (rust-anything)

Without re-porting skipped areas, compare:

- CLI subcommands (`pascal-anything --help` vs upstream `anything` / docs in upstream `README` and `llms.txt`).
- MCP tools (`tools/list` semantics documented in skill vs upstream MCP).
- Agent loop affordances (rules, shadow, bench, fuzz, skill-eval, setup targets).

For each gap that fits Pascal/Lazarus scope:

1. Check the codebase for partial implementation; prefer finishing over parallel code paths.
2. If new work is large, add a `defer` entry and a short `tasks/todo.md` line instead of a half port.
3. If small and clear, implement in this run.

## Phase C — morluto/rea (light touch)

1. Same commit walk from `docs/upstream-morluto-rea.json` → `lastSeenSha`.
2. **PORT** only: verification/evidence wording, CONTRIBUTING/AGENTS patterns, bilingual doc structure, FAQ boundaries (source rewrite vs binary RE), showcase/evidence tables, validation scripts that do not import Go/Rust RE binaries.
3. **SKIP** all REA product surface (analysis CLIs, binary pipelines, Craft, etc.).
4. Never add dependencies on REA tooling.

## Phase D — awesome-reverse-engineer-anything

Follow `docs/upstream-awesome-rea.json` `role`, `ported`, and `skip` lists. List-only README churn stays **SKIP** unless it changes verification culture docs already mirrored here.

## Validation (required when anything changed)

```bash
cd /home/beto/Documentos/dev/Repositorios/pascal-anything
python3 scripts/validate_project.py
./scripts/build.sh
```

If `src/pa_*.pas` or record/gate paths changed, run `pascal-anything doctor` and slug demo gate when feasible (`docs/SDD.md`).

## Finish trackers

Set `lastSeenSha` / `lastSeenMessage` to each upstream `HEAD`, `lastCheckedAt` to now (UTC), and concise `notes` / `lastSyncNotes` for this run.

## Git publish (required when there are committed-worthy changes)

1. Stage only intentional files (no secrets, no `/tmp` mirrors).
2. Commit message in English, focused on why (upstream sync summary). End with:

```
Co-authored-by: OpenBot <335604065+openbotgit[bot]@users.noreply.github.com>
```

3. `git push origin HEAD`
4. Report to the user (thread): upstream range processed, PORT/SKIP/DEFER counts, commit hash, or “no upstream changes / no repo changes”.

## OpenBot reporting

- No tracker movement and no file edits: `openbot.routine_no_update` (no user text with it).
- Blocked (network, git auth, build failure after fix attempts): `openbot.routine_report_failure` with cause and what was tried.