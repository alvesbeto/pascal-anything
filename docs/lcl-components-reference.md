# LCL components — reference for agents

**English** · [Português (Brasil)](lcl-components-reference.pt-BR.md) · [LCL wiki index](https://wiki.freepascal.org/LCL) · [LCL Components tutorials](https://wiki.freepascal.org/LCL_Components)

Use this when choosing controls for **any** Lazarus GUI port (Delphi VCL, other desktops, greenfield). Prefer these over custom widgets. Pair with [lcl-delphi-mapping.md](lcl-delphi-mapping.md), [lcl-layout-fidelity.md](lcl-layout-fidelity.md), and [lazarus-gui-patterns.md](lazarus-gui-patterns.md).

**Reporting** on printable/banded UI is **not** LCL — mandatory [FortesReport CE](fortesreport-ce-reference.md).

## Class hierarchy (mental model)

| Type | Base | Role |
|------|------|------|
| `TComponent` | — | Non-visual: menus, actions, datasets, dialogs, timers |
| `TControl` | `TControl` | Visual, no HWND requirement: `TLabel`, `TImage`, `TPaintBox` |
| `TWinControl` | `TWinControl` | Native child window, focus, tab order: `TEdit`, `TPanel`, `TButton` |

**Units:** `Forms` (`TForm`, `TFrame`), `StdCtrls`, `ExtCtrls`, `ComCtrls`, `Dialogs`, `Menus`, `ActnList`, `DBCtrls`, `DB`, SQLdb units, optional packages (`DateTimeCtrls`, `TAChart`, SynEdit, VirtualTreeView, …).

## Cross-cutting rules

| Topic | Rule |
|-------|------|
| Commands | `TActionList` + `TAction`; menu/toolbar/popup `Action := act…` |
| Main menu | `TForm.Menu := MainMenu1` in `.lfm` |
| Status | `TStatusBar` + `TStatusPanels`, not footer `TPanel` |
| Layout | Copy `.dfm` metrics; `DesignTimePPI = 96`; `Application.Scaled := False` on GTK when matching Delphi |
| GTK labels | +2 px gap between label and edit below ([lcl-layout-fidelity.md](lcl-layout-fidelity.md)) |
| Toolbar icons | Assign `TToolBar.Images`; `TActionList.Images` alone does not paint glyphs on `TToolButton` |
| LFM parity | Every `.lfm` child → field on form class; `python3 scripts/lfm_field_audit.py lazarus/` |
| Large lists | Prefer `TVirtualStringTree` over thousand-row `TListBox` |
| Design-time IDE (Luni) | Same LCL rules; wizard/templates use `TForm` + standard palette components |

---

## Forms (`Forms`)

### TForm

- **When:** Application window, dialog (`BorderStyle = bsDialog`), wizard page host.
- **Properties:** `Caption`, `ClientWidth`/`ClientHeight`, `Position`, `BorderStyle`, `KeyPreview`, `Menu`, `Icon`, `DesignTimePPI`.
- **Events:** `OnCreate`, `OnShow`, `OnClose`, `OnCloseQuery`, `OnResize`, `OnKeyDown`.
- **GTK:** Disable scaling when lifting Delphi 96 DPI layouts; verify client size on GTK vs Windows.
- **How:** `Application.CreateForm`; modal `ShowModal` + `ModalResult`; modeless `Show`.

### TFrame

- **When:** Reusable UI block embedded in multiple forms (user control).
- **Properties:** Same layout props as form minus border icons; `Enabled` cascades to children.
- **Events:** `OnResize`, `OnEnter`/`OnExit`.
- **GTK:** Prefer `Align`/`Anchors` inside parent; avoid absolute coords copied from a full form without adjustment.
- **How:** Drop on form; optional `TFrame` descendant unit per feature.

---

## Standard tab (`StdCtrls`, `Menus`, `ActnList`)

### TMainMenu

- **When:** Menu bar on the main form.
- **Properties:** `Items` (`TMenuItem` tree), `OwnerDraw` (rare).
- **Events:** (usually on items) `OnClick` via `TAction`.
- **GTK / macOS:** Requires `Form.Menu` assignment; nested submenus must stay nested ([stack.md](stack.md)).
- **How:** Root `TMenuItem`s; separator `Caption = '-'`.

### TPopupMenu

- **When:** Context menu on controls.
- **Properties:** `Items`, `PopupComponent` (set at popup time).
- **Events:** Item `OnClick` or `Action`.
- **GTK:** Attach `PopupMenu` on `TTreeView`, `TListView`, grids, tabs.
- **How:** `Popup(X, Y)` or assign `PopupMenu` property.

### TActionList / TAction

- **When:** Any command used from menu, toolbar, shortcut, or popup.
- **Properties (action):** `Caption`, `Hint`, `ShortCut`, `Enabled`, `Checked`, `ImageIndex`, `OnExecute`, `OnUpdate`.
- **Events:** `OnExecute`, `OnUpdate` (enable/check state).
- **GTK:** Centralize state; avoid duplicating `Enabled` on menu and button separately.
- **How:** Non-visual on form/datamodule; bind UI via `Action := actFoo`.

### TButton

- **When:** Primary/secondary push actions (OK, Apply, Cancel).
- **Properties:** `Caption`, `ModalResult`, `Default`, `Cancel`, `Enabled`, `Images`/`ImageIndex` (if used).
- **Events:** `OnClick` (omit if using `Action` or `ModalResult`).
- **GTK:** `Default`/`Cancel` work on modal forms; test focus ring.
- **How:** Dialogs: `ModalResult` closes form; main window: call logic unit from `OnClick`/`Action`.

### TLabel

- **When:** Static text, field captions.
- **Properties:** `Caption`, `Alignment`, `Layout`, `FocusControl` (associate with edit), `AutoSize`, `WordWrap`.
- **Events:** `OnClick` (hyperlink-style rare).
- **GTK:** Allow ≥18 px vertical gap to next edit (+2 px vs Delphi) — [lcl-layout-fidelity.md](lcl-layout-fidelity.md).
- **How:** `FocusControl := EdName` for accessibility.

### TEdit

- **When:** Single-line text input.
- **Properties:** `Text`, `MaxLength`, `PasswordChar`, `ReadOnly`, `CharCase`, `NumbersOnly`.
- **Events:** `OnChange`, `OnExit`, `OnKeyPress`, `OnEnter`.
- **GTK:** IME and font metrics differ; test accented input.
- **How:** Validate on `OnExit` or before save; masked input → **TMaskEdit**.

### TMemo

- **When:** Multiline plain text, logs, simple notes.
- **Properties:** `Lines`, `ScrollBars`, `ReadOnly`, `WantReturns`, `WordWrap`.
- **Events:** `OnChange`, `OnKeyPress`.
- **GTK:** Large text OK; for code editing use **TSynEdit**.
- **How:** `Lines.Text` / `Lines.Add`; find/replace → **TFindDialog** + handlers.

### TToggleBox

- **When:** Boolean state with pressed-button chrome (uncommon).
- **Properties:** `Checked`, `Caption`.
- **Events:** `OnChange`.
- **GTK:** Prefer **TCheckBox** unless mimicking legacy UI.
- **How:** Same as checkbox semantically.

### TCheckBox

- **When:** Independent boolean option.
- **Properties:** `Checked`, `Caption`, `AllowGrayed` (tri-state if supported).
- **Events:** `OnChange`, `OnClick`.
- **GTK:** Tri-state may differ from Windows; document in `known-diffs.jsonl` if required.
- **How:** Bind to record field or `TAction.Checked`.

### TRadioButton

- **When:** Exclusive choice within a group.
- **Properties:** `Checked`, `Caption`, `TabStop`.
- **Events:** `OnChange`.
- **GTK:** Parent **TGroupBox** / **TRadioGroup** required for mutual exclusion.
- **How:** One checked per container.

### TListBox

- **When:** Simple string list, single/multi select.
- **Properties:** `Items`, `ItemIndex`, `MultiSelect`, `Style`, `Sorted`.
- **Events:** `OnClick`, `OnDblClick`, `OnSelectionChange`.
- **GTK:** Slow with huge lists; virtualize → **TVirtualStringTree**.
- **How:** `Items[i]`; owner-draw only when necessary.

### TComboBox

- **When:** Pick from list and optionally type custom value.
- **Properties:** `Items`, `ItemIndex`, `Text`, `Style` (`csDropDownList` = pick only), `AutoComplete`.
- **Events:** `OnChange`, `OnSelect`, `OnCloseUp`.
- **GTK:** Dropdown height/platform theme varies.
- **How:** `csDropDownList` for enums; editable combo for search-as-you-type.

### TScrollBar

- **When:** Standalone scroll (custom UI); rarely needed.
- **Properties:** `Min`, `Max`, `Position`, `PageSize`, `Kind`.
- **Events:** `OnScroll`, `OnChange`.
- **GTK:** Prefer control’s built-in scroll (**TScrollBox**).
- **How:** Buddy to custom-painted view.

### TGroupBox

- **When:** Visual grouping with caption.
- **Properties:** `Caption`, `Align`, `Color`.
- **Events:** None critical.
- **GTK:** Do not rely on border for layout only — use `Align` children.
- **How:** Container for radios/checks.

### TRadioGroup

- **When:** Several exclusive options with single `ItemIndex`.
- **Properties:** `Items`, `ItemIndex`, `Columns`.
- **Events:** `OnClick`, `OnSelectionChanged`.
- **GTK:** Easier than multiple **TRadioButton** for porting Delphi `TRadioGroup`.
- **How:** `ItemIndex` ↔ enum in code.

### TCheckGroup

- **When:** Multiple checks encoded as bit mask / set.
- **Properties:** `Items`, `Checked[]`, `Columns`.
- **Events:** `OnClick`, `OnItemClick`.
- **GTK:** Test check alignment with multi-column layout.
- **How:** Read `Checked[i]` into set type.

### TPanel

- **When:** Layout container, toolbars host, grouping.
- **Properties:** `Align`, `Anchors`, `BevelOuter`, `Caption` (avoid caption for layout-only), `Color`.
- **Events:** `OnResize`, `OnClick`.
- **GTK:** Primary layout workhorse with `Align = alTop/alClient/alBottom`.
- **How:** Avoid business logic in panel events.

### TFrame

*(Listed under Forms — also on Standard palette in some versions.)*

---

## Additional tab (`ExtCtrls`, parts of `Grids`)

### TBitBtn

- **When:** Buttons with glyph kind (OK/Cancel/Help) Delphi-style.
- **Properties:** `Kind`, `Glyph`, `NumGlyphs`, `ModalResult`.
- **Events:** `OnClick`.
- **GTK:** Glyph kits differ; PNG toolbars often use **TButton** + **TImageList**.
- **How:** `Kind = bkOK` etc. on dialogs.

### TSpeedButton

- **When:** Flat/toolbar toggle without full **TToolBar**.
- **Properties:** `AllowAllUp`, `GroupIndex`, `Down`, `Flat`, `Glyph`.
- **Events:** `OnClick`.
- **GTK:** Prefer **TToolButton** on **TToolBar** for ports with actions.
- **How:** `GroupIndex` for exclusive toggles.

### TStaticText

- **When:** Label with extra draw options (ellipsize, transparent).
- **Properties:** `Caption`, `AutoSize`, `ShowAccelChar`, link styles (platform).
- **Events:** `OnClick`.
- **GTK:** Use when **TLabel** truncates incorrectly.
- **How:** Status hints, long filenames.

### TImage

- **When:** Display bitmap/icon on form.
- **Properties:** `Picture`, `Stretch`, `Proportional`, `Center`, `Transparent`.
- **Events:** `OnClick`.
- **GTK:** Prefer PNG via stream; large images cost repaint.
- **How:** Load at runtime from `assets/`; splash/logo not toolbar PNG ([lazarus-gui-patterns.md](lazarus-gui-patterns.md)).

### TShape / TBevel

- **When:** Decorative lines/rectangles/separators.
- **Properties:** `Shape` / `Shape` type, `Brush`, `Pen`.
- **Events:** None.
- **GTK:** Lightweight; **TDividerBevel** (LazControls) in IDE-style UIs.
- **How:** Avoid for structural layout.

### TPaintBox

- **When:** Custom 2D drawing (`OnPaint`).
- **Properties:** `Canvas` in event, `Color`.
- **Events:** `OnPaint`, `OnResize`.
- **GTK:** `Invalidate` after data change; no heavy work in paint.
- **How:** Charts preview light-weight; real charts → **TChart**.

### TNotebook

- **When:** Legacy page switch by `PageIndex` without tabs.
- **Properties:** `Pages`, `PageIndex`.
- **Events:** `OnChange`.
- **GTK:** Prefer **TPageControl**.
- **How:** Maintenance ports only.

### TLabeledEdit

- **When:** Edit with integrated label (compact rows).
- **Properties:** `EditLabel.Caption`, `Text`, `LabelPosition`.
- **Events:** Edit standard events.
- **GTK:** Check label-edit internal spacing on GTK.
- **How:** Settings dialogs.

### TSplitter

- **When:** User-resizable split between two `Align` neighbours.
- **Properties:** `Align`, `MinSize`, `ResizeStyle`.
- **Events:** `OnMoved`.
- **GTK:** Place between e.g. `alLeft` tree and `alClient` editor.
- **How:** Order in `.lfm` affects which control resizes.

### TPairSplitter

- **When:** Two-pane split with dedicated API.
- **Properties:** `Orientation`, splitter position props.
- **Events:** On position change.
- **GTK:** Alternative to **TSplitter** for IDE layouts.
- **How:** Master/detail panes.

### TTrayIcon

- **When:** System tray / status icon apps.
- **Properties:** `Icon`, `Hint`, `Visible`, `PopupMenu`, `BalloonTitle/Hint`.
- **Events:** `OnBalloonClick`, `OnClick`, `OnDblClick`.
- **GTK:** Tray support depends on desktop environment; test on target distro.
- **How:** Minimize-to-tray patterns; show `TPopupMenu`.

### TControlBar

- **When:** Dockable toolbars (legacy Delphi style).
- **Properties:** Bands, `AutoSize`.
- **Events:** Band events.
- **GTK:** Often replaced by fixed **TToolBar** rows in ports.
- **How:** Preserve only if original used dock UI.

### TFlowPanel

- **When:** Wrapping row of controls (tags, chips).
- **Properties:** `FlowStyle`, `Wrap`, `AutoWrap`.
- **Events:** `OnResize`.
- **GTK:** Good for filter chip rows.
- **How:** Add controls as children; auto layout.

### TMaskEdit

- **When:** Partially fixed format (phone, date part).
- **Properties:** `EditMask`, `Text`.
- **Events:** `OnChange`, `OnKeyPress`.
- **GTK:** Mask parsing differs; always validate semantics in code.
- **How:** Prefer **TDateEdit** / **TDateTimePicker** for dates.

### TCheckListBox

- **When:** List with per-line checkbox.
- **Properties:** `Items`, `Checked[i]`, `ItemEnabled[i]`.
- **Events:** `OnClickCheck`, `OnItemClick`.
- **GTK:** Used for multi-select feature lists.
- **How:** Read checked indices on OK.

### TScrollBox

- **When:** Scrollable form area larger than viewport.
- **Properties:** `HorzScrollBar`, `VertScrollBar`, `AutoScroll`.
- **Events:** `OnResize`.
- **GTK:** Children use `Anchors` inside scroll box.
- **How:** Preference dialogs with many fields.

### TApplicationProperties

- **When:** App-wide hint/behavior settings.
- **Properties:** `ShowHint`, `HintShowSeconds`, `Title`, `UpdateFormatSettings`.
- **Events:** Hint events.
- **GTK:** Set once on main form.
- **How:** Central hint configuration.

### TStringGrid / TDrawGrid

- **When:** Spreadsheet-like UI without DB; property sheets.
- **Properties:** `ColCount`, `RowCount`, `Cells`, `Options`, `FixedCols`, `FixedRows`, `OnGetEditText`/`OnSetEditText`.
- **Events:** `OnSelectCell`, `OnDblClick`, draw grid `OnDrawCell`.
- **GTK:** Do not confuse with **TDBGrid**; row height ~20 px unless deliberate ([lcl-layout-fidelity.md](lcl-layout-fidelity.md)).
- **How:** **TValueListEditor** for name/value pairs.

### TColorBox / TColorListBox

- **When:** Pick from fixed palette inline.
- **Properties:** `Selected`, `Items`/`Colors`.
- **Events:** `OnChange`.
- **GTK:** **TColorDialog** for full picker.
- **How:** Theme color pickers.

### TValueListEditor

- **When:** Two-column name/value grid (like object inspector lite).
- **Properties:** `Strings`, `Titles`, `ItemProps`.
- **Events:** `OnEditClick`, `OnValidate`.
- **GTK:** Strings in UTF-8; used in options dialogs.
- **How:** Serialize to INI/JSON.

---

## Common Controls tab (`ComCtrls`, `DateTimeCtrls`)

### TTrackBar

- **When:** Slider for numeric range (volume, zoom).
- **Properties:** `Min`, `Max`, `Position`, `Frequency`, `TickMarks`.
- **Events:** `OnChange`, `OnTracking`.
- **GTK:** `OnChange` fires often while dragging — debounce if costly.
- **How:** Link label showing `Position`.

### TProgressBar

- **When:** Long operation feedback.
- **Properties:** `Min`, `Max`, `Position`, `Step`, `Style` (`pbstMarquee` indeterminate).
- **Events:** None (update from code).
- **GTK:** Never block UI thread while advancing.
- **How:** `StepIt` in loop; use worker thread + `QueueAsyncCall`.

### TTreeView

- **When:** Hierarchical data (folders, XML, categories).
- **Properties:** `Items`, `Images`, `Indent`, `ShowLines`, `Selected`.
- **Events:** `OnChange`, `OnExpanded`, `OnDblClick`, drag-drop events.
- **GTK:** Large trees → **TVirtualStringTree** + **TImageList**.
- **How:** `Items.AddChild`; optional `TPopupMenu`.

### TListView

- **When:** Multi-column lists, details view, icons.
- **Properties:** `ViewStyle`, `Columns`, `Items`, `LargeImages`/`SmallImages`, `CheckBoxes`.
- **Events:** `OnSelectItem`, `OnDblClick`, `OnColumnClick`.
- **GTK:** `vsReport` for grids; sort via `OnColumnClick`.
- **How:** Fill `Items` or virtual modes in CCR.

### TStatusBar

- **When:** Application status line.
- **Properties:** `Panels` (`Text`, `Width`, `Style`), `SimplePanel`.
- **Events:** `OnDrawPanel` (owner draw panels).
- **GTK:** Required pattern vs ad-hoc labels ([stack.md](stack.md)).
- **How:** Panel 0 auto width; fixed widths for clock/version.

### TToolBar / TToolButton

- **When:** Command bars with icons.
- **Properties:** Toolbar `ButtonWidth/Height`, `Images`/`HotImages`; button `Action`, `Style` (`tbsDropDown`), `DropdownMenu`.
- **Events:** `OnClick` (if no Action).
- **GTK:** **Must** set toolbar `Images`; verify PNG list ([png-imagelist.md](png-imagelist.md)).
- **How:** One `TAction` per command.

### TCoolBar

- **When:** Legacy banded coolbar UI.
- **Properties:** Bands with controls.
- **Events:** Band events.
- **GTK:** Rare in new ports; use **TToolBar**.
- **How:** Delphi fidelity only.

### TUpDown

- **When:** Spinner buddy for edit.
- **Properties:** `Associate`, `Min`, `Max`, `Position`, `Increment`.
- **Events:** `OnChanging`, `OnClick`.
- **GTK:** Prefer **TSpinEdit** for new UI.
- **How:** Links to **TEdit** buddy.

### TPageControl / TTabSheet

- **When:** Tabbed regions (main navigation, inspectors).
- **Properties:** `ActivePageIndex`, `TabIndex`, sheet `Caption`, `Images`.
- **Events:** `OnChange` (page change), `OnChanging`.
- **GTK:** Each sheet hosts `alClient` content; attach `PopupMenu` on tabs if needed.
- **How:** Lazy-create heavy tabs on first show optional.

### TTabControl

- **When:** Tabs without separate page hosts (rare).
- **Properties:** `Tabs`, `TabIndex`.
- **Events:** `OnChange`.
- **GTK:** Prefer **TPageControl** for form children.
- **How:** Legacy Delphi controls.

### THeaderControl

- **When:** Clickable column headers (custom lists).
- **Properties:** `Sections`, drag reorder.
- **Events:** `OnSectionClick`, `OnSectionTrack`.
- **GTK:** **TListView** includes headers in report mode.
- **How:** Custom drawn lists.

### TImageList

- **When:** Shared 16/24/32 px icon strips.
- **Properties:** `Width`, `Height`, `Masked`, images count.
- **Events:** N/A.
- **GTK:** Load via `pa_png_imagelist` template — not raw GTK-unsafe loaders ([png-imagelist.md](png-imagelist.md)).
- **How:** `ImageIndex` on toolbar/listview.

### TPopupNotifier

- **When:** Balloon near tray corner.
- **Properties:** `Title`, `Text`, `Timeout`, `Color`.
- **Events:** `OnClick`.
- **GTK:** Limited vs Windows; test DE.
- **How:** Non-modal notifications.

### TDateTimePicker *(package `DateTimeCtrls`)*

- **When:** Compact date and/or time entry.
- **Properties:** `Kind` (`dtkDate`/`dtkTime`), `Date`, `Time`, `TimeFormat`, `TimeDisplay`, `ShowCheckbox`.
- **Events:** `OnChange`, `OnDropDown`.
- **GTK:** Seconds need `TimeDisplay = tdHMS` and `TimeFormat = tf24` (Delphi `hh:mm:ss` mapping — [lcl-delphi-mapping.md](lcl-delphi-mapping.md)).
- **How:** Add package to `.lpi` `RequiredPackages`.

---

## Dialogs tab (non-visual, `Dialogs`)

Pattern: drop component on form, call **`Execute`**, read properties (`FileName`, `Font`, `Color`, etc.) or use **`MessageDlg`**, **`InputQuery`**, **`ShowMessage`** without components.

### TOpenDialog / TSaveDialog

- **When:** File pick/save.
- **Properties:** `Filter`, `DefaultExt`, `Options` (`ofOverwritePrompt`, `ofFileMustExist`), `InitialDir`.
- **Events:** `OnShow`, `OnClose`.
- **GTK:** Native file chooser; filters use `|` syntax.

### TSelectDirectoryDialog

- **When:** Folder selection.
- **Properties:** `Options`, initial path helpers.
- **Events:** `OnShow`.
- **GTK:** Prefer over custom **TDirectoryEdit** only for one-off browse.

### TColorDialog / TFontDialog

- **When:** System color/font picker.
- **Properties:** `Color`, `Font`, `Options`.
- **Events:** `OnShow`.
- **GTK:** Modal; returns `mrOk`.

### TFindDialog / TReplaceDialog

- **When:** Search in **TMemo** / **TSynEdit**.
- **Properties:** `FindText`, `ReplaceText`, `Options` (case, whole word).
- **Events:** `OnFind`, `OnReplace`.
- **GTK:** Modeless find — keep dialog instance on form.

### TTaskDialog

- **When:** Modern message boxes (verify buttons, command links).
- **Properties:** `Title`, `Text`, `CommonButtons`, `VerificationText`.
- **Events:** `OnButtonClicked`.
- **GTK:** Availability varies; fallback `MessageDlg` in `known-diffs.jsonl` if needed.

### TOpenPictureDialog / TSavePictureDialog

- **When:** Image file filters.
- **Properties:** `Filter`, `FileName`.
- **Events:** Standard.
- **GTK:** Same as open dialog.

### TCalendarDialog / TCalculatorDialog

- **When:** Modal date/math helper.
- **Properties:** Result date/value after `Execute`.
- **Events:** N/A.
- **GTK:** Niche; **TDateTimePicker** more common.

### TPrintDialog / TPrinterSetupDialog / TPageSetupDialog

- **When:** OS print UI for plain printing.
- **Properties:** Printer settings objects.
- **Events:** N/A.
- **GTK:** Banded reports → **FortesReport CE** preview/print, not memo dump.

---

## Data Access tab (`DB`, `Sqldb`, file datasets)

### TDataSource

- **When:** Bridge between any `TDataSet` and data-aware controls.
- **Properties:** `DataSet`, `Enabled`.
- **Events:** `OnDataChange`, `OnStateChange`, `OnUpdateData`.
- **GTK:** Class name case `TDataSource` in `.lfm` (pitfall audit).
- **How:** One source per logical dataset in forms.

### TMemDataset / TBufDataset

- **When:** In-memory tables, buffering, save/load snapshots.
- **Properties:** Field defs, `Active`.
- **Events:** Dataset events.
- **GTK:** Headless-friendly; good for prototypes.
- **How:** Replace `TClientDataSet` patterns in Delphi ports.

### TCSVDataSet / TSdfDataSet / TFixedFormatDataSet

- **When:** Text file as table.
- **Properties:** `FileName`, delimiter/format props.
- **Events:** Dataset events.
- **GTK:** Encoding UTF-8; path via `UTF8` APIs.
- **How:** Import/export pipelines.

### TDbf

- **When:** dBase/DBF legacy files.
- **Properties:** `TableName`, indexes.
- **Events:** Standard dataset.
- **GTK:** Legacy ERP ports.
- **How:** Prefer SQLdb for new apps.

---

## Data Controls tab (`DBCtrls`, `DateTimeCtrls`)

Pattern: always set **`DataSource`** + **`DataField`** (and lookup `KeyField`/`ListField`/`ListSource`).

### TDBNavigator

- **When:** Record navigation / post / delete UI.
- **Properties:** `DataSource`, `VisibleButtons`, `Hints`, avoid **`Flat := True` on GTK**.
- **Events:** `OnClick` (custom buttons).
- **GTK:** Flat breaks glyphs — [lcl-layout-fidelity.md](lcl-layout-fidelity.md).
- **How:** Match `.dfm` position.

### TDBText / TDBEdit / TDBMemo / TDBImage

- **When:** Display/edit single field.
- **Properties:** `DataField`, `DataSource`, `ReadOnly` (where applicable).
- **Events:** `OnChange`, `OnEnter`/`OnExit`.
- **GTK:** Label gap rules for companion labels.
- **How:** Mirror non-DB counterparts.

### TDBListBox / TDBComboBox / TDBLookupListBox / TDBLookupComboBox

- **When:** Field bound to list or lookup table.
- **Properties:** Lookup: `KeyField`, `ListField`, `ListSource`.
- **Events:** `OnChange`.
- **GTK:** Dropdown list width.
- **How:** Lookup for foreign keys.

### TDBCheckBox / TDBRadioGroup

- **When:** Boolean/enum stored in field.
- **Properties:** `DataField`, `Values` (radio).
- **Events:** `OnChange`.
- **GTK:** Same as non-DB versions.
- **How:** `ValueChecked`/`ValueUnchecked` on checkbox.

### TDBGrid

- **When:** Tabular browse/edit for dataset.
- **Properties:** `Columns`, `DataSource`, `Options`, `TitleFont`; **do not** set huge `DefaultRowHeight` from `TDBCtrlGrid.PanelHeight`.
- **Events:** `OnColExit`, `OnDrawColumnCell`, `OnDblClick`.
- **GTK:** Row height ~20 px unless tall-row UI documented.
- **How:** Column titles from field display labels.

### TDBCalendar / TDBDateTimePicker

- **When:** Date field UI.
- **Properties:** `DataField`, `DataSource`.
- **Events:** `OnChange`.
- **GTK:** Package `DateTimeCtrls` on `.lpi`.
- **How:** Match Delphi `TDBDateTimePicker` lifts.

### TDBGroupBox

- **When:** Group related DB inputs.
- **Properties:** `DataSource` (context), children fields.
- **Events:** N/A.
- **GTK:** Layout container only.
- **How:** Rare; usually plain **TGroupBox**.

---

## System tab

### TTimer

- **When:** Periodic lightweight tasks (clock, poll, animation).
- **Properties:** `Interval`, `Enabled`.
- **Events:** `OnTimer`.
- **GTK:** Keep handler fast; no DB/network blocking.
- **How:** Disable when form hidden.

### TIdleTimer

- **When:** Fire after idle period.
- **Properties:** `IdleTime`, `Enabled`.
- **Events:** `OnTimer`.
- **GTK:** Background indexing, autosave draft.
- **How:** Lower priority work.

### TProcess / TProcessUTF8 / TAsyncProcess

- **When:** Run external commands.
- **Properties:** `Executable`, `Parameters`, `Options`, `ShowWindow`.
- **Events:** `OnTerminate` (async).
- **GTK:** Use `TAsyncProcess` + output reader for long jobs.
- **How:** Avoid shell injection — pass args array.

### TSimpleIPCClient / TSimpleIPCServer

- **When:** Single-instance app, helper process RPC lite.
- **Properties:** `ServerID`, queues/messages.
- **Events:** `OnMessage`.
- **GTK:** Local machine IPC.
- **How:** Mutex alternative on Windows.

### TXMLConfig / TEventLog / TLazComponentQueue

- **When:** XML app config; Windows event log; internal queue (IDE).
- **Properties:** Vary by class.
- **Events:** Vary.
- **GTK:** Prefer **TINIPropStorage**/**TJSONPropStorage** for app settings.
- **How:** Legacy/Windows-specific paths.

### HTML / CHM help components

- **When:** `Application.HelpFile`, F1 help integration.
- **Properties:** Database paths, viewers.
- **Events:** Help viewer events.
- **GTK:** CHM needs `TCHMHelpDatabase` + viewer packages.
- **How:** IDE-style help systems.

### TServiceManager

- **When:** Windows service control from GUI.
- **Properties:** Service names.
- **Events:** N/A.
- **GTK:** Windows-only meaningful.
- **How:** Admin tools.

---

## Misc tab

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

## LazControls tab (IDE-grade widgets)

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

## RTTI tab (property inspectors)

| Component | When |
|-----------|------|
| **TTIEdit**, **TTIComboBox**, **TTIButton**, **TTICheckBox**, **TTILabel**, **TTIGroupBox**, **TTIRadioGroup**, **TTICheckGroup**, **TTICheckListBox**, **TTIListBox**, **TTIMemo**, **TTICalendar**, **TTIImage**, **TTIFloatSpinEdit**, **TTISpinEdit**, **TTITrackBar**, **TTIProgressBar**, **TTIMaskEdit**, **TTIColorButton** | Bind single published property via RTTI |
| **TMultiPropertyLink** | Links object instance to TTI editors |
| **TTIPropertyGrid** / **TTIGrid** | Full object / multi-row property sheet |

**Properties:** `TIObject`, property name paths. **Events:** `OnFilterProperty`, change notifications. **GTK:** Heavy refresh — batch updates. **How:** Object inspectors, runtime theme editors (Luni property surface).

---

## SQLdb tab (`SQLDBLaz` — server databases)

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

**Pitfalls:** `Connection.Transaction` unset → pitfall audit; never concatenate SQL for user input. **How:** One transaction per operation batch; param queries.

---

## Pascal Script tab

**TPSScript**, **TPSScriptDebugger**, **TPSDllPlugin**, **TPSImport_*** units: embed Pascal-like scripting. **When:** user macros, configurable rules. **GTK:** Sandboxing is your responsibility. **How:** niche; not default for business apps.

---

## SynEdit tab (`synedit` package)

### TSynEdit

- **When:** Source/code/log editor with syntax highlighting, folding, gutter.
- **Properties:** `Lines`, highlighter, `Gutter`, `Options`, `Font`.
- **Events:** `OnKeyPress`, `OnChange`, completion events.
- **GTK:** Fully owner-drawn — consistent cross-platform; use for IDE/editor ports.
- **How:** Assign `TSynPasSyn` / `TSynFreePascalSyn` for Pascal.

### TSynCompletion / TSynAutoComplete / TSynMacroRecorder / TSynExporterHTML

- **When:** Completion popup, macros, export to HTML.
- **How:** IDE-grade editing only.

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

## Chart tab (`TAChart`)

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

## IPro tab (HTML)

| Component | When |
|-----------|------|
| **TIpHtmlPanel** | Render HTML pane |
| **TIpFileDataProvider** / **TIpHtmlDataProvider** / **TIpHttpDataProvider** | HTML content sources |

**GTK:** Lightweight HTML (help, hints); not a full browser engine. **How:** CHM/help popups in IDE.

---

## Virtual Controls (`virtualtreeview` package)

### TVirtualStringTree / TVirtualDrawTree

- **When:** Huge lists/trees (millions of rows) with owner-draw.
- **Properties:** `NodeDataSize`, columns, tree options.
- **Events:** `OnGetText`, `OnInitNode`, `OnCompareNodes`, paint events.
- **GTK:** Preferred over filled **TListBox** for ERP grids.
- **How:** Allocate per-node data in `OnInitNode`; never add all nodes eagerly.

### TVTHeaderPopupMenu

- **When:** Column visibility popup on virtual tree headers.
- **How:** Pair with string tree.

---

## Decision guide (quick)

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

## See also

- [stack.md](stack.md) · [lazarus-gui-patterns.md](lazarus-gui-patterns.md) · [lcl-delphi-mapping.md](lcl-delphi-mapping.md) · [pascal-lazarus-pitfalls.md](pascal-lazarus-pitfalls.md)
- [Wiki — LCL](https://wiki.freepascal.org/LCL) · [Wiki — LCL in various platforms](https://wiki.freepascal.org/The_LCL_in_various_platforms)