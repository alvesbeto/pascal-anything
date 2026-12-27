# Delphi VCL → Lazarus LCL mapping (agents)

**English** · [Português (Brasil)](lcl-delphi-mapping.pt-BR.md) · [stack.md](stack.md)

Use this when lifting `.dfm` forms to `.lfm`. **Do not flatten menus** or drop events. **Open source / free-first** ([stack.md](stack.md)): map paid Delphi/TMS/DevExpress controls to LCL or maintained **Lazarus CCR** packages — never to unrelated shortcuts (e.g. ribbon → tab control) when a free ribbon exists.

## Component substitution (common)

| Delphi (VCL / TMS / Indy) | LCL / FPC (free) | Notes |
| --- | --- | --- |
| `TForm` | `TForm` | `{$R *.lfm}`; `TForm.Menu := MainMenu` for menu bar |
| `TMainMenu` + `TMenuItem` | same | Cascade: child `TMenuItem` under parent; separator `Caption = '-'` |
| `TPopupMenu` | same | `Grid.PopupMenu := PopupMenu1`; every item needs `OnClick` or `Action` |
| `TActionManager` / `TAction` | `TActionList` + `TAction` | One list per app or form; `Images = ImageList1` |
| `TToolBar` / `TToolButton` | same (`ComCtrls`, `ToolWin`) | `ToolButton.Action := act...`; declare **every** `TToolButton` on the form class |
| `TBitBtn` | `TBitBtn` (`Buttons`) | `Glyph` from `TImageList` or `Kind` + `NumGlyphs` |
| `TSpeedButton` | `TSpeedButton` (`Buttons`) | `Glyph`, `GroupIndex`, `AllowAllUp` |
| `TAdvToolBar*` / `TAdvGlowButton` | `TPageControl` + `TToolBar` + `TToolButton` + `TActionList` | Tab captions = ribbon pages; actions carry captions and images |
| `TPngImageList` / `TImageList` | `TImageList` + `pa_png_imagelist.pas` | See [png-imagelist.md](png-imagelist.md); extract PNGs with `extract_dfm_pnglist.py` |
| `TDBGrid` / `TSQLQuery` | same (`SQLDBLaz`) | `Transaction` on connection **and** each query |
| `TDataSource` | same | `DataSet := Qry...` |
| `TDateTimePicker` | `TDateTimePicker` (`DateTimeCtrls` package) | Add `DateTimeCtrls` to `.lpi` |
| `TDBLookupComboBox` | same | `ListSource` / `KeyFields` / `ListField` |
| `TDBNavigator` | same | `DataSource := Ds...`; **no `Flat := True` on GTK**; fixed `Left`/`Top` like `.dfm` when possible |
| `TDBCtrlGrid` | `TDBGrid` or CCR grid | **Do not** set `DefaultRowHeight` to panel height (56); see [lcl-layout-fidelity.md](lcl-layout-fidelity.md) |
| `TMonthCalendar` | `TCalendar` (`Calendar`) | Prefer over dropdown `TDateTimePicker` when Delphi used month calendar |
| QuickReport / `RLReport` (Fortes) | FortesReport CE only (`frce`, `TRLReport`, `.fr3`) | [fortesreport-ce-reference.md](fortesreport-ce-reference.md) |

## Properties agents miss

| Area | Delphi | Lazarus LCL |
| --- | --- | --- |
| Main menu on form | `Menu = MainMenu1` on form | Same in `.lfm`; field `MainMenu1: TMainMenu` on class |
| Popup on control | `PopupMenu = PopupMenu1` | Same; **must** declare `PopupMenu1` and items on form class |
| Action on control | `Action = actSave` | Same; wire `OnExecute` on `TAction`, not duplicate `OnClick` on button |
| Shortcuts | `TAction.ShortCut` | Same; menu item with `Action := act...` picks it up |
| Images on actions | `TAction.ImageIndex`, `ActionList.Images` | `ActionList1.Images := ImageList1`; each `TAction.ImageIndex` |
| `TToolButton` | `Action`, `DropdownMenu`, `Style` | Prefer `Action := act...`; `tbsDivider` / `tbsSeparator` for gaps |
| `Align` / `Anchors` | same names | Copy from `.dfm`; `ClientHeight` / `ClientWidth` on forms |
| DB grid | `Columns`, `PopupMenu` | Port `TColumn` titles; attach popup |

