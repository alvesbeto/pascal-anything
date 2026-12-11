# Windows application manifest (Lazarus `.res`)

**English** · [Português (Brasil)](windows-lazarus-manifest.pt-BR.md) · [Lazarus GUI patterns](lazarus-gui-patterns.md)

On **Windows**, a Lazarus LCL `.exe` often compiles but shows **classic** controls (pre–Common Controls 6): flat toolbars, Win98-style lists, inconsistent owner-draw. That is usually **not** a missing theme DLL — the **embedded application manifest** never linked into the binary.

## Not the Pascal Anything crate manifest

| Topic | File / mechanism |
| --- | --- |
| **This doc** — OS visual styles on Windows | `.res` + `{$R *.res}` in the program (`.lpr`) |
| **Pascal Anything bridge manifest** | `pascal-anything.json` in each crate |

Do not confuse the two when reading `TASK.md` or `gate` output (`windows_res_linked`).

## Cause

Lazarus **generates** a project `.res` that includes the Common Controls 6 dependency manifest, but the linker only embeds it when the **program** contains:

```pascal
{$R *.res}
```

Without that directive, a `.res` file may sit beside the `.lpi` and still **not** ship inside the `.exe`.

## Fix (whole-app GUI)

1. Copy the template [`templates/lazarus/app.lpr`](../templates/lazarus/app.lpr) (already includes `{$R *.res}` under `{$IFDEF MSWINDOWS}`).
2. Confirm **Project → Project Options → Application** has a manifest / version info as you expect (IDE-generated `.res`).
3. Rebuild with `lazbuild` and run the `.exe` on Windows (Wine does not fully emulate themed Common Controls).

## Recommended program setup

In `app.lpr` (before `Application.Run`):

- `Application.MainFormOnTaskBar := True` — correct taskbar icon grouping on Windows 7+.
- `Application.Scaled := False` when matching fixed layouts from another toolkit (GTK/Linux notes in [lcl-layout-fidelity.md](lcl-layout-fidelity.md)).
- Optional: call `InitNativeApp` from [`templates/lazarus/unative.pas`](../templates/lazarus/unative.pas) for Segoe UI / system font and DPI-aware default font size when `Screen.PixelsPerInch <> 96`.

## Validation

```bash
python3 scripts/validate_lazarus_lpr.py path/to/lazarus-or-repo-root
```

For GUI crates, `pascal-anything gate` can record a `windows_res_linked` gap when a `.lpi` exists and the main `.lpr` omits `{$R *.res}` (see `docs/ui-event-fidelity.md`).

## References

- [Lazarus Wiki — Windows manifest](https://wiki.lazarus.freepascal.org/Windows_Portal#Manifest)
- [Microsoft — Common Controls 6](https://learn.microsoft.com/en-us/windows/win32/controls/cookbook-overview)