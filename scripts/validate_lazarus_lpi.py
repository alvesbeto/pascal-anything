#!/usr/bin/env python3
"""Heuristic: warn when project .pas units mention packages not hinted in .lpi.

Usage:
  python3 validate_lazarus_lpi.py <lazarus-root>
"""
from __future__ import annotations

import argparse
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

USES_TOKEN = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*)\b")

# unit name (lower) -> hint for humans / TASK.md
UNIT_PACKAGE_HINTS: dict[str, str] = {
    "blcksock": "Synapse (blcksock/ssockets) — add package path or OtherUnitFiles in .lpi",
    "ssockets": "Synapse — see docs/stack.md § Blocking TCP/UDP",
    "synapse": "Synapse — add search paths for shipped units",
    "sslayers": "Synapse SSL — optional package paths",
    "tsynedit": "Synapse/TSynEdit package (Install from CCR or package manager)",
    "synedit": "SynEdit (CCR / IDE package)",
    "zeosdbc": "Zeos lib — RequiredPackages + library path",
    "zconnection": "Zeos — RequiredPackages in .lpi",
    "pcre": "libpcre / regex package",
    "idhttp": "Indy or fphttpclient (prefer FCL fphttpclient for new ports)",
    "idsslopenssl": "Indy OpenSSL — document .lpi packages",
}

RTL_UNITS = frozenset(
    {
        "sysutils",
        "classes",
        "types",
        "typinfo",
        "variants",
        "math",
        "dateutils",
        "generics",
        "fpc",
    }
)
LCL_UNITS = frozenset(
    {
        "forms",
        "controls",
        "graphics",
        "dialogs",
        "stdctrls",
        "comctrls",
        "menus",
        "actnlist",
        "extctrls",
        "lcltype",
        "lclintf",
        "lmessages",
        "interfaces",
        "buttons",
        "grids",
        "imglist",
    }
)


def parse_uses_units(pas_path: Path) -> set[str]:
    text = pas_path.read_text(encoding="utf-8", errors="replace")
    units: set[str] = set()
    for block in re.finditer(
        r"\buses\b(.*?)(?=\b(?:interface|implementation|type|const|var)\b|\Z)",
        text,
        re.IGNORECASE | re.DOTALL,
    ):
        for m in USES_TOKEN.finditer(block.group(1)):
            name = m.group(1).lower()
            if name not in {"uses", "in"}:
                units.add(name)
    return units


def lpi_search_blob(lpi_path: Path) -> str:
    try:
        tree = ET.parse(lpi_path)
    except ET.ParseError:
        return lpi_path.read_text(encoding="utf-8", errors="replace").lower()
    parts: list[str] = [ET.tostring(tree.getroot(), encoding="unicode").lower()]
    return " ".join(parts)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("root", type=Path)
    args = ap.parse_args()
    root = args.root.resolve()
    if not root.is_dir():
        print(f"validate_lazarus_lpi: not a directory: {root}", file=sys.stderr)
        sys.exit(2)

    lpis = list(root.rglob("*.lpi"))
    if not lpis:
        print("validate_lazarus_lpi: no .lpi (skipped)")
        return

    warnings = 0
    for lpi in lpis:
        blob = lpi_search_blob(lpi)
        pas_files = list(lpi.parent.rglob("*.pas"))
        for pas in pas_files:
            if "lib" in pas.parts and "cpu" in pas.parts:
                continue
            for unit in parse_uses_units(pas):
                if unit in RTL_UNITS or unit in LCL_UNITS:
                    continue
                hint = UNIT_PACKAGE_HINTS.get(unit)
                if not hint:
                    continue
                if unit in blob or unit.replace("blcksock", "synapse") in blob:
                    continue
                print(f"WARN: {pas.name} uses {unit} — {hint}", file=sys.stderr)
                warnings += 1

    if warnings:
        print(f"validate_lazarus_lpi: {warnings} hint(s) — see docs/stack.md")
    else:
        print("validate_lazarus_lpi: ok")


if __name__ == "__main__":
    main()