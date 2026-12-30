# Padrões de GUI Lazarus (qualquer linguagem de origem)

**Português (Brasil)** · [English](lazarus-gui-patterns.md) · [stack.pt-BR.md](stack.pt-BR.md)

Use em **todo** port Lazarus—Delphi VCL, desktop Python, Java, C#, UI web recriada em LCL ou app novo em Pascal. O objetivo é **LCL nativa**, sem reencarnar toolkits estrangeiros.

## Três formatos de port (mesmas regras)

| Origem | Lógica (`pascal-anything gate`) | Interface |
| --- | --- | --- |
| CLI / biblioteca | `port.pas` + harness | Só FPC |
| App desktop (não Delphi) | Gravar comportamento; UI em LCL | Padrões abaixo + `lazbuild` |
| Delphi VCL / FMX | Mesmo loop + `record` em Delphi | Padrões + [lcl-delphi-mapping.pt-BR.md](lcl-delphi-mapping.pt-BR.md) e auditorias `.dfm` |

**Pronto** numa tela GUI: `lazbuild` ok, comportamento bate com gravações, UI segue os padrões—not stub que só compila.

## Padrões

### 1. Camadas

- Regras em unidades não visuais (`pascal/<unit>_pas/`), testáveis com `gate`.
- Forms só ligam controles, `TAction` e datasets; handlers chamam lógica portada.
- `.lpr`: `Application.Scaled := False` no GTK quando o layout é fixo; título e ícone antes de `CreateForm`.
- **Layout greenfield** (lista + cadastro): painéis flat por linha, `pnlLista`/`pnlEd` — [lcl-greenfield-layout.pt-BR.md](lcl-greenfield-layout.pt-BR.md); `lfm_responsive_layout_audit.py` / `gate` → `lfm_responsive`.

### 2. Comandos e menus

- `TActionList` + `TAction` para menu, toolbar, ribbon, popup e atalho.
- `TForm.Menu := MainMenu`; **não** achatar submenus; separador `Caption = '-'`.
- `TPopupMenu` em grids e árvores; `Action := act...` quando possível.
- `TStatusBar` + painéis no rodapé.

Ver [stack.pt-BR.md](stack.pt-BR.md).

### 3. Imagens de toolbar / ribbon

- Vendor `pa_png_imagelist.pas` (`vendor_pa_png_imagelist.sh`).
- PNGs em `assets/toolbar/` + `toolbar-order.txt`.
- `FormCreate`: `PaImageListLoadOrderFile`, `ActionList.Images`, toolbar/ribbon `Images` / `LargeImages`.
- Paths: `PaResolveExecutableAssetsDir`, `PA_ASSETS_DIR` / `BELA_ASSETS_DIR`.
- [png-imagelist.pt-BR.md](png-imagelist.pt-BR.md).

### 4. Ícone do aplicativo

- `assets/app/app.ico` (ou nome em `PA_APP_ICON`)—**não** PNG de toolbar.
- Delphi: `extract_dfm_app_icon.py` no splash.
- Outras origens: coloque o `.ico` da marca; `Application.Icon.LoadFromFile`.
- Template: `templates/lazarus/app_assets.pas`.

### 5. Dados e relatórios

- SQLDB ou Zeos; `Transaction` em conexão e queries.
- **Relatórios em bandas (obrigatório):** só [FortesReport CE](https://github.com/fortesinformatica/fortesreport-ce) — [fortesreport-ce-reference.pt-BR.md](fortesreport-ce-reference.pt-BR.md). Pacotes `frce` + `Printer4Lazarus`. `gate` reprova LazReport/QuickReport em `lazarus/`.
- Provisório: preview em linhas até `.fr3` passar revisão; `known-diffs.jsonl`. Modelo: `templates/lazarus/fortes_report_helper.pas`.

### 6. Build

- `.lpi` com pacotes necessários; `lfm_field_audit.py`.
- `lazbuild`; copiar `assets/` junto ao binário no dev.
- **Windows:** `{$R *.res}` no `app.lpr` — [windows-lazarus-manifest.pt-BR.md](windows-lazarus-manifest.pt-BR.md).
- Templates: [`templates/lazarus/app.lpr`](../templates/lazarus/app.lpr), [`umain.pas`](../templates/lazarus/umain.pas).

### 7. Eventos (origem não-Delphi)

`scripts/source_ui_action_audit.py` — [ui-event-fidelity.pt-BR.md](ui-event-fidelity.pt-BR.md).

## Ferramentas só Delphi

Com VCL, rode também `dfm_lfm_*_audit.py`, `delphi_oss_component_audit.py`, [lcl-layout-fidelity.pt-BR.md](lcl-layout-fidelity.pt-BR.md).

## Referências

- [lcl-components-reference.pt-BR.md](lcl-components-reference.pt-BR.md) — fichas LCL por componente
- [png-imagelist.pt-BR.md](png-imagelist.pt-BR.md) · [fortesreport-port.pt-BR.md](fortesreport-port.pt-BR.md) · [lcl-delphi-mapping.pt-BR.md](lcl-delphi-mapping.pt-BR.md)