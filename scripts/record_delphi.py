#!/usr/bin/env python3
"""Characterize a non-visual Delphi unit for pascal-anything record.

Compiles the original unit with ``fpc -Mdelphi`` and calls interface functions.
This is the Delphi source, not the Pascal port. VCL/FMX units are not executed
(exit 3); the CLI then keeps case skeletons. Exit 1 is a real failure.

Usage:
  record_delphi.py --root <repo> --unit <relpath> --out cases.jsonl [--inputs extra.jsonl] [--count N]
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Any


SECRET_NAME_PARTS = (
    "SECRET",
    "TOKEN",
    "PASSWORD",
    "PASSWD",
    "PASSPHRASE",
    "CREDENTIAL",
    "API_KEY",
    "PRIVATE_KEY",
)
MIN_SECRET_CHARS = 8

STRING_TYPES = {"string", "ansistring", "unicodestring", "utf8string", "widestring", "shortstring"}
INT_TYPES = {
    "integer",
    "longint",
    "int64",
    "cardinal",
    "nativeint",
    "byte",
    "word",
    "smallint",
    "shortint",
    "longword",
}
BOOL_TYPES = {"boolean"}
FLOAT_TYPES = {"double", "real", "single", "extended"}
TYPE_KINDS = {"class", "record", "object", "interface", "dispinterface"}

EDGES: dict[str, list[Any]] = {
    "string": ["", " ", "a", "Hello, Pascal!", "Already-ok", "  Foo   Bar  "],
    "int": [0, 1, -1, 42],
    "bool": [False, True],
    "float": [0.0, 1.5, -2.25],
}


@dataclass
class FunctionSig:
    name: str
    params: list[str]
    ret: str


def fail(msg: str, code: int = 1) -> None:
    print(msg, file=sys.stderr)
    raise SystemExit(code)


def strip_comments(src: str) -> str:
    out: list[str] = []
    i = 0
    n = len(src)
    state = "code"
    while i < n:
        if state == "code":
            if src.startswith("(*", i):
                state = "star"
                i += 2
            elif src[i] == "{":
                state = "brace"
                i += 1
            elif src.startswith("//", i):
                state = "line"
                i += 2
            elif src[i] == "'":
                state = "str"
                out.append("'")
                i += 1
            else:
                out.append(src[i])
                i += 1
        elif state == "str":
            out.append(src[i])
            if src[i] == "'":
                if i + 1 < n and src[i + 1] == "'":
                    out.append("'")
                    i += 2
                    continue
                state = "code"
            i += 1
        elif state == "line":
            if src[i] == "\n":
                out.append("\n")
                state = "code"
            i += 1
        elif state == "brace":
            if src[i] == "}":
                state = "code"
            elif src[i] == "\n":
                out.append("\n")
            i += 1
        elif state == "star":
            if src.startswith("*)", i):
                state = "code"
                i += 2
            else:
                if src[i] == "\n":
                    out.append("\n")
                i += 1
    return "".join(out)


def blank_type_bodies(body: str) -> str:
    """Hide methods declared inside class/record/interface types."""
    chars = list(body)
    i = 0
    n = len(body)
    depth = 0
    blank_from: int | None = None
    ident = re.compile(r"[A-Za-z_]\w*")
    while i < n:
        match = ident.match(body, i)
        if not match:
            i += 1
            continue
        word = match.group(0).lower()
        prev = match.start() - 1
        while prev >= 0 and body[prev] in " \t\r\n":
            prev -= 1
        after_eq = prev >= 0 and body[prev] == "="
        nxt = match.end()
        while nxt < n and body[nxt] in " \t\r\n":
            nxt += 1
        next_word = ident.match(body, nxt)
        next_is_of = bool(next_word and next_word.group(0).lower() == "of")
        forward = nxt < n and body[nxt] == ";"
        if word in TYPE_KINDS and after_eq and not next_is_of and not forward:
            if depth == 0:
                blank_from = match.start()
            depth += 1
        elif word == "end" and depth > 0:
            depth -= 1
            if depth == 0 and blank_from is not None:
                for pos in range(blank_from, match.end()):
                    if chars[pos] != "\n":
                        chars[pos] = " "
                blank_from = None
        i = match.end()
    return "".join(chars)


def extract_interface(src: str) -> str | None:
    section = re.search(r"(?im)^[ \t]*interface\b", src)
    if not section:
        return None
    rest = src[section.end() :]
    impl = re.search(r"(?im)^[ \t]*implementation\b", rest)
    if not impl:
        return None
    return rest[: impl.start()]


def read_parens(src: str, open_at: int) -> tuple[str, int]:
    depth = 0
    i = open_at
    while i < len(src):
        if src[i] == "(":
            depth += 1
        elif src[i] == ")":
            depth -= 1
            if depth == 0:
                return src[open_at + 1 : i], i + 1
        i += 1
    return src[open_at + 1 :], len(src)


def split_top_commas(src: str) -> list[str]:
    parts: list[str] = []
    buf: list[str] = []
    depth = 0
    for ch in src:
        if ch == "(":
            depth += 1
        elif ch == ")" and depth > 0:
            depth -= 1
        if ch == "," and depth == 0:
            parts.append("".join(buf))
            buf = []
        else:
            buf.append(ch)
    parts.append("".join(buf))
    return parts


def kind_of(type_name: str) -> str | None:
    leaf = type_name.strip().split(".")[-1].lower()
    if leaf in STRING_TYPES:
        return "string"
    if leaf in INT_TYPES:
        return "int"
    if leaf in BOOL_TYPES:
        return "bool"
    if leaf in FLOAT_TYPES:
        return "float"
    return None


def parse_params(param_src: str) -> list[str] | None:
    text = param_src.strip()
    if text == "":
        return []
    pending: list[str] = []
    kinds: list[str] = []
    for piece in split_top_commas(text):
        chunk = piece.strip()
        if chunk == "":
            return None
        if ":" not in chunk:
            pending.append(chunk)
            continue
        left, right = chunk.split(":", 1)
        names = pending + [left.strip()]
        pending = []
        for name in names:
            head = name.strip().lower()
            if head.startswith("var ") or head.startswith("out ") or head.startswith("constref "):
                return None
        type_name = right.split("=")[0].strip()
        kind = kind_of(type_name)
        if kind is None:
            return None
        kinds.extend([kind] * len(names))
    if pending:
        return None
    return kinds


def interface_functions(src: str) -> list[FunctionSig]:
    body = extract_interface(strip_comments(src))
    if body is None:
        return []
    body = blank_type_bodies(body)
    found: list[FunctionSig] = []
    seen: set[str] = set()
    for match in re.finditer(r"(?im)^[ \t]*(class\s+)?function\s+([A-Za-z_]\w*)", body):
        if match.group(1):
            continue
        name = match.group(2)
        i = match.end()
        while i < len(body) and body[i] in " \t\r\n":
            i += 1
        params = ""
        if i < len(body) and body[i] == "(":
            params, i = read_parens(body, i)
        while i < len(body) and body[i] in " \t\r\n":
            i += 1
        if i >= len(body) or body[i] != ":":
            continue
        i += 1
        type_match = re.match(r"\s*([A-Za-z_][\w\.]*)", body[i:])
        if not type_match:
            continue
        ret = kind_of(type_match.group(1))
        parsed = parse_params(params)
        if ret is None or parsed is None:
            print(f"skip {name}: unsupported signature", file=sys.stderr)
            continue
        key = name.lower()
        if key in seen:
            print(f"skip {name}: overloaded name", file=sys.stderr)
            continue
        seen.add(key)
        found.append(FunctionSig(name, parsed, ret))
    return found


def unit_name(src: str, fallback: str) -> str:
    match = re.search(r"(?im)^[ \t]*unit\s+([A-Za-z_]\w*)\s*;", src)
    if match:
        return match.group(1)
    return fallback


def is_visual(src: str, path: Path) -> bool:
    low = src.lower()
    if any(token in low for token in ("vcl.", "fmx.", "winapi.", "{$r *.dfm}", "{$r *.fmx}", "{$r *.xfm}")):
        return True
    return path.with_suffix(".dfm").exists() or path.with_suffix(".fmx").exists()


def pas_quote(text: str) -> str:
    return "'" + text.replace("'", "''") + "'"


def call_expr(fn: FunctionSig) -> str:
    args: list[str] = []
    for index, kind in enumerate(fn.params):
        helper = {"string": "ArgStr", "int": "ArgInt", "bool": "ArgBool", "float": "ArgFloat"}[kind]
        args.append(f"{helper}(Args, {index})")
    invoke = f"{fn.name}({', '.join(args)})"
    if fn.ret == "string":
        return f"TJSONString.Create({invoke})"
    if fn.ret == "int":
        return f"TJSONInt64Number.Create({invoke})"
    if fn.ret == "bool":
        return f"TJSONBoolean.Create({invoke})"
    return f"TJSONFloatNumber.Create({invoke})"


def harness_source(unit: str, fns: list[FunctionSig]) -> str:
    branches = []
    for fn in fns:
        branches.append(
            "  if Fn = " + pas_quote(fn.name) + " then\n"
            "  begin\n"
            "    Result := " + call_expr(fn) + ";\n"
            "    Exit;\n"
            "  end;"
        )
    dispatch = "\n".join(branches)
    return f"""program pa_delphi_rec;

