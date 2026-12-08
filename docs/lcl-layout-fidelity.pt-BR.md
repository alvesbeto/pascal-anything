# Fidelidade de layout LCL (Delphi `.dfm` → `.lfm`)

**Português (Brasil)** · [English](lcl-layout-fidelity.md) · [lcl-delphi-mapping.pt-BR.md](lcl-delphi-mapping.pt-BR.md)

Agentes devem manter **posições, tamanhos, propriedades e eventos** do `.dfm` original (`DataField`, `DataSource`, `OnClick`, …). O audit de layout não cobre bindings ignorados — use `dfm_lfm_property_event_audit.py`. No crate de um form, `gate` roda `dfm_lfm_layout_audit.py` e grava cada folga em `gaps.jsonl`. O form fica pronto quando o comportamento passa e essa lista não tem linha de layout aberta. Uma diferença intencional sai da lista com `check`, `differs` (a linha do audit) e `reason` em `known-diffs.jsonl`.

## Métricas do programa e do form

| Delphi `.dfm` | Lazarus `.lfm` / `.lpr` |
| --- | --- |
| `PixelsPerInch = 96` | `DesignTimePPI = 96` no form |
| (escala VCL implícita) | `Application.Scaled := False` no `.lpr` quando o design é 96 DPI |
| `ClientHeight` / `ClientWidth` | Mesmos valores, salvo entrada em `known-diffs.jsonl` |
| `Font.Height = -11`, `Font.Name = 'Tahoma'` | Copiar; no GTK o rótulo pode ficar mais alto — ver folga abaixo |

Não redimensione o client “para UI moderna” se o original não fazia isso.

## Copiar coordenadas do `.dfm` primeiro

1. Levante `Left`, `Top`, `Width`, `Height`, `Align`, `Anchors`, `ClientHeight`, `ClientWidth`.
2. Mantenha posição **absoluta** quando o original usava (ex.: `TDBNavigator` em `7,7`), ou desloque **todos** os filhos se mudar para `Align = alTop`.
3. Barra no topo com `Align` exige recalcular `Top` dos demais controles para bater o retângulo útil do Delphi.

**Prioridade:** mesma árvore e números do `.dfm`; corrigir GTK com deltas pequenos.

## GTK / Linux: rótulo vs edit

No Windows, `TLabel` com 13 px e `TDBEdit` em `Top = label.Top + 16` costuma bastar.

No **GTK**, o texto do rótulo invade a borda do edit se a folga for curta.

| Situação | Recomendação |
| --- | --- |
| Original `Label.Top = 48`, `Edit.Top = 64` | Mesmo `Left`/`Width`; `Edit.Top = 66` (+2 px) ou **≥ 18 px** entre topo do rótulo e topo do edit |
| Várias linhas label+edit | Painel com label `4 + 40*n`, edit `20 + 40*n` **só se** +2 px não resolver |
| Evitar | Subir rótulos em direção ao navigator sem mover os edits |

Rode o audit de layout após mudanças no GTK.

## `TDBNavigator`

| Original | LCL |
| --- | --- |
| Retângulo fixo no `.dfm` | Copiar `Left`/`Top`/`Width`/`Height` quando possível |
| `Flat = True` | **Não usar no GTK** — ícones quebrados |
| Só navigator no form | **Não** adicionar segunda barra de ações se o Delphi não tinha |

## Grades: `TDBGrid` vs `TDBCtrlGrid`

| Delphi | Lazarus |
| --- | --- |
| `TDBCtrlGrid`, `PanelHeight = 56` | Documentar em `known-diffs.jsonl` ou usar pacote CCR |
| **Não** copiar 56 para `DefaultRowHeight` do `TDBGrid` | ~**20 px** para listas tabulares |
| `FormResize` inflando altura de linha | Remover se não existia no Delphi |

## Data / calendário

| Delphi | LCL |
| --- | --- |
| `TMonthCalendar` | `TCalendar` (`Calendar`), eventos de dia/mês |
| `TDBEdit` de data | Manter `TDBEdit` se era assim no original |
| `TDateTimePicker` só dropdown | Para calendário mensal do Delphi, preferir `TCalendar` |

## Audit

```bash
python3 scripts/dfm_lfm_layout_audit.py <pasta-dfm> <pasta-lazarus>
```

Compara client size e `Left`/`Top`/`Width`/`Height`, sinaliza `Flat` no navigator, `DefaultRowHeight` alto e folga rótulo–edit pequena.

Fluxo completo: [lcl-delphi-mapping.md](lcl-delphi-mapping.md) (versão em inglês com tabelas de componentes).