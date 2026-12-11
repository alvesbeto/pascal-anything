#!/usr/bin/env python3
"""Compare action IDs in original UI code vs Lazarus TAction / events.

Usage:
  python3 source_ui_action_audit.py <original-root> <lazarus-root> [--jsonl]

Emits human lines or JSONL gaps (check ui_action / action_missing / no_on_update).
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

# C++ / pseudo-ui-kit hooks (extensible)
ORIG_ACTION = re.compile(
    r"""on_action(?:_id)?\s*\(\s*["'#]?\s*act_([A-Za-z0-9_]+)\s*["']?\s*\)""",
    re.IGNORECASE,
)

LFM_ACTION = re.compile(
    r"object\s+(act\w*)\s*:\s*TAction\b(.*?)(?=object\s+|\Z)",
    re.IGNORECASE | re.DOTALL,
)
LFM_ON_UPDATE = re.compile(r"OnUpdate\s*=\s*(\w+)", re.IGNORECASE)
PAS_ACTION_NAME = re.compile(
    r"\b(act\w*)\s*:\s*TAction\b",
    re.IGNORECASE,
)
PAS_ON_UPDATE = re.compile(
    r"procedure\s+(\w+)\s*\([^)]*\)\s*;.*?OnUpdate",
    re.IGNORECASE | re.DOTALL,
)


def normalize_act_id(name: str) -> str:
    s = name.strip()
    if s.startswith("act_"):
        return "act_" + s[4:].lower()
    if s.lower().startswith("act"):
        rest = s[3:]
        if rest and rest[0].isupper():
            # actStart -> act_start
            out: list[str] = []
            for ch in rest:
                if ch.isupper() and out:
                    out.append("_")
                out.append(ch.lower())
            return "act_" + "".join(out)
    return s.lower()


def scan_original(root: Path) -> set[str]:
    found: set[str] = set()
    for path in root.rglob("*"):
        if path.suffix.lower() not in {".cpp", ".cc", ".cxx", ".h", ".hpp", ".java", ".kt"}:
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for m in ORIG_ACTION.finditer(text):
            found.add(normalize_act_id("act_" + m.group(1)))
    return found


def scan_lazarus(root: Path) -> tuple[set[str], set[str]]:
    actions: set[str] = set()
    with_update: set[str] = set()
    for path in root.rglob("*"):
        if path.suffix.lower() == ".lfm":
            text = path.read_text(encoding="utf-8", errors="replace")
            for m in LFM_ACTION.finditer(text):
                obj_name = m.group(1)
                block = m.group(2)
                actions.add(normalize_act_id(obj_name))
                if LFM_ON_UPDATE.search(block):
                    with_update.add(normalize_act_id(obj_name))
        elif path.suffix.lower() == ".pas":
            text = path.read_text(encoding="utf-8", errors="replace")
            for m in PAS_ACTION_NAME.finditer(text):
                actions.add(normalize_act_id(m.group(1)))
            if "UpdateActions" in text:
                for m in PAS_ACTION_NAME.finditer(text):
                    with_update.add(normalize_act_id(m.group(1)))
            for m in re.finditer(
                r"object\s+(act\w*)\s*:\s*TAction[\s\S]*?OnUpdate\s*=\s*(\w+)",
                text,
                re.IGNORECASE,
            ):
                with_update.add(normalize_act_id(m.group(1)))
    return actions, with_update


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("original_root", type=Path)
    ap.add_argument("lazarus_root", type=Path)
    ap.add_argument("--jsonl", action="store_true")
    args = ap.parse_args()
    orig = args.original_root.resolve()
    laz = args.lazarus_root.resolve()
    if not orig.is_dir() or not laz.is_dir():
        print("source_ui_action_audit: both roots must be directories", file=sys.stderr)
        sys.exit(2)

    want = scan_original(orig)
    have, updates = scan_lazarus(laz)
    issues: list[tuple[str, str, str]] = []

    for act in sorted(want):
        if act not in have:
            issues.append(("ui_action", f"action_missing:{act}", "source_ui_action_audit"))
        elif act not in updates:
            issues.append(("ui_action", f"no_on_update:{act}", "source_ui_action_audit"))

    if issues:
        for check, differs, evidence in issues:
            if args.jsonl:
                print(json.dumps({"check": check, "differs": differs, "evidence": evidence}))
            else:
                print(f"{check}: {differs}")
        sys.exit(1)
    print(f"source_ui_action_audit: ok ({len(want)} action(s))")
    sys.exit(0)


if __name__ == "__main__":
    main()