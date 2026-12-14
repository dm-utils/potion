"""Tests for tools/i18n_sync.py: Final texts land in the CSV, bad placeholders are refused, the namespace comes from
--ns (stdlib only, fake server).
Usage: python3 -I tests/test_i18n_sync.py
"""
import contextlib
import csv
import importlib.util
import io
import os
import shutil
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("i18n_sync", os.path.join(here, "..", "tools", "i18n_sync.py"))
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)

NS = "white-test"
failures = []


def check(ok: bool, what: str) -> None:
    if not ok:
        failures.append(what)
        print("FAIL:", what)


def run(argv: list) -> tuple:
    out, err = io.StringIO(), io.StringIO()
    code = None
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            code = sync.main(argv)
        except SystemExit as e:
            code = e.code
    return code, out.getvalue() + err.getvalue()


tmp = tempfile.mkdtemp()
try:
    path = os.path.join(tmp, "strings.csv")
    shutil.copy(os.path.join(here, "fixtures", "py", "strings.csv"), path)
    os.environ.update({"I18N_URL": "https://i18n.test/", "I18N_CLIENT_ID": "id", "I18N_CLIENT_SECRET": "secret"})
    sent = []

    def fake_call(method, url, headers, body=None):
        sent.append((method, url, headers, body))
        if url == f"https://i18n.test/api/sync/final?ns={NS}":
            return {"final": {"nl": {"MENU_PLAY": "SPEEL!", "HUD_LEFT": "nog {aantal}", "NOT_A_KEY": "x"}, "de": {"MENU_PLAY": "SPIELEN"}}}
        return {"strings": 1, "english_changed": 0, "removed": 0}

    sync.call = fake_call
    code, _ = run(["--ns", NS, "--csv", path, "pull"])
    check(code == 0, "pull exits 0")
    with open(path, encoding="utf-8", newline="") as fh:
        rows = {r[0]: r for r in csv.reader(fh)}
    header = rows["keys"]
    nl = header.index("nl")
    check(rows["MENU_PLAY"][nl] == "SPEEL!", "Final text applied")
    check(rows["HUD_LEFT"][nl] == "nog {count}", "Final text with wrong placeholders refused, code text kept")
    check("de" not in header and "NOT_A_KEY" not in rows, "a language or key the game does not have is ignored")
    check(rows["COMMON_BACK"][3] == "button", "columns starting with _ are kept")
    check(sent[0][1].endswith(f"ns={NS}"), "pull asks the namespace given by --ns")
    check(sent[0][2] == {"CF-Access-Client-Id": "id", "CF-Access-Client-Secret": "secret"}, "service token headers sent")

    sent.clear()
    code, _ = run(["--ns", NS, "--csv", path, "push"])
    body = sent[0][3]
    check(code == 0 and body["ns"] == NS and body["langs"] == ["nl"], "push sends the namespace given by --ns and the languages")
    check(any(s["key"] == "COMMON_BACK" and s["en"] == "Back" and s["code"]["nl"] == "Terug" and s["context"] for s in body["strings"]),
          "push sends English, context and the code's Dutch")

    ragged = os.path.join(tmp, "ragged.csv")
    with open(ragged, "w", encoding="utf-8", newline="") as fh:
        fh.write("keys,en,nl\nMENU_PLAY,PLAY,SPELEN\n\nSHORT,Short\nKEY_ONLY\n")
    code, _ = run(["--ns", NS, "--csv", ragged, "pull"])
    with open(ragged, encoding="utf-8", newline="") as fh:
        text = fh.read()
    check(code == 0 and text == "keys,en,nl\nMENU_PLAY,PLAY,SPEEL!\n\nSHORT,Short\nKEY_ONLY\n",
          "pull skips an empty line and lines w/o the language column, keeps them")
    sent.clear()
    code, _ = run(["--ns", NS, "--csv", ragged, "push"])
    check(code == 0 and [(s["key"], s["code"]) for s in sent[0][3]["strings"]] == [("MENU_PLAY", {"nl": "SPEEL!"}), ("SHORT", {"nl": ""})],
          "push skips an empty line and a key w/o English, a missing language column is empty")

    sent.clear()
    code, out = run(["pull", "--csv", path])
    check(code == 2 and not sent, "missing --ns is a usage error")
    code, out = run(["--ns", NS, "--csv", os.path.join(tmp, "none.csv"), "pull"])
    check(code == 2 and "no strings file" in out and not sent, "missing strings file gives a plain message")

    for key in ("I18N_URL", "I18N_CLIENT_ID", "I18N_CLIENT_SECRET"):
        os.environ.pop(key)
    code, out = run(["--ns", NS, "--csv", path, "push"])
    check(code == 0 and "not configured" in out and not sent, "without the service token it skips and exits 0")
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print("i18n sync tests:", "OK" if not failures else f"{len(failures)} failure(s)")
sys.exit(1 if failures else 0)
