# FortesReport CE — referência de componentes

**Português (Brasil)** · [English](fortesreport-ce-reference.md)

Stack **obrigatória** de relatórios em portes **pascal-anything**: [fortesinformatica/fortesreport-ce](https://github.com/fortesinformatica/fortesreport-ce). **Não** entregar LazReport, QuickReport ou memo como solução final.

## Pacotes Lazarus

| Pacote | Caminho | Observação |
|--------|---------|------------|
| **frce** | `Packages/frce.lpk` | Runtime + design; paleta **Fortes Report CE** |
| **Printer4Lazarus** | CCR / IDE | Dependência obrigatória do `frce` |

Inclua os dois no `.lpi`. Compile `frce.lpk` antes do app.

## Componentes registrados (`Source/RLReg.pas`)

| Componente | Uso |
|------------|-----|
| `TRLReport` | Controlador: `Prepare`, `Preview`, `PreviewModal` |
| `TRLBand` | Faixas (título, detalhe, rodapé, grupo) |
| `TRLDetailGrid`, `TRLGroup`, `TRLSubDetail` | Grade / agrupamento |
| `TRLLabel`, `TRLDBText`, `TRLDBMemo`, … | Texto e campos ligados ao dataset |
| `TRLSystemInfo` | Página, data/hora, título |
| Filtros (`TRLPDFFilter`, `TRLXLSXFilter`, …) | Exportação |

Delphi **RLReport / QuickReport** → recriar com `TRLBand` e salvar **`.fr3`**.

## Código

```pascal
uses RLReport, RLTypes, RLPrinters;
```

Ligue `DataSource`/`DataSet`, preencha totais e chame `Report.Preview` ou `Report.PreviewModal`.

## Política

- Todo relatório em bandas → **somente FortesReport CE**.
- `gate` falha com `lazreport_stack` se houver LazReport/QuickReport em `lazarus/`.
- Preview provisório em texto só com `known-diffs.jsonl` — [fortesreport-port.pt-BR.md](fortesreport-port.pt-BR.md).

## Modelo

[`templates/lazarus/fortes_report_helper.pas`](../templates/lazarus/fortes_report_helper.pas)