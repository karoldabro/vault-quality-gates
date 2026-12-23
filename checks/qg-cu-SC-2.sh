#!/usr/bin/env bash
# commit-unmeasured SC-2 — `qg doctor --ci` leaves out the git hooks, the Claude Code guards and
# qg on PATH, and still fails on what a CI runner needs.
# Plan: vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md.
# Exit 0 pass, 1 fail, 2 could not run. Cases: tests/unit/.
. "$(dirname "${BASH_SOURCE[0]}")/_qg-cases.sh"
qg_cases \
    qg-doctor-ci.bats \
    "doctor --ci exits 0 on a runner: no git hooks, no ~/.claude, qg off the clean PATH" \
    "plain doctor on the same runner reports 5 broken and the PATH warning" \
    "doctor --ci still fails when the tool-path file is absent or HEAD has no checks.tsv" \
    "doctor --ci still fails on a checks.tsv that does not load" \
    "doctor --ci still fails when a driver needs a tool that is not installed" \
    "doctor --ci ignores core.hooksPath and a per-repo guard entry" \
    "doctor --ci --json counts match its text" \
    "doctor --ci with another option exits 2" \
    -- \
    qg-cli.bats \
    "doctor exits 0 on a fully installed setup and --json counts match the text" \
    "doctor fails when core.hooksPath is set"
