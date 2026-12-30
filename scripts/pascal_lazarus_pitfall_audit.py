#!/usr/bin/env python3
"""Emit JSONL gap lines for common Pascal/Lazarus port pitfalls (for pascal-anything gate)."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

# FPC 3.2.2+ class registration is case-sensitive in .lfm (forum #61181).
_LFM_CLASS_FIXES = {
    "TDatasource": "TDataSource",
    "TDataSet": "TDataSet",
    "TQuery": "TQuery",
}

_SKIP_DIRS = frozenset({"lib", "backup", "lib$(TargetCPU)-$(TargetOS)", ".git"})


def _emit(check: str, differs: str, evidence: str) -> str:
    return json.dumps({"check": check, "differs": differs, "evidence": evidence}, ensure_ascii=False)


def _pas_files(root: Path) -> list[Path]:
    out: list[Path] = []
    for p in sorted(root.rglob("*.pas")):
        if any(part in _SKIP_DIRS for part in p.relative_to(root).parts):
            continue
        out.append(p)
    return out


def _lpr_files(root: Path) -> list[Path]:
    return [p for p in sorted(root.rglob("*.lpr")) if p.is_file()]


def audit_hplus(pas: Path, root: Path, lazarus_only: bool) -> list[str]:
    text = pas.read_text(encoding="utf-8", errors="replace")
    rel = pas.relative_to(root)
    if re.search(r"\{\$H-", text, re.I):
        return [_emit("pitfall", "h_minus", f"{rel}: uses {{$H-}} (ShortString); ports need {{$mode objfpc}}{{$H+}}")]
    if not lazarus_only:
        return []
    if re.search(r"\{\$mode\s+delphi\}", text, re.I) and not re.search(r"\{\$H\+\}", text, re.I):
        return [
            _emit(
                "pitfall",
                "delphi_mode_strings",
                f"{rel}: {{$mode delphi}} without {{$H+}}; prefer objfpc + Unicode String for new LCL code",
            )
        ]
    return []


def audit_unicode_antipatterns(pas: Path, root: Path, port_surface: bool) -> list[str]:
    if not port_surface:
        return []
    text = pas.read_text(encoding="utf-8", errors="replace")
    lines: list[str] = []
    rel = pas.relative_to(root)
    if re.search(r"\{\$codepage\s+utf8\}", text, re.I):
        lines.append(_emit("pitfall", "codepage_utf8", f"{rel}: remove {{$codepage UTF8}}; use UTF-8 source files + String (wiki Better Unicode)"))
    if re.search(r"\bUTF8Encode\s*\(", text) and "deprecated" not in text.lower():
        lines.append(_emit("pitfall", "utf8encode", f"{rel}: avoid UTF8Encode; assign literals to String directly"))
    if re.search(r"\bAnsiString\b", text) and "{$MODE DELPHI}" not in text.upper():
        lines.append(
            _emit(
                "pitfall",
                "explicit_ansistring",
                f"{rel}: prefer type String, not AnsiString, for Delphi Unicode ports",
            )
        )
    return lines


def audit_sql_concat(pas: Path, root: Path, port_surface: bool) -> list[str]:
    if not port_surface:
        return []
    text = pas.read_text(encoding="utf-8", errors="replace")
    rel = pas.relative_to(root)
    issues: list[str] = []
    for m in re.finditer(
        r"(SQL\.(Text|Add)|ExecSQL)\s*.*\+\s*",
        text,
        re.I,
    ):
        issues.append(
            _emit(
                "pitfall",
                "sql_concat",
                f"{rel}: possible SQL concatenation near column {m.start()}; use Params[] / ParamByName",
            )
        )
        if len(issues) >= 3:
            break
    return issues


def audit_lfm_class_names(lfm: Path, root: Path) -> list[str]:
    text = lfm.read_text(encoding="utf-8", errors="replace")
    lines: list[str] = []
    rel = lfm.relative_to(root)
    for wrong, right in _LFM_CLASS_FIXES.items():
        if re.search(rf":\s*{wrong}\b", text):
            lines.append(_emit("pitfall", "lfm_class_case", f"{rel}: use {right} not {wrong} (FPC 3.2.2+ registration)"))
    return lines


def audit_lpr_unix_threading(lpr: Path, root: Path) -> list[str]:
    text = lpr.read_text(encoding="utf-8", errors="replace")
    rel = lpr.relative_to(root)
    needs_threads = bool(
        re.search(r"\b(THorse|TThread|BeginThread|cthreads)\b", text)
        or "horse" in text.lower()
    )
    if not needs_threads:
        return []
    if re.search(r"\bcthreads\b", text, re.I):
        return []
    return [
        _emit(
            "pitfall",
            "missing_cthreads",
            f"{rel}: add cthreads to uses inside {{$IFDEF UNIX}} for Horse/threaded servers",
        )
    ]


_FORTES_BANNED_PAS = re.compile(
    r"\b(LazReport|LrBarCod|lr_\w+|TfrReport|frReport|TQuickRep|TQR\w+|QuickReport)\b",
    re.I,
)
_FORTES_BANNED_LFM = re.compile(
    r"\b(TfrReport|frReport|TQuickRep|QuickRep\d*|LazReport)\b",
    re.I,
)
_FORTES_ALLOWED_PAS = frozenset({"fortes_report_helper.pas"})


def audit_fortes_report_stack(path: Path, root: Path, lazarus_only: bool) -> list[str]:
    """FortesReport CE is mandatory; LazReport/QuickReport stacks are not accepted in lazarus/."""
    if not lazarus_only:
        return []
    if path.name in _FORTES_ALLOWED_PAS:
        return []
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return []
    rel = path.relative_to(root)
    suf = path.suffix.lower()
    if suf == ".pas" and _FORTES_BANNED_PAS.search(text):
        return [
            _emit(
                "pitfall",
                "lazreport_stack",
                f"{rel}: use FortesReport CE (frce / TRLReport) only — see docs/fortesreport-ce-reference.md",
            )
        ]
    if suf == ".lfm" and _FORTES_BANNED_LFM.search(text):
        return [
            _emit(
                "pitfall",
                "lazreport_stack",
                f"{rel}: form streams non-Fortes report component; target TRLReport + .fr3",
            )
        ]
    return []


def audit_lpi_fortes_package(laz: Path) -> list[str]:
    """When the Lazarus app references Fortes units/components, .lpi must list package frce."""
    if not laz.is_dir():
        return []
    lines: list[str] = []
    needs_fortes = False
    for pas in _pas_files(laz):
        t = pas.read_text(encoding="utf-8", errors="replace")
        if re.search(r"\bRLReport\b|\bTRLReport\b", t):
            needs_fortes = True
            break
    if not needs_fortes:
        for lfm in laz.rglob("*.lfm"):
            if "TRLReport" in lfm.read_text(encoding="utf-8", errors="replace"):
                needs_fortes = True
                break
    if not needs_fortes:
        return []
    for lpi in laz.rglob("*.lpi"):
        xml = lpi.read_text(encoding="utf-8", errors="replace")
        if re.search(r'PackageName\s+Value="frce"', xml, re.I) or "fortesreport" in xml.lower():
            return []
        rel = lpi.relative_to(laz)
        lines.append(
            _emit(
                "pitfall",
                "fortes_lpi_missing",
                f"{rel}: TRLReport/RLReport in project but RequiredPackages missing frce (+ Printer4Lazarus)",
            )
        )
        return lines
    return [
        _emit(
            "pitfall",
            "fortes_lpi_missing",
            "lazarus/: Fortes report units/forms present but no .lpi found with package frce",
        )
    ]


def audit_application_scaled(lpr: Path, root: Path) -> list[str]:
    text = lpr.read_text(encoding="utf-8", errors="replace")
    if re.search(r"Application\.Scaled\s*:=\s*True", text, re.I):
        return [
            _emit(
                "pitfall",
                "application_scaled",
                f"{lpr.relative_to(root)}: prefer Application.Scaled := False for GTK layout parity (docs/lcl-layout-fidelity)",
            )
        ]
    return []


def _is_port_surface(pas: Path, crate: Path, laz_path: Path | None) -> bool:
    if laz_path is not None and (pas == laz_path or laz_path in pas.parents):
        return True
    try:
        pas.relative_to(crate)
        return True
    except ValueError:
        return False


def audit_tree(crate: Path, lazarus: Path | None) -> list[str]:
    script_dir = Path(__file__).resolve().parent
    if str(script_dir) not in sys.path:
        sys.path.insert(0, str(script_dir))
    from lfm_field_audit import audit_lazarus_tree
    from lfm_responsive_layout_audit import audit_tree as audit_responsive_lfm

    crate = crate.resolve()
    out: list[str] = []
    laz_path = lazarus.resolve() if lazarus else None
    scan_roots: list[Path] = [crate]
    if laz_path and laz_path.is_dir() and laz_path not in scan_roots:
        scan_roots.append(laz_path)

    seen_pas: set[Path] = set()
    for base in scan_roots:
        rel_root = base
        for pas in _pas_files(base):
            if pas in seen_pas:
                continue
            seen_pas.add(pas)
            under_laz = laz_path is not None and (pas == laz_path or laz_path in pas.parents)
            on_surface = _is_port_surface(pas, crate, laz_path)
            out.extend(audit_hplus(pas, rel_root, under_laz))
            out.extend(audit_unicode_antipatterns(pas, rel_root, on_surface))
            out.extend(audit_sql_concat(pas, rel_root, on_surface))
            out.extend(audit_fortes_report_stack(pas, rel_root, under_laz))

        for lpr in _lpr_files(base):
            out.extend(audit_lpr_unix_threading(lpr, rel_root))
            out.extend(audit_application_scaled(lpr, rel_root))

        for lfm in base.rglob("*.lfm"):
            if any(part in _SKIP_DIRS for part in lfm.relative_to(base).parts):
                continue
            out.extend(audit_lfm_class_names(lfm, rel_root))
            out.extend(audit_fortes_report_stack(lfm, rel_root, laz_path is not None and (lfm == laz_path or laz_path in lfm.parents)))

    if laz_path and laz_path.is_dir():
        out.extend(audit_lpi_fortes_package(laz_path))

    lfm_roots: list[Path] = [crate]
    if laz_path and laz_path.is_dir():
        try:
            laz_path.relative_to(crate)
        except ValueError:
            lfm_roots.append(laz_path)

    seen_root: set[Path] = set()
    for lfm_root in lfm_roots:
        key = lfm_root.resolve()
        if key in seen_root:
            continue
        seen_root.add(key)
        for issue in audit_lazarus_tree(lfm_root):
            out.append(_emit("pitfall", "lfm_field", issue))
        for issue in audit_responsive_lfm(lfm_root):
            out.append(_emit("pitfall", "lfm_responsive", issue))

    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("crate", type=Path, help="Bridged FPC crate directory (pascal/<unit>_pas)")
    ap.add_argument("--lazarus", type=Path, default=None, help="lazarus/ project dir")
    ap.add_argument("--jsonl", action="store_true", help="Print gap JSONL lines on stdout")
    args = ap.parse_args()
    crate = args.crate.resolve()
    laz = args.lazarus.resolve() if args.lazarus else None
    if not crate.is_dir():
        print(f"pitfall_audit: not a directory: {crate}", file=sys.stderr)
        return 2

    issues = audit_tree(crate, laz)
    if args.jsonl:
        for line in issues:
            print(line)
        return 0 if not issues else 0

    if not issues:
        print("pascal_lazarus_pitfall_audit: ok")
        return 0
    for line in issues:
        obj = json.loads(line)
        print(obj.get("evidence", line), file=sys.stderr)
    print(f"pascal_lazarus_pitfall_audit: {len(issues)} issue(s)", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())