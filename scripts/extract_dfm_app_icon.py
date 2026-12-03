#!/usr/bin/env python3
"""Build a .ico from an embedded TImage in a Delphi .dfm (e.g. login splash logo).

Example (BelaOffice):
  python3 scripts/extract_dfm_app_icon.py \\
    --dfm uLogin.dfm --image Image1 --crop 200x200+46+22 \\
    --out-ico lazarus/assets/app/salao.ico
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path


def collect_picture_bmp(dfm: Path, image_name: str) -> bytes:
    lines = dfm.read_text(encoding="utf-8", errors="replace").splitlines()
    start = next(
        i
        for i, line in enumerate(lines)
        if line.strip() == f"object {image_name}: TImage"
    )
    pic = next(i for i, line in enumerate(lines[start:], start) if "Picture.Data = {" in line)
    end = pic + 1
    while end < len(lines) and not lines[end].strip().startswith("Explicit"):
        end += 1
    data_end = end - 1
    hex_parts = [re.sub(r"[^0-9A-Fa-f]", "", line) for line in lines[pic + 1 : data_end + 1]]
    data = bytes.fromhex("".join(hex_parts))
    off = data.find(b"BM")
    if off < 0:
        raise RuntimeError(f"no BMP in {image_name} Picture.Data ({dfm})")
    return data[off:]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--dfm", type=Path, required=True)
    ap.add_argument("--image", default="Image1")
    ap.add_argument("--crop", default="200x200+0+0", help="ImageMagick -crop geometry")
    ap.add_argument("--out-ico", type=Path, required=True)
    ap.add_argument("--out-bmp", type=Path, default=None)
    args = ap.parse_args()

    bmp = collect_picture_bmp(args.dfm.resolve(), args.image)
    out_dir = args.out_ico.parent
    out_dir.mkdir(parents=True, exist_ok=True)
    bmp_path = args.out_bmp or (out_dir / "app-icon-source.bmp")
    bmp_path.write_bytes(bmp)
    png_path = out_dir / "app-icon-256.png"
    subprocess.run(
        ["convert", str(bmp_path), "-crop", args.crop, "-resize", "256x256", str(png_path)],
        check=True,
    )
    subprocess.run(
        [
            "convert",
            str(png_path),
            "-define",
            "icon:auto-resize=256,48,32,16",
            str(args.out_ico),
        ],
        check=True,
    )
    print(f"wrote {bmp_path}")
    print(f"wrote {png_path}")
    print(f"wrote {args.out_ico}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (RuntimeError, subprocess.CalledProcessError) as exc:
        print(f"extract_dfm_app_icon: {exc}", file=sys.stderr)
        raise SystemExit(1) from exc