# PNG de toolbar → `TImageList` (Lazarus)

**Português (Brasil)** · [English](png-imagelist.md)

Use em qualquer port VCL com `TPngImageList`, `TImageList`, ícones grandes de ribbon ou imagens em `TAction`.

## Peças do toolkit

| Peça | Função |
| --- | --- |
| `scripts/extract_dfm_pnglist.py` | Extrai PNGs do `.dfm`; grava `toolbar-order.txt` na ordem do `ImageIndex` |
| `scripts/verify_png_imagelist_assets.py` | CI/smoke: PNGs válidos, manifesto, 48×48 RGBA opcional |
| `scripts/extract_dfm_app_icon.py` | Gera `.ico` a partir do `TImage` do login (não use PNG da toolbar) |
| `scripts/vendor_pa_png_imagelist.sh <lazarus/>` | Instala `pa_png_imagelist.pas` no app |
| `templates/lazarus/pa_png_imagelist.pas` | Lógica **canônica** de carga (alpha correto no GTK/Linux) |
| `templates/lazarus/app_assets.pas` | Helpers opcionais: manifest da toolbar + `Application.Icon` (qualquer origem) |

## Regras de carga (não regredir)

1. **Use** `TPortableNetworkGraphic` → `Assign` → `Add(Bmp, nil)` (`PaImageListAddPngFile`).
2. **Fallback opcional:** `AddMasked` com cor de fundo da toolbar (`PA_PNG_CHROMA_OFFICE_RIBBON` no SpkToolbar Office), não fúcsia.
3. **Não use** `TLazIntfImage.CreateBitmaps` no Linux (*Failed to create handles*).
4. **Não use** `LoadFromRawImage` + `Add` no GTK (ícones viram ruído colorido).
5. **Não** desenhe PNG em bitmap opaco com `StretchDraw` sem chroma-key.
6. Atribua `ActionList.Images` e `LargeImages` **depois** de criar botões no ribbon; `ForceRepaint` no `TSpkToolbar`.

## Fluxo típico

```bash
python3 scripts/extract_dfm_pnglist.py delphi/uPrincipal.dfm lazarus/assets/toolbar
python3 scripts/vendor_pa_png_imagelist.sh lazarus
python3 scripts/verify_png_imagelist_assets.py lazarus/assets/toolbar \
  --manifest lazarus/assets/toolbar/toolbar-order.txt --size 48 48 --require-rgba
```

No `FormCreate`, use `pa_png_imagelist` como em [png-imagelist.md](png-imagelist.md) (exemplo Pascal em inglês — mesmo código no projeto).

Copie `assets/toolbar/` para junto do executável (`lazarus/bin/assets/toolbar` no dev).

**Caminhos em runtime:** `PaResolveExecutableAssetsDir` procura `PA_ASSETS_DIR` / `BELA_ASSETS_DIR`, depois `assets/...` ao lado do exe e `../` / `../../` (bin **e** `lib/cpu-os` ao rodar pelo Lazarus). Toolbar: `toolbar-order.txt`. App: `app.ico` por padrão ou `PA_APP_ICON` (`PaAppIconFileName` aceita também `salao.ico`).

**Ícone do programa:** use o `.ico` original do Delphi em `assets/app/` ou extraia do splash:

```bash
python3 scripts/extract_dfm_app_icon.py --dfm uLogin.dfm --image Image1 \
  --crop 200x200+46+22 --out-ico lazarus/assets/app/salao.ico
```

Veja [lcl-delphi-mapping.pt-BR.md](lcl-delphi-mapping.pt-BR.md) (Delphi) e [lazarus-gui-patterns.pt-BR.md](lazarus-gui-patterns.pt-BR.md) (qualquer linguagem).