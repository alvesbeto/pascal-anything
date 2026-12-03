#!/usr/bin/env python3
"""Verify toolbar/action PNG assets for Lazarus TImageList ports.

Checks: PNG structure (via extract_dfm_pnglist), optional manifest coverage,
optional width/height and RGBA color type (PNG IHDR).
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from extract_dfm_pnglist import verify_png_bytes  # noqa: E402


def png_size_and_ctype(data: bytes) -> tuple[int, int, int] | str:
    err = verify_png_bytes(data)
    if err:
        return err
    if len(data) < 24:
        return "file too short for IHDR"
    ihdr_len = struct.unpack(">I", data[8:12])[0]
    if ihdr_len != 13 or data[12:16] != b"IHDR":
        return "IHDR missing"
    w, h, _bit_depth, color_type = struct.unpack(">IIBB", data[16:26])
    return w, h, color_type


def load_manifest(manifest: Path) -> list[str]:
    if manifest.suffix.lower() == ".json":
        data = json.loads(manifest.read_text(encoding="utf-8"))
        if isinstance(data, list):
            return [str(x) for x in data]
        if isinstance(data, dict) and "files" in data:
            return [str(x) for x in data["files"]]
        raise ValueError("JSON manifest must be a list or {\"files\": [...]}")
    lines: list[str] = []
    for line in manifest.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        lines.append(s)
    return lines


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("assets_dir", type=Path, help="directory containing .png files")
    ap.add_argument(
        "--manifest",
        type=Path,
        help="toolbar-order.txt or .json listing required filenames in ImageIndex order",
    )
    ap.add_argument(
        "--size",
        type=int,
        nargs=2,
        metavar=("W", "H"),
        help="require PNG dimensions (e.g. 48 48)",
    )
    ap.add_argument(
        "--require-rgba",
        action="store_true",
        help="require IHDR color type RGBA (6) or grayscale+alpha (4)",
    )
    args = ap.parse_args()
    assets = args.assets_dir.resolve()
    if not assets.is_dir():
        print(f"verify_png_imagelist: not a directory: {assets}", file=sys.stderr)
        return 1

    errors = 0
    names: list[str] | None = None
    if args.manifest is not None:
        if not args.manifest.is_file():
            print(f"verify_png_imagelist: manifest missing: {args.manifest}", file=sys.stderr)
            return 1
        try:
            names = load_manifest(args.manifest.resolve())
        except (OSError, ValueError, json.JSONDecodeError) as exc:
            print(f"verify_png_imagelist: manifest: {exc}", file=sys.stderr)
            return 1

    if names is None:
        names = sorted(p.name for p in assets.glob("*.png"))

    for name in names:
        path = assets / name
        if not path.is_file():
            print(f"verify_png_imagelist: missing {name}", file=sys.stderr)
            errors += 1
            continue
        data = path.read_bytes()
        meta = png_size_and_ctype(data)
        if isinstance(meta, str):
            print(f"verify_png_imagelist: {name}: {meta}", file=sys.stderr)
            errors += 1
            continue
        w, h, ctype = meta
        if args.size is not None:
            ew, eh = args.size
            if w != ew or h != eh:
                print(
                    f"verify_png_imagelist: {name}: size {w}x{h}, expected {ew}x{eh}",
                    file=sys.stderr,
                )
                errors += 1
        if args.require_rgba and ctype not in (4, 6):
            print(
                f"verify_png_imagelist: {name}: color type {ctype}, expected alpha PNG",
                file=sys.stderr,
            )
            errors += 1

    extra = {p.name for p in assets.glob("*.png")} - set(names)
    for name in sorted(extra):
        print(f"verify_png_imagelist: WARN unlisted {name}", file=sys.stderr)

    if errors:
        print(f"verify_png_imagelist: {errors} error(s)", file=sys.stderr)
        return 1
    print(f"verify_png_imagelist: OK ({len(names)} file(s) in {assets})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())