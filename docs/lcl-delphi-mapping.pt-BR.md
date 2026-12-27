# Mapeamento Delphi VCL → Lazarus LCL

**Português (Brasil)** · [English](lcl-delphi-mapping.md) · [stack.pt-BR.md](stack.pt-BR.md)

Guias para agentes: propriedades, eventos, menus em árvore, `TPopupMenu`, `TActionList`, `TImageList`. Não achatar menus nem perder `OnClick` / `OnExecute`. **Priorize alternativas open source ou gratuitas** (ver [stack.pt-BR.md](stack.pt-BR.md)); não troque controles pagos por atalhos LCL quando existir pacote CCR free equivalente.

Use `python3 scripts/lfm_field_audit.py lazarus/`, `scripts/dfm_lcl_gui_audit.py`, `scripts/dfm_lfm_layout_audit.py` ([fidelidade de layout](lcl-layout-fidelity.pt-BR.md)), `scripts/extract_dfm_pnglist.py`, `scripts/verify_png_imagelist_assets.py` e a unit `pa_png_imagelist.pas` (ver [png-imagelist.pt-BR.md](png-imagelist.pt-BR.md)) ao fazer lift de formulários.

O conteúdo completo (tabelas de componentes, passo a passo `.dfm` → `.lfm`) está na versão em inglês: [lcl-delphi-mapping.md](lcl-delphi-mapping.md). **Referência por componente LCL (paleta wiki):** [lcl-components-reference.pt-BR.md](lcl-components-reference.pt-BR.md).

- [Wiki LCL](https://wiki.freepascal.org/LCL) · [LCL Components](https://wiki.freepascal.org/LCL_Components)