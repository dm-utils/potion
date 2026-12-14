"""Art and size budgets as a CI check. Fails when something grows past its budget.

The game lists its budgets in tools/budgets.json, a list of {"name", "glob", "kind", "max"}; globs are relative to the
game root (the current folder), except web_mb, relative to the web build folder.

  size     every .png or .svg matching glob: longest side <= max px
  area     every folder matching glob: its .svg parts (at their import scale) as one square, side <= max px
  count    number of files matching glob <= max (build/ and dot folders left out)
  web_mb   what a player downloads at the start <= max MB (the .br file when CI made one); only with a web folder

Globs honour ** (any depth). A budget whose glob matches nothing is a config error, so a renamed folder or a typo
cannot switch a check off.

Exit 0 all within budget, 1 over budget, 2 config error (budgets file missing or malformed, glob matching nothing,
no web folder).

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


def config_error(message: str) -> None:
    print(f"budgets: {message}", file=sys.stderr)
    sys.exit(2)


def load(path: str) -> list:
    """Budgets from the file; a plain message and exit 2 when it is missing or malformed."""
    try:
        with open(path, encoding="utf-8") as fh:
            budgets = json.load(fh)
    except (OSError, ValueError) as e:
        config_error(f"cannot read {path}: {e}")
    if not isinstance(budgets, list):
        config_error(f"{path} must be a list of budgets")
    for i, b in enumerate(budgets):
        missing = [k for k in ("name", "glob", "kind", "max") if not isinstance(b, dict) or k not in b]
        if missing:
            config_error(f"entry {i + 1} in {path} lacks {', '.join(missing)}")
        if isinstance(b["max"], bool) or not isinstance(b["max"], (int, float)):
            config_error(f"entry {i + 1} ({b['name']}) has max {b['max']!r}, expected a number")
        if b["kind"] not in KINDS:
            config_error(f"entry {i + 1} ({b['name']}) has kind {b['kind']!r}, expected one of {', '.join(KINDS)}")
    return budgets


def measure(b: dict, web: str) -> list:
    """(label, value, unit) per measured item of one budget; empty when the glob matches nothing."""
    kind, pattern = b["kind"], b["glob"]
    if kind == "size":
        out = []
        for f in sorted(glob.glob(pattern, recursive=True)):
            w, h = png_size(f) if f.endswith(".png") else svg_size(f)
            out.append((f"{b['name']} {os.path.basename(f)} (longest side)", max(w, h), " px"))
        return out
    if kind == "area":
        out = []
        for folder in sorted(d for d in glob.glob(pattern, recursive=True) if os.path.isdir(d)):
            area = 0.0
            for svg in glob.glob(os.path.join(folder, "*.svg")):
                w, h = svg_size(svg)
                s = import_scale(svg)
                area += w * s * h * s
            out.append((f"{b['name']}/{os.path.basename(folder)} (parts, as a square)", round(area ** 0.5), " px"))
        return out
    if kind == "count":
        files = [f for f in glob.glob(pattern, recursive=True) if os.path.isfile(f) and outside_build(f)]
        return [(b["name"], len(files), "")] if files else []
    found = glob.glob(os.path.join(web, pattern), recursive=True)
    files = [p for p in found if not p.endswith(".br") and os.path.isfile(p)]
    total = sum(os.path.getsize(p + ".br") if os.path.exists(p + ".br") else os.path.getsize(p) for p in files)
    return [(b["name"], round(total / 1e6, 1), " MB")] if files else []


def main(argv: list) -> int:
    parser = argparse.ArgumentParser(description="Art and size budgets of a game")
    parser.add_argument("--budgets", default=os.path.join("tools", "budgets.json"), help="default tools/budgets.json")
    parser.add_argument("web", nargs="?", default="", help="web build folder, e.g. build/web")
    args = parser.parse_args(argv)
    if args.web and not os.path.isdir(args.web):
        config_error(f"no web folder {args.web}")
    rows, failures, unmatched = [], [], []
    for b in load(args.budgets):
        if b["kind"] == "web_mb" and not args.web:
            continue
        items = measure(b, args.web)
        if not items:
            unmatched.append(f"budget {b['name']} ({b['glob']}) matches nothing")
        for what, value, unit in items:
            ok = value <= b["max"]
            rows.append(f"| {what} | {value:g}{unit} | {b['max']:g}{unit} | {'ok' if ok else 'OVER'} |")
            if not ok:
                failures.append(f"{what}: {value:g}{unit} > {b['max']:g}{unit}")
    print("| Budget | Now | Max | |\n|---|---|---|---|\n" + "\n".join(rows))
    if failures:
        print("over budget:\n  " + "\n  ".join(failures), file=sys.stderr)
    if unmatched:
        print("budgets: " + "\n  ".join(unmatched) + "\n  (check the glob in the budgets file)", file=sys.stderr)
        return 2
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
