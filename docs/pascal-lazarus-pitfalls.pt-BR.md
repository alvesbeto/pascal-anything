# Armadilhas Pascal / Lazarus em portas

Catálogo de falhas recorrentes em fóruns, wiki FPC, issues GitLab/GitHub e migrações Delphi→Lazarus. O **pascal-anything** reduz o risco com `gate` → lacunas `pitfall` (`scripts/pascal_lazarus_pitfall_audit.py`), auditorias de layout/LFM já existentes e as práticas abaixo.

A pesquisa é **amostral** (não varredura exaustiva). As fontes estão citadas para aprofundamento.

## Runtime e linking

| Problema | Sintoma típico | Prevenção |
| --- | --- | --- |
| **Classe LFM não registrada** (`EClassNotFound`) | `Class "TToolButton" not found` ao criar o form | Cada filho no `.lfm` precisa de campo na classe do form; inclua units na `uses` do `.lpr` ([auditoria lfm](../scripts/lfm_field_audit.py)). **Caixa** errada no `.lfm` (`TDatasource` vs `TDataSource`) quebra FPC 3.2+ — `pitfall` / `lfm_class_case`. |
| **Smart linking remove units** | Classe ausente em runtime apesar de compilar | Referencie tipos no `.lpr` ou numa `uses` central; não dependa de campos de form não referenciados. |
| **`{$R *.res}` ausente no Windows** | Sem ícone/manifest | `validate_lazarus_lpr.py` → `windows_res_linked` ([windows-lazarus-manifest.md](windows-lazarus-manifest.md)). |

## Strings, encoding, portas Unicode Delphi

| Problema | Sintoma típico | Prevenção |
| --- | --- | --- |
| **`{$H-}` / ShortString** | Truncamento vs Delphi Unicode | `{$mode objfpc}{$H+}`; `pitfall` → `h_minus`. |
| **`{$codepage UTF8}` / `UTF8Encode`** | Padrões obsoletos | Fontes UTF-8 + `String`; wiki Better Unicode. |
| **AnsiString na UI** | Mojibake no Linux | Prefira `String`. |
| **Encoding do arquivo** | Literais corrompidos | Salve `.pas` em UTF-8. |

## GTK / Linux

| Problema | Sintoma típico | Prevenção |
| --- | --- | --- |
| **ibus / IME duplicado** | Tecla repetida | `GTK_IM_MODULE=ibus` ou `fcitx`; [run-linux.sh](../templates/lazarus/run-linux.sh). |
| **Menu global Ubuntu** | Menus estranhos | `UBUNTU_MENUPROXY=0` ao depurar. |
| **`Application.Scaled := True`** | DPI diferente do Delphi | `False` + métricas explícitas ([lcl-layout-fidelity.md](lcl-layout-fidelity.pt-BR.md)). |

## Relatórios (somente FortesReport CE)

| Problema | Sintoma | Prevenção |
| --- | --- | --- |
| **Stack LazReport / QuickReport** | Preview errado vs Delphi RLReport | [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) (`frce`, `TRLReport`, `.fr3`); `pitfall` → `lazreport_stack`. |
| **`frce` ausente no `.lpi`** | Erro ao compilar `RLReport` | Pacotes `frce` + `Printer4Lazarus`; `fortes_lpi_missing`. Ver [fortesreport-ce-reference.pt-BR.md](fortesreport-ce-reference.pt-BR.md). |

## Threads e servidores (Horse)

| Problema | Sintoma típico | Prevenção |
| --- | --- | --- |
| **Sem `cthreads` no Unix** | Falha ao carregar pthread | `cthreads` na `uses` com `{$IFDEF UNIX}`; `pitfall` → `missing_cthreads`. |

## SQL e dados

| Problema | Sintoma típico | Prevenção |
| --- | --- | --- |
| **Concatenação em SQL** | Injeção / bugs de locale | `Params` / `ParamByName`. |
| **Conexão global no form** | Vazamentos | Data modules; ACBr quando aplicável ([acbr-components.pt-BR.md](acbr-components.pt-BR.md)). |

## Arredondamento e dinheiro (manual; o `gate` pega divergência)

Medido no Free Pascal 3.2.2, Linux, `{$mode objfpc}` e `{$mode delphi}`. Um `Double` não guarda `1.005` (valor armazenado `1.0049999999999999`). O mesmo literal decimal ainda formata como `Extended`.

| Chamada | Resultado para o preço `1.005` |
| --- | --- |
| `Format('%.2f', [1.005])` literal | `1.01` |
| `D: Double; D := 1.005; Format('%.2f', [D])` | `1.00` |
| `FormatFloat('0.00', D)` | `1.00` |
| `FloatToStrF(D, ffFixed, 15, 2)` | `1.01` |
| `SimpleRoundTo(D, -2)` | `1.00` |
| `Round(2.5)`, `Round(3.5)`, `Round(-2.5)` | `2`, `4`, `-2` (metade para o par) |
| `Round(0.125 * 100) / 100` | `0.12` |

`0.125` é exato em binário, e `Format('%.2f', [0.125])` imprime `0.13`. O `format(0.125, '.2f')` do Python imprime `0.12`. O `toFixed(2)` do JavaScript imprime `0.13` para `0.125` e `1.00` para `1.005`; `Intl.NumberFormat` com duas casas imprime `1.01` para `1.005`.

Grave o original com `0.125`, `1.005`, `1.115` e `4.015`. Iguale as respostas gravadas. Mantenha dinheiro em `Currency` ou centavos inteiros quando o original fizer isso. O `gate` falha enquanto um preço gravado ainda divergir.

## Fluxo do agente

1. Ler [pitfalls-lazarus.md](../skills/pascal-anything/pitfalls-lazarus.md).
2. `pascal-anything gate <crate>` — corrigir ou aceitar linhas `pitfall` em `known-diffs.jsonl` só com `reason` explícito.

Chaves `differs` do `pitfall`: ver tabela no [doc em inglês](pascal-lazarus-pitfalls.md).