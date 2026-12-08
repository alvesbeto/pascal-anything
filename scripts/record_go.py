#!/usr/bin/env python3
"""Record exported Go functions for pascal-anything.

Writes a temporary test next to the unit, runs `go test` for that test only,
and deletes the file. A read-only tree falls back to a copy under the crate
when every import is from the standard library.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ALLOWED = {"string", "int", "int64", "bool", "float64"}
STRINGS = ["", " ", "a", "Hello, World!", "café", "😀", "TAB\tline", "already-ok", "  padded  "]
INTS = [0, 1, -1, 42]
BOOLS = [False, True]
FLOATS = [0.0, 1.5, -2.0]
TEST_NAME = "zz_pascal_anything_record_test.go"
FUNC_RE = re.compile(r"^func\s+([A-Z]\w*)\s*\(([^)]*)\)\s*(.*)$")


def parse_params(text: str) -> list[str] | None:
    text = text.strip()
    if text == "":
        return []
    if "..." in text:
        return None
    out: list[str] = []
    for part in text.split(","):
        bits = part.split()
        if len(bits) < 2:
            return None
        typ = bits[-1]
        if typ not in ALLOWED:
            return None
        out.append(typ)
    return out


def parse_results(text: str) -> list[str] | None:
    text = text.strip()
    if text.endswith("{"):
        text = text[:-1].strip()
    if text == "":
        return []
    if text.startswith("(") and text.endswith(")"):
        text = text[1:-1].strip()
    types: list[str] = []
    if text == "":
        return types
    for part in text.split(","):
        bits = part.split()
        if not bits:
            continue
        types.append(bits[-1])
    if types == ["error"]:
        return types
    if len(types) == 1 and types[0] in ALLOWED:
        return types
    if len(types) == 2 and types[0] in ALLOWED and types[1] == "error":
        return types
    return None


def parse_funcs(text: str) -> dict[str, tuple[list[str], list[str]]]:
    found: dict[str, tuple[list[str], list[str]]] = {}
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped.startswith("func ") or stripped.startswith("func ("):
            continue
        if "{" not in stripped:
            continue
        match = FUNC_RE.match(stripped)
        if match is None:
            continue
        params = parse_params(match.group(2))
        results = parse_results(match.group(3))
        if params is None or results is None:
            print(f"skip {match.group(1)}: unsupported signature", file=sys.stderr)
            continue
        found[match.group(1)] = (params, results)
    return found


def package_name(text: str) -> str:
    match = re.search(r"(?m)^package\s+(\w+)", text)
    if match is None:
        raise SystemExit("Go file has no package name")
    name = match.group(1)
    if name == "main" or name.endswith("_test"):
        raise SystemExit(f"package {name} has no callable library functions for record")
    return name


def edge_value(typ: str, n: int):
    if typ == "string":
        return STRINGS[n % len(STRINGS)]
    if typ in ("int", "int64"):
        return INTS[n % len(INTS)]
    if typ == "bool":
        return BOOLS[n % len(BOOLS)]
    return FLOATS[n % len(FLOATS)]


def go_literal(value, typ: str) -> str | None:
    if typ == "string" and isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if typ in ("int", "int64") and isinstance(value, int) and not isinstance(value, bool):
        lit = str(value)
        return f"int64({lit})" if typ == "int64" else lit
    if typ == "bool" and isinstance(value, bool):
        return "true" if value else "false"
    if typ == "float64" and isinstance(value, (int, float)) and not isinstance(value, bool):
        return f"float64({float(value)!r})"
    return None


def load_inputs(path: Path) -> list[dict]:
    rows: list[dict] = []
    text = path.read_text(encoding="utf-8-sig")
    for idx, line in enumerate(text.splitlines(), start=1):
        line = line.strip()
        if not line:
            continue
        try:
            data = json.loads(line)
        except json.JSONDecodeError as exc:
            raise SystemExit(f"{path}:{idx}: malformed JSON: {exc}") from exc
        if not isinstance(data, dict) or "fn" not in data:
            raise SystemExit(f'{path}:{idx}: line must be an object with "fn"')
        args = data.get("args", [])
        if not isinstance(args, list):
            raise SystemExit(f'{path}:{idx}: "args" must be an array')
        rows.append({"fn": data["fn"], "args": args})
    return rows


def generate_rows(funcs: dict[str, tuple[list[str], list[str]]], count: int) -> list[dict]:
    names = list(funcs)
    rows: list[dict] = []
    i = 0
    while len(rows) < count and names:
        name = names[i % len(names)]
        params, _ = funcs[name]
        args = [edge_value(typ, i + j) for j, typ in enumerate(params)]
        rows.append({"fn": name, "args": args})
        i += 1
    return rows


def call_line(name: str, params: list[str], results: list[str], args: list, args_json: str) -> str:
    lits: list[str] = []
    if len(args) != len(params):
        return (
            "\t{\n"
            f'\t\tpaRec(enc, {json.dumps(name)}, paArgs({json.dumps(args_json, ensure_ascii=False)}), '
            'nil, errors.New("argument count does not match"))\n'
            "\t}"
        )
    for value, typ in zip(args, params):
        lit = go_literal(value, typ)
        if lit is None:
            return (
                "\t{\n"
                f'\t\tpaRec(enc, {json.dumps(name)}, paArgs({json.dumps(args_json, ensure_ascii=False)}), '
                'nil, errors.New("unsupported argument"))\n'
                "\t}"
            )
        lits.append(lit)
    call = f'{name}({", ".join(lits)})'
    shown = f'paArgs({json.dumps(args_json, ensure_ascii=False)})'
    if results == []:
        body = f'\t\t{call}\n\t\tpaRec(enc, {json.dumps(name)}, {shown}, nil, nil)'
    elif results == ["error"]:
        body = f'\t\te := {call}\n\t\tpaRec(enc, {json.dumps(name)}, {shown}, nil, e)'
    elif len(results) == 2:
        body = f'\t\tv, e := {call}\n\t\tpaRec(enc, {json.dumps(name)}, {shown}, v, e)'
    else:
        body = f'\t\tv := {call}\n\t\tpaRec(enc, {json.dumps(name)}, {shown}, v, nil)'
    return "\t{\n" + body + "\n\t}"


def render_test(pkg: str, funcs: dict, rows: list[dict]) -> str:
    body: list[str] = []
    known = ", ".join(sorted(funcs))
    for row in rows:
        name = row["fn"]
        args_json = json.dumps(row["args"], ensure_ascii=False)
        spec = funcs.get(name)
        if spec is None:
            body.append(
                "\t{\n"
                f'\t\tpaRec(enc, {json.dumps(name)}, paArgs({json.dumps(args_json, ensure_ascii=False)}), '
                f'nil, errors.New("not an exported function (exports: {known})"))\n'
                "\t}"
            )
            continue
        params, results = spec
        body.append(call_line(name, params, results, row["args"], args_json))
    calls = "\n".join(body)
    extra = '\n\t"errors"' if "errors." in calls else ""
    return f'''package {pkg}

import (
	"encoding/json"{extra}
	"os"
	"testing"
)

func paRec(enc *json.Encoder, name string, args []any, ok any, err error) {{
	row := map[string]any{{"fn": name, "args": args}}
	if err != nil {{
		row["err"] = err.Error()
	}} else {{
		row["ok"] = ok
	}}
	_ = enc.Encode(row)
}}

func paArgs(s string) []any {{
	var v []any
	if json.Unmarshal([]byte(s), &v) != nil {{
		return []any{{}}
	}}
	return v
}}

func TestPascalAnythingRecord(t *testing.T) {{
	f, err := os.Create(os.Getenv("PA_RECORD_OUT"))
	if err != nil {{
		t.Fatal(err)
	}}
	defer f.Close()
	enc := json.NewEncoder(f)
	enc.SetEscapeHTML(false)
{calls}
}}
'''


def stdlib_imports(text: str) -> bool:
    match = re.search(r"import\s*(?:\((.*?)\)|\"([^\"]+)\")", text, re.S)
    if match is None:
        return True
    blob = match.group(1) if match.group(1) is not None else match.group(2)
    for raw in re.findall(r'"([^"]+)"', blob):
        if "." in raw.split("/")[0]:
            return False
    return True


def run_go_test(work: Path, out: Path) -> None:
    env = dict(os.environ)
    env["PA_RECORD_OUT"] = str(out)
    try:
        proc = subprocess.run(
            ["go", "test", "-count=1", "-run", r"^TestPascalAnythingRecord$"],
            cwd=work,
            env=env,
            capture_output=True,
            text=True,
            timeout=180,
            check=False,
        )
    except FileNotFoundError as exc:
        raise SystemExit("go is not on PATH") from exc
    except subprocess.TimeoutExpired as exc:
        raise SystemExit("go test timed out") from exc
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        raise SystemExit(proc.returncode or 1)


def list_exports(text: str) -> list[tuple[str, bool]]:
    found: list[tuple[str, bool]] = []
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped.startswith("func ") or stripped.startswith("func ("):
            continue
        if "{" not in stripped:
            continue
        match = FUNC_RE.match(stripped)
        if match is None:
            continue
        params = parse_params(match.group(2))
        results = parse_results(match.group(3))
        found.append((match.group(1), params is not None and results is not None))
    return found


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", required=True)
    ap.add_argument("--unit", required=True)
    ap.add_argument("--out")
    ap.add_argument("--inputs")
    ap.add_argument("--count", type=int, default=50)
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()

    root = Path(args.root)
    unit_path = root / args.unit
    if not unit_path.is_file():
        raise SystemExit(f"unit not found: {unit_path}")
    source = unit_path.read_text(encoding="utf-8-sig")
    if args.list:
        for name, callable_ in list_exports(source):
            print(json.dumps({"fn": name, "callable": callable_}, ensure_ascii=False))
        return
    if not args.out:
        raise SystemExit("--out is required")
    pkg = package_name(source)
    funcs = parse_funcs(source)
    if args.inputs:
        rows = load_inputs(Path(args.inputs))
    else:
        if not funcs:
            raise SystemExit(f"no supported exported functions in {args.unit}")
        rows = generate_rows(funcs, args.count)
    if not rows and not funcs:
        raise SystemExit(f"no supported exported functions in {args.unit}")

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    test_path = unit_path.parent / TEST_NAME
    copy_dir: Path | None = None
    wrote_beside = False
    try:
        source_test = render_test(pkg, funcs, rows)
        if test_path.exists():
            raise SystemExit(f"{test_path} already exists; remove it and record again")
        try:
            test_path.write_text(source_test, encoding="utf-8")
            wrote_beside = True
            work = unit_path.parent
        except OSError:
            if not stdlib_imports(source):
                raise SystemExit(
                    "Go recorder cannot write next to the unit, and the file imports a module outside the standard library"
                ) from None
            copy_dir = out.parent / ".pa-go-record"
            if copy_dir.exists():
                shutil.rmtree(copy_dir)
            copy_dir.mkdir(parents=True)
            (copy_dir / "go.mod").write_text("module pa-record\n\ngo 1.21\n", encoding="utf-8")
            (copy_dir / unit_path.name).write_text(source, encoding="utf-8")
            (copy_dir / TEST_NAME).write_text(source_test, encoding="utf-8")
            work = copy_dir
        run_go_test(work, out)
    finally:
        if wrote_beside and test_path.exists():
            test_path.unlink()
        if copy_dir is not None and copy_dir.exists():
            shutil.rmtree(copy_dir, ignore_errors=True)

    count = 0
    if out.is_file():
        count = len([line for line in out.read_text(encoding="utf-8").splitlines() if line.strip()])
    noun = "case" if count == 1 else "cases"
    print(f"wrote {count} {noun} to {out}", file=sys.stderr)


if __name__ == "__main__":
    main()
