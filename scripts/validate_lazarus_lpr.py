#!/usr/bin/env python3
"""Fail when a Lazarus GUI project .lpr does not link {$R *.res} (Windows manifest).

Usage:
  python3 validate_lazarus_lpr.py <root> [--jsonl]
"""
from __future__ import annotations

import argparse
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

RES_DIRECTIVE = re.compile(r"\{\$R\s+(\*\.res|\w+\.res)\s*\}", re.IGNORECASE)


def lpi_lpr_files(root: Path) -> list[Path]:
    out: list[Path] = []
    for lpi in root.rglob("*.lpi"):
        try:
            tree = ET.parse(lpi)
        except ET.ParseError:
            continue
        prog = tree.getroot().findtext(".//ProgramFile")
        if prog:
            p = (lpi.parent / prog).resolve()
            if p.is_file():
                out.append(p)
                continue
        # fallback: same stem as .lpi
        guess = lpi.with_suffix(".lpr")
        if guess.is_file():
            out.append(guess)
    if not out:
        for lpr in root.rglob("*.lpr"):
            if "harness" in lpr.name.lower():
                continue
            out.append(lpr)
    return sorted({p.resolve() for p in out})


def check_lpr(path: Path) -> str | None:
    text = path.read_text(encoding="utf-8", errors="replace")
    if RES_DIRECTIVE.search(text):
        return None
    return f"{path}: missing {{$R *.res}} (Windows Common Controls manifest may not link)"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("root", type=Path)
    ap.add_argument("--jsonl", action="store_true")
    args = ap.parse_args()
    root = args.root.resolve()
    if not root.is_dir():
        print(f"validate_lazarus_lpr: not a directory: {root}", file=sys.stderr)
        sys.exit(2)

    issues: list[str] = []
    lprs = lpi_lpr_files(root)
    if not lprs:
        print("validate_lazarus_lpr: no .lpr found (skipped)")
        sys.exit(0)
    for lpr in lprs:
        msg = check_lpr(lpr)
        if msg:
            issues.append(msg)

    if issues:
        for msg in issues:
            if args.jsonl:
                import json

                print(
                    json.dumps(
                        {
                            "check": "windows_res_linked",
                            "differs": msg,
                            "evidence": "validate_lazarus_lpr",
                        },
                        ensure_ascii=False,
                    )
                )
            else:
                print(msg, file=sys.stderr)
        sys.exit(1)
    print(f"validate_lazarus_lpr: ok ({len(lprs)} program(s))")
    sys.exit(0)


if __name__ == "__main__":
    main()