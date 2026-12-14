"""Translation build flow with the St33f i18n site (stdlib only).

  push: send the English source, a context per key (where it appears) and the game's own translations (drafts)
  pull: fetch the reviewers' Final texts and write them into i18n/strings.csv for this build only
        (CI runs it before exporting; the change is not committed). Placeholders are checked again here.

Authentication: a Cloudflare Access service token (CF-Access-Client-Id / CF-Access-Client-Secret).
Without I18N_URL, I18N_CLIENT_ID and I18N_CLIENT_SECRET it prints a notice and exits 0.

Usage (from the game root): python3 -I addons/potion/tools/i18n_sync.py --ns <namespace> [--csv i18n/strings.csv] push|pull
"""
import argparse
import csv
import json
import os
import re
import sys
import urllib.request

PLACEHOLDER = re.compile(r"\{[a-z_][a-z0-9_]*\}|%[sd]", re.I)

# Where a key shows up, so a reviewer can picture it. More specific prefixes first.
CONTEXT = [
    ("HUD_CONTROLS", "match: control hint, bottom left, one line"),
    ("HUD_", "match HUD, short (big text over the island)"),
    ("MENU_", "main menu"),
    ("RESULT_", "result screen after a match"),
    ("SETTINGS_", "settings screen, section heading or button"),
    ("CONTROLS_", "settings: controls choice"),
    ("ACCOUNT_", "settings: account section"),
    ("SIGNIN_", "settings: sign-in by e-mail code"),
    ("ERROR_", "error line under a form"),
    ("REPORT_", "report-a-problem dialog"),
    ("ANIMAL_", "animal name with nickname"),
    ("REWARD_", "Treasure Path reward name"),
    ("BOOT_", "start screen"),
    ("DROP_", "short text while dropping into a match"),
    ("PATH_", "Treasure Path"),
    ("COMMON_", "button used on many screens"),
]


def context_for(key: str) -> str:
    for prefix, text in CONTEXT:
        if key.startswith(prefix):
            return text
    return ""


def config():
    url, cid, secret = os.environ.get("I18N_URL"), os.environ.get("I18N_CLIENT_ID"), os.environ.get("I18N_CLIENT_SECRET")
    if not (url and cid and secret):
        print("::notice::i18n service token not configured (OWNER_TASKS); skipping translation sync")
        sys.exit(0)
    return url.rstrip("/"), {"CF-Access-Client-Id": cid, "CF-Access-Client-Secret": secret}


def call(method: str, url: str, headers: dict, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={**headers, "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as res:
        return json.loads(res.read())


def read_csv(path: str):
    with open(path, encoding="utf-8", newline="") as fh:
        rows = list(csv.reader(fh))
    return rows[0], rows[1:]


def has_text(row: list) -> bool:
    """A string row: key and English; empty lines and a lone key are skipped."""
    return len(row) > 1 and row[0] != ""


def cell(row: list, col: int) -> str:
    return row[col] if col < len(row) else ""


def push(ns: str, path: str) -> None:
    url, headers = config()
    header, body = read_csv(path)
    langs = [h for h in header[2:] if not h.startswith("_")]
    strings = [{"key": r[0], "en": r[1], "context": context_for(r[0]), "code": {lang: cell(r, header.index(lang)) for lang in langs}}
               for r in body if has_text(r)]
    res = call("POST", f"{url}/api/sync/source", headers, {"ns": ns, "langs": langs, "strings": strings})
    print(f"i18n push: {res.get('strings')} strings, English changed: {res.get('english_changed')}, removed: {res.get('removed')}")


def pull(ns: str, path: str) -> None:
    url, headers = config()
    final = call("GET", f"{url}/api/sync/final?ns={ns}", headers).get("final", {})
    header, body = read_csv(path)
    applied = 0
    for lang, texts in final.items():
        if lang not in header:
            continue
        col = header.index(lang)
        for r in body:
            if not has_text(r) or len(r) <= col:
                continue
            text = texts.get(r[0])
            if text is None:
                continue
            if sorted(PLACEHOLDER.findall(text)) != sorted(PLACEHOLDER.findall(r[1])):
                print(f"::warning::i18n pull: placeholders differ for {r[0]} ({lang}); keeping the code text")
                continue
            r[col] = text
            applied += 1
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(header)
        w.writerows(body)
    print(f"i18n pull: {applied} Final texts applied to this build")


def main(argv: list) -> int:
    parser = argparse.ArgumentParser(description="Translation sync with the St33f i18n site")
    parser.add_argument("--ns", required=True, help="namespace of the game, e.g. white-cap")
    parser.add_argument("--csv", default=os.path.join("i18n", "strings.csv"), help="strings file (default i18n/strings.csv)")
    parser.add_argument("action", choices=["push", "pull"])
    args = parser.parse_args(argv)
    if not os.path.isfile(args.csv):
        print(f"i18n sync: no strings file {args.csv} (run from the game root or give --csv)", file=sys.stderr)
        return 2
    {"push": push, "pull": pull}[args.action](args.ns, args.csv)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
