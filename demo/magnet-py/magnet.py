"""Minimal magnet parsing reference for demo/magnet-py (record + gate)."""

from __future__ import annotations

_UTF8_BOM = "\ufeff"


def _strip_bom(s: str) -> str:
    if s.startswith(_UTF8_BOM):
        return s[1:]
    raw = s.encode("latin-1", errors="ignore")
    if raw.startswith(b"\xef\xbb\xbf"):
        return s[3:]
    return s


def magnet_btih_hex(link: str) -> str:
    """Return lowercase hex (32 or 40 chars) or empty if not found."""
    s = _strip_bom(link.strip())
    lower = s.lower()
    for needle in ("xt=urn:btih:", "urn:btih:"):
        idx = lower.find(needle)
        if idx < 0:
            continue
        rest = s[idx + len(needle) :]
        out: list[str] = []
        for ch in rest:
            if ch in "0123456789abcdefABCDEF":
                out.append(ch)
            else:
                break
        return "".join(out).lower()
    return ""


def magnet_valid(link: str) -> bool:
    h = magnet_btih_hex(link)
    return len(h) in (32, 40)