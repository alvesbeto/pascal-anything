#!/usr/bin/env python3
"""Build or refresh docs/acbr-ecosystem.json from a local ACBr trunk2 checkout (SVN or git mirror).

Source of truth URL: https://svn.code.sf.net/p/acbr/code/trunk2
Typical layout: Pacotes/Lazarus/<area>/*.lpk
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "acbr-ecosystem.json"
BASELINE = ROOT / "docs" / "acbr-ecosystem.baseline.json"
SVN_URL = "https://svn.code.sf.net/p/acbr/code/trunk2"


def discover_lpk(trunk: Path) -> list[dict]:
    laz = trunk / "Pacotes" / "Lazarus"
    if not laz.is_dir():
        return []
    rows: list[dict] = []
    for lpk in sorted(laz.rglob("*.lpk")):
        rel = lpk.relative_to(trunk).as_posix()
        area = lpk.parent.name
        if area == "Lazarus":
            area = lpk.parent.parent.name if lpk.parent.parent.name != "Lazarus" else lpk.stem
        rows.append(
            {
                "lpk": rel,
                "name": lpk.stem,
                "area": area,
                "discovered": True,
            }
        )
    return rows


def svn_export_list(trunk: Path) -> bool:
    if trunk.is_dir() and (trunk / "Pacotes").is_dir():
        return True
    svn = subprocess.run(["which", "svn"], capture_output=True, text=True)
    if svn.returncode != 0:
        return False
    trunk.parent.mkdir(parents=True, exist_ok=True)
    r = subprocess.run(
        ["svn", "checkout", "--depth", "immediates", SVN_URL, str(trunk)],
        capture_output=True,
        text=True,
    )
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        return False
    subprocess.run(
        ["svn", "update", "--set-depth", "infinity", str(trunk / "Pacotes" / "Lazarus")],
        check=False,
    )
    return (trunk / "Pacotes" / "Lazarus").is_dir()


def merge_baseline(discovered: list[dict], baseline: dict) -> dict:
    by_lpk = {p["lpk"]: p for p in baseline.get("packages", [])}
    for d in discovered:
        key = d["lpk"]
        if key in by_lpk:
            by_lpk[key]["discovered"] = True
        else:
            by_lpk[key] = {**d, "useWhen": [], "depends": [], "notes": "Auto-discovered; fill useWhen manually."}
    baseline["packages"] = sorted(by_lpk.values(), key=lambda x: x["lpk"])
    baseline["packageCount"] = len(baseline["packages"])
    baseline["discoveredCount"] = sum(1 for p in baseline["packages"] if p.get("discovered"))
    return baseline


def main() -> None:
    trunk = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/tmp/acbr-trunk2")
    if not BASELINE.is_file():
        print(f"missing {BASELINE}", file=sys.stderr)
        sys.exit(1)
    data = json.loads(BASELINE.read_text(encoding="utf-8"))
    if not (trunk / "Pacotes").is_dir():
        print(f"no Pacotes/ under {trunk}; try: svn checkout {SVN_URL} {trunk}", file=sys.stderr)
    disc = discover_lpk(trunk) if (trunk / "Pacotes").is_dir() else []
    payload = merge_baseline(disc, data)
    payload["svnTrunk"] = SVN_URL
    payload["localScan"] = str(trunk.resolve()) if disc else None
    OUT.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"wrote {OUT} ({payload['packageCount']} packages, {len(disc)} from scan)")


if __name__ == "__main__":
    main()