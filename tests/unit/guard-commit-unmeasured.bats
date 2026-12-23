#!/usr/bin/env bats
# lib/guard-commit.sh — a commit row that could not run. `guard.sh commit` and `guard.sh verify`
# print it as a warning, keep its status `unmeasurable` and exit 0; a worse row still refuses and
# lists it apart; a push row that could not run still exits 2.
# Decision: vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md.

load guard-helpers

V2_HEADER=$'id\ton\tkind\tdriver\targs\tdirection\tthreshold\tgate\twhy'
# A row whose command prints no number, so it cannot be measured.
BROKEN=$'broken\tcommit\tdiff\tshell\t-- echo not-a-number\tdown\t0\trefuse\tthe count stays at zero'
BROKEN_TOO=$'broken-too\tcommit\tdiff\tshell\t-- exit 7\tdown\t0\trefuse\tthe tool exits clean'
BROKEN_PUSH=$'broken-push\tpush\tdiff\tshell\t-- echo not-a-number\tdown\t0\trefuse\tthe same check on a push'
# A row that counts the files under app/ holding the word BAD. Ceiling 0.
BAD_COUNT=$'bad-count\tcommit\tdiff\tshell\t-- grep -rl BAD app 2>/dev/null | wc -l\tdown\t0\trefuse\tno file under app says BAD'
WARNING='could not run (the commit goes through)'
NOTE='These rows judged nothing and refuse nothing at commit. Repair each check: qg explain <id>.'

setup() {
    export LC_ALL=C
    WORK="$(mktemp -d)"
    export GUARD_LOCK_WAIT=5
    unset QG_SKIP_REASON CLAUDECODE AI_AGENT GUARD_SKIP GUARD_CONFIG_REV
    new_repo "$WORK/repo"
    write_rules
    mkdir -p app
    printf 'clean\n' > app/a.php
}

teardown() {
    [ -n "${WORK:-}" ] && [ -d "$WORK" ] && rm -rf "$WORK"
    return 0
}

# gated <row>... — HEAD carries a v2 quality/checks.tsv with these rows.
gated() {
    { printf '%s\n' "$V2_HEADER"; printf '%s\n' "$@"; } > quality/checks.tsv
    commit_all gate
}
stage() { printf '%s\n' "$1" > app/b.php; git add app/b.php; }
common() { git rev-parse --path-format=absolute --git-common-dir; }
install_hooks() { ( export GUARD_LIB_DIR=/code/lib; . /code/lib/guard-metrics.sh; . /code/lib/guard-install.sh; guard_hooks_install >/dev/null ); }

@test "a commit row that cannot run prints its reason as a warning and the gate exits 0" {
    gated "$BROKEN" "$BAD_COUNT" "$BROKEN_TOO"
    stage fine
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 0 ]
    [[ "$output" == *"vault-guard: 2 rows ${WARNING}"* ]]
    grep -qE "^  broken +could not run: .*'not-a-number', which is not a number" <<<"$output"
    grep -qE '^  broken-too +could not run: ' <<<"$output"
    [[ "$output" == *"$NOTE"* ]]
    [[ "$output" != *'was refused'* ]]
    [[ "$output" != *'How to pass:'* ]]
    [ ! -e "$(common)/qg-last/REFUSAL.txt" ]
    # Not measured is never recorded as a pass: the results and the report keep the status.
    grep -q '^broken|-|-|unmeasurable|' "$(common)/qg-last/RESULTS.txt"
    grep -q '^bad-count|0|0|ok|' "$(common)/qg-last/RESULTS.txt"
    sed -n '/^## Unmeasurable/,/^## All metrics/p' quality-reports/REPORT.md | grep -q '^| broken-too |'
    [ "$(jq -r '.categories.codeQuality.checks.broken.status' quality-reports/status.json)" = unmeasurable ]
    [ "$(jq -r '.categories.codeQuality.checks["bad-count"].status' quality-reports/status.json)" = pass ]
    [ "$(jq -r '.categories.codeQuality.status' quality-reports/status.json)" = unmeasurable ]
}

@test "git commit goes through the installed hook with the warning and an ok pass record" {
    gated "$BROKEN"
    install_hooks
    stage fine
    run git commit -q -m change
    [ "$status" -eq 0 ]
    [[ "$output" == *"vault-guard: 1 row ${WARNING}"* ]]
    [ "$(git log -1 --format=%s)" = change ]
    [ "$(pass_record_of HEAD)" = ok ]
}

@test "a worse row still refuses, and lists the row that could not run apart with no reproduce block" {
    gated "$BROKEN" "$BAD_COUNT"
    stage BAD
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    [[ "$output" == *'vault-guard: the staged commit was refused'* ]]
    grep -qE '^  bad-count +worse: measured 1' <<<"$output"
    [[ "$output" == *$'\n''Could not run:'$'\n''  broken '*'could not run: '*"$NOTE"* ]]
    [[ "$output" == *'reproduce: qg run commit --only bad-count'* ]]
    # The row that could not run refuses nothing, so no step to pass names it.
    [[ "$output" != *'--only broken'* ]]
    [[ "$output" != *'qg explain broken'* ]]
    [[ "$output" != *'Output of broken'* ]]
    [[ "$output" != *'Nothing in your code was measured'* ]]
    [[ "$output" != *"$WARNING"* ]]
    [[ "$output" == *"$NOTE"*'How to pass:'*'Fix what is listed above in the code'* ]]
    grep -q '^Could not run:$' "$(common)/qg-last/REFUSAL.txt"
}

