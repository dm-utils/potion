#!/bin/bash
# Local check of Potion, same steps as .github/workflows/ci.yml: import and kit tests in the host project, reference
# vectors, Python tool tests, workflow drift and screenshot fetch tests, determinism grep. Prints "check ok" or
# "check failed"; exit 0 or 1.
# Usage: bash tools/check.sh (from the repo root)
set -uo pipefail
cd "$(dirname "$0")/.."
root=$(pwd)
min=$(sed -n 's/.*run_kit_tests.tscn -- --min-checks=\([0-9]*\).*/\1/p' .github/workflows/ci.yml | head -n 1)
fail=0
out=$(bash tools/kit_host.sh "$root/build/host" -- --min-checks="$min" 2>&1)
rc=$?
echo "kit: $(echo "$out" | grep -E '^tests:') (min $min)"
[ $rc = 0 ] || { echo "$out" | grep -E 'FAIL|too few|rror'; fail=1; }
if echo "$out" | grep -q -i -E 'leaked|still in use'; then
	echo "warning: leaks at exit (not counted, as in CI)"
fi
pick='^(fnv|seed|state|u32|int|float) '
timeout 120 godot --headless --path build/host -s res://addons/potion/tools/rng_vectors.gd | grep -E "$pick" > build/godot_vectors.txt
python3 -I tools/reference/white_rng.py > build/python_vectors.txt
if diff -q build/godot_vectors.txt build/python_vectors.txt > /dev/null; then
	echo "vectors: equal"
else
	echo "vectors: Godot and Python reference differ"
	fail=1
fi
for t in tests/test_i18n_sync.py tests/test_budgets.py tests/test_tools.py; do
	out=$(python3 -I "$t" 2>&1)
	rc=$?
	echo "$out" | tail -n 1
	[ $rc = 0 ] || { echo "$out" | grep -E '^FAIL|Error'; fail=1; }
done
for t in tests/workflow_drift_test.sh tests/fetch_ci_shots_test.sh; do
	out=$(bash "$t" 2>&1)
	rc=$?
	echo "$out" | tail -n 1
	[ $rc = 0 ] || { echo "$out" | grep -E '^FAIL'; fail=1; }
done
if grep -rnE 'RandomNumberGenerator|randi\(|randf\(|randomize\(' core tools --include='*.gd'; then
	echo "engine random used in core/ or tools/"
	fail=1
fi
[ $fail = 0 ] && echo "check ok" || echo "check failed"
exit $fail
