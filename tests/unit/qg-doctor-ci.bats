#!/usr/bin/env bats
# `qg doctor --ci` — the setup check for a CI runner. A runner has an installed plugin and a gated
# checkout, but no git hooks, no ~/.claude and no qg on the clean PATH: plain `qg doctor` fails
# there, `--ci` leaves those checks out and still fails on everything else.

load guard-helpers

V2_HEADER=$'id\ton\tkind\tdriver\targs\tdirection\tthreshold\tgate\twhy'
LEFT_OUT='git hooks, Claude Code guards and qg on PATH not checked'

setup() {
    export LC_ALL=C
    WORK="$(mktemp -d)"
    export GUARD_LOCK_WAIT=5
    unset QG_SKIP_REASON CLAUDECODE AI_AGENT GUARD_SKIP GUARD_CONFIG_REV
    # The install a workflow makes: the plugin in a folder with its own git dir and a tool-path
    # file. HOME holds no Claude Code settings.
    PLUGIN="$WORK/plugin"
    mkdir -p "$PLUGIN" "$WORK/tools" "$WORK/home"
    cp -a /code/bin /code/lib /code/templates /code/drivers /code/extend "$PLUGIN/"
    git -C "$PLUGIN" init -q
    printf '%s\n' "$WORK/tools" > "$PLUGIN/.git/qg-tool-path"
    export HOME="$WORK/home"
    QG="$PLUGIN/bin/qg"
    # The gated checkout: no hook is installed. A built-in driver row and a push glob make doctor
    # reach the driver and glob checks, which run after the ones --ci leaves out.
    new_repo "$WORK/repo"
    write_rules
    mkdir -p app
    printf 'clean\n' > app/a.txt
    { printf '%s\n' "$V2_HEADER"
      printf 'zero\tcommit,push\tdiff\tshell\t-- echo 0\tdown\t0\trefuse\tthe count stays at zero\n'
      printf 'todo\tcommit\tdiff\tgrep-count\tpaths=app -- TODO\tdown\t0\trefuse\tno TODO marker under app\n'
      printf 'rel\tpush:refs/heads/release/*\tdiff\tshell\t-- echo 0\tdown\t0\trefuse\trelease pushes stay clean\n'
    } > quality/checks.tsv
    printf 'guard_protected_paths: quality/checks.tsv\n' > quality/config
    commit_all gate
}

GLOB_WARNING='  warn  push:refs/heads/release/* matches no local or remote branch; check it for a typo'

teardown() {
    [ -n "${WORK:-}" ] && [ -d "$WORK" ] && rm -rf "$WORK"
    return 0
}

@test "doctor --ci exits 0 on a runner: no git hooks, no ~/.claude, qg off the clean PATH" {
    run "$QG" doctor --ci
    [ "$status" -eq 0 ]
    [ "$output" = "${GLOB_WARNING}"$'\n'"qg doctor --ci: 0 broken, 1 warnings, 9 fine; ${LEFT_OUT}" ]
    # The kept checks ran: the driver resolved, and a matching branch clears the glob warning.
    git branch release/1.0
    run "$QG" doctor --ci --json
    [ "$status" -eq 0 ]
    [ "$(jq -r '[.checks[] | select(.text == "driver grep-count resolves")] | length' <<<"$output")" = 1 ]
    [ "$(jq -r '[.checks[] | select(.text | test("matches a branch"))] | length' <<<"$output")" = 1 ]
    [ "$(jq -r '.warnings' <<<"$output")" = 0 ]
}

@test "plain doctor on the same runner reports 5 broken and the PATH warning" {
    run "$QG" doctor
    [ "$status" -eq 1 ]
    local h
    for h in pre-commit pre-merge-commit pre-applypatch post-rewrite; do
        [[ "$output" == *"fail  ${h} hook is not installed (a human runs qg hooks install)"* ]]
    done
    [[ "$output" == *"fail  ${HOME}/.claude/settings.json is missing or not JSON"* ]]
    [[ "$output" == *'warn  qg is not on PATH'* ]]
    # The same nine checks pass in both modes: --ci drops checks, it never turns one green.
    [[ "$output" == *$'\n''qg doctor: 5 broken, 2 warnings, 9 fine' ]]
    [[ "$output" != *'not checked'* ]]
}