## Events

- Map `OnClick` → `OnClick` (same name on form class).
- `OnExecute` on `TAction` replaces Delphi action manager execute handlers.
- Grid: `OnDrawColumnCell`, `OnDblClick`, `PopupMenu` context before porting logic.
- **Order:** load `.lfm` fields on the class first; then handler names in `.pas` must match `.lfm` (`OnCreate = FormCreate`).

## `.dfm` → `.lfm` workflow

1. Convert form text: `object` tree, properties (Lazarus IDE **delphi2laz** or manual).
2. Run `python3 scripts/lfm_field_audit.py lazarus/` — every streamed control has a Pascal field.
3. Run `python3 scripts/dfm_lcl_gui_audit.py <delphi-root> lazarus/` — menus, popups, actions vs port.
3b. Run `python3 scripts/dfm_lfm_layout_audit.py <delphi-root> lazarus/` — positions, sizes, GTK overlap risks ([lcl-layout-fidelity.md](lcl-layout-fidelity.md)).
3c. Run `python3 scripts/dfm_lfm_property_event_audit.py <delphi-root> lazarus/` — `DataField`, `DataSource`, `On*`, missing controls.
4. Extract toolbar PNGs: `extract_dfm_pnglist.py` → `verify_png_imagelist_assets.py` → vendor `pa_png_imagelist.pas` → load with `PaImageListAddPngFile` ([png-imagelist.md](png-imagelist.md)). **Do not** use `CreateBitmaps` or `LoadFromRawImage`+`Add` on GTK (broken icons).
5. **LCL toolbar icons**: assign `TToolBar.Images` (and action `ImageIndex`); `TActionList.Images` alone does not paint on `TToolButton`.
6. **Strip Delphi-only `.lfm` properties** after `.dfm` lift (e.g. `UseFourDigitYear` on `TDateTimePicker` — VCL-only; causes runtime “Unknown property”). `lfm_field_audit.py` flags these.
7. **`TDateTimePicker` (DateTimeCtrls package)**: Delphi `TimeFormat = 'hh:mm:ss'` → LCL `TimeFormat = tf24` and `TimeDisplay = tdHMS` when seconds are needed.
8. **Delphi TMS / DevExpress ribbons** (`TAdvToolBarPager`, `TRibbon`): prefer Lazarus CCR **[SpkToolbar](https://wiki.freepascal.org/SpkToolbar)** (`TSpkToolbar` + panes + `TSpkLargeButton` + `TAction`). Do not replace ribbon shells with `TPageControl` tab strips unless the user asks for a simplified layout.
9. **OSS audit:** `python3 scripts/delphi_oss_component_audit.py <delphi-root> lazarus/` — lists commercial types in `.dfm`, blocks forbidden shell substitutions (e.g. ribbon → `TPageControl` on `uprincipal`).
10. Add missing units to `.lpr` `uses` (`ComCtrls`, `Menus`, `Buttons`, `ImgList`, `ActnList`).
11. Build with `lazbuild`; smoke GUI.

## Menu trees (non-negotiable)

```
object MainMenu1: TMainMenu
  ...
  object miArquivo: TMenuItem
    Caption = 'Arquivo'
    object miSair: TMenuItem
      Action = actSair
    end
  end
  object miSeparador: TMenuItem
    Caption = '-'
  end
end
```

- **Never** replace a multi-level `TMainMenu` with a flat `TMainMenu` unless the original was flat.
- **Popup:** replicate item count and captions; same handlers or shared `TAction`.

## Paid / missing components

Document in crate `known-diffs.jsonl` when behavior or chrome differs. Implement minimum viable LCL equivalent (e.g. ribbon → `TPageControl` + toolbars).

## References

- [lcl-components-reference.md](lcl-components-reference.md) — LCL palette fichas (when/how, properties, events, GTK)
- [Lazarus Wiki — LCL](https://wiki.freepascal.org/LCL) · [LCL Components](https://wiki.freepascal.org/LCL_Components)
- [Lazarus Wiki — VCL to LCL](https://wiki.lazarus.freepascal.org/index.php?title=Delphi_Converter)
- [Menus](https://wiki.lazarus.freepascal.org/Menus)
- [TActionList](https://wiki.lazarus.freepascal.org/TActionList)