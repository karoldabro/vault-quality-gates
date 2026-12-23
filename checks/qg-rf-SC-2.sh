#!/usr/bin/env bash
# refusing-checks SC-2 — a driver's `status: refused` is recorded `worse` with its reason and refuses
# a commit, a verify and a push, whatever the row's gate, kind or direction.
# Plan: vault/plans/2026-12-23-0930-refusing-checks-refuse-at-commit.md.
# Exit 0 pass, 1 fail, 2 could not run. Cases: tests/unit/.
. "$(dirname "${BASH_SOURCE[0]}")/_qg-cases.sh"
qg_cases \
    qg-driver-refused.bats \
    "a refused row exits 1 at commit with its reason, and every record says worse" \
    "a refused row refuses whatever its gate, kind, direction or baseline" \
    "a refused row with no reason still refuses, with a fixed reason" \
    "a refused row beside one that could not run: the refusal lists both apart" \
    "verify refuses a commit whose row is refused and writes no pass record" \
    "a refused push row exits 1 and prints the push refusal" \
    "qg explain of a refused row says to undo what it names, and offers no accept"
