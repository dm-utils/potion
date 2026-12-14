"""Tests for tools/check_budgets.py with a fixture budgets.json in a temporary game tree (stdlib only).
Usage: python3 -I tests/test_budgets.py
"""
import contextlib
import importlib.util
import io
import json
import os
import shutil
import struct
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("check_budgets", os.path.join(here, "..", "tools", "check_budgets.py"))
budgets = importlib.util.module_from_spec(spec)
spec.loader.exec_module(budgets)

# the layout of White Cap, with its limits
CAP = [
    {"name": "island", "glob": "assets/island/*.png", "kind": "size", "max": 2048},
    {"name": "animals", "glob": "assets/animals/*", "kind": "area", "max": 1024},
    {"name": "looks", "glob": "assets/looks/*", "kind": "area", "max": 1024},
    {"name": "shaders", "glob": "**/*.gdshader", "kind": "count", "max": 3},
    {"name": "web download", "glob": "*", "kind": "web_mb", "max": 30},
]
failures = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL:", what)


def put(path: str, data) -> None:
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "wb" if isinstance(data, bytes) else "w") as fh:
        fh.write(data)


def png(w: int, h: int) -> bytes:
    return b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", w, h)


def svg(w: int, h: int) -> str:
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}"></svg>'


def run(argv: list, config: list = None) -> tuple:
    if config is not None:
        put(os.path.join("tools", "budgets.json"), json.dumps(config))
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            code = budgets.main(argv)
        except SystemExit as e:
            code = e.code if isinstance(e.code, int) else 1
            print(e.code, file=err)
    return code, out.getvalue(), err.getvalue()


tmp = tempfile.mkdtemp()
start = os.getcwd()
try:
    os.chdir(tmp)
    put("assets/island/atlas.png", png(512, 300))
    put("assets/animals/crab/body.svg", svg(300, 200))
    put("assets/animals/crab/claw.svg", svg(100, 100))
    put("assets/animals/crab/claw.svg.import", "[params]\nsvg/scale=2.0\n")
    put("assets/looks/crab_storm/body.svg", svg(10, 10))
    put("view/island.gdshader", "shader_type canvas_item;")
    put("build/web/x.gdshader", "")
    put(".godot/y.gdshader", "")
    put("build/web/index.wasm", b"x" * 2_000_000)
    put("build/web/index.wasm.br", b"x" * 500_000)
    put("build/web/index.pck", b"x" * 1_000_000)

    code, out, err = run([], CAP)
    check(code == 0, "pass: exit 0")
    check(out.splitlines() == [
        "| Budget | Now | Max | |",
        "|---|---|---|---|",
        "| island atlas.png (longest side) | 512 px | 2048 px | ok |",
        "| animals/crab (parts, as a square) | 316 px | 1024 px | ok |",
        "| looks/crab_storm (parts, as a square) | 10 px | 1024 px | ok |",
        "| shaders | 1 | 3 | ok |",
    ], "pass: same table as the game tool of today, area at import scale, build/ and dot folders not counted")

    code, out, _ = run(["build/web"])
    check(code == 0 and "| web download | 1.5 MB | 30 MB | ok |" in out, "web folder: .br counted instead of the file")

    over = [dict(b) for b in CAP]
    over[0]["max"] = 500
    over[3]["max"] = 0
    code, out, err = run([], over)
    check(code == 1, "over budget: exit 1")
    check("| island atlas.png (longest side) | 512 px | 500 px | OVER |" in out and "| shaders | 1 | 0 | OVER |" in out,
          "over budget: rows marked OVER")
    check("island atlas.png (longest side): 512 px > 500 px" in err and "shaders: 1 > 0" in err, "over budget: each failure named")

    nothing = [{"name": "tiles", "glob": "assets/none/*.png", "kind": "size", "max": 1},
               {"name": "parts", "glob": "assets/none/*", "kind": "area", "max": 1},
               {"name": "sounds", "glob": "**/*.ogg", "kind": "count", "max": 1},
               {"name": "web", "glob": "*.none", "kind": "web_mb", "max": 1}]
    code, out, err = run(["build/web"], nothing)
    check(code == 2 and all(f"budget {b['name']} ({b['glob']}) matches nothing" in err for b in nothing),
          "glob that matches nothing: config error, exit 2, each budget named")
    code, _, err = run([], [nothing[0], dict(CAP[3], max=0)])
    check(code == 2 and "tiles" in err and "shaders: 1 > 0" in err, "matches nothing and over budget: exit 2, both named")

    put("assets/tiles/a/b/deep.png", png(64, 32))
    code, out, _ = run([], [{"name": "tiles", "glob": "assets/tiles/**/*.png", "kind": "size", "max": 100}])
    check(code == 0 and "| tiles deep.png (longest side) | 64 px | 100 px | ok |" in out, "size: ** matches recursively")

    code, _, err = run([], [{"name": "island", "kind": "size", "max": 1}])
    check(code == 2 and "entry 1" in err and "lacks glob" in err, "missing glob: plain message, exit 2")
    code, _, err = run([], [{"name": "x", "glob": "*", "kind": "weight", "max": 1}])
    check(code == 2 and "kind 'weight'" in err, "unknown kind: plain message, exit 2")
    code, _, err = run([], [{"name": "x", "glob": "*", "kind": "count", "max": "3"}])
    check(code == 2 and "expected a number" in err, "max that is no number: plain message, exit 2")
    code, _, err = run(["--budgets", "nope.json"])
    check(code == 2 and "cannot read nope.json" in err, "missing budgets file: plain message, exit 2")
    code, _, err = run(["build/none"], CAP)
    check(code == 2 and "no web folder" in err, "missing web folder: plain message, exit 2")
finally:
    os.chdir(start)
    shutil.rmtree(tmp, ignore_errors=True)

print("budget tests:", "OK" if not failures else f"{len(failures)} failure(s)")
sys.exit(1 if failures else 0)
