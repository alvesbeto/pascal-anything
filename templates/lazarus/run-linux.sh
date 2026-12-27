#!/usr/bin/env sh
# Optional launcher for LCL apps on Linux (IME / Ubuntu global menu quirks).
# Usage: ./run-linux.sh ./yourapp or lazbuild path/to/project.lpi && ./run-linux.sh ./project
set -eu
export GTK_IM_MODULE="${GTK_IM_MODULE:-ibus}"
export UBUNTU_MENUPROXY="${UBUNTU_MENUPROXY:-0}"
exec "$@"