#!/usr/bin/env python3
"""Flag Delphi commercial/proprietary controls and verify Lazarus uses OSS/free replacements."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

OBJ = re.compile(r"^\s+object\s+(\w+):\s+(\w+)")

# Delphi class prefixes → required OSS direction (documented in docs/stack.md).
COMMERCIAL_PREFIXES = (
    "TAdv",
    "Tcx",
    "Tdx",
    "TsSkin",
    "TPngSpeed",
    "TAppProtect",
    "TAdvOffice",
    "TAdvGlow",
    "TAdvPage",
    "TAdvToolBar",
)

# When these appear in Delphi .dfm, the Lazarus port must not use the forbidden LCL substitute.
# Delphi report components → FortesReport CE (frce / TRLReport), never LazReport.
DELPHI_REPORT_MARKERS = (
    "TRLReport",
    "TQuickRep",
    "TQRReport",
    "TQRCompositeReport",
    "TfrReport",
    "object RLReport",
    "object QuickRep",
)
_FORTES_BANNED_LAZ = re.compile(
    r"\b(LazReport|TfrReport|frReport|TQuickRep|QuickReport\d*)\b",
    re.I,
)


def audit_delphi_reports_fortes(delphi_root: Path, lazarus_root: Path) -> list[str]:
    issues: list[str] = []
    delphi_has_report = False
    for dfm in sorted(delphi_root.rglob("*.dfm")):
        text = dfm.read_text(encoding="utf-8", errors="replace")
        if any(marker in text for marker in DELPHI_REPORT_MARKERS):
            delphi_has_report = True
            break
    if not delphi_has_report:
        return []
    blob_parts: list[str] = []
    skip = frozenset({"lib", "backup"})
    for path in sorted(list(lazarus_root.rglob("*.pas")) + list(lazarus_root.rglob("*.lfm"))):
        if any(p in skip for p in path.relative_to(lazarus_root).parts):
            continue
        blob_parts.append(path.read_text(encoding="utf-8", errors="replace"))
    blob = "\n".join(blob_parts)
    if _FORTES_BANNED_LAZ.search(blob):
        issues.append(
            "Delphi report port: lazarus/ uses LazReport/QuickReport — "
            "use FortesReport CE (TRLReport, package frce). See docs/fortesreport-ce-reference.md"
        )
    if "TRLReport" not in blob and "RLReport" not in blob:
        issues.append(
            "Delphi report port: no TRLReport/RLReport in lazarus/ yet — "
            "add frce + Fortes layout (.fr3)"
        )
    return issues


SHELL_RULES: list[tuple[str, str, str, str]] = [
    (
        "uPrincipal",
        "TAdvToolBarPager",
        "TSpkToolbar",
        "Do not use TPageControl tabs for the main shell; use SpkToolbar (CCR).",
    ),
    (
        "uMain",
        "TRibbon",
        "TSpkToolbar",
        "DevExpress TRibbon → SpkToolbar (CCR), not TPageControl.",
    ),
]


def commercial_types_in_dfm(path: Path) -> dict[str, int]:
    counts: dict[str, int] = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        m = OBJ.match(line)
        if not m:
            continue
        cls = m.group(2)
        if any(cls.startswith(p) for p in COMMERCIAL_PREFIXES) or cls in (
            "TRibbon",
            "TRibbonPage",
            "TRibbonGroup",
        ):
            counts[cls] = counts.get(cls, 0) + 1
    return counts


def lazarus_source_for_stem(lazarus_root: Path, stem: str) -> tuple[Path | None, Path | None]:
    low = stem.lower()
    pas = lazarus_root / f"{low}.pas"
    lfm = lazarus_root / f"{low}.lfm"
    if not pas.is_file():
        pas = None
    if not lfm.is_file():
        lfm = None
    return pas, lfm


def check_shell_rule(
    delphi_root: Path,
    lazarus_root: Path,
    stem: str,
    delphi_type: str,
    required_token: str,
    message: str,
) -> str | None:
    dfm = delphi_root / f"{stem}.dfm"
    if not dfm.is_file():
        return None
    text = dfm.read_text(encoding="utf-8", errors="replace")
    if delphi_type not in text:
        return None
    pas, lfm = lazarus_source_for_stem(lazarus_root, stem)
    if pas is None:
        return None  # alternate Delphi shell not ported (e.g. uMain vs uPrincipal)
    pas_text = pas.read_text(encoding="utf-8", errors="replace")
    if required_token not in pas_text:
        return f"{stem}: {message} Expected {required_token} in {pas.name}."
    if lfm and "TPageControl" in lfm.read_text(encoding="utf-8", errors="replace"):
        if stem.lower() == "uprincipal":
            return (
                f"{stem}: main shell still has TPageControl in .lfm "
                f"(forbidden substitute for {delphi_type})."
            )
    return None


def commercial_in_lazarus_lfm(lazarus_root: Path) -> list[str]:
    issues: list[str] = []
    skip = frozenset({"lib", "backup"})
    for lfm in sorted(lazarus_root.rglob("*.lfm")):
        if any(p in skip for p in lfm.relative_to(lazarus_root).parts):
            continue
        for line in lfm.read_text(encoding="utf-8", errors="replace").splitlines():
            m = OBJ.match(line)
            if not m:
                continue
            cls = m.group(2)
            if any(cls.startswith(p) for p in COMMERCIAL_PREFIXES):
                issues.append(f"{lfm.relative_to(lazarus_root)}: commercial class {cls} in .lfm")
    return issues


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("delphi_root", type=Path, help="Delphi sources (.dfm)")
    ap.add_argument("lazarus_root", type=Path, help="Lazarus tree")
    ap.add_argument(
        "--report-only",
        action="store_true",
        help="print Delphi commercial inventory without failing on shell rules",
    )
    args = ap.parse_args()
    delphi_root = args.delphi_root.resolve()
    lazarus_root = args.lazarus_root.resolve()
    issues: list[str] = []
    inventory: list[str] = []

    for dfm in sorted(delphi_root.glob("*.dfm")):
        counts = commercial_types_in_dfm(dfm)
        if counts:
            inventory.append(
                f"{dfm.name}: " + ", ".join(f"{k}={v}" for k, v in sorted(counts.items()))
            )

    for stem, dtyp, token, msg in SHELL_RULES:
        err = check_shell_rule(delphi_root, lazarus_root, stem, dtyp, token, msg)
        if err:
            issues.append(err)

    issues.extend(commercial_in_lazarus_lfm(lazarus_root))
    issues.extend(audit_delphi_reports_fortes(delphi_root, lazarus_root))

    spk_pkg = delphi_root / "packages" / "spktoolbar" / "spktoolbar_runtime.lpk"
    principal = lazarus_root / "uprincipal.pas"
    if principal.is_file() and "TSpkToolbar" in principal.read_text(encoding="utf-8", errors="replace"):
        if not spk_pkg.is_file():
            issues.append("BelaOffice: uprincipal uses TSpkToolbar but packages/spktoolbar/ missing")

    for line in inventory:
        print(line)
    if inventory:
        print("delphi_oss_component_audit: Delphi commercial/proprietary types listed above")
    if not issues:
        print("delphi_oss_component_audit: ok")
        return 0
    for line in issues:
        print(line, file=sys.stderr)
    print(f"delphi_oss_component_audit: {len(issues)} issue(s)", file=sys.stderr)
    return 0 if args.report_only else 1


if __name__ == "__main__":
    raise SystemExit(main())