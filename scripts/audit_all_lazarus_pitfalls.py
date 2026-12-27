#!/usr/bin/env python3
"""Run pascal_lazarus_pitfall_audit (incl. Fortes policy) on every demo lazarus tree."""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUDIT = ROOT / "scripts" / "pascal_lazarus_pitfall_audit.py"
PA = ROOT / "bin" / "pascal-anything"

# (crate_dir for gate, optional lazarus_dir for pitfall)
CRATES: list[tuple[Path, Path | None]] = [
    (ROOT / "demo/magnet-py/pascal/magnet_pas", None),
    (ROOT / "demo/slug-delphi/pascal/slug_pas", ROOT / "demo/slug-delphi/lazarus"),
    (ROOT / "demo/slug-go/pascal/slug_pas", None),
    (ROOT / "demo/slug-js/pascal/slug_pas", None),
    (ROOT / "demo/slug-py/pascal/slug_pas", None),
]

LAZARUS_ONLY: list[Path] = [
    ROOT / "demo/whole-app-lazarus/lazarus",
]


def run_pitfall(crate: Path, lazarus: Path | None) -> int:
    cmd = [sys.executable, str(AUDIT), str(crate)]
    if lazarus is not None:
        cmd.extend(["--lazarus", str(lazarus)])
    proc = subprocess.run(cmd, cwd=ROOT, check=False)
    return proc.returncode


def run_gate(crate: Path) -> int:
    if not PA.is_file():
        print("audit_all_lazarus_pitfalls: skip gate (bin/pascal-anything missing)")
        return 0
    proc = subprocess.run([str(PA), "gate", str(crate)], cwd=ROOT, check=False)
    return proc.returncode


def main() -> int:
    fail = 0
    for crate, laz in CRATES:
        label = crate.relative_to(ROOT)
        print(f"--- pitfall {label} ---")
        if run_pitfall(crate, laz) != 0:
            fail = 1
        print(f"--- gate {label} ---")
        if run_gate(crate) != 0:
            fail = 1
    for laz in LAZARUS_ONLY:
        print(f"--- pitfall {laz.relative_to(ROOT)} (tree only) ---")
        if run_pitfall(laz, laz) != 0:
            fail = 1
    if fail:
        print("audit_all_lazarus_pitfalls: FAILED", file=sys.stderr)
        return 1
    print("audit_all_lazarus_pitfalls: OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())