#!/usr/bin/env python3
"""Copy form ClientWidth/ClientHeight and DesignTimePPI from .dfm to matching .lfm.

Does not move child controls (use IDE or manual lift). See docs/lcl-layout-fidelity.md.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

# Shared with dfm_lfm_layout_audit.py
_LAZARUS_ALIASES: dict[str, str] = {
    "upagar": "ufinpagar",
    "ulivrocx": "ufinlivro",
}


def find_lfm(delphi_root: Path, lazarus_root: Path, stem: str) -> Path | None:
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


def read_form_metrics(path: Path) -> dict[str, int]:
    props: dict[str, int] = {}
    in_root = False
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("object ") and not in_root:
            in_root = True
            continue
        if not in_root:
            continue
        if line.strip().startswith("object "):
            break
        m = re.match(r"^\s+(ClientHeight|ClientWidth|Height|Width|PixelsPerInch)\s*=\s*(\d+)", line)
        if m:
            props[m.group(1)] = int(m.group(2))
    return props


def patch_lfm(lfm: Path, metrics: dict[str, int], *, dry_run: bool) -> list[str]:
    lines = lfm.read_text(encoding="utf-8", errors="replace").splitlines()
    out: list[str] = []
    in_root = False
    seen_dpi = False
    changes: list[str] = []
    ch = metrics.get("ClientHeight")
    cw = metrics.get("ClientWidth")
    dpi = metrics.get("PixelsPerInch", 96)

    for line in lines:
        if line.startswith("object ") and not in_root:
            in_root = True
            out.append(line)
            continue
        if not in_root:
            out.append(line)
            continue
        if line.strip().startswith("object "):
            if not seen_dpi and dpi:
                out.append(f"  DesignTimePPI = {dpi}")
                changes.append(f"  +DesignTimePPI = {dpi}")
                seen_dpi = True
            out.append(line)
            in_root = False
            continue
        m = re.match(r"^(\s+)(ClientHeight|ClientWidth|Height|Width|DesignTimePPI)\s*=\s*\d+", line)
        if m and in_root:
            key = m.group(2)
            if key == "DesignTimePPI":
                seen_dpi = True
                new = dpi
            elif key == "ClientHeight" and ch is not None:
                new = ch
            elif key == "ClientWidth" and cw is not None:
                new = cw
            elif key == "Height" and ch is not None:
                new = ch
            elif key == "Width" and cw is not None:
                new = cw
            else:
                out.append(line)
                continue
            newline = f"{m.group(1)}{key} = {new}"
            if newline != line:
                changes.append(f"  {key}: {line.strip()} -> {key} = {new}")
            out.append(newline)
            continue
        out.append(line)

    if in_root and not seen_dpi and dpi:
        # insert before first child - find last form-level prop line
        pass  # handled above only when child starts; if no children, append at end of form header
    if not seen_dpi:
        # form has no children: inject DesignTimePPI before final end
        for i in range(len(out) - 1, -1, -1):
            if out[i].strip() == "end" and i > 0:
                out.insert(i, f"  DesignTimePPI = {dpi}")
                changes.append(f"  +DesignTimePPI = {dpi}")
                break

    if changes and not dry_run:
        lfm.write_text("\n".join(out) + "\n", encoding="utf-8")
    return changes


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("delphi_root", type=Path)
    ap.add_argument("lazarus_root", type=Path)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument(
        "--skip",
        nargs="*",
        default=["uPrincipal"],
        help="Form stems to skip (default: uPrincipal ribbon shell)",
    )
    args = ap.parse_args()
    skip = {s.lower() for s in args.skip}
    touched = 0
    for dfm in sorted(args.delphi_root.glob("*.dfm")):
        stem = dfm.stem
        if stem.lower() in skip:
            print(f"skip {stem}")
            continue
        lfm = find_lfm(args.delphi_root, args.lazarus_root, stem)
        if lfm is None:
            continue
        metrics = read_form_metrics(dfm)
        if not metrics:
            continue
        changes = patch_lfm(lfm, metrics, dry_run=args.dry_run)
        if changes:
            touched += 1
            print(f"{stem} -> {lfm.name}")
            for c in changes:
                print(c)
    print(f"dfm_lfm_apply_form_metrics: {touched} form(s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())