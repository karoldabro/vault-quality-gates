#!/usr/bin/env bats
# bin/guard-baseline-growth.sh — per-entry growth of the tool baselines, never a net total.

load guard-helpers

setup() {
    export LC_ALL=C
    WORK="$(mktemp -d)"
    new_repo "$WORK/repo"
    mkdir -p app quality
    printf 'x\n' > app/A.php
}

teardown() {
    [ -n "${WORK:-}" ] && [ -d "$WORK" ] && rm -rf "$WORK"
    return 0
}

growth() { bash /code/bin/guard-baseline-growth.sh "$@"; }

# neon <entry>... — a PHPStan baseline; each entry is "path@identifier@message@count".
neon() {
    local e path id msg count
    printf 'parameters:\n\tignoreErrors:\n'
    for e in "$@"; do
        IFS='@' read -r path id msg count <<<"$e"
        printf '\t\t-\n\t\t\tmessage: %s\n\t\t\tidentifier: %s\n\t\t\tcount: %s\n\t\t\tpath: %s\n\n' "$msg" "$id" "$count" "$path"
    done
}

A1="app/A.php@missingType.return@'#^Method A\\:\\:a\\(\\) has no return type\\.\$#'@1"
B1="app/B.php@argument.type@'#^Parameter \\\$param1 of foo expects int\\.\$#'@1"
B2="app/B.php@argument.type@'#^Parameter \\\$param2 of foo expects int\\.\$#'@1"
CC15="app/C.php@complexity.functionTooComplex@'#^Cognitive complexity for \"C\\:\\:run\\(\\)\" is (1[0-5]|[0-9]), keep it under 10\\.\$#'@1"
CC12="app/C.php@complexity.functionTooComplex@'#^Cognitive complexity for \"C\\:\\:run\\(\\)\" is (1[0-2]|[0-9]), keep it under 10\\.\$#'@1"

# The ratchet's exact output (recycling-api quality/bin/baseline-complexity-ratchet.php).
ratchet() { printf "app/C.php@complexity.functionLike@'#^Cognitive complexity for \"App\\\\\\\\C\\\\:\\\\:run\\\\(\\\\)\" is %s, keep it under 10\$#'@1" "$1"; }
RATCHET11="$(ratchet '(?:[0-9]|1[0-1])')"
RATCHET29="$(ratchet '(?:[0-9]|1[0-9]|2[0-9])')"
RATCHET1204="$(ratchet '(?:[0-9]|[1-9][0-9]|[1-9][0-9]{2}|1[0-1][0-9]{2}|120[0-4])')"
RATCHETANY="$(ratchet '.*')"

stage_neon() { neon "$@" > phpstan-baseline.neon; git add phpstan-baseline.neon; }

# counts_foreign <baseline> <line> [<argument>...] — the staged baseline counts 1, stderr names the
# line, and GUARD_LIST=1 prints it as `<baseline>:<line> <reason>` with no tab left in it.
counts_foreign() {
    local file="$1" line="$2" count list err
    shift 2
    err="$WORK/growth.err"
    count="$(growth "$@" 2>"$err")" || { echo "exit $? for ${file}:${line}: $(cat "$err")"; return 1; }
    [ "$count" = 1 ] || { echo "counted ${count} for ${file}:${line}"; return 1; }
    grep -qF "${file} line ${line}: " "$err" || { echo "stderr: $(cat "$err")"; return 1; }
    list="$(GUARD_LIST=1 growth "$@" 2>/dev/null)"
    [[ "$list" == "${file}:${line} "* ]] && [[ "$list" != *$'\t'* ]] && [ "$(wc -l <<<"$list")" -eq 1 ] \
        || { echo "listed: ${list}"; return 1; }
}

@test "PHPStan's empty baseline form is accepted; an entry after it is refused" {
    printf 'parameters:\n\tignoreErrors: []\n' > phpstan-baseline.neon
    commit_all base
    run growth
    [ "$status" -eq 0 ]
    [ "$output" = 0 ]
    printf 'parameters:\n\tignoreErrors: []\n\t\t-\n' > phpstan-baseline.neon
    git add phpstan-baseline.neon
    counts_foreign phpstan-baseline.neon 3
}

@test "one new entry counts 1; a subset counts 0" {
    neon "$A1" "$B1" > phpstan-baseline.neon
    commit_all base
    stage_neon "$A1" "$B1" "$B2"
    run growth
    [ "$output" = 1 ]
    stage_neon "$A1"
    run growth
    [ "$output" = 0 ]
}

@test "a fixed error does not pay for a new one: a swap counts 1" {
    neon "$A1" "$B1" > phpstan-baseline.neon
    commit_all base
    stage_neon "$A1" "$B2"
    run growth
    [ "$output" = 1 ]
    GUARD_LIST=1 run growth
    [[ "$output" == *'param2'* ]]
}

@test "a count rise is growth" {
    neon "$A1" > phpstan-baseline.neon
    commit_all base
    stage_neon "${A1%@1}@2"
    run growth
    [ "$output" = 1 ]
}