{{$mode delphi}}{{$H+}}

uses
  SysUtils, Classes, fpjson, jsonparser, {unit};

function ArgStr(Args: TJSONArray; Index: Integer): string;
begin
  if (Args = nil) or (Index < 0) or (Index >= Args.Count) or
     (Args.Items[Index].JSONType = jtNull) then
    Result := ''
  else
    Result := Args.Items[Index].AsString;
end;

function ArgInt(Args: TJSONArray; Index: Integer): Int64;
begin
  if (Args = nil) or (Index < 0) or (Index >= Args.Count) or
     (Args.Items[Index].JSONType = jtNull) then
    Result := 0
  else
    Result := Args.Items[Index].AsInt64;
end;

function ArgBool(Args: TJSONArray; Index: Integer): Boolean;
begin
  if (Args = nil) or (Index < 0) or (Index >= Args.Count) or
     (Args.Items[Index].JSONType = jtNull) then
    Result := False
  else
    Result := Args.Items[Index].AsBoolean;
end;

function ArgFloat(Args: TJSONArray; Index: Integer): Double;
begin
  if (Args = nil) or (Index < 0) or (Index >= Args.Count) or
     (Args.Items[Index].JSONType = jtNull) then
    Result := 0
  else
    Result := Args.Items[Index].AsFloat;
