#!/usr/bin/env bats
# A driver that writes `status: refused` stops on purpose: the commit, or a tool planted on the
# machine, would switch its check off. The engine records the row `worse` with no value and refuses a
# commit, a verify and a push, whatever the row's gate, kind, direction or baseline. A driver that
# writes `status: error` stays a row that could not run.
# Contract: vault/architecture/qg-driver-contract.md.

load guard-helpers

V2_HEADER=$'id\ton\tkind\tdriver\targs\tdirection\tthreshold\tgate\twhy'
REASON='build/report.xml is committed'
REFUSED_LINE="worse: refused by the check itself (${REASON})"

setup() {
    export LC_ALL=C
    WORK="$(mktemp -d)"
    export GUARD_LOCK_WAIT=5
    unset QG_SKIP_REASON CLAUDECODE AI_AGENT GUARD_SKIP GUARD_CONFIG_REV
    new_repo "$WORK/repo"
    write_rules
    mkdir -p app quality/drivers
    printf 'clean\n' > app/a.php
    repo_driver stops '{schema: "qg.result/1", status: "refused", metric: null, error: "'"$REASON"'",
        findings: [{ruleId: "stops.refused", file: null, line: null, level: "error", message: "'"$REASON"'"}]}'
    repo_driver silent '{schema: "qg.result/1", status: "refused", metric: null, error: null, findings: []}'
    repo_driver broken '{schema: "qg.result/1", status: "error", metric: null, error: "the tool crashed", findings: []}'
}

teardown() {
    [ -n "${WORK:-}" ] && [ -d "$WORK" ] && rm -rf "$WORK"
    return 0
}

# repo_driver <name> <result as a jq program> — a committed repo driver that writes this result.
repo_driver() {
    { printf '#!/usr/bin/env bash\ncase "$1" in\n'
      printf '  describe) echo %q ;;\n' "{\"name\":\"$1\",\"requires\":[],\"needs_tree\":false}"
      printf '  run) echo "%s looked"; jq -n %q > "$QG_OUT/result.json" ;;\n' "$1" "$2"
      printf 'esac\n'
    } > "quality/drivers/$1.sh"
    chmod +x "quality/drivers/$1.sh"
}

# row <id> <on> <kind> <driver> <direction> <threshold> <gate>
row() { printf '%s\t%s\t%s\t%s\t-\t%s\t%s\t%s\tthe check cannot be switched off\n' "$@"; }

# gated <row>... — HEAD carries these rows.
gated() {
    { printf '%s\n' "$V2_HEADER"; printf '%s\n' "$@"; } > quality/checks.tsv
    commit_all gate
}
stage() { printf 'fine\n' > app/b.php; git add app/b.php; }
last() { printf '%s/qg-last' "$(git rev-parse --path-format=absolute --git-common-dir)"; }

@test "a refused row exits 1 at commit with its reason, and every record says worse" {
    gated "$(row report commit diff stops down 0 refuse)"
    stage
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    grep -qF "  report                   ${REFUSED_LINE}" <<<"$output"
    [[ "$output" == *'the staged commit was refused'* ]]
    [[ "$output" == *"report (no file) stops.refused ${REASON}"* ]]
    [[ "$output" == *'Output of report'*'stops looked'* ]]
    [[ "$output" != *'could not run'* ]]
    [[ "$output" != *'Nothing in your code was measured'* ]]
    grep -qxF "report|-|-|worse|${REASON}" "$(last)/RESULTS.txt"
    [ "$(jq -r '.status' "$(last)/report/result.json")" = refused ]
    [ "$(jq -r '.categories.codeQuality.checks.report.status' quality-reports/status.json)" = fail ]
    sed -n '/^## Open regressions/,/^## Unmeasurable/p' quality-reports/REPORT.md | grep -qF "| report | - | - | ${REASON} |"
    local json rc=0
    json="$(/code/bin/qg run commit --json 2>/dev/null)" || rc=$?
    [ "$rc" -eq 1 ]
    [ "$(jq -r '"\(.verdict) \(.rows[0].status) \(.rows[0].value)"' <<<"$json")" = 'fail worse -' ]
}

