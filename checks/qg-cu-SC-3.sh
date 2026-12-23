#!/usr/bin/env bash
# commit-unmeasured SC-3 — delivery, on this host with the qg of this checkout: in a new gated
# repository, a commit row that cannot run lets `qg run commit` exit 0 and print the warning, and
# the same check as a push row makes `qg run push` exit 2 and print the refusal.
# Plan: vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md.
# Exit 0 pass, 1 fail, 2 could not run.
set -uo pipefail
exec < /dev/null
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for tool in git jq flock mktemp; do
    command -v "$tool" >/dev/null 2>&1 || { printf '%s is not installed\n' "$tool"; exit 2; }
done
work="$(mktemp -d)" || exit 2
trap 'rm -rf "$work"' EXIT

git init -q "$work/repo" && cd "$work/repo" || exit 2
git config user.email check@example.invalid
git config user.name check
git config commit.gpgsign false
mkdir -p quality
{
    printf 'id\ton\tkind\tdriver\targs\tdirection\tthreshold\tgate\twhy\n'
    printf 'no-number\tcommit\tdiff\tshell\t-- echo not-a-number\tdown\t0\trefuse\tthe command prints no number\n'
    printf 'no-number-push\tpush\tdiff\tshell\t-- echo not-a-number\tdown\t0\trefuse\tthe same check on a push\n'
} > quality/checks.tsv
printf 'id\ttool\tenforced_by\temits\n' > quality/rules.tsv
git add quality/checks.tsv quality/rules.tsv || exit 2
git -c core.hooksPath=/dev/null commit -q -m gate -- quality/checks.tsv quality/rules.tsv || exit 2
printf 'x\n' > a.txt
git add a.txt || exit 2

fail=0
want() {  # want <what> <pattern> <text>
    grep -qE -- "$2" <<<"$3" || { printf 'FAILING  %s: no line matches %s\n%s\n' "$1" "$2" "$3"; fail=1; }
}

out="$("$root/bin/qg" run commit 2>&1)"; rc=$?
[ "$rc" -eq 0 ] || { printf 'FAILING  qg run commit exited %s, expected 0\n%s\n' "$rc" "$out"; fail=1; }
want 'qg run commit' '^ +no-number +could not run: ' "$out"
want 'qg run commit' 'could not run \(the commit goes through\)' "$out"
want 'qg run commit' '^qg: commit gate passed$' "$out"
if grep -q 'was refused' <<<"$out"; then printf 'FAILING  qg run commit printed a refusal\n%s\n' "$out"; fail=1; fi

out="$("$root/bin/qg" run push 2>&1)"; rc=$?
[ "$rc" -eq 2 ] || { printf 'FAILING  qg run push exited %s, expected 2\n%s\n' "$rc" "$out"; fail=1; }
want 'qg run push' '^ +no-number-push +could not run: ' "$out"
want 'qg run push' 'the push gate failed' "$out"

[ "$fail" -eq 0 ] && printf 'commit: a row that cannot run warns, exit 0; push: it refuses, exit 2\n'
exit "$fail"
