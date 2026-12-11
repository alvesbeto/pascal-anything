# UI event and action fidelity (non-Delphi sources)

**English** · [Português (Brasil)](ui-event-fidelity.pt-BR.md) · [Lazarus GUI patterns](lazarus-gui-patterns.md)

Delphi ports lean on `.dfm` audits (`dfm_lfm_property_event_audit.py`). **C++, Qt, Java Swing, custom UI kits** (e.g. `on_action_id("act_…")`) keep behaviour in **source code** — captions in the Lazarus port are not enough.

## Expected Lazarus behaviour

| Original (code-driven) | Lazarus LCL |
| --- | --- |
| `on_action_id("act_start")` / `on_action("#act_…")` | `TAction` named `actStart` (or documented map in `known-diffs.jsonl`) |
| `init_actions()` + enable/disable rules | `TAction.OnUpdate` or central `UpdateActions` on refresh/timer |
| `on_checked` / filter sidebar | `TAction.Checked` or `TCheckListBox` / `TTreeView` selection |
| `on_context_menu` | `TPopupMenu` on the control, items bound to the same `TActionList` |
| `on_key_press` / shortcuts | `KeyPreview`, `TAction.ShortCut`, control `OnKeyDown` |
| Dialog `init_actions()` | Same `TActionList` pattern on each `TForm` |

**Done** for the shell: `lazbuild` succeeds, `gate` behaviour passes, and **open `ui_action` gaps** are zero (or accepted in `known-diffs.jsonl`).

## Inventory workflow

1. Grep the **original** tree for action IDs and event hooks (see script below).
2. Port each ID to `TAction` (or document renames).
3. Wire **one** `TActionList` across main menu, toolbar, and `TListView` / grid `PopupMenu`.
4. Implement `procedure TMainForm.UpdateActions(Sender: TObject);` — selection and task state drive `Enabled` / `Checked`.
5. Prefer **`.lfm` + published fields** over 100% programmatic UI (audits: `lfm_field_audit.py`).

## Audit script

```bash
python3 scripts/source_ui_action_audit.py <original-root> <lazarus-root> [--jsonl]
```

Emits lines suitable for `gaps.jsonl` (`check`: `ui_action`, `action_missing`, `no_on_update`, …).

`gate` runs this when the bridged repo has **no** `.dfm` beside the unit (typical non-Delphi whole-app) and a `lazarus/` tree exists.

## Magnet / URL parsers (logic ports)

Torrent clients often reject valid magnets with a generic error. A common **agent anti-pattern** when porting hash extraction:

```pascal
{ WRONG — truncates Result each iteration }
for I := 1 to Length(Result) do
  if HexChar(Result[I]) then
    Result := Copy(Result, 1, I)
  else
    Break;
```

**Correct:** walk an immutable `HashPart`; append hex digits to `Result`. Strip UTF-8 BOM before parsing. Split query on `&` manually for `xt=` / `tr=` edge cases. See `demo/magnet-py` harness and `TASK.md` golden strings.

## Windows manifest (separate check)

GUI crates on Windows need `{$R *.res}` in `app.lpr` — [windows-lazarus-manifest.md](windows-lazarus-manifest.md), check `windows_res_linked` in `gate`.

## References

- [whole-app.md](../skills/pascal-anything/whole-app.md)
- [stack.md](stack.md) — Synapse / `.lpi` paths for socket units