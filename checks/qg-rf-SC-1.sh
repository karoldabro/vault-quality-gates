#!/usr/bin/env bash
# refusing-checks SC-1 — a tool-baseline line its generator never writes counts as growth and refuses
# the commit; a reader that crashed stays a row that could not run.
# Plan: vault/plans/2026-12-23-0930-refusing-checks-refuse-at-commit.md.
# Exit 0 pass, 1 fail, 2 could not run. Cases: tests/unit/.
. "$(dirname "${BASH_SOURCE[0]}")/_qg-cases.sh"
qg_cases \
    guard-baseline-growth.bats \
    "a string entry, an inline map or another neon key in the target counts 1 and is listed with its line" \
    "a PHPMD baseline line the generator never writes counts 1 and is listed with its line" \
    "a foreign line in one baseline does not hide growth in the other" \
    "a foreign line the parent already holds is not growth, and a change beside it is refused" \
    "a baseline reader that crashes exits 2, never a count" \
    -- \
    guard-commit-unmeasured.bats \
    "a baseline line outside the generator's shape refuses the commit as growth"
