# ACBr component reuse (Projeto ACBr trunk2)

**English** · [Português (Brasil)](acbr-components.pt-BR.md) · [Back to README](../README.md)

[Pascal Anything](../README.md) treats [Projeto ACBr](https://projetoacbr.com.br/) as the **default reuse layer** for Brazilian automation: fiscal electronic documents (DFe), banking files, TEF, PIX, SPED, SAT, and related hardware — instead of reimplementing schemas or CNAB rules in ports.

## Source tree

| Item | Location |
| --- | --- |
| **SVN trunk** | `https://svn.code.sf.net/p/acbr/code/trunk2` |
| **Lazarus packages** | `Pacotes/Lazarus/**/*.lpk` |
| **Implementation** | `Fontes/` |
| **Examples** | `Exemplos/` |
| **Install order** | `Doctos/Bem_Vindo_ao_Trunk2.pdf` (package hierarchy) |
| **Optional installer** | `ACBrInstall_Trunk2.exe` / ACBrInstall CLI |

After checkout, refresh the agent catalog:

```bash
python3 scripts/sync_acbr_ecosystem.py /path/to/trunk2
```

Committed fallback: [`acbr-ecosystem.json`](acbr-ecosystem.json) (from [`acbr-ecosystem.baseline.json`](acbr-ecosystem.baseline.json)).

## Detection in analyze

`pascal-anything analyze` adds:

- `acbr.recommended` — fiscal/banking keywords or existing `ACBr*` units in source
- `acbr.suggestedPackages` — Lazarus package names (e.g. `ACBr_NFe`, `ACBr_Boleto`)
- `acbr.svnTrunk` — canonical SVN URL
- Skill: `skills/pascal-anything/acbr-reuse.md`

## Component families (what to reuse)

### Foundation

| Package | Use |
| --- | --- |
| `laz_synapse` | Synapse for ACBr network stack (often compile-only) |
| `ACBrComum` | Base types — required for any ACBr work |
| `ACBrDiversos` | Shared utilities |
| `PCNComum` | XML/PCN shared for DFe |
| `ACBrOpenSSL` | Certificates + TLS for SEFAZ/banks |

### Documentos eletrônicos (DFe)

| Package | Document |
| --- | --- |
| `ACBrDFeComum` | Shared webservice client |
| `ACBr_NFe` | NF-e / NFC-e |
| `ACBr_CTe` | CT-e |
| `ACBr_MDFe` | MDF-e |
| `ACBr_NFSe` | NFS-e (municipal) |
| `ACBr_BPe` | BP-e |
| `ACBr_GNRE` | GNRE |
| `ACBre_Social` | eSocial |
| `ACBr_BlocoX`, `ACBr_CIOT`, `ACBr_NF3e`, … | Niche DFe (see JSON catalog) |

### Pagamentos e bancos

| Package | Use |
| --- | --- |
| `ACBr_Boleto` | Boletos + CNAB |
| `ACBr_PIXCD` | PIX |
| `ACBr_TEFD` | TEF / pinpad |
| `ACBr_PagFor` | PagFor files |
| `acbr_ofx` | OFX import |

### Arquivos texto / SPED

| Package | Use |
| --- | --- |
| `ACBrTXTComum` | Text layout base |
| `ACBr_SPED` | SPED Fiscal / Contribuições / ECD |
| `ACBr_Sintegra` | Sintegra |
| `ACBr_PAF` | PAF-ECF/NFC-e retail |
| `ACBr_Ponto` | Time clock AFD |

### Hardware / integração

| Package | Use |
| --- | --- |
| `ACBrSerial` | RS-232 devices |
| `ACBrTCP` | TCP protocols |
| `ACBr_SAT` | SAT equipment |
| `ACBr_Integrador` | Fiscal integrator |

## Architecture rules for ports

1. **One capability, one owner** — if ACBr implements it, the port wires ACBr; do not duplicate in Python/Rust/original-style XML.
2. **Minimal `.lpk` set** — smaller IDE and faster CI; document deps in `pascal/RULES.md`.
3. **ACBrLib** for headless microservices when Lazarus packages are heavy — thin FFI + gate with fixtures.
4. Combine with **Horse** for HTTP front doors ([horse-backend.md](horse-backend.md)); ACBr stays in service layer.

## Lazarus / FPC notes

- Target **Lazarus 4.x + FPC 3.2.2** for current `.lpk` files; 32-bit builds remain common for DFe printing edge cases (see ACBr forum).
- Install packages in dependency order; partial install fails mysteriously if `PCNComum` or `ACBrDFeComum` was skipped.

## References

- [Portal fontes](https://projetoacbr.com.br/fontes/)
- [Skill acbr-reuse.md](../skills/pascal-anything/acbr-reuse.md)
- [docs/stack.md](stack.md) — global preference order