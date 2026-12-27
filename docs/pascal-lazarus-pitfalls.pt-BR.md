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

## Fluxo do agente

1. Ler [pitfalls-lazarus.md](../skills/pascal-anything/pitfalls-lazarus.md).
2. `pascal-anything gate <crate>` — corrigir ou aceitar linhas `pitfall` em `known-diffs.jsonl` só com `reason` explícito.

Chaves `differs` do `pitfall`: ver tabela no [doc em inglês](pascal-lazarus-pitfalls.md).