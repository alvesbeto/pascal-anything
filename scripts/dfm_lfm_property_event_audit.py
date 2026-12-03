#!/usr/bin/env python3
"""Compare Delphi .dfm properties and events to Lazarus .lfm.

Catches ignored DataField/DataSource, missing OnClick/OnChange, and dropped controls.
See docs/lcl-layout-fidelity.md § Properties and events.

Usage:
  python3 dfm_lfm_property_event_audit.py <delphi-root> <lazarus-root> [--stem uCadCli]
"""

from __future__ import annotations

import argparse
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

SKIP_OBJECTS = frozenset(
    {
        "TPopupMenu",
        "TMainMenu",
        "TMenuItem",
        "TActionList",
        "TAction",
        "TImageList",
        "TPngImageList",
        "TDataSource",
        "TClientDataSet",
        "TSQLQuery",
        "TTimer",
        "TOpenDialog",
        "TSaveDialog",
        "TOpenPictureDialog",
    }
)

# Delphi-only / commercial — substitution expected; do not require same class.
CLASS_ALIAS_OK = {
    "TPngSpeedButton": {"TButton", "TSpeedButton", "TBitBtn"},
    "TAdvDBDateTimePicker": {"TDateTimePicker", "TDBDateTimePicker"},
    "TAdvGlassButton": {"TButton"},
    "TDBCtrlGrid": {"TDBGrid"},
    "TMonthCalendar": {"TCalendar"},
    "TRxDBLookupCombo": {"TDBLookupComboBox"},
    "TRxDBComboEdit": {"TDBEdit", "TEdit"},
    "TComboEdit": {"TEdit"},
    "TW7Panel": {"TPanel"},
    "TW7InformationBar": {"TStatusBar", "TPanel"},
}


def parse_form(path: Path) -> tuple[dict[str, str], dict[str, dict]]:
    """Return (form_props, {name: {class, props}})."""
    form_props: dict[str, str] = {}
    controls: dict[str, dict] = {}
    stack: list[tuple[str, str]] = []
    form_name = ""

    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("object ") and not stack:
            m = re.match(r"^object\s+(\w+):\s+(\S+)", line.strip())
            if m:
                form_name = m.group(1)
                stack.append((form_name, m.group(2)))
            continue
        m = OBJ_START.match(line)
        if m:
            name, cls = m.group(1), m.group(2)
            stack.append((name, cls))
            controls[name] = {"class": cls, "props": {}}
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
        if raw.startswith("{") or raw.startswith("(") and raw.endswith("("):
            continue
        cur = stack[-1][0]
        if cur == form_name and len(stack) == 1:
            form_props[key] = raw
        elif cur in controls:
            controls[cur]["props"][key] = raw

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


def norm_ds(val: str) -> str:
    v = val.strip()
    if "." in v:
        v = v.split(".")[-1]
    return v.lower().replace("ds", "ds")


def norm_data_value(key: str, val: str) -> str:
    if key in ("DataSource", "ListSource"):
        return norm_ds(val)
    return val.strip().strip("'")


EVENT_KEYS = re.compile(r"^On[A-Z]")
DATA_KEYS = frozenset(
    {
        "DataField",
        "DataSource",
        "ListSource",
        "ListField",
        "KeyField",
        "KeyFields",
        "LookupField",
        "LookupTable",
        "LookupSource",
    }
)
FORM_EVENT_KEYS = frozenset(
    {"OnCreate", "OnShow", "OnClose", "OnDestroy", "OnKeyDown", "OnResize"}
)


def compare_form(stem: str, dfm: Path, lfm: Path) -> list[str]:
    issues: list[str] = []
    d_form, d_ctl = parse_form(dfm)
    l_form, l_ctl = parse_form(lfm)

    for key in FORM_EVENT_KEYS:
        if key in d_form and key not in l_form:
            issues.append(f"{stem}: form missing {key} (Delphi: {d_form[key]})")
        elif key in d_form and key in l_form and d_form[key] != l_form[key]:
            issues.append(
                f"{stem}: form {key} Delphi={d_form[key]} LCL={l_form[key]}"
            )

    d_by_low = {n.lower(): n for n in d_ctl}
    l_by_low = {n.lower(): n for n in l_ctl}

    for low, d_name in d_by_low.items():
        d_cls = d_ctl[d_name]["class"]
        if d_cls in SKIP_OBJECTS or d_cls.endswith("TMenuItem"):
            continue
        if low not in l_by_low:
            if d_ctl[d_name]["props"].get("OnClick") or d_ctl[d_name]["props"].get(
                "DataField"
            ):
                issues.append(
                    f"{stem}: missing control {d_name} ({d_cls}) with data/events"
                )
            continue
        l_name = l_by_low[low]
        l_cls = l_ctl[l_name]["class"]
        if d_cls != l_cls:
            ok = CLASS_ALIAS_OK.get(d_cls, set())
            if l_cls not in ok and d_cls not in ("TLabel", "TDBEdit"):
                issues.append(
                    f"{stem}: {d_name} class Delphi={d_cls} LCL={l_cls} (map or rename)"
                )

        dp, lp = d_ctl[d_name]["props"], l_ctl[l_name]["props"]
        for k, v in dp.items():
            if EVENT_KEYS.match(k):
                if k not in lp:
                    issues.append(f"{stem}: {d_name} missing {k} (= {v})")
                elif lp[k].lower() != v.lower():
                    issues.append(f"{stem}: {d_name} {k} Delphi={v} LCL={lp[k]}")
            elif k in DATA_KEYS:
                nv, lv = norm_data_value(k, v), norm_data_value(k, lp.get(k, ""))
                if k not in lp:
                    issues.append(f"{stem}: {d_name} missing {k} (= {v})")
                elif nv != lv:
                    issues.append(
                        f"{stem}: {d_name} {k} Delphi={v} LCL={lp.get(k, '')}"
                    )
            elif k in ("ReadOnly", "Enabled", "TabOrder", "Hint", "ShowHint"):
                if k in lp and lp[k] != v:
                    issues.append(f"{stem}: {d_name} {k} Delphi={v} LCL={lp[k]}")

    return issues


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("delphi_root", type=Path)
    ap.add_argument("lazarus_root", type=Path)
    ap.add_argument("--stem", help="Only this unit stem (e.g. uCadCli)")
    ap.add_argument("--warn-only", action="store_true")
    args = ap.parse_args()
    issues: list[str] = []
    dfms = sorted(args.delphi_root.glob("*.dfm"))
    if args.stem:
        dfms = [p for p in dfms if p.stem.lower() == args.stem.lower()]
    for dfm in dfms:
        lfm = find_lfm(args.delphi_root, args.lazarus_root, dfm.stem)
        if lfm is None:
            continue
        issues.extend(compare_form(dfm.stem, dfm, lfm))
    if not issues:
        print("dfm_lfm_property_event_audit: ok")
        return 0
    for line in issues[:200]:
        print(line, file=sys.stderr)
    if len(issues) > 200:
        print(f"... and {len(issues) - 200} more", file=sys.stderr)
    print(
        f"dfm_lfm_property_event_audit: {len(issues)} issue(s)",
        file=sys.stderr,
    )
    return 0 if args.warn_only else 1


if __name__ == "__main__":
    raise SystemExit(main())