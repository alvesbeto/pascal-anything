#!/usr/bin/env python3
"""Extract TPngImageList embedded PNG blobs from a Delphi .dfm into .png files."""

from __future__ import annotations

import argparse
import json
import re
import struct
import sys
import zlib
from pathlib import Path

def collect_hex(chunk: str) -> str:
    buf: list[str] = []
    for line in chunk.splitlines():
        stripped = line.strip()
        if stripped in ("end", "end,"):
            break
        if stripped == "}":
            break
        if stripped.endswith("}"):
            tail = re.sub(r"[^0-9A-Fa-f]", "", stripped)
            if tail:
                buf.append(tail)
            break
        h = re.sub(r"[^0-9A-Fa-f]", "", stripped)
        if len(h) >= 8:
            buf.append(h)
    return "".join(buf)


def sanitize_name(name: str) -> str:
    return re.sub(r"[^\w\-]+", "_", name).strip("_") or "image"


def verify_png_bytes(data: bytes) -> str | None:
    """Return None if PNG chunks parse cleanly through IEND, else an error string."""
    sig = b"\x89PNG\r\n\x1a\n"
    if data[:8] != sig:
        return "bad signature"
    pos = 8
    while pos + 12 <= len(data):
        length = struct.unpack(">I", data[pos : pos + 4])[0]
        if pos + 12 + length > len(data):
            return f"truncated chunk at offset {pos} (need {length} bytes)"
        ctype = data[pos + 4 : pos + 8]
        pos += 8
        chunk = data[pos : pos + length]
        pos += length
        crc = struct.unpack(">I", data[pos : pos + 4])[0]
        pos += 4
        if zlib.crc32(ctype + chunk) & 0xFFFFFFFF != crc:
            return f"bad CRC on {ctype!r}"
        if ctype == b"IEND":
            return None
    return "missing IEND"


def verify_png_dir(out: Path) -> int:
    failed = 0
    for path in sorted(out.glob("*.png")):
        err = verify_png_bytes(path.read_bytes())
        if err:
            print(f"verify FAIL: {path.name}: {err}", file=sys.stderr)
            failed += 1
        else:
            print(f"verify ok: {path.name}")
    return failed


def extract_pnglist(dfm: Path, out: Path) -> int:
    text = dfm.read_text(encoding="utf-8", errors="replace")
    start = text.find("object PngImageList")
    if start < 0:
        start = text.upper().find("TPNGIMAGELIST")
    if start < 0:
        print(f"extract_dfm_pnglist: no TPngImageList in {dfm}", file=sys.stderr)
        return 0
    block = text[start:]
    names = re.findall(r"Name\s*=\s*'([^']+)'", block)
    # After PngImage.Data = { collect hex until closing brace at item level
    parts = re.split(r"PngImage\.Data\s*=\s*\{", block, flags=re.I)
    out.mkdir(parents=True, exist_ok=True)
    count = 0
    order: list[str] = []
    for i, chunk in enumerate(parts[1:], start=0):
        hex_digits = collect_hex(chunk)
        if len(hex_digits) < 16:
            continue
        name = names[i] if i < len(names) else f"image_{i}"
        filename = f"{sanitize_name(name)}.png"
        path = out / filename
        path.write_bytes(bytes.fromhex(hex_digits))
        order.append(filename)
        count += 1
        print(f"wrote {path} ({len(hex_digits) // 2} bytes)")
    if order:
        (out / "toolbar-order.txt").write_text(
            "\n".join(order) + "\n", encoding="utf-8"
        )
        manifest = {"files": order}
        (out / "toolbar-order.json").write_text(
            json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
        )
    return count


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("dfm", nargs="?", type=Path)
    ap.add_argument("out_dir", nargs="?", type=Path)
    ap.add_argument(
        "--verify",
        metavar="DIR",
        type=Path,
        help="validate existing .png files (CRC chunks through IEND)",
    )
    args = ap.parse_args()
    if args.verify is not None:
        n = verify_png_dir(args.verify.resolve())
        if n:
            print(f"extract_dfm_pnglist: {n} PNG(s) failed verify", file=sys.stderr)
            return 1
        return 0
    if args.dfm is None or args.out_dir is None:
      ap.error("dfm and out_dir required unless --verify is used")
    n = extract_pnglist(args.dfm.resolve(), args.out_dir.resolve())
    if n == 0:
        return 1
    failed = verify_png_dir(args.out_dir.resolve())
    if failed:
      return 1
    print(f"extract_dfm_pnglist: {n} PNG(s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())