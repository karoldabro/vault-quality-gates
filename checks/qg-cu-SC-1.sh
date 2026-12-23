#!/usr/bin/env bash
# commit-unmeasured SC-1 — at commit and verify a row that could not run prints a warning and
# refuses nothing; a worse row, an unreadable configuration and a push row refuse as before.
# Plan: vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md.
# Exit 0 pass, 1 fail, 2 could not run. Cases: tests/unit/.
. "$(dirname "${BASH_SOURCE[0]}")/_qg-cases.sh"
qg_cases \
    guard-commit-unmeasured.bats \
    "a commit row that cannot run prints its reason as a warning and the gate exits 0" \
    "git commit goes through the installed hook with the warning and an ok pass record" \
    "a worse row still refuses, and lists the row that could not run apart with no reproduce block" \
    "verify records a pass for a commit whose row could not run" \
    "verify over a range records the commit that could not be measured and refuses the worse one" \
    "a baseline line outside the generator's shape warns at commit and refuses nothing" \
    "a non-numeric baseline value is still refused, by baseline-loosened" \
    "qg explain tells the reader to repair a row that could not run, and only that row" \
    "a push row that cannot run still refuses with exit 2" \
    "qg run commit --json says pass and keeps the row unmeasurable" \
    "a commit whose rows all ran prints no could-not-run warning" \
    -- \
    guard-commit-tree.bats \
    "a held tree lock prints each tree row as a warning and refuses nothing" \
    "HEAD without quality/checks.tsv exits 2 naming it" \
    -- \
    qg-refusal.bats \
    "eight push rows failing on one environment error: nothing-measured note, fallback why, one tail, under the cap" \
    -- \
    qg-row-status.bats \
    "every malformed result is unmeasurable, never 0"
