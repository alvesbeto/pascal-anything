# Stack backend Horse (HashLoad)

**Português (Brasil)** · [English](horse-backend.md) · [Voltar ao README](../README.md)

O [Pascal Anything](README.md) direciona migrações **HTTP/API** para o [Horse](https://github.com/HashLoad/horse): framework web estilo Express para **Delphi e Lazarus** (MIT, instalação via Boss).

## Detecção

O `pascal-anything analyze` preenche:

- `app_kind`: `backend` | `gui` | `cli` | `library` | `unknown`
- `target`: `pascal-horse-backend` quando o repositório parece servidor de API
- `horse.recommended` e `horse.reason` — carregue a skill `skills/pascal-anything/backend-horse.md`

Projeto com foco em formulários (`.dfm`, `.lpi`, `.lfm`) continua em **`pascal-lazarus`**.

## Catálogo

Lista em JSON de middlewares, provedores e skills do próprio Horse:

- [`docs/horse-ecosystem.json`](horse-ecosystem.json) — atualize com `python3 scripts/sync_horse_ecosystem.py`

Lista humana no upstream: [middleware ecosystem](https://github.com/HashLoad/horse/blob/master/doc/middleware-ecosystem.md).

## Ordem de stack

FCL → Horse (`boss install horse`) → middlewares oficiais HashLoad → pacotes com **Lazarus ✔** no JSON → provedores opcionais.

## Modelo

- Entrada: [`templates/horse/app.lpr`](../templates/horse/app.lpr)
- MVC: `src/controllers`, `src/services`, `src/repositories`, `src/models` — regras de negócio **sem** `uses Horse`.

Veja [docs/stack.pt-BR.md](stack.pt-BR.md) para a política geral Lazarus/FPC.