#!/usr/bin/env python3
"""Compare pascal-anything CLI/MCP to rust-anything cli-help.json (mirror in /tmp)."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUST_HELP = Path("/tmp/pascal-anything-upstream/rust-anything/website/content/cli-help.json")

PASCAL_CORE = {
    "analyze",
    "bridge",
    "record",
    "build",
    "diff",
    "gate",
    "shadow",
    "bench",
    "fuzz",
    "go",
    "enable",
    "disable",
    "report",
    "log",
    "rules",
    "doctor",
    "setup",
    "mcp",
    "skill-eval",
    "cases",
    "next",
}

# rust commands that must not be ported as Pascal CLI (product / Rust-only)
RUST_SKIP = {
    "coverage",
    "confidence",
    "mutate",
    "equiv",
    "contract",
    "refresh",
    "cases",
    "explore",
    "profile",
    "worth-it",
    "projects",
    "clean",
    "selftest",
    "package",
    "app",
    "drift",
    "map",
    "brief",
    "explain",
    "result",
    "obligations",
    "new",
    "spec",
    "help",
    "version",
}

# rust-only name collision: rust `cases` != pascal `cases` (we port read-only summary)
RUST_ALIGNED_EXTRA = {"cases", "next"}


def load_rust_commands() -> list[str]:
    if not RUST_HELP.is_file():
        return []
    data = json.loads(RUST_HELP.read_text(encoding="utf-8"))
    names: list[str] = []
    for entry in data.get("commands", []):
        cmd = (entry.get("command") or "").strip()
        if cmd and cmd not in ("", "help", "version"):
            names.append(cmd.split()[0])
    return sorted(set(names))


def pascal_help_commands() -> set[str]:
    binary = ROOT / "bin" / "pascal-anything"
    if not binary.is_file():
        binary = ROOT / "bin" / "pascalanything"
    if not binary.is_file():
        return set()
    out = subprocess.check_output([str(binary), "--help"], text=True)
    found: set[str] = set()
    for raw in out.splitlines():
        if not raw.startswith("  ") or raw.strip().startswith("fresh inputs"):
            continue
        line = raw.strip()
        if not line or line.startswith("Usage") or line.startswith("Loop"):
            continue
        token = line.split()[0]
        if token == "enable|disable":
            found.update(("enable", "disable"))
        elif "|" in token:
            found.update(token.split("|"))
        else:
            found.add(token)
    found.add("mcp")  # documented via `pascal-anything mcp`, not always in help body
    return found


def main() -> int:
    rust = load_rust_commands()
    pas = pascal_help_commands()
    if not rust:
        print(
            "rust_anything_parity_audit: skip — clone rust-anything to",
            RUST_HELP.parent,
            file=sys.stderr,
        )
        return 0

    missing_core = sorted(PASCAL_CORE - pas)
    if missing_core:
        print("FAIL: pascal-anything --help missing:", ", ".join(missing_core), file=sys.stderr)
        return 1

    unmapped = []
    for cmd in rust:
        if cmd in RUST_SKIP:
            continue
        if cmd in PASCAL_CORE or cmd in ("enable", "disable"):
            continue
        if cmd == "go":
            continue
        unmapped.append(cmd)

    print("rust_anything_parity_audit: OK")
    print(f"  rust commands in cli-help.json: {len(rust)}")
    print(f"  pascal core CLI: {len(PASCAL_CORE)} declared, {len(pas)} in --help")
    if unmapped:
        print("  rust loop commands not in PASCAL_CORE (review rust-anything-parity.md):", ", ".join(unmapped))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())