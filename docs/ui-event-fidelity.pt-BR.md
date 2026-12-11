# Fidelidade de eventos e ações (origens não-Delphi)

**Português (Brasil)** · [English](ui-event-fidelity.md) · [Padrões GUI Lazarus](lazarus-gui-patterns.pt-BR.md)

Portes Delphi usam auditoria de `.dfm`. Apps **C++, Qt, Java Swing, UI proprietária** (`on_action_id("act_…")`) guardam comportamento no **código** — só legenda no Lazarus não basta.

## Comportamento esperado no Lazarus

| Original | Lazarus LCL |
| --- | --- |
| `on_action_id("act_start")` | `TAction` + `OnExecute` / `OnUpdate` |
| Regras de enable/disable | `TAction.OnUpdate` ou `UpdateActions` central |
| Filtros / `on_checked` | `TAction.Checked` ou seleção em lista lateral |
| Menu de contexto | `TPopupMenu` no controle, mesma `TActionList` |
| Atalhos | `KeyPreview`, `TAction.ShortCut` |

## Auditoria

```bash
python3 scripts/source_ui_action_audit.py <raiz-original> <lazarus/> [--jsonl]
```

O `gate` roda quando **não** há `.dfm` na unidade e existe pasta `lazarus/`.

## Parsers magnet (anti-padrão)

Não truncar a mesma variável no loop de prefixo hex — ver [ui-event-fidelity.md](ui-event-fidelity.md) (inglês) e `demo/magnet-py`.

## Manifest Windows

[windows-lazarus-manifest.pt-BR.md](windows-lazarus-manifest.pt-BR.md) — `{$R *.res}` no `app.lpr`.