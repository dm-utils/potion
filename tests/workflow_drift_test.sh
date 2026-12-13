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

out=$(bash $drift "$tmp/no-template.yml" $tpl)
expect "$?:$out" "2:workflow drift: $tmp/no-template.yml not found" "missing template: plain message"

bash $drift $tpl > /dev/null
expect "$?" "2" "one argument: usage, exit 2"

# ios.yml: own env values pass, a changed step fails
ios=templates/ios.yml
sed -e 's/^  MIN_CHECKS: .*/  MIN_CHECKS: "123"/' -e 's/^  BUNDLE_ID: .*/  BUNDLE_ID: "nl.steefbeest.whiteexample"/' \
	$ios > "$tmp/ios_env.yml"
bash $drift $ios "$tmp/ios_env.yml" > /dev/null
expect "$?:$(grep -c 'whiteexample' "$tmp/ios_env.yml")" "0:1" "ios.yml: only env values changed passes"
sed -e '0,/runs-on: macos/s/runs-on: macos[^ ]*/runs-on: macos-13/' $ios > "$tmp/ios_step.yml"
bash $drift $ios "$tmp/ios_step.yml" > "$tmp/ios_step.out"
expect "$?:$(grep -c '^+ *runs-on: macos-13$' "$tmp/ios_step.out")" "1:1" "ios.yml: changed runner fails and is shown"

# a job-level env block is not the top-level one: a change in it fails
awk '!done && /^    steps:$/ { print "    env:"; print "      EXTRA: \"1\""; done = 1 } { print }' $tpl > "$tmp/job_env.yml"
bash $drift $tpl "$tmp/job_env.yml" > /dev/null
expect "$?" "1" "job-level env block counts as a change"

# changed comment below the header counts
sed -e 's/^jobs:$/# extra comment\njobs:/' $tpl > "$tmp/comment.yml"
bash $drift $tpl "$tmp/comment.yml" > /dev/null
expect "$?" "1" "comment line after the header fails"

# CRLF copy (Windows checkout with autocrlf): strict, fails with a plain message
sed -e 's/$/\r/' $tpl > "$tmp/crlf.yml"
out=$(bash $drift $tpl "$tmp/crlf.yml")
expect "$?:$(echo "$out" | tail -n 1)" \
	"1:workflow drift: $tmp/crlf.yml differs from templates/ci.yml outside the header comment and the env block" \
	"CRLF copy fails"

# every line of both templates: a change outside header and env block fails, inside the env block passes
for t in $tpl $ios; do
	env_from=$(grep -n '^env:$' $t | cut -d: -f1)
	env_to=$(awk -v f="$env_from" 'NR > f && /^[^ ]/ { print NR - 1; exit }' $t)
	head_to=$(awk '!/^#/ { print NR - 1; exit }' $t)
	missed=0
	total=$(wc -l < $t)
	for n in $(seq $((head_to + 1)) "$total"); do
		[ -n "$(sed -n "${n}p" $t)" ] || continue
		sed -e "${n}s/\$/ x/" $t > "$tmp/line.yml"
		bash $drift $t "$tmp/line.yml" > /dev/null
		rc=$?
		if [ "$n" -ge "$env_from" ] && [ "$n" -le "$env_to" ]; then want=0; else want=1; fi
		[ $rc = $want ] || { missed=$((missed + 1)); echo "line $n of $t: exit $rc, want $want"; }
	done
	expect "$missed" "0" "$t: each line changed alone, fails outside the env block, passes inside"
done

# F3 (test report 2026-12-13-kit-0-6-0): env block left out or a template key dropped fails, else a game runs with an
# empty MIN_CHECKS or GAME
sed -e '/^env:$/,/^$/d' $tpl > "$tmp/no_env.yml"
out=$(bash $drift $tpl "$tmp/no_env.yml")
expect "$?:$(echo "$out" | grep -c 'misses .*GAME.*MIN_CHECKS')" "1:1" "workflow without env block fails, names the keys"
sed -e '/^  MIN_CHECKS: /d' $tpl > "$tmp/no_min.yml"
out=$(bash $drift $tpl "$tmp/no_min.yml")
expect "$?:$out" "1:workflow drift: env block of $tmp/no_min.yml misses MIN_CHECKS (keys of templates/ci.yml)" \
	"env block without MIN_CHECKS fails with a plain message"
sed -e '/^  GAME: /d' $tpl > "$tmp/no_game.yml"
bash $drift $tpl "$tmp/no_game.yml" > /dev/null
expect "$?" "1" "env block without GAME fails"
for key in MIN_CHECKS APP_NAME APP_LABEL BUNDLE_ID MIN_IOS ORIENTATIONS; do
	sed -e "/^  $key: /d" $ios > "$tmp/ios_no_key.yml"
	bash $drift $ios "$tmp/ios_no_key.yml" > /dev/null
	expect "$?" "1" "ios.yml: env block without $key fails"
done

echo "drift tests: $passed passed, $failed failed"
[ $failed = 0 ]
