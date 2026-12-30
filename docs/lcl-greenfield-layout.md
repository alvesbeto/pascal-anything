# Greenfield LCL layout (list + form, anchors)

**English** · [Português (Brasil)](lcl-greenfield-layout.pt-BR.md)

Use when **writing new Lazarus screens** (not copying a `.dfm`). Behavioral `gate` does not catch overlapping lista/cadastro or broken anchors; `pascal-anything gate` runs `lfm_responsive_layout_audit.py` as `pitfall` → `lfm_responsive`.

## Cadastro lista + detalhe (master–detail)

Typical pattern: list on the left, fields on the right.

```
TForm
├── TPanel  pnlTop      Align = alTop,   BevelOuter = bvNone
└── TPanel  pnlClient   Align = alClient, BevelOuter = bvNone
    ├── TPanel  pnlLista  Align = alLeft,  Width ≈ 240–320, BevelOuter = bvNone
    │   └── TListBox      Align = alClient
    └── TPanel  pnlEd     Align = alClient, BevelOuter = bvNone, BorderSpacing.Left
        └── TPanel  pnlForm  Align = alClient, BevelOuter = bvNone
            ├── TPanel  pnlRowCnpj      Align = alTop, Height ~48–56, BevelOuter = bvNone
            ├── TPanel  pnlRowRazao      Align = alTop, …
            └── TPanel  pnlActions       Align = alTop or alBottom, …
```

**Rules**

- **Never** place `TListBox` and several `TEdit` as **siblings** on the same panel or form — they will overlap when the window resizes or when GTK mis-parents controls.
- Group each logical row (label + edits + button) in its own **flat** `TPanel` (`BevelOuter = bvNone`). Use `Align = alTop` on row panels; put the field stack in one `alClient` panel.
- Set **`ClientWidth` / `ClientHeight`** on the form.
- Declare **every** named `object` from the `.lfm` on the form class in the `.pas` (including `pnlClient`, `pnlLista`, row panels). Audit: `scripts/lfm_field_audit.py`.

## Anchors

| Situation | Prefer |
| --- | --- |
| CNPJ + button on one row | `ed` `akTop, akLeft, akRight`; `btn` `akTop, akRight` only |
| Endereço + número | Same row panel; do **not** give both edits `akRight` on the same `Top` |
| Bairro + IBGE | `edBairro` `akTop, akLeft` fixed width; `edIbge` `akTop, akLeft, akRight` from a fixed `Left` |
| Cidade + UF + CEP | Fixed columns or three zones; avoid `akRight` on both cidade and CEP without a row panel |

At most **one** control per row should use `akRight` unless it also spans with `akLeft` and siblings use fixed `Left`/`Width` inside a dedicated row panel.

## Audits (before `gate` green)

```bash
python3 scripts/lfm_field_audit.py path/to/lazarus-or-repo
python3 scripts/lfm_responsive_layout_audit.py path/to/lazarus-or-repo
```

Delphi lifts still use [lcl-layout-fidelity.md](lcl-layout-fidelity.md) and `dfm_lfm_layout_audit.py`.

## References

- [lazarus-gui-patterns.md](lazarus-gui-patterns.md) — layering, LFM parity
- [lcl-components-reference.md](lcl-components-reference.md) — `TPanel`, `Align`, GTK notes
- [pascal-lazarus-pitfalls.md](pascal-lazarus-pitfalls.md) — `lfm_field`, `lfm_responsive`