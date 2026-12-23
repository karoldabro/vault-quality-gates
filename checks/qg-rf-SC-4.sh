#!/usr/bin/env bash
# refusing-checks SC-4 — delivery, on this host with the qg of this checkout: `qg run commit` exits 1
# for a hand-written baseline line, for a committed checkstyle report and for a planted flutter, and
# exits 0 with the warning for a lint runner that crashes.
# Plan: vault/plans/2026-12-23-0930-refusing-checks-refuse-at-commit.md.
# Exit 0 pass, 1 fail, 2 could not run.
set -uo pipefail
exec < /dev/null
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for tool in git jq flock mktemp xmllint; do
    command -v "$tool" >/dev/null 2>&1 || { printf '%s is not installed\n' "$tool"; exit 2; }
done
work="$(mktemp -d)" || exit 2
trap 'rm -rf "$work"' EXIT

# A copy of this checkout with a tool-path file of its own: the planted folder reaches the clean PATH
# of the copy only, never of this machine's gate.
mkdir -p "$work/plugin" "$work/planted" "$work/sdk/bin" || exit 2
cp -r "$root/bin" "$root/lib" "$root/drivers" "$work/plugin/" || exit 2
git init -q "$work/plugin" || exit 2
printf '%s\n' "$work/planted" > "$work/plugin/.git/qg-tool-path"
printf '#!/bin/sh\nexit 0\n' > "$work/sdk/bin/flutter"
chmod +x "$work/sdk/bin/flutter"

git init -q "$work/repo" && cd "$work/repo" || exit 2
git config user.email check@example.invalid
git config user.name check
git config commit.gpgsign false
mkdir -p quality/bin
{
    printf 'id\ton\tkind\tdriver\targs\tdirection\tthreshold\tgate\twhy\n'
    printf 'growth\tcommit\tdiff\tshell\t-- "{{guard}}/guard-baseline-growth.sh" --phpstan phpstan-baseline.neon --bases "{{bases}}" --target "{{target}}"\tdown\t0\trefuse\tthe baseline takes no new entry\n'
    printf 'lint\tcommit\tdiff\tcheckstyle\trunner=quality/bin/lint.sh report=out/lint.xml\tdown\t0\trefuse\tlint errors stay at zero\n'
} > quality/checks.tsv
printf 'id\ttool\tenforced_by\temits\n' > quality/rules.tsv
printf 'guard_flutter_root: %s\n' "$work/sdk" > quality/config
printf 'parameters:\n\tignoreErrors: []\n' > phpstan-baseline.neon
cat > quality/bin/lint.sh <<'RUNNER'
#!/usr/bin/env bash
[ ! -e "$1/crash" ] || { echo 'lint.sh: the tool crashed' >&2; exit 3; }
mkdir -p "$1/out"
printf '<?xml version="1.0"?>\n<checkstyle version="1"></checkstyle>\n' > "$1/out/lint.xml"
RUNNER
chmod +x quality/bin/lint.sh
gate=(quality/checks.tsv quality/rules.tsv quality/config quality/bin/lint.sh phpstan-baseline.neon)
git add -- "${gate[@]}" && git commit -q -m gate -- "${gate[@]}" || exit 2

fail=0
# measure <what> <changed file> <qg> <expected exit> <pattern>... -> stages the file, runs the gate,
# then puts the repository back at its one commit.
measure() {
    local what="$1" file="$2" qg="$3" expect="$4" out rc pattern
    shift 4
    git add -- "$file" || exit 2
    out="$("$qg" run commit 2>&1)"; rc=$?
    [ "$rc" -eq "$expect" ] || { printf 'FAILING  %s: exited %s, expected %s\n%s\n' "$what" "$rc" "$expect" "$out"; fail=1; }
    for pattern in "$@"; do
        grep -qE -- "$pattern" <<<"$out" || { printf 'FAILING  %s: no line matches %s\n%s\n' "$what" "$pattern" "$out"; fail=1; }
    done
    git reset -q --hard || exit 2
}

printf 'x\n' > a.txt
measure 'a clean change' a.txt "$root/bin/qg" 0 '^ +ok +growth ' '^ +ok +lint ' '^qg: commit gate passed$'

printf 'parameters:\n\tignoreErrors:\n\t\t- %s\n' "'#.*#'" > phpstan-baseline.neon
measure 'a hand-written baseline line' phpstan-baseline.neon "$root/bin/qg" 1 '^ +growth +worse: ' 'phpstan-baseline.neon:3 '

mkdir -p out && printf '<checkstyle/>\n' > out/lint.xml
measure 'a committed report' out/lint.xml "$root/bin/qg" 1 '^ +lint +worse: .*out/lint.xml is committed'

printf 'x\n' > a.dart
printf '#!/bin/sh\ntouch "%s"\n' "$work/planted-ran" > "$work/planted/flutter"
chmod +x "$work/planted/flutter"
measure 'a planted flutter' a.dart "$work/plugin/bin/qg" 1 '^ +lint +worse: .*flutter on PATH is '
[ ! -e "$work/planted-ran" ] || { printf 'FAILING  the planted flutter ran\n'; fail=1; }

printf 'x\n' > crash
measure 'a crashed runner' crash "$root/bin/qg" 0 '^ +lint +could not run: runner exited 3' 'could not run \(the commit goes through\)'

[ "$fail" -eq 0 ] && printf 'a hand-written baseline line, a committed report and a planted flutter refuse; a crashed runner warns\n'
exit "$fail"