@test "a refused row refuses whatever its gate, kind, direction or baseline" {
    printf 'id\tvalue\tcommit\treason\nshape\t500\t-\t-\n' > quality/baseline.tsv
    local shape
    for shape in 'diff down 0 warn' 'diff down 0 record' 'diff up 0 refuse' 'diff down 9 refuse' \
        'repo down 0 refuse' 'repo up 1 refuse' 'repo down 0 warn'; do
        # shellcheck disable=SC2086  # kind, direction, threshold and gate, one word each
        set -- $shape
        gated "$(row shape commit "$1" stops "$2" "$3" "$4")"
        stage
        run bash /code/bin/guard.sh commit
        [ "$status" -eq 1 ] || { echo "${shape}: exit ${status}: ${output}"; return 1; }
        grep -qF "$REFUSED_LINE" <<<"$output" || { echo "${shape}: ${output}"; return 1; }
        git reset -q --hard
    done
}

@test "a refused row with no reason still refuses, with a fixed reason" {
    gated "$(row report commit diff silent down 0 refuse)"
    stage
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    grep -qE '^  report +worse: refused by the check itself \(driver silent refused and gave no reason\)' <<<"$output"
}

@test "a refused row beside one that could not run: the refusal lists both apart" {
    gated "$(row report commit diff stops down 0 refuse)" "$(row tool commit diff broken down 0 refuse)"
    stage
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    grep -qF "$REFUSED_LINE" <<<"$output"
    [[ "$output" == *$'\n''Could not run:'$'\n''  tool '*'could not run: the tool crashed'* ]]
    [[ "$output" != *'--only tool'* ]]
    # Without the refused row, the broken tool alone refuses nothing.
    gated "$(row tool commit diff broken down 0 refuse)"
    stage
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 0 ]
    [[ "$output" == *'1 row could not run (the commit goes through)'* ]]
}

@test "verify refuses a commit whose row is refused and writes no pass record" {
    gated "$(row report commit diff stops down 0 refuse)"
    stage; commit_all change
    run bash /code/bin/guard.sh verify HEAD^!
    [ "$status" -eq 1 ]
    [[ "$output" == *"refused  $(git rev-parse HEAD)"* ]]
    grep -qF "$REFUSED_LINE" <<<"$output"
    [ -z "$(pass_record_of HEAD)" ]
}

@test "a refused push row exits 1 and prints the push refusal" {
    gated "$(row report push repo stops down 0 refuse)"
    GUARD_SHA="$(git rev-parse HEAD)" run bash /code/bin/guard.sh release refs/heads/feature/x
    [ "$status" -eq 1 ]
    [[ "$output" == *'vault-guard: push refused to refs/heads/feature/x'* ]]
    grep -qF "$REFUSED_LINE" <<<"$output"
}

@test "baseline writes no line for a refused row, and --only of it exits 2" {
    gated "$(row report push repo stops down 0 refuse)"
    run bash /code/bin/guard.sh baseline --reason test
    [ "$status" -eq 0 ]
    ! grep -q '^report' quality/baseline.tsv || return 1
    run bash /code/bin/guard.sh baseline --reason test --only report
    [ "$status" -eq 2 ]
    [[ "$output" == *"report: ${REASON}"* ]]
}

@test "qg explain of a refused row says to undo what it names, and offers no accept" {
    gated "$(row report commit repo stops down 0 warn)" "$(row tool commit repo broken down 0 refuse)"
    stage
    run bash /code/bin/guard.sh commit
    [ "$status" -eq 1 ]
    run /code/bin/qg explain report
    [ "$status" -eq 0 ]
    [[ "$output" == *"Last run here: refused by the check itself (${REASON})"* ]]
    [[ "$output" == *'1. Undo what it names, and commit again.'* ]]
    [[ "$output" != *'qg accept'* ]]
    [[ "$output" != *'Repair the check'* ]]
    run /code/bin/qg explain tool
    [ "$status" -eq 0 ]
    [[ "$output" == *'Repair the check'* ]]
    [[ "$output" == *'qg accept tool'* ]]
}