@test "verify records a pass for a commit whose row could not run" {
    gated "$BROKEN" "$BAD_COUNT"
    printf 'fine\n' > app/b.php; commit_all fine
    run bash /code/bin/guard.sh verify HEAD^!
    [ "$status" -eq 0 ]
    [[ "$output" == *"vault-guard: 1 row ${WARNING}"* ]]
    [[ "$output" == *"verified $(git rev-parse HEAD)"* ]]
    [ "$(pass_record_of HEAD)" = ok ]
    printf 'BAD\n' > app/c.php; commit_all bad
    run bash /code/bin/guard.sh verify HEAD^!
    [ "$status" -eq 1 ]
    [[ "$output" == *"commit $(git rev-parse --short=12 HEAD) was refused"* ]]
    [[ "$output" == *"refused  $(git rev-parse HEAD)"* ]]
    [ -z "$(pass_record_of HEAD)" ]
}

@test "verify over a range records the commit that could not be measured and refuses the worse one" {
    # The count reads each commit's own tree: a range holds commits older than the working tree.
    gated "$BROKEN" "${BAD_COUNT/BAD app/BAD \{\{tree\}\}/app}"
    local base fine
    base="$(git rev-parse HEAD)"
    printf 'fine\n' > app/b.php; commit_all fine
    fine="$(git rev-parse HEAD)"
    printf 'BAD\n' > app/c.php; commit_all bad
    run bash /code/bin/guard.sh verify "${base}..HEAD"
    [ "$status" -eq 1 ]
    [[ "$output" == *"verified ${fine}"* ]]
    [[ "$output" == *"refused  $(git rev-parse HEAD)"* ]]
    grep -qE '^  bad-count +worse: ' <<<"$output"
    [ "$(pass_record_of "$fine")" = ok ]
    [ -z "$(pass_record_of HEAD)" ]
}

# A hand-written baseline line can silence every error, so the helper counts it instead of failing.
@test "a baseline line outside the generator's shape refuses the commit as growth" {
    printf 'parameters:\n\tignoreErrors: []\n' > phpstan-baseline.neon
    gated $'baseline-growth\tcommit\tdiff\tshell\t-- "{{guard}}/guard-baseline-growth.sh" --phpstan phpstan-baseline.neon --bases "{{bases}}" --target "{{target}}"\tdown\t0\trefuse\tthe baseline takes no new entry'
    stage fine
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 0 ]
    [[ "$output" != *"$WARNING"* ]]
    printf 'parameters:\n\tignoreErrors:\n\t\t- %s\n' "'#.*#'" > phpstan-baseline.neon
    git add phpstan-baseline.neon
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    grep -qE '^  baseline-growth +worse: measured 1 ' <<<"$output"
    grep -qE "^baseline-growth phpstan-baseline.neon:3 a line .*'#\.\*#' → fix the code; never regenerate or hand-edit" <<<"$output"
    grep -q 'phpstan-baseline.neon line 3: .*only the generator writes this file' "$(common)/qg-last/baseline-growth/output.txt"
}

@test "a non-numeric baseline value is still refused, by baseline-loosened" {
    printf 'id\tvalue\tcommit\treason\nsize\tabc\t-\t-\n' > quality/baseline.tsv
    gated $'size\tcommit\trepo\tshell\t-- echo 3\tdown\t0\trefuse\tthe size does not grow'
    stage fine
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    grep -qE '^  baseline-loosened +worse: ' <<<"$output"
    grep -qE '^  size +could not run: baseline row is not a number' <<<"$output"
}

@test "qg explain tells the reader to repair a row that could not run, and only that row" {
    gated "$BROKEN" "$BAD_COUNT"
    stage fine
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 0 ]
    run /code/bin/qg explain broken
    [ "$status" -eq 0 ]
    [[ "$output" == *'Last run here: unmeasurable'* ]]
    [[ "$output" == *'The last run could not run this row. Repair the check'* ]]
    [[ "$output" == *'Until then a commit prints a warning and a push is refused.'* ]]
    run /code/bin/qg explain bad-count
    [ "$status" -eq 0 ]
    [[ "$output" != *'Repair the check'* ]]
}

@test "a push row that cannot run still refuses with exit 2" {
    gated "$BROKEN" "$BROKEN_PUSH"
    GUARD_SHA="$(git rev-parse HEAD)" run bash /code/bin/guard.sh release refs/heads/feature/x
    [ "$status" -eq 2 ]
    [[ "$output" == *'vault-guard: push refused to refs/heads/feature/x'* ]]
    grep -qE '^  broken-push +could not run: ' <<<"$output"
    [[ "$output" == *'Nothing in your code was measured'* ]]
    [[ "$output" == *'reproduce: qg run push --ref refs/heads/feature/x --only broken-push'* ]]
    [[ "$output" != *'Could not run:'* ]]
    [[ "$output" != *"$WARNING"* ]]
}

@test "qg run commit --json says pass and keeps the row unmeasurable" {
    gated "$BROKEN" "$BAD_COUNT"
    stage fine
    run /code/bin/qg run commit --json
    [ "$status" -eq 0 ]
    [[ "$output" == *"vault-guard: 1 row ${WARNING}"* ]]
    json="$(sed -n '/^{/,$p' <<<"$output")"
    [ "$(jq -r '.verdict' <<<"$json")" = pass ]
    [ "$(jq -r '.exit' <<<"$json")" = 0 ]
    [ "$(jq -r '.rows[] | select(.id == "broken") | .status' <<<"$json")" = unmeasurable ]
    [ "$(jq -r '.rows[] | select(.id == "broken") | .value' <<<"$json")" = - ]
    run /code/bin/qg run commit
    [ "$status" -eq 0 ]
    [[ "$output" == *'qg: commit gate passed'* ]]
}

@test "a commit whose rows all ran prints no could-not-run warning" {
    gated "$BAD_COUNT"
    stage fine
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 0 ]
    [[ "$output" != *'could not run'* ]]
    [[ "$output" != *"$NOTE"* ]]
}
