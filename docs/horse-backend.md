# Horse backend stack (HashLoad)

**English** · [Português (Brasil)](horse-backend.pt-BR.md) · [Back to README](../README.md)

[Pascal Anything](README.md) routes **HTTP/API** migrations to [Horse](https://github.com/HashLoad/horse): an Express-style web framework for **Delphi and Lazarus** (MIT, Boss install).

## Detection

`pascal-anything analyze` sets:

- `app_kind`: `backend` | `gui` | `cli` | `library` | `unknown`
- `target`: `pascal-horse-backend` when the tree looks like an API server (framework markers, `routes/` / OpenAPI, low GUI score)
- `horse.recommended` + `horse.reason` — load skill `skills/pascal-anything/backend-horse.md`

GUI-first Delphi (`.dfm`) or Lazarus (`.lpi`/`.lfm`) stays **`pascal-lazarus`**.

## Catalog

Machine-readable list of official middleware, community packages (with **Delphi/Lazarus** flags), providers, and links to Horse’s own agent skills:

- [`docs/horse-ecosystem.json`](horse-ecosystem.json) — refresh with `python3 scripts/sync_horse_ecosystem.py [/path/to/horse]`

Human-oriented upstream list: [Horse middleware ecosystem](https://github.com/HashLoad/horse/blob/master/doc/middleware-ecosystem.md).

## Stack order (agents)

1. **FPC RTL/FCL** — domain logic, SQLDB, `fpjson`
2. **Horse core** — `boss install horse`
3. **Official HashLoad middleware** — Jhonson, CORS, HandleException, Logger, JWT, compression, …
4. **Lazarus-compatible third-party** rows from `horse-ecosystem.json`
5. **Optional providers** — default Indy; high-concurrency alternatives documented in JSON (`thirdPartyProviders`)

## Templates

- Console API entry: [`templates/horse/app.lpr`](../templates/horse/app.lpr)
- MVC folders: `src/controllers`, `src/services`, `src/repositories`, `src/models`

## Security defaults

Use HandleException + helmet/sanitize middleware when exposing public APIs; JWT or Basic for protected groups; never commit secrets to `cases.jsonl` (existing D12 policy). Prefer parameterized SQL (SQLDB) and schema/DTO validation middleware for input.

## References

- [Horse README](https://github.com/HashLoad/horse)
- [Horse agent skills index](https://github.com/HashLoad/horse/tree/master/doc/skills)
- [docs/stack.md](stack.md) — global FPC/LCL preference order