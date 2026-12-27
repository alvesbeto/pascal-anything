# LCL — referência de componentes para agentes

**Português (Brasil)** · [English](lcl-components-reference.md) · [LCL wiki index](https://wiki.freepascal.org/LCL) · [LCL Components tutorials](https://wiki.freepascal.org/LCL_Components)

Use ao escolher controles em **qualquer** port GUI Lazarus (Delphi VCL, outros desktops, app novo). Prefira estes a widgets ad hoc. Combine com [lcl-delphi-mapping.md](lcl-delphi-mapping.md), [lcl-layout-fidelity.md](lcl-layout-fidelity.md), and [lazarus-gui-patterns.md](lazarus-gui-patterns.md).

**Relatórios** bandeados/impressão **não** são LCL — obrigatório [FortesReport CE](fortesreport-ce-reference.md).

## Hierarquia de classes (modelo mental)

| Tipo | Base | Papel |
|------|------|------|
| `TComponent` | — | Não visual: menus, actions, datasets, dialogs, timers |
| `TControl` | `TControl` | Visual, sem HWND obrigatório: `TLabel`, `TImage`, `TPaintBox` |
| `TWinControl` | `TWinControl` | Janela filha nativa, foco, tab order: `TEdit`, `TPanel`, `TButton` |

**Units / pacotes:** `Forms` (`TForm`, `TFrame`), `StdCtrls`, `ExtCtrls`, `ComCtrls`, `Dialogs`, `Menus`, `ActnList`, `DBCtrls`, `DB`, SQLdb units, optional packages (`DateTimeCtrls`, `TAChart`, SynEdit, VirtualTreeView, …).

## Regras transversais

| Tópico | Regra |
|-------|------|
| Comandos | `TActionList` + `TAction`; menu/toolbar/popup `Action := act…` |
| Menu principal | `TForm.Menu := MainMenu1` in `.lfm` |
| Status | `TStatusBar` + `TStatusPanels`, não um `TPanel` |
| Layout | Copie métricas do `.dfm`; `DesignTimePPI = 96`; `Application.Scaled := False` on GTK ao espelhar Delphi |
| Labels GTK | +2 px entre label e edit abaixo ([lcl-layout-fidelity.md](lcl-layout-fidelity.md)) |
| Ícones da toolbar | Assign `TToolBar.Images`; `TActionList.Images` sozinho não desenha glifos em `TToolButton` |
| Paridade LFM | Cada filho `.lfm` → campo na classe do form; `python3 scripts/lfm_field_audit.py lazarus/` |
| Listas grandes | Prefira `TVirtualStringTree` a `TListBox` com milhares de linhas `TListBox` |
| IDE design-time (Luni) | Mesmas regras LCL; wizard/templates usam `TForm` + standard palette components |

---

## Formulários (`Forms`)

### TForm

- **Quando:** Application window, dialog (`BorderStyle = bsDialog`), wizard page host.
- **Propriedades:** `Caption`, `ClientWidth`/`ClientHeight`, `Position`, `BorderStyle`, `KeyPreview`, `Menu`, `Icon`, `DesignTimePPI`.
- **Eventos:** `OnCreate`, `OnShow`, `OnClose`, `OnCloseQuery`, `OnResize`, `OnKeyDown`.
- **GTK:** Disable scaling when lifting Delphi 96 DPI layouts; verify client size on GTK vs Windows.
- **Como:** `Application.CreateForm`; modal `ShowModal` + `ModalResult`; modeless `Show`.

### TFrame

- **Quando:** Reusable UI block embedded in multiple forms (user control).
- **Propriedades:** Same layout props as form minus border icons; `Enabled` cascades to children.
- **Eventos:** `OnResize`, `OnEnter`/`OnExit`.
- **GTK:** Prefer `Align`/`Anchors` inside parent; avoid absolute coords copied from a full form without adjustment.
- **Como:** Drop on form; optional `TFrame` descendant unit per feature.

---

## Aba Standard (`StdCtrls`, `Menus`, `ActnList`)

### TMainMenu

- **Quando:** Menu bar on the main form.
- **Propriedades:** `Items` (`TMenuItem` tree), `OwnerDraw` (rare).
- **Eventos:** (usually on items) `OnClick` via `TAction`.
- **GTK / macOS:** Requires `Form.Menu` assignment; nested submenus must stay nested ([stack.md](stack.md)).
- **Como:** Root `TMenuItem`s; separator `Caption = '-'`.

### TPopupMenu

- **Quando:** Context menu on controls.
- **Propriedades:** `Items`, `PopupComponent` (set at popup time).
- **Eventos:** Item `OnClick` or `Action`.
- **GTK:** Attach `PopupMenu` on `TTreeView`, `TListView`, grids, tabs.
- **Como:** `Popup(X, Y)` or assign `PopupMenu` property.

### TActionList / TAction

- **Quando:** Any command used from menu, toolbar, shortcut, or popup.
- **Properties (action):** `Caption`, `Hint`, `ShortCut`, `Enabled`, `Checked`, `ImageIndex`, `OnExecute`, `OnUpdate`.
- **Eventos:** `OnExecute`, `OnUpdate` (enable/check state).
- **GTK:** Centralize state; avoid duplicating `Enabled` on menu and button separately.
- **Como:** Non-visual on form/datamodule; bind UI via `Action := actFoo`.

### TButton

- **Quando:** Primary/secondary push actions (OK, Apply, Cancel).
- **Propriedades:** `Caption`, `ModalResult`, `Default`, `Cancel`, `Enabled`, `Images`/`ImageIndex` (if used).
- **Eventos:** `OnClick` (omit if using `Action` or `ModalResult`).
- **GTK:** `Default`/`Cancel` work on modal forms; test focus ring.
- **Como:** Dialogs: `ModalResult` closes form; main window: call logic unit from `OnClick`/`Action`.

### TLabel

- **Quando:** Static text, field captions.
- **Propriedades:** `Caption`, `Alignment`, `Layout`, `FocusControl` (associate with edit), `AutoSize`, `WordWrap`.
- **Eventos:** `OnClick` (hyperlink-style rare).
- **GTK:** Allow ≥18 px vertical gap to next edit (+2 px vs Delphi) — [lcl-layout-fidelity.md](lcl-layout-fidelity.md).
- **Como:** `FocusControl := EdName` for accessibility.

### TEdit

- **Quando:** Single-line text input.
- **Propriedades:** `Text`, `MaxLength`, `PasswordChar`, `ReadOnly`, `CharCase`, `NumbersOnly`.
- **Eventos:** `OnChange`, `OnExit`, `OnKeyPress`, `OnEnter`.
- **GTK:** IME and font metrics differ; test accented input.
- **Como:** Validate on `OnExit` or before save; masked input → **TMaskEdit**.

### TMemo

- **Quando:** Multiline plain text, logs, simple notes.
- **Propriedades:** `Lines`, `ScrollBars`, `ReadOnly`, `WantReturns`, `WordWrap`.
- **Eventos:** `OnChange`, `OnKeyPress`.
- **GTK:** Large text OK; for code editing use **TSynEdit**.
- **Como:** `Lines.Text` / `Lines.Add`; find/replace → **TFindDialog** + handlers.

### TToggleBox

- **Quando:** Boolean state with pressed-button chrome (uncommon).
- **Propriedades:** `Checked`, `Caption`.
- **Eventos:** `OnChange`.
- **GTK:** Prefer **TCheckBox** unless mimicking legacy UI.
- **Como:** Same as checkbox semantically.

### TCheckBox

- **Quando:** Independent boolean option.
- **Propriedades:** `Checked`, `Caption`, `AllowGrayed` (tri-state if supported).
- **Eventos:** `OnChange`, `OnClick`.
- **GTK:** Tri-state may differ from Windows; document in `known-diffs.jsonl` if required.
- **Como:** Bind to record field or `TAction.Checked`.

### TRadioButton

- **Quando:** Exclusive choice within a group.
- **Propriedades:** `Checked`, `Caption`, `TabStop`.
- **Eventos:** `OnChange`.
- **GTK:** Parent **TGroupBox** / **TRadioGroup** required for mutual exclusion.
- **Como:** One checked per container.

### TListBox

- **Quando:** Simple string list, single/multi select.
- **Propriedades:** `Items`, `ItemIndex`, `MultiSelect`, `Style`, `Sorted`.
- **Eventos:** `OnClick`, `OnDblClick`, `OnSelectionChange`.
- **GTK:** Slow with huge lists; virtualize → **TVirtualStringTree**.
- **Como:** `Items[i]`; owner-draw only when necessary.

### TComboBox

- **Quando:** Pick from list and optionally type custom value.
- **Propriedades:** `Items`, `ItemIndex`, `Text`, `Style` (`csDropDownList` = pick only), `AutoComplete`.
- **Eventos:** `OnChange`, `OnSelect`, `OnCloseUp`.
- **GTK:** Dropdown height/platform theme varies.
- **Como:** `csDropDownList` for enums; editable combo for search-as-you-type.

### TScrollBar

- **Quando:** Standalone scroll (custom UI); rarely needed.
- **Propriedades:** `Min`, `Max`, `Position`, `PageSize`, `Kind`.
- **Eventos:** `OnScroll`, `OnChange`.
- **GTK:** Prefer control’s built-in scroll (**TScrollBox**).
- **Como:** Buddy to custom-painted view.

### TGroupBox

- **Quando:** Visual grouping with caption.
- **Propriedades:** `Caption`, `Align`, `Color`.
- **Eventos:** None critical.
- **GTK:** Do not rely on border for layout only — use `Align` children.
- **Como:** Container for radios/checks.

### TRadioGroup

- **Quando:** Several exclusive options with single `ItemIndex`.
- **Propriedades:** `Items`, `ItemIndex`, `Columns`.
- **Eventos:** `OnClick`, `OnSelectionChanged`.
- **GTK:** Easier than multiple **TRadioButton** for porting Delphi `TRadioGroup`.
- **Como:** `ItemIndex` ↔ enum in code.

### TCheckGroup

- **Quando:** Multiple checks encoded as bit mask / set.
- **Propriedades:** `Items`, `Checked[]`, `Columns`.
- **Eventos:** `OnClick`, `OnItemClick`.
- **GTK:** Test check alignment with multi-column layout.
- **Como:** Read `Checked[i]` into set type.

### TPanel

- **Quando:** Layout container, toolbars host, grouping.
- **Propriedades:** `Align`, `Anchors`, `BevelOuter`, `Caption` (avoid caption for layout-only), `Color`.
- **Eventos:** `OnResize`, `OnClick`.
- **GTK:** Primary layout workhorse with `Align = alTop/alClient/alBottom`.
- **Como:** Avoid business logic in panel events.

### TFrame

*(Listed under Forms — also on Standard palette in some versions.)*

---

## Aba Additional (`ExtCtrls`, `Grids`)

### TBitBtn

- **Quando:** Buttons with glyph kind (OK/Cancel/Help) Delphi-style.
- **Propriedades:** `Kind`, `Glyph`, `NumGlyphs`, `ModalResult`.
- **Eventos:** `OnClick`.
- **GTK:** Glyph kits differ; PNG toolbars often use **TButton** + **TImageList**.
- **Como:** `Kind = bkOK` etc. on dialogs.

### TSpeedButton

- **Quando:** Flat/toolbar toggle without full **TToolBar**.
- **Propriedades:** `AllowAllUp`, `GroupIndex`, `Down`, `Flat`, `Glyph`.
- **Eventos:** `OnClick`.
- **GTK:** Prefer **TToolButton** on **TToolBar** for ports with actions.
- **Como:** `GroupIndex` for exclusive toggles.

### TStaticText

- **Quando:** Label with extra draw options (ellipsize, transparent).
- **Propriedades:** `Caption`, `AutoSize`, `ShowAccelChar`, link styles (platform).
- **Eventos:** `OnClick`.
- **GTK:** Use when **TLabel** truncates incorrectly.
- **Como:** Status hints, long filenames.

### TImage

- **Quando:** Display bitmap/icon on form.
- **Propriedades:** `Picture`, `Stretch`, `Proportional`, `Center`, `Transparent`.
- **Eventos:** `OnClick`.
- **GTK:** Prefer PNG via stream; large images cost repaint.
- **Como:** Load at runtime from `assets/`; splash/logo not toolbar PNG ([lazarus-gui-patterns.md](lazarus-gui-patterns.md)).

### TShape / TBevel

- **Quando:** Decorative lines/rectangles/separators.
- **Propriedades:** `Shape` / `Shape` type, `Brush`, `Pen`.
- **Eventos:** None.
- **GTK:** Lightweight; **TDividerBevel** (LazControls) in IDE-style UIs.
- **Como:** Avoid for structural layout.

### TPaintBox

- **Quando:** Custom 2D drawing (`OnPaint`).
- **Propriedades:** `Canvas` in event, `Color`.
- **Eventos:** `OnPaint`, `OnResize`.
- **GTK:** `Invalidate` after data change; no heavy work in paint.
- **Como:** Charts preview light-weight; real charts → **TChart**.

### TNotebook

- **Quando:** Legacy page switch by `PageIndex` without tabs.
- **Propriedades:** `Pages`, `PageIndex`.
- **Eventos:** `OnChange`.
- **GTK:** Prefer **TPageControl**.
- **Como:** Maintenance ports only.

### TLabeledEdit

- **Quando:** Edit with integrated label (compact rows).
- **Propriedades:** `EditLabel.Caption`, `Text`, `LabelPosition`.
- **Eventos:** Edit standard events.
- **GTK:** Check label-edit internal spacing on GTK.
- **Como:** Settings dialogs.

### TSplitter

- **Quando:** User-resizable split between two `Align` neighbours.
- **Propriedades:** `Align`, `MinSize`, `ResizeStyle`.
- **Eventos:** `OnMoved`.
- **GTK:** Place between e.g. `alLeft` tree and `alClient` editor.
- **Como:** Order in `.lfm` affects which control resizes.

### TPairSplitter

- **Quando:** Two-pane split with dedicated API.
- **Propriedades:** `Orientation`, splitter position props.
- **Eventos:** On position change.
- **GTK:** Alternative to **TSplitter** for IDE layouts.
- **Como:** Master/detail panes.

### TTrayIcon

- **Quando:** System tray / status icon apps.
- **Propriedades:** `Icon`, `Hint`, `Visible`, `PopupMenu`, `BalloonTitle/Hint`.
- **Eventos:** `OnBalloonClick`, `OnClick`, `OnDblClick`.
- **GTK:** Tray support depends on desktop environment; test on target distro.
- **Como:** Minimize-to-tray patterns; show `TPopupMenu`.

### TControlBar

- **Quando:** Dockable toolbars (legacy Delphi style).
- **Propriedades:** Bands, `AutoSize`.
- **Eventos:** Band events.
- **GTK:** Often replaced by fixed **TToolBar** rows in ports.
- **Como:** Preserve only if original used dock UI.

### TFlowPanel

- **Quando:** Wrapping row of controls (tags, chips).
- **Propriedades:** `FlowStyle`, `Wrap`, `AutoWrap`.
- **Eventos:** `OnResize`.
- **GTK:** Good for filter chip rows.
- **Como:** Add controls as children; auto layout.

### TMaskEdit

- **Quando:** Partially fixed format (phone, date part).
- **Propriedades:** `EditMask`, `Text`.
- **Eventos:** `OnChange`, `OnKeyPress`.
- **GTK:** Mask parsing differs; always validate semantics in code.
- **Como:** Prefer **TDateEdit** / **TDateTimePicker** for dates.

### TCheckListBox

- **Quando:** List with per-line checkbox.
- **Propriedades:** `Items`, `Checked[i]`, `ItemEnabled[i]`.
- **Eventos:** `OnClickCheck`, `OnItemClick`.
- **GTK:** Used for multi-select feature lists.
- **Como:** Read checked indices on OK.

### TScrollBox

- **Quando:** Scrollable form area larger than viewport.
- **Propriedades:** `HorzScrollBar`, `VertScrollBar`, `AutoScroll`.
- **Eventos:** `OnResize`.
- **GTK:** Children use `Anchors` inside scroll box.
- **Como:** Preference dialogs with many fields.

### TApplicationProperties

- **Quando:** App-wide hint/behavior settings.
- **Propriedades:** `ShowHint`, `HintShowSeconds`, `Title`, `UpdateFormatSettings`.
- **Eventos:** Hint events.
- **GTK:** Set once on main form.
- **Como:** Central hint configuration.

### TStringGrid / TDrawGrid

- **Quando:** Spreadsheet-like UI without DB; property sheets.
- **Propriedades:** `ColCount`, `RowCount`, `Cells`, `Options`, `FixedCols`, `FixedRows`, `OnGetEditText`/`OnSetEditText`.
- **Eventos:** `OnSelectCell`, `OnDblClick`, draw grid `OnDrawCell`.
- **GTK:** Do not confuse with **TDBGrid**; row height ~20 px unless deliberate ([lcl-layout-fidelity.md](lcl-layout-fidelity.md)).
- **Como:** **TValueListEditor** for name/value pairs.

### TColorBox / TColorListBox

- **Quando:** Pick from fixed palette inline.
- **Propriedades:** `Selected`, `Items`/`Colors`.
- **Eventos:** `OnChange`.
- **GTK:** **TColorDialog** for full picker.
- **Como:** Theme color pickers.

### TValueListEditor

- **Quando:** Two-column name/value grid (like object inspector lite).
- **Propriedades:** `Strings`, `Titles`, `ItemProps`.
- **Eventos:** `OnEditClick`, `OnValidate`.
- **GTK:** Strings in UTF-8; used in options dialogs.
- **Como:** Serialize to INI/JSON.

---

## Aba Common Controls (`ComCtrls`, `DateTimeCtrls`)

### TTrackBar

- **Quando:** Slider for numeric range (volume, zoom).
- **Propriedades:** `Min`, `Max`, `Position`, `Frequency`, `TickMarks`.
- **Eventos:** `OnChange`, `OnTracking`.
- **GTK:** `OnChange` fires often while dragging — debounce if costly.
- **Como:** Link label showing `Position`.

### TProgressBar

- **Quando:** Long operation feedback.
- **Propriedades:** `Min`, `Max`, `Position`, `Step`, `Style` (`pbstMarquee` indeterminate).
- **Eventos:** None (update from code).
- **GTK:** Never block UI thread while advancing.
- **Como:** `StepIt` in loop; use worker thread + `QueueAsyncCall`.

### TTreeView

- **Quando:** Hierarchical data (folders, XML, categories).
- **Propriedades:** `Items`, `Images`, `Indent`, `ShowLines`, `Selected`.
- **Eventos:** `OnChange`, `OnExpanded`, `OnDblClick`, drag-drop events.
- **GTK:** Large trees → **TVirtualStringTree** + **TImageList**.
- **Como:** `Items.AddChild`; optional `TPopupMenu`.

### TListView

- **Quando:** Multi-column lists, details view, icons.
- **Propriedades:** `ViewStyle`, `Columns`, `Items`, `LargeImages`/`SmallImages`, `CheckBoxes`.
- **Eventos:** `OnSelectItem`, `OnDblClick`, `OnColumnClick`.
- **GTK:** `vsReport` for grids; sort via `OnColumnClick`.
- **Como:** Fill `Items` or virtual modes in CCR.

### TStatusBar

- **Quando:** Application status line.
- **Propriedades:** `Panels` (`Text`, `Width`, `Style`), `SimplePanel`.
- **Eventos:** `OnDrawPanel` (owner draw panels).
- **GTK:** Required pattern vs ad-hoc labels ([stack.md](stack.md)).
- **Como:** Panel 0 auto width; fixed widths for clock/version.

### TToolBar / TToolButton

- **Quando:** Command bars with icons.
- **Propriedades:** Toolbar `ButtonWidth/Height`, `Images`/`HotImages`; button `Action`, `Style` (`tbsDropDown`), `DropdownMenu`.
- **Eventos:** `OnClick` (if no Action).
- **GTK:** **Must** set toolbar `Images`; verify PNG list ([png-imagelist.md](png-imagelist.md)).
- **Como:** One `TAction` per command.

### TCoolBar

- **Quando:** Legacy banded coolbar UI.
- **Propriedades:** Bands with controls.
- **Eventos:** Band events.
- **GTK:** Rare in new ports; use **TToolBar**.
- **Como:** Delphi fidelity only.

### TUpDown

- **Quando:** Spinner buddy for edit.
- **Propriedades:** `Associate`, `Min`, `Max`, `Position`, `Increment`.
- **Eventos:** `OnChanging`, `OnClick`.
- **GTK:** Prefer **TSpinEdit** for new UI.
- **Como:** Links to **TEdit** buddy.

### TPageControl / TTabSheet

- **Quando:** Tabbed regions (main navigation, inspectors).
- **Propriedades:** `ActivePageIndex`, `TabIndex`, sheet `Caption`, `Images`.
- **Eventos:** `OnChange` (page change), `OnChanging`.
- **GTK:** Each sheet hosts `alClient` content; attach `PopupMenu` on tabs if needed.
- **Como:** Lazy-create heavy tabs on first show optional.

### TTabControl

- **Quando:** Tabs without separate page hosts (rare).
- **Propriedades:** `Tabs`, `TabIndex`.
- **Eventos:** `OnChange`.
- **GTK:** Prefer **TPageControl** for form children.
- **Como:** Legacy Delphi controls.

### THeaderControl

- **Quando:** Clickable column headers (custom lists).
- **Propriedades:** `Sections`, drag reorder.
- **Eventos:** `OnSectionClick`, `OnSectionTrack`.
- **GTK:** **TListView** includes headers in report mode.
- **Como:** Custom drawn lists.

### TImageList

- **Quando:** Shared 16/24/32 px icon strips.
- **Propriedades:** `Width`, `Height`, `Masked`, images count.
- **Eventos:** N/A.
- **GTK:** Load via `pa_png_imagelist` template — not raw GTK-unsafe loaders ([png-imagelist.md](png-imagelist.md)).
- **Como:** `ImageIndex` on toolbar/listview.

### TPopupNotifier

- **Quando:** Balloon near tray corner.
- **Propriedades:** `Title`, `Text`, `Timeout`, `Color`.
- **Eventos:** `OnClick`.
- **GTK:** Limited vs Windows; test DE.
- **Como:** Non-modal notifications.

### TDateTimePicker *(package `DateTimeCtrls`)*

- **Quando:** Compact date and/or time entry.
- **Propriedades:** `Kind` (`dtkDate`/`dtkTime`), `Date`, `Time`, `TimeFormat`, `TimeDisplay`, `ShowCheckbox`.
- **Eventos:** `OnChange`, `OnDropDown`.
- **GTK:** Seconds need `TimeDisplay = tdHMS` and `TimeFormat = tf24` (Delphi `hh:mm:ss` mapping — [lcl-delphi-mapping.md](lcl-delphi-mapping.md)).
- **Como:** Add package to `.lpi` `RequiredPackages`.

---

## Aba Dialogs (não visual, `Dialogs`)

Padrão: coloque no form, chame **`Execute`**, leia propriedades (`FileName`, `Font`, `Color`, etc.) or use **`MessageDlg`**, **`InputQuery`**, **`ShowMessage`** without components.

### TOpenDialog / TSaveDialog

- **Quando:** File pick/save.
- **Propriedades:** `Filter`, `DefaultExt`, `Options` (`ofOverwritePrompt`, `ofFileMustExist`), `InitialDir`.
- **Eventos:** `OnShow`, `OnClose`.
- **GTK:** Native file chooser; filters use `|` syntax.

### TSelectDirectoryDialog

- **Quando:** Folder selection.
- **Propriedades:** `Options`, initial path helpers.
- **Eventos:** `OnShow`.
- **GTK:** Prefer over custom **TDirectoryEdit** only for one-off browse.

### TColorDialog / TFontDialog

- **Quando:** System color/font picker.
- **Propriedades:** `Color`, `Font`, `Options`.
- **Eventos:** `OnShow`.
- **GTK:** Modal; returns `mrOk`.

### TFindDialog / TReplaceDialog

- **Quando:** Search in **TMemo** / **TSynEdit**.
- **Propriedades:** `FindText`, `ReplaceText`, `Options` (case, whole word).
- **Eventos:** `OnFind`, `OnReplace`.
- **GTK:** Modeless find — keep dialog instance on form.

### TTaskDialog

- **Quando:** Modern message boxes (verify buttons, command links).
- **Propriedades:** `Title`, `Text`, `CommonButtons`, `VerificationText`.
- **Eventos:** `OnButtonClicked`.
- **GTK:** Availability varies; fallback `MessageDlg` in `known-diffs.jsonl` if needed.

### TOpenPictureDialog / TSavePictureDialog

- **Quando:** Image file filters.
- **Propriedades:** `Filter`, `FileName`.
- **Eventos:** Standard.
- **GTK:** Same as open dialog.

### TCalendarDialog / TCalculatorDialog

- **Quando:** Modal date/math helper.
- **Propriedades:** Result date/value after `Execute`.
- **Eventos:** N/A.
- **GTK:** Niche; **TDateTimePicker** more common.

### TPrintDialog / TPrinterSetupDialog / TPageSetupDialog

- **Quando:** OS print UI for plain printing.
- **Propriedades:** Printer settings objects.
- **Eventos:** N/A.
- **GTK:** Banded reports → **FortesReport CE** preview/print, not memo dump.

---

## Aba Data Access (`DB`, `Sqldb`, datasets em arquivo)

### TDataSource

- **Quando:** Bridge between any `TDataSet` and data-aware controls.
- **Propriedades:** `DataSet`, `Enabled`.
- **Eventos:** `OnDataChange`, `OnStateChange`, `OnUpdateData`.
- **GTK:** Class name case `TDataSource` in `.lfm` (pitfall audit).
- **Como:** One source per logical dataset in forms.

### TMemDataset / TBufDataset

- **Quando:** In-memory tables, buffering, save/load snapshots.
- **Propriedades:** Field defs, `Active`.
- **Eventos:** Dataset events.
- **GTK:** Headless-friendly; good for prototypes.
- **Como:** Replace `TClientDataSet` patterns in Delphi ports.

### TCSVDataSet / TSdfDataSet / TFixedFormatDataSet

- **Quando:** Text file as table.
- **Propriedades:** `FileName`, delimiter/format props.
- **Eventos:** Dataset events.
- **GTK:** Encoding UTF-8; path via `UTF8` APIs.
- **Como:** Import/export pipelines.

### TDbf

- **Quando:** dBase/DBF legacy files.
- **Propriedades:** `TableName`, indexes.
- **Eventos:** Standard dataset.
- **GTK:** Legacy ERP ports.
- **Como:** Prefer SQLdb for new apps.

---

## Aba Data Controls (`DBCtrls`, `DateTimeCtrls`)

Padrão: always set **`DataSource`** + **`DataField`** (and lookup `KeyField`/`ListField`/`ListSource`).

### TDBNavigator

- **Quando:** Record navigation / post / delete UI.
- **Propriedades:** `DataSource`, `VisibleButtons`, `Hints`, avoid **`Flat := True` on GTK**.
- **Eventos:** `OnClick` (custom buttons).
- **GTK:** Flat breaks glyphs — [lcl-layout-fidelity.md](lcl-layout-fidelity.md).
- **Como:** Match `.dfm` position.

### TDBText / TDBEdit / TDBMemo / TDBImage

- **Quando:** Display/edit single field.
- **Propriedades:** `DataField`, `DataSource`, `ReadOnly` (where applicable).
- **Eventos:** `OnChange`, `OnEnter`/`OnExit`.
- **GTK:** Label gap rules for companion labels.
- **Como:** Mirror non-DB counterparts.

### TDBListBox / TDBComboBox / TDBLookupListBox / TDBLookupComboBox

- **Quando:** Field bound to list or lookup table.
- **Propriedades:** Lookup: `KeyField`, `ListField`, `ListSource`.
- **Eventos:** `OnChange`.
- **GTK:** Dropdown list width.
- **Como:** Lookup for foreign keys.

### TDBCheckBox / TDBRadioGroup

- **Quando:** Boolean/enum stored in field.
- **Propriedades:** `DataField`, `Values` (radio).
- **Eventos:** `OnChange`.
- **GTK:** Same as non-DB versions.
- **Como:** `ValueChecked`/`ValueUnchecked` on checkbox.

### TDBGrid

- **Quando:** Tabular browse/edit for dataset.
- **Propriedades:** `Columns`, `DataSource`, `Options`, `TitleFont`; **do not** set huge `DefaultRowHeight` from `TDBCtrlGrid.PanelHeight`.
- **Eventos:** `OnColExit`, `OnDrawColumnCell`, `OnDblClick`.
- **GTK:** Row height ~20 px unless tall-row UI documented.
- **Como:** Column titles from field display labels.

### TDBCalendar / TDBDateTimePicker

- **Quando:** Date field UI.
- **Propriedades:** `DataField`, `DataSource`.
- **Eventos:** `OnChange`.
- **GTK:** Package `DateTimeCtrls` on `.lpi`.
- **Como:** Match Delphi `TDBDateTimePicker` lifts.

### TDBGroupBox

- **Quando:** Group related DB inputs.
- **Propriedades:** `DataSource` (context), children fields.
- **Eventos:** N/A.
- **GTK:** Layout container only.
- **Como:** Rare; usually plain **TGroupBox**.

---

## Aba System

### TTimer

- **Quando:** Periodic lightweight tasks (clock, poll, animation).
- **Propriedades:** `Interval`, `Enabled`.
- **Eventos:** `OnTimer`.
- **GTK:** Keep handler fast; no DB/network blocking.
- **Como:** Disable when form hidden.

### TIdleTimer

- **Quando:** Fire after idle period.
- **Propriedades:** `IdleTime`, `Enabled`.
- **Eventos:** `OnTimer`.
- **GTK:** Background indexing, autosave draft.
- **Como:** Lower priority work.

### TProcess / TProcessUTF8 / TAsyncProcess

- **Quando:** Run external commands.
- **Propriedades:** `Executable`, `Parameters`, `Options`, `ShowWindow`.
- **Eventos:** `OnTerminate` (async).
- **GTK:** Use `TAsyncProcess` + output reader for long jobs.
- **Como:** Avoid shell injection — pass args array.

### TSimpleIPCClient / TSimpleIPCServer

- **Quando:** Single-instance app, helper process RPC lite.
- **Propriedades:** `ServerID`, queues/messages.
- **Eventos:** `OnMessage`.
- **GTK:** Local machine IPC.
- **Como:** Mutex alternative on Windows.

### TXMLConfig / TEventLog / TLazComponentQueue

- **Quando:** XML app config; Windows event log; internal queue (IDE).
- **Propriedades:** Vary by class.
- **Eventos:** Vary.
- **GTK:** Prefer **TINIPropStorage**/**TJSONPropStorage** for app settings.
- **Como:** Legacy/Windows-specific paths.

### HTML / CHM help components

- **Quando:** `Application.HelpFile`, F1 help integration.
- **Propriedades:** Database paths, viewers.
- **Eventos:** Help viewer events.
- **GTK:** CHM needs `TCHMHelpDatabase` + viewer packages.
- **Como:** IDE-style help systems.

### TServiceManager

- **Quando:** Windows service control from GUI.
- **Propriedades:** Service names.
- **Eventos:** N/A.
- **GTK:** Windows-only meaningful.
- **Como:** Admin tools.

---

## Aba Misc

| Component | When | Key props / events | GTK notes |
|-----------|------|-------------------|-----------|
| **TSpinEdit** / **TFloatSpinEdit** | Numeric entry with arrows | `Value`, `Min`, `Max`, `Increment`, `OnChange` | Prefer over **TUpDown**+edit |
| **TDateEdit** / **TTimeEdit** | Separate date/time fields | `Date`/`Time`, `OnChange` | Package deps |
| **TCalcEdit** | Calculator keypad field | `Value`, `Precision` | Validate format |
| **TFileNameEdit** / **TDirectoryEdit** | Path with browse button | `FileName`, `OnButtonClick` | Wire to dialogs |
| **TEditButton** | Generic ellipsis button edit | `OnButtonClick` | Custom pickers |
| **TFileListBox** / **TFilterComboBox** | Simple file browser UI | `Mask`, `Directory` | Legacy explorers |
| **TComboBoxEx** / **TCheckComboBox** | Extended combo / multi-check | Items, `Checked` | Test dropdown on GTK |
| **TButtonPanel** | OK/Cancel bar | `OKButton`, `CancelButton`, `BorderStyle` | Standard dialog footers |
| **TShellTreeView** / **TShellListView** | OS shell hierarchy | Root paths, `OnChange` | Platform shell API |
| **TINIPropStorage** / **TJSONPropStorage** / **TXMLPropStorage** | Persist window/layout | `Active`, `INIFileName` | JSON for new apps |
| **TMRUManager** | Recent files menu | `MenuItem`, `MaxRecent` | Hook open/save |
| **TStrHolder** | Shared string list component | `Strings` | Legacy |
| **TColorButton** | Button opens color pick | `ButtonColor`, `OnClick` | Lazarus-specific UX |
| **TArrow** | Decorative arrow | `Direction` | Rare |
| **TCalendar** | Month calendar widget | `Date`, `OnChange` | Vs **TDateTimePicker** |

---

## Aba LazControls (widgets nível IDE)

| Component | When | Notes |
|-----------|------|-------|
| **TCheckBoxThemed** | Themed checkbox | Match IDE |
| **TDividerBevel** | Section divider | Settings/forms |
| **TExtendedNotebook** / **TExtendedTabControl** | Tab variants | Complex tab chrome |
| **TListFilterEdit** / **TTreeFilterEdit** / **TListViewFilterEdit** | Filter-as-you-type | Pair with list/tree |
| **TLvlGraphControl** | Mini level graph | Progress/metrics |
| **TShortPathEdit** | Compact path display | Toolbars |
| **TSpinEditEx** / **TFloatSpinEditEx** | Enhanced spin edits | IDE inspectors |

Use when building **IDE-like** or **Luni-style** designers; otherwise standard palette is enough.

---

## Aba RTTI (inspetores de propriedade)

| Component | When |
|-----------|------|
| **TTIEdit**, **TTIComboBox**, **TTIButton**, **TTICheckBox**, **TTILabel**, **TTIGroupBox**, **TTIRadioGroup**, **TTICheckGroup**, **TTICheckListBox**, **TTIListBox**, **TTIMemo**, **TTICalendar**, **TTIImage**, **TTIFloatSpinEdit**, **TTISpinEdit**, **TTITrackBar**, **TTIProgressBar**, **TTIMaskEdit**, **TTIColorButton** | Bind single published property via RTTI |
| **TMultiPropertyLink** | Links object instance to TTI editors |
| **TTIPropertyGrid** / **TTIGrid** | Full object / multi-row property sheet |

**Properties:** `TIObject`, property name paths. **Events:** `OnFilterProperty`, change notifications. **GTK:** Heavy refresh — batch updates. **How:** Object inspectors, runtime theme editors (Luni property surface).

---

## Aba SQLdb (`SQLDBLaz` — bancos servidor)

| Component | When |
|-----------|------|
| **TSQLConnector** | Generic connector |
| **TSQLite3Connection**, **TIBConnection**, **TPQConnection**, **TMySQL*Connection**, **TODBCConnection**, **TOracleConnection**, **TMSSQLConnection**, **TSybaseConnection** | Driver-specific connection |
| **TSQLTransaction** | Transaction scope (**required** before `Open`/`ExecSQL`) |
| **TSQLQuery** | SQL text or params, linked to connection + transaction |
| **TSQLScript** | Run script files |
| **TPQTEventMonitor** / **TFBEventMonitor** | DB events |
| **TFBAdmin** | Firebird admin tasks |
| **TSQLDBLibraryLoader** | Load client `.so`/DLL |

**Armadilhas:** `Connection.Transaction` unset → pitfall audit; never concatenate SQL for user input. **How:** One transaction per operation batch; param queries.

---

## Aba Pascal Script

**TPSScript**, **TPSScriptDebugger**, **TPSDllPlugin**, **TPSImport_*** units: embed Pascal-like scripting. **When:** user macros, configurable rules. **GTK:** Sandboxing is your responsibility. **How:** niche; not default for business apps.

---

## Aba SynEdit (pacote `synedit`)

### TSynEdit

- **Quando:** Source/code/log editor with syntax highlighting, folding, gutter.
- **Propriedades:** `Lines`, highlighter, `Gutter`, `Options`, `Font`.
- **Eventos:** `OnKeyPress`, `OnChange`, completion events.
- **GTK:** Fully owner-drawn — consistent cross-platform; use for IDE/editor ports.
- **Como:** Assign `TSynPasSyn` / `TSynFreePascalSyn` for Pascal.

### TSynCompletion / TSynAutoComplete / TSynMacroRecorder / TSynExporterHTML

- **Quando:** Completion popup, macros, export to HTML.
- **Como:** IDE-grade editing only.

### Syntax highlighters (`TSyn*Syn`)

| Class | Language |
|-------|----------|
| TSynPasSyn | Delphi-style Pascal |
| TSynFreePascalSyn | Free Pascal |
| TSynCppSyn | C/C++ |
| TSynJavaSyn | Java |
| TSynPerlSyn / TSynPythonSyn / TSynPHPSyn / TSynVBSyn | Scripting |
| TSynHTMLSyn / TSynXMLSyn / TSynCssSyn | Markup/style |
| TSynSQLSyn | SQL |
| TSynLFMSyn | Lazarus form |
| TSynDiffSyn | Diffs |
| TSynUNIXShellScriptSyn / TSynBatSyn | Shell |
| TSynIniSyn / TSynPoSyn / TSynTeXSyn | INI / gettext / TeX |
| TSynAnySyn / TSynMultiSyn | Multi-language files |

Extra highlighters: Lazarus CCR `extrasyn` package.

---

## Aba Chart (`TAChart`)

| Component | When |
|-----------|------|
| **TChart** | Graph surface |
| **TListChartSource**, **TRandomChartSource**, **TUserDefinedChartSource**, **TCalculatedChartSource**, **TDbChartSource**, **TIntervalChartSource**, **TDateTimeIntervalChartSource** | Data series feeding chart |
| **TChartToolset** | Zoom/pan tools |
| **TChartAxisTransformations** | Log scale, etc. |
| **TChartStyles** | Line/bar/pie series |
| **TChartLegendPanel**, **TChartNavScrollBar**, **TChartNavPanel**, **TChartListBox**, **TChartExtentLink**, **TChartImageList** | Chrome around chart |

**Events:** `OnAfterDraw`, series click events. **GTK:** Anti-alias via AggPas/BGRA connectors optional. **How:** Bind source → series in object inspector.

---

## Aba IPro (HTML)

| Component | When |
|-----------|------|
| **TIpHtmlPanel** | Render HTML pane |
| **TIpFileDataProvider** / **TIpHtmlDataProvider** / **TIpHttpDataProvider** | HTML content sources |

**GTK:** Lightweight HTML (help, hints); not a full browser engine. **How:** CHM/help popups in IDE.

---

## Virtual Controls (pacote `virtualtreeview`)

### TVirtualStringTree / TVirtualDrawTree

- **Quando:** Huge lists/trees (millions of rows) with owner-draw.
- **Propriedades:** `NodeDataSize`, columns, tree options.
- **Eventos:** `OnGetText`, `OnInitNode`, `OnCompareNodes`, paint events.
- **GTK:** Preferred over filled **TListBox** for ERP grids.
- **Como:** Allocate per-node data in `OnInitNode`; never add all nodes eagerly.

### TVTHeaderPopupMenu

- **Quando:** Column visibility popup on virtual tree headers.
- **Como:** Pair with string tree.

---

## Guia de decisão (rápido)

```text
Command?           → TActionList
Menu bar?          → TMainMenu + Form.Menu
Status?            → TStatusBar
Pick file?         → TOpenDialog / TSaveDialog
Table (DB)?        → TDBGrid + TDataSource
Table (memory)?    → TStringGrid or MemDataset + DB controls
Hierarchy?         → TTreeView (small) / TVirtualStringTree (large)
Tabs?              → TPageControl
Date/time?         → TDateTimePicker (lpi: DateTimeCtrls)
Code editor?       → TSynEdit
Report/print?      → FortesReport CE (not LCL)
Server DB?         → SQLdb components + transactions
```

## Veja também

- [stack.md](stack.md) · [lazarus-gui-patterns.md](lazarus-gui-patterns.md) · [lcl-delphi-mapping.md](lcl-delphi-mapping.md) · [pascal-lazarus-pitfalls.md](pascal-lazarus-pitfalls.md)
- [Wiki — LCL](https://wiki.freepascal.org/LCL) · [Wiki — LCL in various platforms](https://wiki.freepascal.org/The_LCL_in_various_platforms)