end;

function CallFn(const Fn: string; Args: TJSONArray): TJSONData;
begin
{dispatch}
  raise Exception.Create('unknown fn ' + Fn);
end;

var
  SL: TStringList;
  I: Integer;
  Data: TJSONData;
  Obj: TJSONObject;
  Args: TJSONArray;
  OutObj: TJSONObject;
  Val: TJSONData;
  Fn: string;
begin
  if ParamCount < 1 then
    Halt(2);
  SL := TStringList.Create;
  try
    SL.LoadFromFile(ParamStr(1));
    for I := 0 to SL.Count - 1 do
    begin
      if Trim(SL[I]) = '' then
        Continue;
      Data := GetJSON(SL[I]);
      try
        Obj := TJSONObject(Data);
        Fn := Obj.Strings['fn'];
        if Obj.Find('args') is TJSONArray then
          Args := TJSONArray(Obj.Find('args'))
        else
          Args := nil;
        OutObj := TJSONObject.Create;
        try
          try
            Val := CallFn(Fn, Args);
            OutObj.Add('ok', Val);
          except
            on E: Exception do
              OutObj.Add('err', E.ClassName + ': ' + E.Message);
          end;
          WriteLn(OutObj.AsJSON);
        finally
          OutObj.Free;
        end;
      finally
        Data.Free;
      end;
    end;
  finally
    SL.Free;
  end;