@test "a lowered complexity score counts 0; a raised one counts 1" {
    neon "$CC15" > phpstan-baseline.neon
    commit_all base
    stage_neon "$CC12"
    run growth
    [ "$output" = 0 ]
    neon "$CC12" > phpstan-baseline.neon
    commit_all lowered
    stage_neon "$CC15"
    run growth
    [ "$output" = 1 ]
    stage_neon "${CC12%@1}@2"
    run growth
    [ "$output" = 1 ]
}

@test "an entry that follows its renamed file counts 0" {
    printf '<?php\nclass B {}\n' > app/B.php
    neon "$B1" > phpstan-baseline.neon
    commit_all base
    git mv app/B.php app/Bee.php
    stage_neon "app/Bee.php@argument.type@'#^Parameter \\\$param1 of foo expects int\\.\$#'@1"
    run growth
    [ "$output" = 0 ]
}

@test "an empty base or an empty target counts 0" {
    commit_all 'no baseline yet'
    stage_neon "$A1"
    run growth
    [ "$output" = 0 ]
    neon "$A1" > phpstan-baseline.neon
    commit_all base
    git rm -q --cached phpstan-baseline.neon
    run growth
    [ "$output" = 0 ]
}

@test "growth against several parents is never higher than against one" {
    neon "$A1" > phpstan-baseline.neon
    commit_all base
    main="$(git symbolic-ref --short HEAD)"
    git checkout -q -b other
    neon "$A1" "$B1" > phpstan-baseline.neon
    commit_all upstream
    git checkout -q "$main"
    stage_neon "$A1" "$B1" "$B2"
    run growth --bases "$(git rev-parse HEAD)"
    [ "$output" = 2 ]
    run growth --bases "$(git rev-parse HEAD) $(git rev-parse other)"
    [ "$output" = 1 ]
    run growth --bases "$(git rev-parse other) $(git rev-parse HEAD) $(git rev-parse other)"
    [ "$output" = 1 ]
}

@test "a PHPMD baseline entry is (file, rule, method)" {
    printf '<?xml version="1.0"?>\n<phpmd-baseline>\n  <violation rule="PHPMD\\Rule\\Design\\TooManyMethods" file="app/A.php"/>\n</phpmd-baseline>\n' > quality/phpmd-baseline.xml
    commit_all base
    { printf '<?xml version="1.0"?>\n<phpmd-baseline>\n'
      printf '  <violation rule="PHPMD\\Rule\\Design\\TooManyMethods" file="app/A.php"/>\n'
      printf '  <violation rule="PHPMD\\Rule\\CleanCode\\ElseExpression" file="app/A.php" method="run"/>\n'
      printf '</phpmd-baseline>\n'; } > quality/phpmd-baseline.xml
    git add quality/phpmd-baseline.xml
    run growth --phpmd quality/phpmd-baseline.xml
    [ "$output" = 1 ]
}

@test "the ratchet's (?:...) form: raised counts 1, lowered counts 0, {n} and .* read as ranges" {
    neon "$RATCHET11" > phpstan-baseline.neon
    commit_all base
    stage_neon "$RATCHET29"
    run growth
    [ "$output" = 1 ]
    stage_neon "$RATCHET1204"
    run growth
    [ "$output" = 1 ]
    stage_neon "$RATCHETANY"
    run growth
    [ "$output" = 1 ]
    neon "$RATCHET29" > phpstan-baseline.neon
    commit_all raised
    stage_neon "$RATCHET11"
    run growth
    [ "$output" = 0 ]
}

@test "a string entry, an inline map or another neon key in the target counts 1 and is listed with its line" {
    neon "$A1" > phpstan-baseline.neon
    commit_all base
    local extra
    for extra in $'\t\t- \'#.*#\'' $'\t\t- {message: \'#.*#\', path: app/D.php}' $'\texcludePaths:' $'\tlevel: 0' 'includes:'; do
        { neon "$A1"; printf '%s\n' "$extra"; } > phpstan-baseline.neon
        git add phpstan-baseline.neon
        counts_foreign phpstan-baseline.neon 9
    done
    stage_neon "${A1%@1}@"
    counts_foreign phpstan-baseline.neon 6
    # Introducing a baseline is no growth, but one with a foreign line hides whatever it says.
    git rm -q --cached phpstan-baseline.neon; commit_all none
    stage_neon "$A1"
    run growth
    [ "$output" = 0 ]
    printf 'parameters:\n\tignoreErrors:\n\t\t- %s\n' "'#.*#'" > phpstan-baseline.neon; git add phpstan-baseline.neon
    counts_foreign phpstan-baseline.neon 3
}

