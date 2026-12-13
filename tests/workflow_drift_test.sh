#!/bin/bash
# Tests of tools/workflow_drift.sh on workflows made from templates/ci.yml. Prints "drift tests: <n> passed, <m> failed".
# Usage: bash tests/workflow_drift_test.sh (from the repo root)
set -uo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT
drift=tools/workflow_drift.sh
tpl=templates/ci.yml
passed=0
failed=0

expect() {
	if [ "$1" = "$2" ]; then passed=$((passed + 1)); else failed=$((failed + 1)); echo "FAIL: $3 (got $1)"; fi
}

out=$(bash $drift $tpl $tpl)
expect "$?:$out" "0:" "template equals itself, no output"

# filled in as a game does: own header and env values
sed -e '1,/^name:/{/^#/d}' -e '1i # CI of White Example' \
	-e 's/^  GAME: .*/  GAME: "white-example"/' -e 's/^  MIN_CHECKS: .*/  MIN_CHECKS: "321"/' $tpl > "$tmp/env.yml"
bash $drift $tpl "$tmp/env.yml" > "$tmp/env.out"
expect "$?:$(cat "$tmp/env.out")" "0:" "only header and env block changed: passes"
expect "$(grep -c 'white-example' "$tmp/env.yml")" "1" "fixture really changes the env block"

# extra env key is part of the env block too
sed -e 's/^  MIN_CHECKS: .*/&\n  EXTRA: "1"/' $tpl > "$tmp/extra.yml"
bash $drift $tpl "$tmp/extra.yml" > /dev/null
expect "$?" "0" "extra key in the env block passes"

# two changed steps: both lines in the output, not only the first
sed -e 's/timeout-minutes: 30/timeout-minutes: 45/' -e 's/retention-days: 1$/retention-days: 9/' $tpl > "$tmp/steps.yml"
bash $drift $tpl "$tmp/steps.yml" > "$tmp/steps.out"
expect "$?" "1" "changed steps fail"
expect "$(grep -c '^+ *timeout-minutes: 45$' "$tmp/steps.out")" "1" "diff shows the changed timeout"
expect "$(grep -c '^+ *retention-days: 9$' "$tmp/steps.out")" "$(grep -c 'retention-days: 1$' $tpl)" \
	"diff shows every changed retention line"
expect "$(grep -c '^--- templates/ci.yml$' "$tmp/steps.out")" "1" "diff is unified, against the template"
expect "$(tail -n 1 "$tmp/steps.out")" \
	"workflow drift: $tmp/steps.yml differs from templates/ci.yml outside the header comment and the env block" \
	"plain message after the diff"

# a change right after the env block is not swallowed with it
sed -e 's/^jobs:$/jobs: # changed/' $tpl > "$tmp/jobs.yml"
bash $drift $tpl "$tmp/jobs.yml" > /dev/null
expect "$?" "1" "change in the line after the env block fails"

out=$(bash $drift $tpl "$tmp/missing.yml")
expect "$?:$out" "2:workflow drift: $tmp/missing.yml not found" "missing workflow: plain message"

echo "drift tests: $passed passed, $failed failed"
[ $failed = 0 ]
