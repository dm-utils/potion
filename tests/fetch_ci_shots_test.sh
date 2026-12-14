#!/bin/bash
# Tests of tools/fetch_ci_shots.sh with a fake gh on PATH. Prints "fetch tests: <n> passed, <m> failed".
# Usage: bash tests/fetch_ci_shots_test.sh (from the repo root)
set -uo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
fetch="$(pwd)/tools/fetch_ci_shots.sh"
dest="$tmp/cap shots"
stamp="2026-12-14_0130_abc1234"
passed=0
failed=0

expect() {
	if [ "$1" = "$2" ]; then passed=$((passed + 1)); else failed=$((failed + 1)); echo "FAIL: $3 (got $1)"; fi
}

# fake gh: one completed run; the download does what FAKE_GH says
mkdir "$tmp/bin"
cat > "$tmp/bin/gh" << 'EOF'
#!/bin/bash
[ "$1 $2" = "run list" ] && { echo "42 abc1234 2026-12-14T01:30:00Z"; exit 0; }
while [ $# -gt 0 ]; do [ "$1" = -D ] && dir="$2"; shift; done
mkdir -p "$dir"
case "$FAKE_GH" in
	ok) echo png > "$dir/a.png"; echo png > "$dir/b.png" ;;
	partial) echo png > "$dir/a.png"; exit 1 ;;
	missing) exit 1 ;;
	term) echo png > "$dir/a.png"; kill -TERM "$PPID" ;;
esac
EOF
chmod +x "$tmp/bin/gh"

run() {
	FAKE_GH="$1" PATH="$tmp/bin:$PATH" bash "$fetch" -R owner/white-cap "$dest" > "$tmp/out" 2>&1
}

left() {
	ls -1A "$dest" 2> /dev/null | grep -c "^$stamp" || true
}

PATH="$tmp/bin:$PATH" bash "$fetch" "$dest" > "$tmp/out" 2>&1
expect "$?:$(grep -c '^usage:' "$tmp/out")" "2:1" "missing -R: usage, exit 2"

run missing
expect "$?:$(left)" "1:0" "missing artifact: exit 1, no run folder left"
run partial
expect "$?:$(left)" "1:0" "download fails halfway: exit 1, no run folder and no .part left"
run term
expect "$?:$(left)" "143:0" "interrupted download: no run folder and no .part left"

mkdir -p "$dest/$stamp.part"
echo png > "$dest/$stamp.part/old.png"
run ok
expect "$?:$(grep -c 'already have' "$tmp/out")" "0:0" "a .part folder is not a finished run: downloads"
expect "$(ls -1A "$dest/$stamp" | tr '\n' ' ')" "a.png b.png " "finished run folder holds the download only"
expect "$(left)" "1" "no .part left after a download"
expect "$(grep -c "$stamp/index.html\">$stamp</a> — 2 screens" "$dest/index.html"):$(grep -c '\.part' "$dest/index.html")" "1:0" \
	"index lists the run with its screens and no .part folder"
run ok
expect "$?:$(grep -c "already have $stamp" "$tmp/out")" "0:1" "second call: already have"

echo "fetch tests: $passed passed, $failed failed"
[ $failed = 0 ]
