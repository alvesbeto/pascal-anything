# Port FortesReport (`RLReport`)

**Português (Brasil)** · [English](fortesreport-port.md)

Projetos Delphi com **`TRQLReport`** / **`RLReport`** devem ir para **[FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce)** no Lazarus, não para memo LazReport definitivo.

## Regras para agents

1. Incluir o pacote FortesReport no `.lpi`.
2. Recriar o layout no designer Fortes (A4 794×1123 em 96 DPI, salvo outro valor no `.dfm`).
3. Portar bandas, labels e campos do `RLReport1` no `.dfm`.
4. LazReport/`ShowTextReport` só como **interim** até o `.fr3` estar correto (`known-diffs.jsonl`).
5. Copiar margens, orientação e tamanho de página do original.

## BelaOffice

- **Diagnóstico:** `udiagreport.lfm` a partir de `uCadDiag.dfm` (`RLReport1`); `scripts/extract_diag_report_lfm.py`.
- **Consulta caixa:** `uconscaixareport.lfm` a partir de `QuickRep1` em `uConsCaixa.dfm`; `scripts/extract_conscaixa_report_lfm.py`.
- **Fallback:** `bela_fortes_report.pas` (linhas) se o preview Fortes falhar; `.lrf` antigo não é stack final.
- **Build:** `packages/fortesreport-ce`, `scripts/build_fortes.sh`, `Printer4Lazarus` no `BelaOffice.lpi`.