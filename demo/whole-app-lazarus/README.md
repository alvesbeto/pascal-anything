# whole-app Lazarus demo (fixtures)

- `original-ui/` — fake C++ `on_action_id` inventory.
- `lazarus/` — template-quality shell (`app.lpr` with `{$R *.res}`, `UpdateActions`).
- `fixtures/lazarus-incomplete/` — intentional gaps for the audit script.

```bash
# Expect gaps (missing pause/remove/copy + no OnUpdate)
python3 scripts/source_ui_action_audit.py \
  demo/whole-app-lazarus/original-ui \
  demo/whole-app-lazarus/fixtures/lazarus-incomplete

# Template reference passes
python3 scripts/source_ui_action_audit.py \
  demo/whole-app-lazarus/original-ui \
  demo/whole-app-lazarus/lazarus

python3 scripts/validate_lazarus_lpr.py demo/whole-app-lazarus/lazarus
```

Magnet regression demo: [../magnet-py](../magnet-py).