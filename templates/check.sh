#!/bin/bash
# Local check, same steps as CI: workflow drift, import, kit tests, game tests. Fails on leak warnings of the game tests
# too.
# Template of Potion (templates/check.sh): copy to tools/check.sh of a game.
# Usage: bash tools/check.sh (from the repo root)
set -uo pipefail
cd "$(dirname "$0")/.."
min=$(sed -n 's/^  MIN_CHECKS: "\([0-9]*\)".*/\1/p' .github/workflows/ci.yml)
kit_min=$(sed -n 's/.*run_kit_tests.tscn -- --min-checks=\([0-9]*\).*/\1/p' .github/workflows/ci.yml | head -n 1)
fail=0
for wf in ci ios; do
	[ -f ".github/workflows/$wf.yml" ] || continue
	bash addons/potion/tools/workflow_drift.sh "addons/potion/templates/$wf.yml" ".github/workflows/$wf.yml" || fail=1
done
timeout 600 godot --headless --path . --import > /dev/null 2>&1 || { echo "import failed"; exit 1; }
out=$(timeout 300 godot --headless --path . res://addons/potion/tests/run_kit_tests.tscn -- --min-checks="$kit_min" 2>&1)
rc=$?
echo "kit: $(echo "$out" | grep -E '^tests:')"
[ $rc = 0 ] || { echo "$out" | grep -E 'FAIL|too few' ; fail=1; }
out=$(timeout 300 godot --headless --path . res://tests/run_tests.tscn -- --min-checks="$min" 2>&1)
rc=$?
echo "game: $(echo "$out" | grep -E '^tests:') (min $min)"
[ $rc = 0 ] || { echo "$out" | grep -E 'FAIL|too few'; fail=1; }
if echo "$out" | grep -q -i -E 'leaked|still in use'; then
	echo "$out" | grep -i -E 'leaked|still in use'
	fail=1
fi
[ $fail = 0 ] && echo "check ok" || echo "check failed"
exit $fail
