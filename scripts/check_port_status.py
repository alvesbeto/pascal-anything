#!/usr/bin/env python3
"""A gated unit stays gated. go must not bridge it again."""

from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def binary() -> Path:
    for name in ("pascalanything", "pascal-anything", "pascalanything.exe"):
        path = ROOT / "bin" / name
        if path.is_file():
            return path
    raise SystemExit("check_port_status: build the CLI first")


def run(args: list[str], cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    # Windows CI defaults to a locale code page; the CLI prints UTF-8 (arrows, em dashes).
    return subprocess.run(
        [str(binary()), *args],
        cwd=cwd or ROOT,
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )


def cli_text(proc: subprocess.CompletedProcess[str]) -> str:
    return (proc.stdout or "") + (proc.stderr or "")


def analyze(root: Path) -> dict:
    proc = run(["analyze", str(root), "--json"])
    if proc.returncode != 0:
        raise SystemExit(cli_text(proc))
    raw = proc.stdout or ""
    return json.loads(raw)


def units(plan: dict) -> dict[str, dict]:
    return {unit["path"]: unit for unit in plan["units"]}


def check_demos() -> None:
    py = analyze(ROOT / "demo" / "slug-py")
    got = units(py)
    if got["slug.py"]["status"] != "gated":
        raise SystemExit(f"slug.py should be gated, got {got['slug.py']}")
    if not str(got["slug.py"].get("crate", "")).endswith("slug_pas"):
        raise SystemExit(f"slug.py crate missing: {got['slug.py']}")
    if py["next_status"] != "gated" or py["next_unit"] != "":
        raise SystemExit(f"slug-py still looks open: {py['next_status']} {py['next_unit']}")
    go = run(["go", str(ROOT / "demo" / "slug-py")])
    go_out = cli_text(go)
    if go.returncode != 0 or "nothing to port" not in go_out:
        raise SystemExit("go reopened a gated slug-py:\n" + go_out)

    delphi = analyze(ROOT / "demo" / "slug-delphi")
    paths = [unit["path"] for unit in delphi["units"]]
    if any(part == "lazarus" for path in paths for part in Path(path).parts):
        raise SystemExit(f"lazarus lift listed as source: {paths}")
    if not paths or not paths[0].endswith("slug.pas"):
        raise SystemExit(f"delphi order changed: {paths}")
    if not paths[-1].endswith("slug.dpr"):
        raise SystemExit(f"delphi program not last: {paths}")
    got = units(delphi)
    if got["slug.pas"]["status"] != "gated":
        raise SystemExit(f"slug.pas should be gated, got {got['slug.pas']}")


def check_continue_and_gap() -> None:
    tmp = Path(tempfile.mkdtemp(prefix="pa-status-"))
    try:
        (tmp / "a.py").write_text("def slugify(text):\n    return text\n", encoding="utf-8")
        (tmp / "b.py").write_text("def other(text):\n    return text\n", encoding="utf-8")
        bridged = run(["bridge", str(tmp), "a.py"])
        if bridged.returncode != 0:
            raise SystemExit(cli_text(bridged))
        crate = tmp / "pascal" / "a_pas"
        port = crate / "src" / "port.pas"
        before = port.read_text(encoding="utf-8")
        (crate / "cases.jsonl").write_text("", encoding="utf-8")

        plan = analyze(tmp)
        got = units(plan)
        if got["a.py"]["status"] != "bridged" or got["b.py"]["status"] != "candidate":
            raise SystemExit(f"fresh bridge status wrong: {got}")
        if plan["next_status"] != "bridged" or plan["next_unit"] != "a.py":
            raise SystemExit(f"next unit should stay on the open crate: {plan['next_status']} {plan['next_unit']}")

        continued = run(["go", str(tmp)])
        continued_out = cli_text(continued)
        if continued.returncode != 0 or "continue a.py" not in continued_out:
            raise SystemExit("go did not continue the bridged unit:\n" + continued_out)
        if "bridge already exists" in continued_out:
            raise SystemExit("go tried to bridge again:\n" + continued_out)
        if port.read_text(encoding="utf-8") != before:
            raise SystemExit("go rewrote port.pas on a bridged crate")
        if (tmp / "pascal" / "b_pas").exists():
            raise SystemExit("go started b.py while a.py was still bridged")

        manifest_path = crate / "pascal-anything.json"
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        manifest["gate_passed"] = True
        manifest_path.write_text(json.dumps(manifest), encoding="utf-8")
        (crate / "gaps.jsonl").write_text(
            '{"check":"layout","differs":"width","evidence":"fixture"}\n',
            encoding="utf-8",
        )
        gapped = units(analyze(tmp))
        if gapped["a.py"]["status"] != "bridged":
            raise SystemExit(f"open gap still counted as done: {gapped['a.py']}")

        (crate / "gaps.jsonl").unlink()
        done = analyze(tmp)
        got = units(done)
        if got["a.py"]["status"] != "gated" or done["next_unit"] != "b.py":
            raise SystemExit(f"closed crate did not yield to b.py: {got} next={done['next_unit']}")
        moved = run(["go", str(tmp)])
        moved_out = cli_text(moved)
        if moved.returncode != 0:
            raise SystemExit(moved_out)
        if "skip a.py" not in moved_out or "candidate hot unit: b.py" not in moved_out:
            raise SystemExit("go did not skip the gated unit:\n" + moved_out)
        if port.read_text(encoding="utf-8") != before:
            raise SystemExit("go rewrote the gated port.pas")
        if not (tmp / "pascal" / "b_pas" / "pascal-anything.json").is_file():
            raise SystemExit("go did not bridge the remaining candidate")
    finally:
        shutil.rmtree(tmp)


def main() -> None:
    check_demos()
    check_continue_and_gap()
    print("check_port_status: OK")


if __name__ == "__main__":
    main()
