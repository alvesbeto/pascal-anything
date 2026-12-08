#!/usr/bin/env python3
"""Compare Delphi .dfm layout metrics to Lazarus .lfm (fidelity audit).

See docs/lcl-layout-fidelity.md.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

OBJ_START = re.compile(r"^\s+object\s+(\w+):\s+(\S+)")
PROP = re.compile(r"^\s+(\w+)\s*=\s*(.+)$")
END_OBJ = re.compile(r"^\s+end\s*$")

_LAZARUS_ALIASES: dict[str, str] = {
    "upagar": "ufinpagar",
    "ulivrocx": "ufinlivro",
}

EDIT_CLASSES = frozenset(
    {
        "TEdit",
        "TDBEdit",
        "TMaskEdit",
        "TDBMemo",
        "TMemo",
        "TComboBox",
        "TDBComboBox",
        "TDBLookupComboBox",
    }
)
LABEL_CLASSES = frozenset({"TLabel", "TStaticText"})

# Design-time coordinates are meaningless for these (still streamed in .dfm/.lfm).
SKIP_LAYOUT_CLASSES = frozenset(
    {
        "TPopupMenu",
        "TMainMenu",
        "TActionList",
        "TAction",
        "TActionManager",
        "TImageList",
        "TPngImageList",
        "TDataSource",
        "TClientDataSet",
        "TSQLQuery",
        "TSQLConnection",
        "TIBConnection",
        "TSQLTransaction",
        "TFDConnection",
        "TTimer",
        "TOpenDialog",
        "TSaveDialog",
        "TOpenPictureDialog",
        "TSavePictureDialog",
        "TPrintDialog",
        "TColorDialog",
        "TFontDialog",
        "TPageSetupDialog",
        "TFindDialog",
        "TReplaceDialog",
    }
)


def parse_lfm(path: Path) -> tuple[dict[str, str | int], dict[str, dict]]:
    """Return (form_props, {control_name: {class, props}}) for direct children patterns."""
    form_props: dict[str, str | int] = {}
    controls: dict[str, dict] = {}
    stack: list[tuple[str, str, int]] = []
    form_name = ""

    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("object ") and not stack:
            m = re.match(r"^object\s+(\w+):\s+(\S+)", line.strip())
            if m:
                form_name = m.group(1)
                stack.append((form_name, m.group(2), 0))
            continue
        m = OBJ_START.match(line)
        if m:
            name, cls = m.group(1), m.group(2)
            depth = len(stack)
            stack.append((name, cls, depth))
            controls[name] = {"class": cls, "props": {}, "depth": depth}
            continue
        if END_OBJ.match(line):
            if stack:
                stack.pop()
            continue
        if not stack:
            continue
        pm = PROP.match(line)
        if not pm:
            continue
        key, raw = pm.group(1), pm.group(2).strip()
        val: str | int = raw
        if raw.isdigit() or (raw.startswith("-") and raw[1:].isdigit()):
            val = int(raw)
        cur_name = stack[-1][0]
        if cur_name == form_name and len(stack) == 1:
            if key in (
                "ClientHeight",
                "ClientWidth",
                "Height",
                "Width",
                "DesignTimePPI",
                "PixelsPerInch",
                "WindowState",
            ):
                form_props[key] = val
        elif cur_name in controls:
            if key in (
                "Left",
                "Top",
                "Width",
                "Height",
                "Align",
                "Flat",
                "DefaultRowHeight",
                "FocusControl",
            ):
                controls[cur_name]["props"][key] = val
    return form_props, controls


def find_lfm(delphi_root: Path, lazarus_root: Path, stem: str) -> Path | None:
    low = stem.lower()
    alias = _LAZARUS_ALIASES.get(low, low)
    for cand in (
        lazarus_root / f"{alias}.lfm",
        lazarus_root / f"{low}.lfm",
        lazarus_root / f"{stem}.lfm",
    ):
        if cand.is_file():
            return cand
    return None


def int_prop(props: dict, key: str) -> int | None:
    v = props.get(key)
    if isinstance(v, int):
        return v
    if isinstance(v, str) and v.lstrip("-").isdigit():
        return int(v)
    return None


def layout_relevant(cls: str) -> bool:
    if cls in SKIP_LAYOUT_CLASSES:
        return False
    if cls.startswith("TMenuItem"):
        return False
    return True


def compare_form(stem: str, dfm: Path, lfm: Path, *, summary: bool) -> list[str]:
    issues: list[str] = []
    d_form, d_ctl = parse_lfm(dfm)
    l_form, l_ctl = parse_lfm(lfm)
    if "PixelsPerInch" in d_form and "DesignTimePPI" not in d_form:
        d_form["DesignTimePPI"] = d_form["PixelsPerInch"]

    maximized = str(d_form.get("WindowState", "")).lower() == "wsmaximized"
    if not maximized:
        for key in ("ClientHeight", "ClientWidth"):
            dv, lv = d_form.get(key), l_form.get(key)
            if dv is not None and lv is not None and dv != lv:
                issues.append(f"{stem}: form {key} Delphi={dv} LCL={lv}")

    if l_form.get("DesignTimePPI") != 96 and d_form.get("DesignTimePPI", 96) == 96:
        issues.append(f"{stem}: missing or non-96 DesignTimePPI on .lfm (set 96 for PixelsPerInch=96)")

    d_names = {k.lower(): k for k in d_ctl}
    l_names = {k.lower(): k for k in l_ctl}

    for low, d_name in d_names.items():
        if low not in l_names:
            continue
        l_name = l_names[low]
        dc, lc = d_ctl[d_name], l_ctl[l_name]
        if not layout_relevant(dc["class"]) and not layout_relevant(lc["class"]):
            continue
        if summary:
            continue
        if dc["class"] != lc["class"] and not (
            dc["class"].startswith("TDB") and lc["class"].startswith("TDB")
        ):
            continue
        dp, lp = dc["props"], lc["props"]
        for key in ("Left", "Width", "Height"):
            di, li = int_prop(dp, key), int_prop(lp, key)
            if di is not None and li is not None and di != li:
                issues.append(
                    f"{stem}: {d_name}.{key} Delphi={di} LCL={li} (delta {li - di})"
                )
        di, li = int_prop(dp, "Top"), int_prop(lp, "Top")
        if di is not None and li is not None:
            delta = li - di
            if lc["class"] in EDIT_CLASSES or dc["class"] in EDIT_CLASSES:
                tol = 2
            elif lc["class"] in LABEL_CLASSES:
                tol = 2
            else:
                tol = 0
            if abs(delta) > tol:
                issues.append(
                    f"{stem}: {d_name}.Top Delphi={di} LCL={li} (delta {delta}, tol {tol})"
                )

    if summary:
        return issues

    for name, ctl in l_ctl.items():
        props = ctl["props"]
        if ctl["class"] == "TDBNavigator" and props.get("Flat") in (True, "True"):
            issues.append(f"{stem}: {name} TDBNavigator.Flat=True (avoid on GTK)")
        if ctl["class"] == "TDBGrid":
            rh = int_prop(props, "DefaultRowHeight")
            if rh is not None and rh > 32:
                issues.append(
                    f"{stem}: {name} TDBGrid.DefaultRowHeight={rh} (likely DBCtrlGrid "
                    "panel height; use ~20 unless documented)"
                )

    for n, c in l_ctl.items():
        fc = c["props"].get("FocusControl")
        if not fc or fc not in l_ctl:
            continue
        edit = l_ctl[fc]
        if edit["class"] not in EDIT_CLASSES:
            continue
        lt = int_prop(c["props"], "Top")
        et = int_prop(edit["props"], "Top")
        if lt is not None and et is not None and et - lt < 16:
            issues.append(
                f"{stem}: label {n} -> {fc} vertical gap {et - lt}px "
                "(<16; GTK overlap risk — +2 on edit or row panel)"
            )

    return issues


def check_lpr_scaled(lazarus_root: Path) -> list[str]:
    out: list[str] = []
    for lpr in lazarus_root.glob("*.lpr"):
        text = lpr.read_text(encoding="utf-8", errors="replace")
        if "Application.Scaled" in text and "Application.Scaled := False" not in text:
            out.append(f"{lpr.name}: set Application.Scaled := False for 96 DPI dfm lift")
        if "DesignTimePPI" not in text and lpr.name.lower() != "harness.lpr":
            pass
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("delphi_root", type=Path, help="Directory with .dfm files")
    ap.add_argument("lazarus_root", type=Path, help="Directory with .lfm files")
    ap.add_argument(
        "--warn-only",
        action="store_true",
        help="Exit 0 even when issues are reported (default: exit 1 if any issue)",
    )
    ap.add_argument(
        "--summary",
        action="store_true",
        help="Only form ClientWidth/ClientHeight and DesignTimePPI (ignore control coords)",
    )
    ap.add_argument(
        "--stem",
        default="",
        help="Compare only the .dfm whose stem matches (case-insensitive)",
    )
    ap.add_argument(
        "--jsonl",
        action="store_true",
        help="Write one gaps.jsonl object per issue to stdout",
    )
    args = ap.parse_args()
    issues: list[str] = []

    if not args.delphi_root.is_dir():
        print(f"delphi_root not found: {args.delphi_root}", file=sys.stderr)
        return 2
    if not args.lazarus_root.is_dir():
        print(f"lazarus_root not found: {args.lazarus_root}", file=sys.stderr)
        return 2

    want = args.stem.lower()
    for dfm in sorted(args.delphi_root.glob("*.dfm")):
        stem = dfm.stem
        if want and stem.lower() != want:
            continue
        lfm = find_lfm(args.delphi_root, args.lazarus_root, stem)
        if lfm is None:
            continue
        issues.extend(compare_form(stem, dfm, lfm, summary=args.summary))

    issues.extend(check_lpr_scaled(args.lazarus_root))

    if not issues:
        if not args.jsonl:
            print("dfm_lfm_layout_audit: ok")
        return 0
    if args.jsonl:
        for line in issues:
            print(
                json.dumps(
                    {
                        "check": "layout",
                        "differs": line,
                        "evidence": "dfm_lfm_layout_audit",
                    },
                    ensure_ascii=False,
                )
            )
    else:
        for line in issues:
            print(line, file=sys.stderr)
    print(
        f"dfm_lfm_layout_audit: {len(issues)} issue(s) — see docs/lcl-layout-fidelity.md",
        file=sys.stderr,
    )
    return 0 if args.warn_only else 1


if __name__ == "__main__":
    raise SystemExit(main())