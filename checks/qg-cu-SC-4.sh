#!/usr/bin/env bash
# commit-unmeasured SC-4 — delivery, on this host: a copy of this checkout installed as a CI
# workflow installs it (its own git dir and a tool-path file), a gated repository with no git
# hooks, and a HOME with no ~/.claude. There `qg doctor` exits 1 naming the hooks and the
# settings file, and `qg doctor --ci` exits 0.
#
#   checks/qg-cu-SC-4.sh [<gated repository to clone>]
#
# With no argument the gated repository is built here. With one, that repository is cloned and
# never written to.
# Plan: vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md.
# Exit 0 pass, 1 fail, 2 could not run.
set -uo pipefail
exec < /dev/null
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
for tool in git jq python3 flock mktemp; do
    command -v "$tool" >/dev/null 2>&1 || { printf '%s is not installed\n' "$tool"; exit 2; }
done
work="$(mktemp -d)" || exit 2
trap 'rm -rf "$work"' EXIT

# The install: the plugin files in a folder with its own git dir, and the tool folders of this
# machine when it has a tool-path file, else one empty folder.
plugin="$work/plugin"
mkdir -p "$plugin" "$work/tools" "$work/home"
cp -a "$root/bin" "$root/lib" "$root/templates" "$root/drivers" "$root/extend" "$plugin/" || exit 2
git init -q "$plugin" || exit 2
machine="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)/qg-tool-path"
if [ -f "$machine" ]; then cp "$machine" "$plugin/.git/qg-tool-path"; else printf '%s\n' "$work/tools" > "$plugin/.git/qg-tool-path"; fi

if [ $# -gt 0 ]; then
    git clone -q --no-hardlinks "$1" "$work/repo" || { printf 'cannot clone %s\n' "$1"; exit 2; }
    cd "$work/repo" || exit 2
else
    git init -q "$work/repo" && cd "$work/repo" || exit 2
    git config user.email check@example.invalid
    git config user.name check
    git config commit.gpgsign false
    mkdir -p quality
    {
        printf 'id\ton\tkind\tdriver\targs\tdirection\tthreshold\tgate\twhy\n'
        printf 'zero\tcommit,push\tdiff\tshell\t-- echo 0\tdown\t0\trefuse\tthe count stays at zero\n'
    } > quality/checks.tsv
    printf 'id\ttool\tenforced_by\temits\n' > quality/rules.tsv
    printf 'guard_protected_paths: quality/checks.tsv\n' > quality/config
    git add quality/checks.tsv quality/rules.tsv quality/config || exit 2
    git -c core.hooksPath=/dev/null commit -q -m gate -- quality/checks.tsv quality/rules.tsv quality/config || exit 2
fi

fail=0
plain="$(HOME="$work/home" "$plugin/bin/qg" doctor 2>&1)"; rc=$?
[ "$rc" -eq 1 ] || { printf 'FAILING  qg doctor exited %s on a runner, expected 1\n%s\n' "$rc" "$plain"; fail=1; }
for text in 'pre-commit hook is not installed' '.claude/settings.json is missing or not JSON'; do
    grep -qF -- "$text" <<<"$plain" || { printf 'FAILING  qg doctor does not print: %s\n%s\n' "$text" "$plain"; fail=1; }
done

ci="$(HOME="$work/home" "$plugin/bin/qg" doctor --ci 2>&1)"; rc=$?
[ "$rc" -eq 0 ] || { printf 'FAILING  qg doctor --ci exited %s, expected 0\n%s\n' "$rc" "$ci"; fail=1; }
grep -qE '^qg doctor --ci: 0 broken, ' <<<"$ci" || { printf 'FAILING  qg doctor --ci prints no summary with 0 broken\n%s\n' "$ci"; fail=1; }
for text in 'hook is not installed' '.claude/settings.json' 'qg is not on PATH'; do
    if grep -qF -- "$text" <<<"$ci"; then printf 'FAILING  qg doctor --ci still prints: %s\n%s\n' "$text" "$ci"; fail=1; fi
done

[ "$fail" -eq 0 ] && printf '%s\n%s\n' "$(grep '^qg doctor: ' <<<"$plain")" "$(grep '^qg doctor --ci: ' <<<"$ci")"
exit "$fail"
