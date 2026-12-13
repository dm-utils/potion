#!/bin/bash
# Drift check of a game workflow against its Potion template (design 16.20): both without the header comment and the
# top-level env: block must be equal. Prints every differing line as a unified diff against the template.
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

if diff -u --label "$1" --label "$2" <(body "$1") <(body "$2"); then
	exit 0
fi
echo "workflow drift: $2 differs from $1 outside the header comment and the env block"
exit 1
