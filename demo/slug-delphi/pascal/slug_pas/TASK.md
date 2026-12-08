# TASK — port `slug.pas` → Free Pascal

- End state: `replace` (replace: delete the original once callers use the Pascal)

1. Read the original unit and fill `src/port.pas` with the same API.
2. Prefer official FPC RTL/FCL and Lazarus LCL; then Lazarus CCR / maintained domain frameworks. No ad-hoc or foreign GUI stacks unless the user asks.
3. For GUI units: apply canonical LCL guidelines (bind `TForm.Menu := MainMenu`, preserve full nested cascaded submenus and separators without flattening, wire `TActionList` (`Action := act...`), use `TStatusBar` with `TStatusPanels`, attach native `TPopupMenu`).
4. `pascal-anything record pascal/slug_pas` (with `--inputs` when useful).
5. Wire `harness.lpr` to dispatch each `fn` from `cases.jsonl`.
6. `pascal-anything build pascal/slug_pas` && `pascal-anything diff pascal/slug_pas`
7. Call it done only when `pascal-anything gate pascal/slug_pas` passes.

Do not paste recorded results into source. Do not weaken tests.

## Delphi → Free Pascal / Lazarus

The original is Delphi. Rewrite the unit; do not paste it into `port.pas`.

- Keep `{$mode objfpc}{$H+}`. Rewrite Delphi-mode habits so the port matches the recording: default parameters, `PChar` width, and `string` as UTF-16 since Delphi 2009 (FPC `string` with `{$H+}` is an AnsiString; Lazarus code stores UTF-8 in it).
- Scoped units: `System.SysUtils` → `SysUtils`, `System.Classes` → `Classes`, `Vcl.Forms` → `Forms`, `Winapi.Windows` → `LCLIntf, LCLType, LMessages`, `Winapi.Messages` → `LMessages`.
- VCL forms become LCL. Every `.dfm` beside the unit is a form resource, not another bridge unit. Express it as an `.lfm` with `TForm.Menu := MainMenu`, cascaded menus, `TActionList`, `TStatusBar` panels and `TPopupMenu`. `welcome.dfm` is `lazarus/welcome.lfm`.
- FireMonkey (`.fmx`, `FMX.*`) has no LCL equivalent. Rebuild that UI with LCL controls.
- `.dpr`, `.dproj` and `.dpk` are the Delphi project. This crate is the unit under test; assemble an `.lpi` only after each unit gates.
- `record` compiles non-visual interface functions with `fpc -Mdelphi`. Visual units are not executed; record the logic you can call without a form.

See the Free Pascal wiki (Code Conversion Guide, Lazarus For Delphi Users) and the Lazarus Delphi converter. Those tools do not replace `gate`.
