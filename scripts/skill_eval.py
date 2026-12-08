#!/usr/bin/env python3
"""Check that the Pascal Anything skill names commands the CLI actually has."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / "skills" / "pascal-anything" / "SKILL.md"
CMDS = [
    "analyze",
    "bridge",
    "record",
    "build",
    "diff",
    "gate",
    "go",
    "doctor",
    "setup",
    "mcp",
    "log",
    "report",
    "enable",
    "shadow",
    "bench",
    "fuzz",
    "skill-eval",
]


def main() -> None:
    binary = ROOT / "bin" / "pascal-anything"
    if not binary.is_file():
        binary = ROOT / "bin" / "pascalanything"
    if not binary.is_file():
        print("skill-eval: bin/pascal-anything is missing; build the CLI first", file=sys.stderr)
        sys.exit(1)
    proc = subprocess.run([str(binary), "--help"], capture_output=True, text=True, check=False)
    help_text = (proc.stdout or "") + (proc.stderr or "")
    skill = SKILL.read_text(encoding="utf-8")
    missing_help = [cmd for cmd in CMDS if cmd not in help_text]
    missing_skill = [cmd for cmd in CMDS if cmd not in skill]
    if missing_help or missing_skill:
        if missing_help:
            print("skill-eval: missing from --help: " + ", ".join(missing_help), file=sys.stderr)
        if missing_skill:
            print("skill-eval: missing from SKILL.md: " + ", ".join(missing_skill), file=sys.stderr)
        sys.exit(1)
    print(f"skill-eval: OK ({len(CMDS)} commands in help and SKILL.md)")


if __name__ == "__main__":
    main()
