#!/usr/bin/env python3
"""Heuristic LCL layout checks for greenfield / hand-written .lfm (overlap, anchors, cadastro split)."""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

_SKIP_DIRS = frozenset({"lib", "backup", "lib$(TargetCPU)-$(TargetOS)"})
_OBJECT_RE = re.compile(r"^(\s+)object\s+(\w+):\s+(\w+)")
_PROP_RE = re.compile(r"^\s+(\w+)\s*=\s*(.+)$")
_END_RE = re.compile(r"^\s+end\s*$")


@dataclass
class LfmNode:
    name: str
    cls: str
    parent: str | None
    props: dict[str, str] = field(default_factory=dict)
    children: list[str] = field(default_factory=list)


def parse_lfm(path: Path) -> dict[str, LfmNode]:
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    nodes: dict[str, LfmNode] = {}
    stack: list[str] = []
    for line in lines:
        if line.strip() == "end" and _END_RE.match(line):
            if stack:
                stack.pop()
            continue
        m = _OBJECT_RE.match(line)
        if m:
            name, cls = m.group(2), m.group(3)
            parent = stack[-1] if stack else None
            nodes[name] = LfmNode(name=name, cls=cls, parent=parent)
            if parent:
                nodes[parent].children.append(name)
            stack.append(name)
            continue
        if not stack:
            continue
        pm = _PROP_RE.match(line)
        if pm:
            nodes[stack[-1]].props[pm.group(1)] = pm.group(2).strip()
    return nodes


def _anchors(node: LfmNode) -> set[str]:
    raw = node.props.get("Anchors", "")
    return {p.strip() for p in raw.strip("[]").split(",") if p.strip()}


def _int_prop(node: LfmNode, key: str, default: int = 0) -> int:
    raw = node.props.get(key, "")
    try:
        return int(raw)
    except ValueError:
        return default


def audit_lfm(path: Path, root: Path) -> list[str]:
    rel = path.relative_to(root)
    nodes = parse_lfm(path)
    if not nodes:
        return []
    issues: list[str] = []

    root_name = next(iter(nodes))
    root_node = nodes[root_name]
    if root_node.cls.startswith("T") and "Form" in root_node.cls:
        if "ClientWidth" not in root_node.props or "ClientHeight" not in root_node.props:
            issues.append(
                f"{rel}: form missing ClientWidth/ClientHeight — resize breaks child coords"
            )

    for name, node in nodes.items():
        if node.cls != "TPanel":
            continue
        align = node.props.get("Align", "")
        if align in ("alTop", "alLeft", "alClient", "alBottom", "alRight"):
            bevel = node.props.get("BevelOuter", "")
            if bevel and bevel != "bvNone":
                issues.append(
                    f"{rel}: {name} layout TPanel should use BevelOuter = bvNone (Align={align})"
                )

    for name, node in nodes.items():
        kids = [nodes[c] for c in node.children]
        has_list = any(k.cls == "TListBox" for k in kids)
        edits = [k for k in kids if k.cls == "TEdit"]
        if has_list and len(edits) >= 2:
            issues.append(
                f"{rel}: {name} mixes TListBox and multiple TEdit siblings — "
                "split lista (alLeft) and formulário (alClient) in nested TPanels"
            )

    for name, node in nodes.items():
        kids = [nodes[c] for c in node.children]
        by_row: dict[int, list[LfmNode]] = {}
        for k in kids:
            top = _int_prop(k, "Top")
            row = (top // 8) * 8
            by_row.setdefault(row, []).append(k)
        for row, group in by_row.items():
            ar = [k for k in group if "akRight" in _anchors(k)]
            edits_ar = [k for k in ar if k.cls == "TEdit"]
            if len(edits_ar) >= 2:
                wide = [
                    e
                    for e in edits_ar
                    if "akLeft" in _anchors(e) and "akRight" in _anchors(e)
                ]
                narrow = [
                    e for e in edits_ar if "akRight" in _anchors(e) and "akLeft" not in _anchors(e)
                ]
                if len(wide) == 1 and narrow and len(edits_ar) == len(wide) + len(narrow):
                    continue
                issues.append(
                    f"{rel}: {name} row Top≈{row} has multiple edits with akRight "
                    "(overlap on resize — use a row TPanel or stretch+fixed column pair)"
                )
            elif len(ar) >= 3:
                issues.append(
                    f"{rel}: {name} row Top≈{row} has {len(ar)} controls with akRight "
                    "(overlap on resize — simplify anchors in this row)"
                )

    for name, node in nodes.items():
        pw = _int_prop(node, "Width")
        if pw <= 0:
            continue
        for cname in node.children:
            child = nodes[cname]
            left = _int_prop(child, "Left")
            width = _int_prop(child, "Width", 0)
            if width <= 0:
                continue
            anch = _anchors(child)
            if "akRight" in anch and "akLeft" in anch:
                continue
            if left + width > pw + 4:
                issues.append(
                    f"{rel}: {cname} extends past {name} Width ({left}+{width}>{pw}) "
                    "without akLeft+akRight — clips or draws over siblings"
                )

    return issues


def audit_tree(root: Path) -> list[str]:
    issues: list[str] = []
    skip = _SKIP_DIRS
    for lfm in sorted(root.rglob("*.lfm")):
        if any(part in skip for part in lfm.relative_to(root).parts):
            continue
        issues.extend(audit_lfm(lfm, root))
    return issues


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("path", type=Path, help="Project root (Lazarus tree or repo with .lfm)")
    args = ap.parse_args()
    path = args.path.resolve()
    if not path.is_dir():
        print(f"lfm_responsive_layout_audit: not a directory: {path}", file=sys.stderr)
        return 2
    issues = audit_tree(path)
    if not issues:
        print("lfm_responsive_layout_audit: ok")
        return 0
    for line in issues:
        print(line, file=sys.stderr)
    print(f"lfm_responsive_layout_audit: {len(issues)} issue(s)", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())