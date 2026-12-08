# TASK — port `slug.js` → Free Pascal

- End state: `replace` (replace: delete the original once callers use the Pascal)

1. Read the original unit and fill `src/port.pas` with the same API.
2. Prefer official FPC RTL/FCL and Lazarus LCL; then Lazarus CCR / maintained domain frameworks. No ad-hoc or foreign GUI stacks unless the user asks.
3. For GUI units: apply canonical LCL guidelines (bind `TForm.Menu := MainMenu`, preserve full nested cascaded submenus and separators without flattening, wire `TActionList` (`Action := act...`), use `TStatusBar` with `TStatusPanels`, attach native `TPopupMenu`).
4. `pascal-anything record /Users/beto/Documents/dev/Repositorios/pascal-anything/demo/slug-js/pascal/slug_pas`
5. Wire `harness.lpr` to dispatch each `fn` from `cases.jsonl`.
6. `pascal-anything build /Users/beto/Documents/dev/Repositorios/pascal-anything/demo/slug-js/pascal/slug_pas` && `pascal-anything diff /Users/beto/Documents/dev/Repositorios/pascal-anything/demo/slug-js/pascal/slug_pas`
7. Call it done only when `pascal-anything gate /Users/beto/Documents/dev/Repositorios/pascal-anything/demo/slug-js/pascal/slug_pas` passes.

Do not paste recorded results into source. Do not weaken tests.
