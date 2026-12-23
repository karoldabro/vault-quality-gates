#!/usr/bin/env bash
# refusing-checks SC-3 — each built-in driver that stops on purpose writes `status: refused`, and
# `status: error` for a broken tool.
# Plan: vault/plans/2026-12-23-0930-refusing-checks-refuse-at-commit.md.
# Exit 0 pass, 1 fail, 2 could not run. Cases: tests/unit/.
. "$(dirname "${BASH_SOURCE[0]}")/_qg-cases.sh"
qg_cases \
    qg-driver-checkstyle.bats \
    "a report= tracked in the index is refused and the runner is never called" \
    "a report= tracked at a QG_TARGET commit is refused; untracked at that commit it measures" \
    "a report= reached through a committed folder link is refused and the runner is never called" \
    "with guard_flutter_root set, a planted flutter is refused and the runner is never called" \
    "with guard_flutter_root set, repo-chosen packages are refused and the runner is never called" \
    "a commit that adds only repo-chosen packages is refused; a later one without Dart is measured" \
    "without guard_flutter_root, or with no Dart file changed, a flutter on PATH changes nothing" \
    "a runner that exits nonzero is status error, never refused" \
    -- \
    qg-dart.bats \
    "a planted earlier flutter on PATH is refused by a Dart driver, and neither it nor the pinned dart runs" \
    "a tracked .dart_tool and a pubspec_overrides.yaml are refused by a Dart driver" \
    "a missing SDK after a refusal in the same shell is status error" \
    -- \
    qg-driver-dart-analyze.bats \
    "nested analysis options not in options-allow= are refused" \
    "a nested analysis_options.yaml that is a link is refused" \
    "files=changed refuses a commit that adds only a nested analysis_options.yaml, and no other commit without Dart" \
    -- \
    qg-driver-dart-lock.bats \
    "a lock missing in the measured commit is refused with metric null" \
    "a flow-style entry in the measured lock is refused, not a count" \
    "a commit QG_TARGET with an unreadable lock is refused, whatever the index holds" \
    "an unreadable lock a parent already holds is status error, never refused" \
    "a lock missing at a base is status error naming that base" \
    "a flow-style entry in a base lock is status error naming the base" \
    -- \
    qg-driver-flutter-test.bats \
    "a planted flutter is refused, and no test runs" \
    -- \
    qg-driver-dart-code-linter.bats \
    "a planted flutter is refused, and the linter never runs" \
    -- \
    qg-driver-doc-lint.bats \
    "a changed markdown path holding a newline is refused" \
    "a deleted path or a picture whose name holds a tab is not refused" \
    "a config path under a symlinked folder is refused"
