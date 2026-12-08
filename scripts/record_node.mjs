#!/usr/bin/env node
// Record exported JavaScript/TypeScript functions for pascal-anything.
// Usage: node record_node.mjs --root <repo> --unit <relpath> --out cases.jsonl [--inputs extra.jsonl] [--count N]

import { spawnSync } from "node:child_process";
import { pathToFileURL } from "node:url";
import fs from "node:fs";
import path from "node:path";

const EDGES = ["", " ", "a", "Hello, World!", "café", "😀", "TAB\tline", "already-ok", "  padded  "];

function parseArgs(argv) {
  const out = { count: 50 };
  for (let i = 2; i < argv.length; i++) {
    const key = argv[i];
    const val = argv[i + 1];
    if (key === "--root") out.root = val;
    else if (key === "--unit") out.unit = val;
    else if (key === "--out") out.out = val;
    else if (key === "--inputs") out.inputs = val;
    else     if (key === "--count") out.count = Number(val);
    else if (key === "--list") {
      out.list = true;
      continue;
    } else continue;
    i++;
  }
  if (!out.root || !out.unit || (!out.list && !out.out)) {
    console.error("usage: record_node.mjs --root <repo> --unit <relpath> --out cases.jsonl [--inputs file] [--count N]");
    process.exit(2);
  }
  return out;
}

function ensureTypeStrip(unit) {
  if (!/\.(cts|mts|tsx?)$/.test(unit)) return;
  if (process.execArgv.includes("--experimental-strip-types")) return;
  const child = spawnSync(process.execPath, ["--experimental-strip-types", ...process.argv.slice(1)], {
    stdio: "inherit",
  });
  process.exit(child.status === null ? 1 : child.status);
}

async function loadModule(unitPath) {
  const href = pathToFileURL(unitPath).href;
  try {
    return await import(href);
  } catch (first) {
    try {
      const { createRequire } = await import("node:module");
      return createRequire(import.meta.url)(unitPath);
    } catch {
      throw first;
    }
  }
}

function collectFunctions(mod) {
  const fns = new Map();
  if (typeof mod === "function") fns.set(mod.name || "default", mod);
  const obj = mod && typeof mod === "object" ? mod : {};
  for (const [name, value] of Object.entries(obj)) {
    if (name.startsWith("_")) continue;
    if (typeof value === "function") fns.set(name, value);
  }
  if (mod && typeof mod.default === "function" && !fns.has("default")) fns.set("default", mod.default);
  return fns;
}

function callArgs(fn, args) {
  const keep = typeof fn.length === "number" ? fn.length : args.length;
  const copy = args.slice();
  while (copy.length > keep && copy.length > 0 && copy[copy.length - 1] && copy[copy.length - 1].$undefined === true) {
    copy.pop();
  }
  return copy.map((item) => (item && item.$undefined === true ? undefined : item));
}

async function runCase(name, fn, args, kwargs) {
  const effective = callArgs(fn, Array.isArray(args) ? args : []);
  const row = { fn: name, args: effective.map((item) => (item === undefined ? null : item)) };
  if (kwargs && Object.keys(kwargs).length > 0) row.kwargs = kwargs;
  try {
    const extra = kwargs && Object.keys(kwargs).length > 0 ? [kwargs] : [];
    const value = await fn(...effective, ...extra);
    row.ok = value === undefined ? null : value;
  } catch (err) {
    row.err = `${err && err.name ? err.name : "Error"}: ${err && err.message ? err.message : err}`;
  }
  return row;
}

function generateCases(fns, count) {
  const names = [...fns.keys()];
  const cases = [];
  let i = 0;
  while (cases.length < count && names.length > 0) {
    const name = names[i % names.length];
    const fn = fns.get(name);
    const arity = typeof fn.length === "number" ? fn.length : 0;
    const args = [];
    for (let j = 0; j < arity; j++) args.push(EDGES[(i + j) % EDGES.length]);
    cases.push({ name, fn, args, kwargs: null });
    i++;
  }
  return cases;
}

function loadInputs(file, fns) {
  const text = fs.readFileSync(file, "utf8").replace(/^\uFEFF/, "");
  const planned = [];
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i].trim();
    if (!line) continue;
    let data;
    try {
      data = JSON.parse(line);
    } catch (err) {
      console.error(`${file}:${i + 1}: malformed JSON: ${err.message}`);
      process.exit(1);
    }
    if (!data || typeof data !== "object" || Array.isArray(data)) {
      console.error(`${file}:${i + 1}: line must be a JSON object`);
      process.exit(1);
    }
    if (typeof data.fn !== "string") {
      console.error(`${file}:${i + 1}: "fn" is missing`);
      process.exit(1);
    }
    const args = data.args === undefined ? [] : data.args;
    if (!Array.isArray(args)) {
      console.error(`${file}:${i + 1}: "args" must be an array of arguments`);
      process.exit(1);
    }
    let kwargs = null;
    if (data.kwargs !== undefined && data.kwargs !== null) {
      if (typeof data.kwargs !== "object" || Array.isArray(data.kwargs)) {
        console.error(`${file}:${i + 1}: "kwargs" must be an object of argument names to values`);
        process.exit(1);
      }
      kwargs = data.kwargs;
    }
    const fn = fns.get(data.fn);
    if (!fn) {
      const known = [...fns.keys()].sort().join(", ");
      planned.push({
        missing: true,
        row: {
          fn: data.fn,
          args,
          err: `\`${data.fn}\` is not an export of this unit (exports: ${known})`,
        },
      });
      continue;
    }
    planned.push({ name: data.fn, fn, args, kwargs });
  }
  return planned;
}

function writeCases(file, rows) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const text = rows.map((row) => JSON.stringify(row)).join("\n") + (rows.length ? "\n" : "");
  fs.writeFileSync(file, text, "utf8");
}

const args = parseArgs(process.argv);
ensureTypeStrip(args.unit);
const unitPath = path.resolve(args.root, args.unit);
if (!fs.existsSync(unitPath)) {
  console.error(`unit not found: ${unitPath}`);
  process.exit(1);
}

const mod = await loadModule(unitPath);
const fns = collectFunctions(mod);
if (args.list) {
  for (const name of [...fns.keys()].sort()) console.log(JSON.stringify({ fn: name }));
  process.exit(0);
}
if (fns.size === 0) {
  console.error(`no exported functions in ${args.unit}`);
  process.exit(1);
}

const planned = args.inputs ? loadInputs(args.inputs, fns) : generateCases(fns, args.count);
const rows = [];
for (const item of planned) {
  if (item.missing) rows.push(item.row);
  else rows.push(await runCase(item.name, item.fn, item.args, item.kwargs));
}
writeCases(path.resolve(args.out), rows);
const noun = rows.length === 1 ? "case" : "cases";
console.error(`wrote ${rows.length} ${noun} to ${args.out}`);
