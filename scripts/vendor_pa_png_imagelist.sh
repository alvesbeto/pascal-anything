#!/usr/bin/env bash
# Copy pa_png_imagelist.pas into a Lazarus project tree (idempotent).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/templates/lazarus/pa_png_imagelist.pas"
if [[ $# -lt 1 ]]; then
  echo "usage: $0 <lazarus-dir>" >&2
  echo "  e.g. $0 ../BelaOffice/lazarus" >&2
  exit 2
fi
DEST="$(cd "$1" && pwd)/pa_png_imagelist.pas"
install -D -m 0644 "$SRC" "$DEST"
echo "vendor_pa_png_imagelist: installed $DEST"