#!/usr/bin/env python3
"""Warn when .lfm child components are missing from the sibling .pas form class (LCL smart-link)."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

OBJECT_RE = re.compile(r"^\s+object\s+(\w+):\s+(\w+)")

# Delphi .dfm leftovers that LCL TDateTimePicker (and peers) do not publish.
_DELPHI_LFM_STRIP_PROPERTIES = frozenset(
    {
        "UseFourDigitYear",
    }
)
# LCL DateTimeCtrls: TimeFormat is tf12 | tf24, not Delphi's 'hh:mm:ss' string.
_DELPHI_TIMEFORMAT_STRING = re.compile(r"^\s+TimeFormat\s*=\s*'", re.M)


def form_class_fields(pas_path: Path) -> set[str]:
    text = pas_path.read_text(encoding="utf-8", errors="replace")
    m = re.search(r"type\s+T\w+\s*=\s*class\s*\([^)]*\)", text, re.I)
    if not m:
        return set()
    start = m.end()
    end = text.find("private", start)
    if end == -1:
        end = text.find("public", start)
    if end == -1:
        end = text.find("published", start)
    if end == -1:
        end = text.find("end;", start)
    block = text[start:end]
    return set(re.findall(r"\b(\w+)\s*:\s*T\w+", block))


def lfm_objects(lfm_path: Path) -> list[tuple[str, str]]:
    root = lfm_path.read_text(encoding="utf-8", errors="replace").splitlines()[0]
    if not root.strip().startswith("object "):
        return []
    root_indent = len(root) - len(root.lstrip())
    out: list[tuple[str, str]] = []
    for line in lfm_path.read_text(encoding="utf-8", errors="replace").splitlines():
        m = OBJECT_RE.match(line)
        if not m:
            continue
        indent = len(line) - len(line.lstrip())
        if indent <= root_indent:
            continue
        out.append((m.group(1), m.group(2)))
    return out


def _lfm_sources(root: Path) -> list[Path]:
    skip = frozenset({"lib", "backup", "lib$(TargetCPU)-$(TargetOS)"})
    out: list[Path] = []
    for lfm in sorted(root.rglob("*.lfm")):
        if any(part in skip for part in lfm.relative_to(root).parts):
            continue
        out.append(lfm)
    return out


def audit_delphi_lfm_properties(root: Path) -> list[str]:
    issues: list[str] = []
    for lfm in _lfm_sources(root):
        text = lfm.read_text(encoding="utf-8", errors="replace")
        for name in _DELPHI_LFM_STRIP_PROPERTIES:
            if re.search(rf"^\s+{re.escape(name)}\s*=", text, re.M):
                issues.append(
                    f"{lfm.relative_to(root)}: remove Delphi-only property {name} "
                    f"(unknown to LCL at runtime)"
                )
        if _DELPHI_TIMEFORMAT_STRING.search(text):
            issues.append(
                f"{lfm.relative_to(root)}: TimeFormat must be tf12/tf24 "
                f"(use TimeDisplay=tdHMS for seconds, not Delphi 'hh:mm:ss')"
            )
    return issues


def audit_lazarus_tree(root: Path) -> list[str]:
    issues: list[str] = []
    issues.extend(audit_delphi_lfm_properties(root))
    for lfm in _lfm_sources(root):
        pas = lfm.with_suffix(".pas")
        if not pas.is_file():
            continue
        fields = form_class_fields(pas)
        for name, cls in lfm_objects(lfm):
            if name not in fields:
                issues.append(f"{lfm.relative_to(root)}: {name}: {cls} not declared in {pas.name}")
    return issues


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("path", type=Path, help="Lazarus project dir (e.g. lazarus/)")
    args = ap.parse_args()
    path = args.path.resolve()
    if not path.is_dir():
        print(f"lfm_field_audit: not a directory: {path}", file=sys.stderr)
        return 2
    issues = audit_lazarus_tree(path)
    if not issues:
        print("lfm_field_audit: ok")
        return 0
    for line in issues:
        print(line, file=sys.stderr)
    print(f"lfm_field_audit: {len(issues)} issue(s)", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())