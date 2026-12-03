# PNG toolbar assets → `TImageList` (Lazarus)

**English** · [Português (Brasil)](png-imagelist.pt-BR.md)

Use this for any Delphi VCL port that had `TPngImageList`, `TImageList`, ribbon large icons, or action bitmaps.

## Toolkit pieces

| Piece | Purpose |
| --- | --- |
| `scripts/extract_dfm_pnglist.py` | Pull embedded PNGs from `.dfm`; writes `toolbar-order.txt` for `ImageIndex` order |
| `scripts/verify_png_imagelist_assets.py` | CI/smoke: valid PNGs, manifest coverage, optional 48×48 RGBA |
| `scripts/extract_dfm_app_icon.py` | Build `.ico` from embedded `TImage` on login/splash (not toolbar PNGs) |
| `scripts/vendor_pa_png_imagelist.sh <lazarus/>` | Install `pa_png_imagelist.pas` into the app |
| `templates/lazarus/pa_png_imagelist.pas` | **Canonical** load logic (alpha-safe on GTK/Linux) |
| `templates/lazarus/app_assets.pas` | Optional helpers: toolbar manifest + `Application.Icon` (any port source) |

## Load rules (do not regress)

1. **Do** load with `TPortableNetworkGraphic` → `TBitmap.Assign` → `TImageList.Add(Bmp, nil)` via `PaImageListAddPngFile`.
2. **Optional fallback:** `AddMasked` with a **toolbar background** chroma color (`PA_PNG_CHROMA_OFFICE_RIBBON` for SpkToolbar Office style), not `clFuchsia`.
3. **Do not** use `TLazIntfImage.CreateBitmaps` on Linux (often raises *Failed to create handles*).
4. **Do not** use `LoadFromRawImage` + `Add` for toolbar PNGs on GTK (icons show as random RGBA noise).
5. **Do not** paint PNGs with `Canvas.StretchDraw` onto an opaque bitmap unless using chroma-key fallback.
6. Set `ActionList.Images` **and** toolbar/ribbon `Images` / `LargeImages` **after** building buttons; call `ForceRepaint` on `TSpkToolbar` when tabs are created at runtime.

## Typical workflow

```bash
# From Delphi form with TPngImageList
python3 scripts/extract_dfm_pnglist.py delphi/uPrincipal.dfm lazarus/assets/toolbar

python3 scripts/vendor_pa_png_imagelist.sh lazarus

python3 scripts/verify_png_imagelist_assets.py lazarus/assets/toolbar \
  --manifest lazarus/assets/toolbar/toolbar-order.txt --size 48 48 --require-rgba
```

In `FormCreate`:

```pascal
uses pa_png_imagelist;

PaImageListClearSized(ImageList1, 48, 48);
PaImageListLoadOrderFile(ImageList1,
  PaResolveExecutableAssetsDir('assets' + PathDelim + 'toolbar', ''),
  'toolbar-order.txt',
  PaPngChromaOfficeRibbon);
ActionList1.Images := ImageList1;
```

Ship `assets/toolbar/` next to the executable (`lazarus/bin/assets/toolbar` in dev).

### Runtime asset paths

`PaResolveExecutableAssetsDir` searches (in order): `PA_ASSETS_DIR` or `BELA_ASSETS_DIR` (optional), then `assets/<subdir>` next to `ParamStr(0)`, then `../assets/...` and `../../assets/...` (covers `lazarus/bin` **and** `lazarus/lib/<cpu>-<os>` when running from the IDE). Marker files: `toolbar-order.txt` (toolbar); under `assets/app`, default `app.ico` or override with env `PA_APP_ICON` (`PaAppIconFileName` also accepts legacy `salao.ico`).

### Application icon (window / taskbar)

Do **not** reuse a random toolbar PNG. Either vendor the Delphi project `.ico` (`MAINICON`) as `assets/app/<app>.ico`, or extract the login splash logo:

```bash
python3 scripts/extract_dfm_app_icon.py --dfm uLogin.dfm --image Image1 \
  --crop 200x200+46+22 --out-ico lazarus/assets/app/salao.ico
```

Load at startup (`Application.Icon.LoadFromFile`) after resolving `assets/app` with the same helper.

## Ribbon (`TSpkToolbar`)

- Bind `FRibbon.LargeImages := ImageList1` after `BuildPrincipalRibbon`.
- Set each large button `LargeImageIndex := Action.ImageIndex` (same order as Delphi `ImageIndex`).

See also [lcl-delphi-mapping.md](lcl-delphi-mapping.md) (Delphi) and [lazarus-gui-patterns.md](lazarus-gui-patterns.md) (any language).