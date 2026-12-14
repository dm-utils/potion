"""Smoke tests for tools/contact_sheet.py and tools/gen_sin_table.py (stdlib only).
Usage: python3 -I tests/test_tools.py
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

tools = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools")
failures = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL:", what)


def tool(name: str, *args: str, cwd: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, "-I", os.path.join(tools, name), *args], cwd=cwd, capture_output=True, text=True)


tmp = tempfile.mkdtemp()
try:
    shots = os.path.join(tmp, "shots")
    os.makedirs(shots)
    for name in ("b-start.png", "a-play.png", "notes.txt"):
        open(os.path.join(shots, name), "wb").close()
    r = tool("contact_sheet.py", shots, "White <Test>", cwd=tmp)
    page = open(os.path.join(shots, "index.html"), encoding="utf-8").read() if r.returncode == 0 else ""
    check("2 screens" in r.stdout and "<h1>White &lt;Test&gt;</h1>" in page, "contact sheet: pngs only, title escaped")
    check(page.index("a-play.png") < page.index("b-start.png"), "contact sheet: sorted by name")
    r = tool("contact_sheet.py", shots, cwd=tmp)
    check("<title>Screenshots</title>" in open(os.path.join(shots, "index.html"), encoding="utf-8").read(), "contact sheet: default title")
    r = tool("contact_sheet.py", os.path.join(tmp, "none"), cwd=tmp)
    check(r.returncode == 2 and "usage" in r.stderr, "contact sheet: missing folder is a usage error")

    r = tool("gen_sin_table.py", cwd=tmp)
    check(r.returncode == 1 and "no folder" in r.stderr, "sin table: missing data/ gives a plain message")
    os.makedirs(os.path.join(tmp, "data"))
    r = tool("gen_sin_table.py", cwd=tmp)
    table = json.load(open(os.path.join(tmp, "data", "sin_table.json"))) if r.returncode == 0 else {}
    check(len(table.get("sin", [])) == 4096 and table["sin"][1024] == 1024 and table["sin"][2048] == 0, "sin table: sin values")
    check(len(table.get("atan", [])) == 1025 and table["atan"][1024] == 512, "sin table: atan values")
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print("tool tests:", "OK" if not failures else f"{len(failures)} failure(s)")
sys.exit(1 if failures else 0)
