# Port FortesReport (`RLReport`)

**Português (Brasil)** · [English](fortesreport-port.md)

**Todo porte pascal-anything** com relatório em bandas ou impressão usa **[FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce)** (`frce`). **Proibido** LazReport / QuickReport / memo como entrega final.

Delphi **RLReport** / **QuickReport** → `TRLReport` e `.fr3`. Catálogo: [fortesreport-ce-reference.pt-BR.md](fortesreport-ce-reference.pt-BR.md).

## Regras para agents

1. Incluir **`frce`** e **`Printer4Lazarus`** no `.lpi`.
2. Recriar o layout no designer Fortes (A4 794×1123 em 96 DPI, salvo outro valor no `.dfm`).
3. Portar bandas, labels e campos do `RLReport1` no `.dfm`.
4. LazReport/`ShowTextReport` só como **interim** até o `.fr3` estar correto (`known-diffs.jsonl`).
5. Copiar margens, orientação e tamanho de página do original.

## BelaOffice

- **Diagnóstico:** `udiagreport.lfm` a partir de `uCadDiag.dfm` (`RLReport1`); `scripts/extract_diag_report_lfm.py`.
- **Consulta caixa:** `uconscaixareport.lfm` a partir de `QuickRep1` em `uConsCaixa.dfm`; `scripts/extract_conscaixa_report_lfm.py`.
- **Fallback:** `bela_fortes_report.pas` (linhas) se o preview Fortes falhar; `.lrf` antigo não é stack final.
- **Build:** `packages/fortesreport-ce`, `scripts/build_fortes.sh`, `Printer4Lazarus` no `BelaOffice.lpi`.