@test "a foreign line in one baseline does not hide growth in the other" {
    neon "$A1" > phpstan-baseline.neon
    printf '<?xml version="1.0"?>\n<phpmd-baseline>\n</phpmd-baseline>\n' > quality/phpmd-baseline.xml
    commit_all base
    { neon "$A1"; printf '\tlevel: 0\n'; } > phpstan-baseline.neon
    printf '<?xml version="1.0"?>\n<phpmd-baseline>\n  <violation rule="R" file="app/A.php"/>\n</phpmd-baseline>\n' > quality/phpmd-baseline.xml
    git add phpstan-baseline.neon quality/phpmd-baseline.xml
    [ "$(growth 2>/dev/null)" = 2 ]
    GUARD_LIST=1 run growth
    [[ "$output" == *'phpstan-baseline.neon:9 '* ]]
    [[ "$output" == *'app/A.php R  (quality/phpmd-baseline.xml)'* ]]
}

@test "a foreign line the parent already holds is not growth, and a change beside it is refused" {
    { neon "$A1"; printf '\tlevel: 0\n'; } > phpstan-baseline.neon
    commit_all base
    printf 'y\n' > app/A.php; git add app/A.php
    run growth
    [ "$status" -eq 0 ]
    [ "$output" = 0 ]
    GUARD_LIST=1 run growth
    [ -z "$output" ]
    { neon "$A1" "$B1"; printf '\tlevel: 0\n'; } > phpstan-baseline.neon
    git add phpstan-baseline.neon
    counts_foreign phpstan-baseline.neon 15
    # A merge that takes one parent's file whole did not write that line.
    local with; with="$(git rev-parse HEAD)"
    git reset -q --hard
    git checkout -q -b clean; neon "$A1" > phpstan-baseline.neon; commit_all clean
    run growth --bases "$(git rev-parse HEAD) ${with}" --target "$with"
    [ "$output" = 0 ]
}

@test "a baseline reader that crashes exits 2, never a count" {
    neon "$A1" > phpstan-baseline.neon
    commit_all base
    stage_neon "$A1" "$B1"
    mkdir -p "$WORK/copy" "$WORK/bin"
    cp -r /code/bin /code/lib "$WORK/copy/"
    printf 'BEGIN { syntax error\n' > "$WORK/copy/lib/guard-baseline-neon.awk"
    run bash "$WORK/copy/bin/guard-baseline-growth.sh" --phpstan phpstan-baseline.neon
    [ "$status" -eq 2 ]
    [[ "$output" == *'the reader of phpstan-baseline.neon failed'* ]]
    ! grep -qx '[0-9][0-9]*' <<<"$output" || return 1
}

# long_neon <tail> — one entry whose message is a ''' block, the form PHPStan writes for
# a message with a newline.
long_neon() {
    printf 'parameters:\n\tignoreErrors:\n\t\t-\n'
    printf "\t\t\tmessage: '''\n\t\t\t\t#^Call to deprecated method get\\\\(\\\\):\n\t\t\t\t%s\$#\n\t\t\t'''\n" "$1"
    printf '\t\t\tidentifier: method.deprecated\n\t\t\tcount: 1\n\t\t\tpath: app/A.php\n'
}

@test "a multi-line message is one entry keyed by its whole text" {
    long_neon 'use input() instead' > phpstan-baseline.neon
    commit_all base
    long_neon 'use input() instead' > phpstan-baseline.neon
    git add phpstan-baseline.neon
    run growth
    [ "$status" -eq 0 ]
    [ "$output" = 0 ]
    long_neon 'use anything instead' > phpstan-baseline.neon
    git add phpstan-baseline.neon
    run growth
    [ "$output" = 1 ]
    printf "parameters:\n\tignoreErrors:\n\t\t-\n\t\t\tmessage: '''\n\t\t\t\tnever closed\n" > phpstan-baseline.neon
    git add phpstan-baseline.neon
    counts_foreign phpstan-baseline.neon 4
}

@test "a PHPMD baseline line the generator never writes counts 1 and is listed with its line" {
    printf '<?xml version="1.0"?>\n<phpmd-baseline>\n  <violation rule="PHPMD\\Rule\\Design\\TooManyMethods" file="app/A.php"/>\n</phpmd-baseline>\n' > quality/phpmd-baseline.xml
    commit_all base
    local extra
    for extra in '  <violation rule="R" file="app/A.php" method="a" extra="x"/>' \
                 '  <violation file="app/A.php" rule="R"/>' '  <!-- note -->' '  <violation rule="R" file="app/B.php"></violation>'; do
        { printf '<?xml version="1.0"?>\n<phpmd-baseline>\n'; printf '%s\n' "$extra"; printf '</phpmd-baseline>\n'; } > quality/phpmd-baseline.xml
        git add quality/phpmd-baseline.xml
        counts_foreign quality/phpmd-baseline.xml 3 --phpmd quality/phpmd-baseline.xml
    done
}

@test "the generator's shape, a leading comment and blank lines included, staged against itself counts 0" {
    { printf '# generated\n'; neon "$A1" "$B1" "$CC15" "$RATCHET11"; } > phpstan-baseline.neon
    commit_all base
    git add phpstan-baseline.neon
    run growth
    [ "$status" -eq 0 ]
    [ "$output" = 0 ]
}
