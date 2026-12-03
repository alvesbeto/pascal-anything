#!/usr/bin/env python3
"""Compare Delphi .dfm GUI affordances (menus, popups, actions, imagelists) to Lazarus .lfm."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

OBJ = re.compile(r"^\s+object\s+(\w+):\s+(\w+)")


def classify_dfm(path: Path) -> dict[str, int]:
    counts: dict[str, int] = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        m = OBJ.match(line)
        if not m:
            continue
        cls = m.group(2)
        if cls in (
            "TMainMenu",
            "TPopupMenu",
            "TMenuItem",
            "TActionList",
            "TAction",
            "TActionManager",
            "TImageList",
            "TPngImageList",
            "TToolBar",
            "TAdvToolBar",
        ):
            counts[cls] = counts.get(cls, 0) + 1
    return counts


_LAZARUS_ALIASES: dict[str, str] = {
    "upagar": "ufinpagar",
    "ulivrocx": "ufinlivro",
}


def find_lfm(_delphi_root: Path, lazarus_root: Path, stem: str) -> Path | None:
    low = stem.lower()
    alias = _LAZARUS_ALIASES.get(low, low)
    for cand in (
        lazarus_root / f"{alias}.lfm",
        lazarus_root / f"{low}.lfm",
        lazarus_root / f"{stem}.lfm",
    ):
        if cand.is_file():
            return cand
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("delphi_root", type=Path, help="Delphi sources (.dfm)")
    ap.add_argument("lazarus_root", type=Path, help="Lazarus tree (.lfm)")
    args = ap.parse_args()
    issues: list[str] = []
    for dfm in sorted(args.delphi_root.glob("*.dfm")):
        stem = dfm.stem
        if stem.lower().startswith("u") and len(stem) > 1:
            pass
        d = classify_dfm(dfm)
        if not d:
            continue
        lfm = find_lfm(args.delphi_root, args.lazarus_root, stem)
        if lfm is None:
            issues.append(f"{dfm.name}: Delphi GUI ({d}) — no matching .lfm")
            continue
        l = classify_dfm(lfm)
        for key in ("TMainMenu", "TPopupMenu", "TAction", "TActionList"):
            if d.get(key, 0) > l.get(key, 0):
                issues.append(
                    f"{stem}: {key} Delphi={d.get(key, 0)} LCL={l.get(key, 0)}"
                )
        if d.get("TPngImageList", 0) and not l.get("TImageList", 0):
            issues.append(f"{stem}: TPngImageList in Delphi but no TImageList in .lfm")
    lazarus = args.lazarus_root.resolve()
    if not (lazarus / "pa_png_imagelist.pas").is_file():
        has_il = any(
            "TImageList" in lfm.read_text(encoding="utf-8", errors="replace")
            for lfm in lazarus.rglob("*.lfm")
        )
        if has_il:
            issues.append(
                "lazarus/: TImageList in .lfm but pa_png_imagelist.pas missing "
                "(run scripts/vendor_pa_png_imagelist.sh; see docs/png-imagelist.md)"
            )
    if not issues:
        print("dfm_lcl_gui_audit: ok")
        return 0
    for line in issues:
        print(line, file=sys.stderr)
    print(
        f"dfm_lcl_gui_audit: {len(issues)} gap(s) — see docs/lcl-delphi-mapping.md",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())