# Layout LCL greenfield (lista + formulário, âncoras)

**Português (Brasil)** · [English](lcl-greenfield-layout.md)

Use ao **criar telas novas no Lazarus** (sem `.dfm` de origem). O `gate` de comportamento não detecta lista/cadastro sobrepostos; o `pascal-anything gate` roda `lfm_responsive_layout_audit.py` como `pitfall` → `lfm_responsive`.

## Cadastro lista + detalhe

Lista à esquerda, campos à direita.

```
TForm
├── TPanel  pnlTop      Align = alTop,   BevelOuter = bvNone
└── TPanel  pnlClient   Align = alClient, BevelOuter = bvNone
    ├── TPanel  pnlLista  Align = alLeft,  Largura ≈ 240–320, BevelOuter = bvNone
    │   └── TListBox      Align = alClient
    └── TPanel  pnlEd     Align = alClient, BevelOuter = bvNone, BorderSpacing.Left
        └── TPanel  pnlForm  Align = alClient, BevelOuter = bvNone
            ├── TPanel  pnlRowCnpj   Align = alTop, Altura ~48–56, BevelOuter = bvNone
            └── … (uma linha por grupo label+campos)
```

**Regras**

- **Não** coloque `TListBox` e vários `TEdit` como **irmãos** no mesmo painel/form — causa sobreposição (como em cadastros NFSe).
- Agrupe cada linha em `TPanel` **sem borda** (`BevelOuter = bvNone`); linhas com `Align = alTop`.
- Form com **`ClientWidth` / `ClientHeight`**.
- **Todo** `object` do `.lfm` precisa de campo na classe do `.pas` (`pnlClient`, `pnlLista`, painéis de linha). Auditoria: `scripts/lfm_field_audit.py`.

## Âncoras

- No máximo **um** controle por linha com `akRight`, salvo campo que usa `akLeft`+`akRight` sozinho na linha.
- Endereço + número, bairro + IBGE, cidade + UF + CEP: use painéis de linha; evite dois `TEdit` com `akRight` no mesmo `Top`.

## Auditorias

```bash
python3 scripts/lfm_field_audit.py caminho/do/projeto
python3 scripts/lfm_responsive_layout_audit.py caminho/do/projeto
```

Lift Delphi: [lcl-layout-fidelity.pt-BR.md](lcl-layout-fidelity.pt-BR.md).

## Referências

- [lazarus-gui-patterns.pt-BR.md](lazarus-gui-patterns.pt-BR.md)
- [pascal-lazarus-pitfalls.pt-BR.md](pascal-lazarus-pitfalls.pt-BR.md)