---
name: pascal-anything-backend-horse
description: Port or build HTTP/REST backends with HashLoad Horse on Free Pascal/Lazarus — framework, Boss packages, official and third-party middleware (Lazarus-compatible), MVC layout, security. Load when analyze reports app_kind backend, horse.recommended true, or the user asks for API/REST/microservice in Pascal.
---

# Backend apps → Horse (Free Pascal / Lazarus)

Use this skill when **pascal-anything analyze** sets `app_kind` to **backend** or `horse.recommended` is true. Desktop GUI work stays on [SKILL.md](SKILL.md) + LCL; do not put business logic in route handlers.

## When to use Horse

| Signal | Action |
| --- | --- |
| Original is Express, FastAPI, Flask, Gin, Axum, Laravel API, ASP.NET Core API, etc. | **Horse** + FCL/SQLDB |
| User asks for REST/JSON API, webhooks, microservice | **Horse** |
| Original has `.dfm` / Lazarus forms as main UX | **LCL**, not Horse |
| CLI tool, no HTTP | **FPC/FCL** only |

Refresh the package list: `python3 scripts/sync_horse_ecosystem.py` (or read committed `docs/horse-ecosystem.json`). Prefer rows with **`lazarus`: true** unless the user targets Delphi only.

## Architecture (mandatory)

1. **Controllers** (`src/controllers/`) — map routes to services; only Horse types here (`THorseRequest`, `THorseResponse`, `TNextProc`).
2. **Services** (`src/services/`) — business rules; **no** `uses Horse`.
3. **Repositories** (`src/repositories/`) — SQLDB/FireDAC access; **no** Horse.
4. **Models** — records/classes for domain data; gate-tested via `harness` + `port.pas` on non-visual units first.

Align with [Horse MVC skill](https://github.com/HashLoad/horse/blob/master/doc/skills/horse-mvc-architecture/SKILL.md) and [horse-app-structure](https://github.com/HashLoad/horse/blob/master/doc/skills/horse-app-structure/SKILL.md).

## Bootstrap

- Install: `boss install horse` (Boss is the usual package manager for Horse).
- Console Lazarus/FPC program: copy [`templates/horse/app.lpr`](../../templates/horse/app.lpr).
- `{$APPTYPE CONSOLE}`; on Unix add `cthreads` in `uses`.
- Register middleware **before** routes (order matters).

### Default middleware stack

Outer → inner:

1. `Horse.HandleException` — consistent JSON errors  
2. `Horse.Logger` — access log  
3. `Horse.CORS` — preflight + headers  
4. `Jhonson` — JSON body (do not `.Free` JSON sent with `Res.Send<T>` when Jhonson is active)  
5. Auth (`Horse.JWT`, `Horse.BasicAuthentication`, or Lazarus-compatible bearer middleware from catalog)  
6. Route handlers  

Security extras when needed (from ecosystem JSON): `horse-helmet`, `horse-sanitize`, `horse-rate-limit`, `horse-ssl-redirect`, `horse-schema-validation`, `horse-dto`.

## Upstream Horse agent skills

For deep topics, read the matching file under [HashLoad/horse `doc/skills/`](https://github.com/HashLoad/horse/tree/master/doc/skills) (also indexed in `docs/horse-ecosystem.json` → `agentSkills`):

| Topic | Skill id |
| --- | --- |
| Routing, groups | `horse-routing` |
| Middleware catalog | `horse-middlewares` |
| Custom middleware | `horse-writing-middleware` |
| JWT / Basic | `horse-security-auth` |
| Lazarus/FPC quirks | `horse-lazarus-compatibility` |
| Integration tests | `horse-integration-tests` |
| Providers (Indy, CGI, …) | `horse-providers` |
| Observability | `horse-telemetry-observability` |

## Porting loop (unchanged)

Same pascal-anything loop: **record** domain units → **port.pas** → **gate**. Wire Horse routes only after services gate. Replay HTTP behavior with integration tests (`horse-integration-tests`) where record cannot capture the wire protocol.

## Rules

- Pascal-first: no second implementation in Python/Node for framework behavior.
- Prefer **FPC SQLDB** over commercial DB stacks unless the user supplies licenses.
- Route params use `:id`, not `{id}`.
- Request-scoped DB connections via Horse IoC / factories — never share `TFDConnection` across threads (see Horse critical rules in upstream `doc/skills/README.md`).
- Document Boss deps and `.lpk` search paths in crate `TASK.md`.

See also [docs/horse-backend.md](../../docs/horse-backend.md).