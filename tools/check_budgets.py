"""Art and size budgets as a CI check. Fails when something grows past its budget.

The game lists its budgets in tools/budgets.json, a list of {"name", "glob", "kind", "max"}; globs are relative to the
game root (the current folder), except web_mb, relative to the web build folder.

  size     every .png or .svg matching glob: longest side <= max px
  area     every folder matching glob: its .svg parts (at their import scale) as one square, side <= max px
  count    number of files matching glob <= max (build/ and dot folders left out)
  web_mb   what a player downloads at the start <= max MB (the .br file when CI made one); only with a web folder

Usage (from the game root): python3 -I addons/potion/tools/check_budgets.py [--budgets tools/budgets.json] [build/web]
"""
import argparse
import glob
import json
import os
import re
import struct
import sys

KINDS = ("size", "area", "count", "web_mb")


def png_size(path: str) -> tuple:
    with open(path, "rb") as fh:
        head = fh.read(24)
    return struct.unpack(">II", head[16:24])


def svg_size(path: str) -> tuple:
    text = open(path, encoding="utf-8").read(400)
    w = re.search(r'\bwidth="([\d.]+)"', text)
    h = re.search(r'\bheight="([\d.]+)"', text)
    return float(w.group(1)), float(h.group(1))


def import_scale(path: str) -> float:
    imp = path + ".import"
    if os.path.exists(imp):
        m = re.search(r"^svg/scale=([\d.]+)", open(imp, encoding="utf-8").read(), re.M)
        if m:
            return float(m.group(1))
    return 1.0


def outside_build(path: str) -> bool:
    parts = os.path.normpath(path).split(os.sep)
    return "build" not in parts and not any(p.startswith(".") and p not in (".", "..") for p in parts)


def load(path: str) -> list:
    """Budgets from the file; a plain message and exit 2 when it is missing or malformed."""
    try:
        with open(path, encoding="utf-8") as fh:
            budgets = json.load(fh)
    except (OSError, ValueError) as e:
        sys.exit(f"budgets: cannot read {path}: {e}")
    if not isinstance(budgets, list):
        sys.exit(f"budgets: {path} must be a list of budgets")
    for i, b in enumerate(budgets):
        missing = [k for k in ("name", "glob", "kind", "max") if not isinstance(b, dict) or k not in b]
        if missing:
            sys.exit(f"budgets: entry {i + 1} in {path} lacks {', '.join(missing)}")
        if isinstance(b["max"], bool) or not isinstance(b["max"], (int, float)):
            sys.exit(f"budgets: entry {i + 1} ({b['name']}) has max {b['max']!r}, expected a number")
        if b["kind"] not in KINDS:
            sys.exit(f"budgets: entry {i + 1} ({b['name']}) has kind {b['kind']!r}, expected one of {', '.join(KINDS)}")
    return budgets


def measure(b: dict, web: str) -> list:
    """(label, value, unit) per measured item of one budget."""
    kind, pattern = b["kind"], b["glob"]
    if kind == "size":
        out = []
        for f in sorted(glob.glob(pattern)):
            w, h = png_size(f) if f.endswith(".png") else svg_size(f)
            out.append((f"{b['name']} {os.path.basename(f)} (longest side)", max(w, h), " px"))
        return out
    if kind == "area":
        out = []
        for folder in sorted(d for d in glob.glob(pattern) if os.path.isdir(d)):
            area = 0.0
            for svg in glob.glob(os.path.join(folder, "*.svg")):
                w, h = svg_size(svg)
                s = import_scale(svg)
                area += w * s * h * s
            out.append((f"{b['name']}/{os.path.basename(folder)} (parts, as a square)", round(area ** 0.5), " px"))
        return out
    if kind == "count":
        files = [f for f in glob.glob(pattern, recursive=True) if os.path.isfile(f) and outside_build(f)]
        return [(b["name"], len(files), "")]
    if not web:
        return []
    total = 0
    for p in glob.glob(os.path.join(web, pattern)):
        if p.endswith(".br") or not os.path.isfile(p):
            continue
        total += os.path.getsize(p + ".br") if os.path.exists(p + ".br") else os.path.getsize(p)
    return [(b["name"], round(total / 1e6, 1), " MB")]


def main(argv: list) -> int:
    parser = argparse.ArgumentParser(description="Art and size budgets of a game")
    parser.add_argument("--budgets", default=os.path.join("tools", "budgets.json"), help="default tools/budgets.json")
    parser.add_argument("web", nargs="?", default="", help="web build folder, e.g. build/web")
    args = parser.parse_args(argv)
    if args.web and not os.path.isdir(args.web):
        sys.exit(f"budgets: no web folder {args.web}")
    rows, failures = [], []
    for b in load(args.budgets):
        for what, value, unit in measure(b, args.web):
            ok = value <= b["max"]
            rows.append(f"| {what} | {value:g}{unit} | {b['max']:g}{unit} | {'ok' if ok else 'OVER'} |")
            if not ok:
                failures.append(f"{what}: {value:g}{unit} > {b['max']:g}{unit}")
    print("| Budget | Now | Max | |\n|---|---|---|---|\n" + "\n".join(rows))
    if failures:
        print("over budget:\n  " + "\n  ".join(failures), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