@test "doctor --ci still fails when the tool-path file is absent or HEAD has no checks.tsv" {
    rm "$PLUGIN/.git/qg-tool-path"
    run "$QG" doctor --ci
    [ "$status" -eq 1 ]
    [[ "$output" == *"fail  the machine tool-path file ${PLUGIN}/.git/qg-tool-path is absent"* ]]
    [[ "$output" == *"qg doctor --ci: 1 broken, 1 warnings, 8 fine; ${LEFT_OUT}" ]]
    printf '%s\n' "$WORK/tools" > "$PLUGIN/.git/qg-tool-path"
    git rm -q quality/checks.tsv
    commit_all ungated
    run "$QG" doctor --ci
    [ "$status" -eq 1 ]
    [[ "$output" == *'fail  HEAD has no quality/checks.tsv: nothing is gated'* ]]
}

@test "doctor --ci still fails on a checks.tsv that does not load" {
    printf 'zero\tcommit\tdiff\tshell\t-- echo 0\tsideways\t0\trefuse\tthe count stays at zero\n' >> quality/checks.tsv
    commit_all 'bad direction'
    run "$QG" doctor --ci
    [ "$status" -eq 1 ]
    [[ "$output" == *'fail  quality/checks.tsv does not load: '* ]]
}

@test "doctor --ci still fails when a driver needs a tool that is not installed" {
    mkdir -p quality/drivers
    { printf '#!/usr/bin/env bash\n'
      printf 'case "$1" in\n'
      printf '  describe) printf "%%s\\n" "{\\"name\\":\\"needy\\",\\"requires\\":[\\"qg-no-such-tool\\"],\\"needs_tree\\":false}";;\n'
      printf '  explain) echo "needs a tool this machine lacks";;\n'
      printf '  *) exit 2;;\nesac\n'
    } > quality/drivers/needy.sh
    chmod +x quality/drivers/needy.sh
    printf 'needy-row\tcommit\tdiff\tneedy\t-\tdown\t0\trefuse\tthe needy tool runs\n' >> quality/checks.tsv
    commit_all needy
    run "$QG" doctor --ci
    [ "$status" -eq 1 ]
    [[ "$output" == *'fail  driver needy needs qg-no-such-tool, which is not installed'* ]]
}

@test "doctor --ci ignores core.hooksPath and a per-repo guard entry" {
    git config core.hooksPath "$WORK/elsewhere"
    mkdir -p .claude
    jq -n '{hooks: {PreToolUse: [{matcher: "Bash", hooks: [{type: "command", command: "/old/plugin/templates/claude-hooks/guard-bash.sh"}]}]}}' > .claude/settings.json
    run "$QG" doctor
    [ "$status" -eq 1 ]
    [[ "$output" == *"fail  core.hooksPath is set to ${WORK}/elsewhere"* ]]
    [[ "$output" == *'lists the guard /old/plugin/templates/claude-hooks/guard-bash.sh'* ]]
    run "$QG" doctor --ci
    [ "$status" -eq 0 ]
    [[ "$output" != *'core.hooksPath'* ]]
    [[ "$output" != *'lists the guard'* ]]
}

@test "doctor --ci --json counts match its text" {
    run "$QG" doctor --ci
    [ "$status" -eq 0 ]
    summary="$(grep '^qg doctor --ci: ' <<<"$output")"
    summary="${summary%%;*}"
    run "$QG" doctor --ci --json
    [ "$status" -eq 0 ]
    [ "$summary" = "$(jq -r '"qg doctor --ci: \(.fails) broken, \(.warnings) warnings, \([.checks[] | select(.level == "ok")] | length) fine"' <<<"$output")" ]
    [ "$(jq -r '[.checks[] | select(.text | test("hook|settings.json|on PATH"))] | length' <<<"$output")" = 0 ]
    [ "$(jq -r 'keys | join(",")' <<<"$output")" = checks,fails,warnings ]
}

@test "doctor --ci with another option exits 2" {
    run "$QG" doctor --ci --all-branches
    [ "$status" -eq 2 ]
    [[ "$output" == *'doctor: unknown option --all-branches'* ]]
    run "$QG" doctor --all-branches --ci
    [ "$status" -eq 2 ]
    [[ "$output" == *'doctor: unknown option --ci'* ]]
    run "$QG" doctor --cia
    [ "$status" -eq 2 ]
    run "$QG" help doctor
    [ "$status" -eq 0 ]
    [[ "$output" == *'qg doctor --ci [--json]'* ]]
}