end.
"""


def generate_cases(fns: list[FunctionSig], count: int) -> list[dict[str, Any]]:
    cases: list[dict[str, Any]] = []
    if not fns or count < 1:
        return cases
    i = 0
    while len(cases) < count:
        fn = fns[i % len(fns)]
        args = []
        for offset, kind in enumerate(fn.params):
            options = EDGES[kind]
            args.append(options[(i + offset) % len(options)])
        cases.append({"fn": fn.name, "args": args})
        i += 1
    return cases


def load_inputs(path: Path, fns: dict[str, FunctionSig]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    text = path.read_text(encoding="utf-8-sig")
    for line_idx, line in enumerate(text.splitlines()):
        line = line.strip()
        if not line:
            continue
        try:
            data = json.loads(line)
        except json.JSONDecodeError as exc:
            fail(f"{path}:{line_idx + 1}: malformed JSON: {exc}")
        if not isinstance(data, dict):
            fail(f"{path}:{line_idx + 1}: line must be a JSON object")
        if "fn" not in data:
            fail(f'{path}:{line_idx + 1}: "fn" is missing')
        name = data["fn"]
        args = data.get("args", [])
        if "args" in data and not isinstance(args, list):
            fail(f'{path}:{line_idx + 1}: "args" must be an array of arguments')
        if name not in fns:
            names = ", ".join(sorted(fns))
            rows.append(
                {
                    "fn": name,
                    "args": args,
                    "err": f"`{name}` is not an export of this unit (exports: {names})",
                    "_skip_run": True,
                }
            )
            continue
        rows.append({"fn": name, "args": args})
    return rows


def value_in_obj(obj: Any, secret: str) -> bool:
    if isinstance(obj, str):
        return secret in obj
    if isinstance(obj, dict):
        return any(secret in str(key) or value_in_obj(val, secret) for key, val in obj.items())
    if isinstance(obj, (list, tuple)):
        return any(value_in_obj(val, secret) for val in obj)
    return False


def cases_hold_secret(cases: list[dict[str, Any]]) -> str:
    for name, val in os.environ.items():
        if len(val) < MIN_SECRET_CHARS:
            continue
        upper = name.upper()
        if not any(part in upper for part in SECRET_NAME_PARTS):
            continue
        if any(value_in_obj(case, val) for case in cases):
            return name
    return ""


def run_fpc(work: Path, source: Path, unit_dir: Path, root: Path) -> Path:
    fpc = shutil.which("fpc")
    if not fpc:
        fail("fpc not found — run pascal-anything doctor")
    exe = work / ("pa_rec.exe" if os.name == "nt" else "pa_rec")
    cmd = [
        fpc,
        "-Mdelphi",
        f"-Fu{unit_dir}",
        f"-Fu{root}",
        f"-Fi{unit_dir}",
        f"-FU{work}",
        f"-FE{work}",
        f"-o{exe}",
        str(source),
    ]
    env = os.environ.copy()
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    env["TMPDIR"] = str(work)
    env["TEMP"] = str(work)
    env["TMP"] = str(work)
    proc = subprocess.run(
        cmd,
        cwd=str(work),
        capture_output=True,
        text=True,
        timeout=90,
        env=env,
        check=False,
    )
    if proc.returncode != 0 or not exe.exists():
        detail = (proc.stdout or "") + (proc.stderr or "")
        fail("fpc -Mdelphi failed:\n" + detail.strip())
    return exe


def characterize(exe: Path, requests: list[dict[str, Any]], work: Path, root: Path) -> list[dict[str, Any]]:
    runnable = [row for row in requests if not row.get("_skip_run")]
    req_path = work / "requests.jsonl"
    req_path.write_text(
        "".join(json.dumps({"fn": row["fn"], "args": row["args"]}, ensure_ascii=False) + "\n" for row in runnable),
        encoding="utf-8",
    )
    results: list[dict[str, Any]] = []
    if runnable:
        env = os.environ.copy()
        env["TMPDIR"] = str(work)
        env["TEMP"] = str(work)
        env["TMP"] = str(work)
        proc = subprocess.run(
            [str(exe), str(req_path)],
            cwd=str(root),
            capture_output=True,
            text=True,
            timeout=60,
            env=env,
            check=False,
        )
        if proc.returncode != 0:
            detail = (proc.stdout or "") + (proc.stderr or "")
            fail("Delphi characterization program failed:\n" + detail.strip())
        lines = [line for line in (proc.stdout or "").splitlines() if line.strip()]
        if len(lines) != len(runnable):
            fail(
                f"characterization returned {len(lines)} lines for {len(runnable)} calls:\n"
                + (proc.stdout or "")
            )
        for line in lines:
            try:
                payload = json.loads(line)
            except json.JSONDecodeError as exc:
                fail(f"characterization emitted invalid JSON: {exc}: {line}")
            if not isinstance(payload, dict):
                fail(f"characterization emitted {payload!r}")
            results.append(payload)
    merged: list[dict[str, Any]] = []
    cursor = 0
    for row in requests:
        if row.get("_skip_run"):
            merged.append({"fn": row["fn"], "args": row["args"], "err": row["err"]})
            continue
        payload = results[cursor]
        cursor += 1
        item = {"fn": row["fn"], "args": row["args"]}
        if "ok" in payload:
            item["ok"] = payload["ok"]
        elif "err" in payload:
            item["err"] = payload["err"]
        else:
            fail(f"characterization row has neither ok nor err: {payload}")
        merged.append(item)
    return merged


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", required=True)
    parser.add_argument("--unit", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--inputs")
    parser.add_argument("--count", type=int, default=50)
    args = parser.parse_args()

    root = Path(args.root).resolve()
    unit_path = (root / args.unit).resolve()
    if not unit_path.is_file():
        fail(f"unit not found: {unit_path}")
    ext = unit_path.suffix.lower()
    if ext in {".dpr", ".dpk"}:
        fail(
            f"{args.unit} is a Delphi project file, not a unit. Bridge a .pas unit.",
            3,
        )
    src = unit_path.read_text(encoding="utf-8-sig", errors="replace")
    if is_visual(src, unit_path):
        fail(
            f"{args.unit} is a VCL/FMX form unit. Port it onto LCL; record is not executing the form. "
            "Case skeletons follow.",
            3,
        )
    fns = interface_functions(src)
    if not fns:
        fail(
            f"no characterizable interface functions in {args.unit}. "
            "record can call string, integer, boolean and float functions without var/out parameters.",
            3,
        )
    by_name = {fn.name: fn for fn in fns}
    if args.inputs:
        requests = load_inputs(Path(args.inputs), by_name)
    else:
        requests = generate_cases(fns, args.count)
    if not requests:
        fail(f"no cases to record for {args.unit}")

    out = Path(args.out)
    work_parent = out.parent / ".delphi-record"
    if work_parent.exists():
        shutil.rmtree(work_parent, ignore_errors=True)
    work_parent.mkdir(parents=True, exist_ok=True)
    try:
        work = Path(tempfile.mkdtemp(prefix="rec-", dir=str(work_parent)))
        harness = work / "pa_rec.lpr"
        harness.write_text(harness_source(unit_name(src, unit_path.stem), fns), encoding="utf-8")
        exe = run_fpc(work, harness, unit_path.parent, root)
        cases = characterize(exe, requests, work, root)
    finally:
        shutil.rmtree(work_parent, ignore_errors=True)

    secret = cases_hold_secret(cases)
    if secret:
        fail(
            f"record refused: cases hold secret from environment variable {secret}. "
            "Record with env -u " + secret + " or change inputs."
        )
    out.parent.mkdir(parents=True, exist_ok=True)
    with out.open("w", encoding="utf-8") as handle:
        for row in cases:
            handle.write(json.dumps(row, ensure_ascii=False) + "\n")
    noun = "case" if len(cases) == 1 else "cases"
    print(f"wrote {len(cases)} {noun} to {out}", file=sys.stderr)


if __name__ == "__main__":
    main()
