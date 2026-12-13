#!/bin/bash
# Drift check of a game workflow against its Potion template (design 16.20): both without the header comment and the
# top-level env: block must be equal, and the env block must keep every key of the template (values are the game's).
# Prints every differing line as a unified diff against the template and every missing env key.
# Usage: workflow_drift.sh <template> <workflow>; exit 0 equal, 1 differs, 2 file missing
set -uo pipefail
if [ $# != 2 ]; then echo "usage: workflow_drift.sh <template> <workflow>"; exit 2; fi
for f in "$1" "$2"; do
	[ -f "$f" ] || { echo "workflow drift: $f not found"; exit 2; }
done

# header comment and env block out; the blank line after the env block too
body() {
	awk 'BEGIN { head = 1 }
		head && /^#/ { next }
		{ head = 0 }
		/^env:/ { env = 1; next }
		env && (/^[ \t]/ || /^$/) { next }
		{ env = 0; print }' "$1"
}

# keys of the top-level env block, sorted
env_keys() {
	awk '/^env:/ { env = 1; next }
		env && /^[^ \t]/ { env = 0 }
		env && match($0, /^  [A-Za-z_][A-Za-z0-9_]*:/) { print substr($0, 3, RLENGTH - 3) }' "$1" | sort -u
}

rc=0
if ! diff -u --label "$1" --label "$2" <(body "$1") <(body "$2"); then
	echo "workflow drift: $2 differs from $1 outside the header comment and the env block"
	rc=1
fi
missing=$(comm -23 <(env_keys "$1") <(env_keys "$2") | tr '\n' ' ')
if [ -n "$missing" ]; then
	echo "workflow drift: env block of $2 misses ${missing% } (keys of $1)"
	rc=1
fi
exit $rc
