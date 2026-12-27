#!/usr/bin/env python3
"""Refresh docs/horse-ecosystem.json from a local Horse checkout (middleware-ecosystem.md + skills/README)."""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path
from urllib.request import urlretrieve

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "horse-ecosystem.json"
DEFAULT_HORSE = Path("/tmp/horse-upstream")
HORSE_REPO = "https://github.com/HashLoad/horse.git"


def ensure_horse(path: Path) -> Path:
    if path.is_dir() and (path / ".git").is_dir():
        subprocess.run(["git", "-C", str(path), "pull", "--ff-only"], check=False)
        return path
    path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["git", "clone", "--depth", "1", HORSE_REPO, str(path)], check=True)
    return path


def parse_middleware_table(md: str) -> list[dict]:
    rows: list[dict] = []
    for line in md.splitlines():
        if not line.startswith("| ["):
            continue
        m = re.match(
            r"\|\s*\[([^\]]+)\]\(([^)]+)\)\s*\|\s*([^|]+)\|\s*([^|]+)\|\s*([^|]+)\|",
            line,
        )
        if not m:
            continue
        name, url, desc, delphi, lazarus = m.groups()
        rows.append(
            {
                "name": name.strip(),
                "url": url.strip(),
                "description": desc.strip(),
                "delphi": "✔" in delphi,
                "lazarus": "✔" in lazarus,
            }
        )
    return rows


def parse_provider_table(md: str) -> list[dict]:
    rows: list[dict] = []
    in_providers = False
    for line in md.splitlines():
        if "Third-party transport Providers" in line:
            in_providers = True
            continue
        if in_providers and line.startswith("## ") and "Adding your middleware" in line:
            break
        if not in_providers or not line.startswith("| **horse"):
            continue
        m = re.match(
            r"\|\s*\*\*([^*]+)\*\*\s*\|\s*([^|]+)\|\s*([^|]+)\|\s*\[([^\]]+)\]\(([^)]+)\)\s*\|",
            line,
        )
        if m:
            rows.append(
                {
                    "name": m.group(1).strip(),
                    "description": m.group(2).strip(),
                    "license": m.group(3).strip(),
                    "url": m.group(5).strip(),
                }
            )
    return rows


def parse_skills(readme: str) -> list[dict]:
    skills: list[dict] = []
    for line in readme.splitlines():
        m = re.search(
            r"\|\s*\*\*([^*]+)\*\*\s*\|\s*\[`([^`]+)`\]\([^)]+\)\s*\|\s*([^|]+)\|",
            line,
        )
        if m:
            skills.append(
                {
                    "id": m.group(1).strip(),
                    "path": m.group(2).strip(),
                    "loadWhen": m.group(3).strip(),
                }
            )
    return skills


def main() -> None:
    horse_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_HORSE
    horse = ensure_horse(horse_dir)
    eco_md = (horse / "doc" / "middleware-ecosystem.md").read_text(encoding="utf-8")
    skills_md = (horse / "doc" / "skills" / "README.md").read_text(encoding="utf-8")
    boss = json.loads((horse / "boss.json").read_text(encoding="utf-8"))

    middleware = parse_middleware_table(eco_md)
    providers = parse_provider_table(eco_md)
    telemetry = [
        r
        for r in parse_middleware_table(eco_md)
        if r["name"] in ("marcobreveglieri/horse-prometheus-metrics",)
        or "opentelemetry" in r["url"]
        or "prometheus" in r["name"].lower()
    ]
    # telemetry block is separate in doc; merge rows that mention prometheus/opentelemetry from full scan
    for line in eco_md.splitlines():
        if "prometheus" in line.lower() or "opentelemetry" in line.lower():
            if line.startswith("| ["):
                extra = parse_middleware_table(line)
                for e in extra:
                    if e not in middleware:
                        middleware.append(e)

    skills = parse_skills(skills_md)
    lazarus_middleware = [m for m in middleware if m.get("lazarus")]

    payload = {
        "schema": "pascal-anything/horse-ecosystem@1",
        "generatedFrom": str(horse.resolve()),
        "framework": {
            "name": boss.get("name", "horse"),
            "version": boss.get("version"),
            "homepage": boss.get("homepage", "https://github.com/HashLoad/horse"),
            "license": boss.get("license", "MIT"),
            "bossInstall": "boss install horse",
            "lazarusSamples": "https://github.com/HashLoad/horse/tree/master/samples/lazarus",
        },
        "officialMiddleware": [
            m for m in middleware if "github.com/HashLoad/" in m["url"]
        ],
        "communityMiddleware": [
            m for m in middleware if "github.com/HashLoad/" not in m["url"]
        ],
        "lazarusCompatibleMiddleware": lazarus_middleware,
        "thirdPartyProviders": providers,
        "agentSkills": skills,
        "agentSkillsBaseUrl": "https://github.com/HashLoad/horse/tree/master/doc/skills",
    }
    OUT.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"wrote {OUT} ({len(middleware)} middleware, {len(lazarus_middleware)} lazarus, {len(skills)} skills)")


if __name__ == "__main__":
    main()