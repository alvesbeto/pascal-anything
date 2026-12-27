---
name: pascal-anything-acbr-reuse
description: Reuse Projeto ACBr (trunk2 SVN) for Brazilian fiscal, banking, TEF, PIX, SPED, and hardware — avoid reimplementing NF-e, boletos, or SEFAZ XML. Load when analyze acbr.recommended is true or the port mentions NFe, NFSe, boleto, PIX, SAT, SPED, Sintegra, TEF, ACBr.
---

# ACBr reuse (trunk2)

Official tree: **`https://svn.code.sf.net/p/acbr/code/trunk2`** (Lazarus packages under `Pacotes/Lazarus/`). Catalog: [`docs/acbr-ecosystem.json`](../../docs/acbr-ecosystem.json). Human guide: [`docs/acbr-components.md`](../../docs/acbr-components.md).

## Policy

1. **Do not reinvent** Receita Federal / SEFAZ layouts, CNAB boletos, PIX PSP flows, TEF pinpad protocols, or SPED records in `port.pas`.
2. **Port thin layers**: configuration, dependency injection, Horse/LCL UI, and glue to ACBr APIs. Gate **business rules** that stay pure Pascal; delegate **document XML/webservice** to ACBr.
3. **Install only needed `.lpk`** — follow `foundationInstallOrder` then the packages `analyze` lists in `acbr.suggestedPackages`.
4. **Headless APIs**: consider **ACBrLib** (DLL/.so in `Projetos/ACBrLib`) when the target has no Lazarus IDE — wrap via ctypes/FFI with a narrow boundary and gate mocks.

## Decision flow

```mermaid
flowchart TD
  A[Domain need] --> B{BR fiscal/bank/TEF/SPED?}
  B -->|no| C[FCL / Horse / LCL]
  B -->|yes| D{ACBr package in catalog?}
  D -->|yes| E[Install .lpk + call ACBr API]
  D -->|no| F[Check ACBrLib or forum — defer custom XML]
```

## Install (Lazarus)

1. Checkout trunk2 (SVN or official export).
2. Open `Doctos/Bem_Vindo_ao_Trunk2.pdf` → **Hierarquia de dependência dos Packages**.
3. Minimum chain (compile/install in order): `laz_synapse` → `ACBrComum` → `ACBrDiversos` → `PCNComum` → `ACBrOpenSSL` → … → feature pack (e.g. `ACBr_NFe`).
4. Add **search paths** in `.lpi` / `fpc.cfg` for `Fontes/` units pulled by each package.
5. Document every `.lpk` path in crate `TASK.md`.

Refresh discovered packages after SVN update:

`python3 scripts/sync_acbr_ecosystem.py /path/to/trunk2`

## Map original → ACBr (common)

| Original signal | ACBr package | Reuse |
| --- | --- | --- |
| NF-e / NFC-e / DANFE | `ACBr_NFe` + `ACBrDFeComum` | Emit, cancel, CC-e, distDFe |
| CT-e | `ACBr_CTe` | Transport documents |
| MDF-e | `ACBr_MDFe` | Road manifest |
| NFS-e | `ACBr_NFSe` | City NFSe providers |
| Boleto / CNAB | `ACBr_Boleto` | Remessa, retorno, linha digitável |
| PIX | `ACBr_PIXCD` | Cobrança, QR dinâmico |
| TEF / pinpad | `ACBr_TEFD` | Acquirers |
| SPED / EFD | `ACBr_SPED` | Text layouts |
| Sintegra | `ACBr_Sintegra` | State file |
| SAT CF-e | `ACBr_SAT` | Hardware SAT |
| eSocial | `ACBre_Social` | Labor events |
| OFX bank file | `acbr_ofx` | Import extrato |

Full matrix: `docs/acbr-ecosystem.json` → `packages[].useWhen` / `reuse`.

## With Horse backends

- **Horse** handles HTTP; **ACBr** handles documents. Controllers call services; services call ACBr components or ACBrLib — same MVC rule as Horse skill (services never `uses Horse`).
- JSON APIs exposing NF-e status: serialize ACBr event results, do not rebuild XML in controllers.

## With Delphi → Lazarus ports

- Delphi projects often already `uses ACBrNFe, ACBrUtil, …`. Map unit names to trunk2 `Fontes/` paths; keep component instances on data modules where the original did.
- VCL / RLReport / QuickReport → **FortesReport CE** (`TRLReport`, `frce`) for all pascal-anything GUI reports ([fortesreport-ce-reference.md](../../docs/fortesreport-ce-reference.md)). Use `ACBrDFeReportRL` only for ACBR DFe print pipelines when fiscal code already depends on it; do not replace Fortes CE banded layouts with LazReport.

## Gate / record

- Record **pure functions** (tax calculation, number formatting) with `record`.
- For webservice calls, use **integration tests** with fixtures (authorized XML samples in testdata) or mocked ACBrLib — do not put production certificates in `cases.jsonl` (D12).

## When not to use ACBr

- Non-Brazilian tax or banking rules.
- Simple REST CRUD with no fiscal document — Horse + SQLDB only.
- Replacing Synapse in non-ACBr HTTP client — prefer FCL `fphttpclient` unless the original is tightly coupled to ACBr TCP stack.