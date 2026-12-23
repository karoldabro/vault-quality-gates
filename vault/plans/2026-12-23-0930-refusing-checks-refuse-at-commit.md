---
type: plan
project: vault-quality-gates
slug: refusing-checks-refuse-at-commit
repos: [vault-quality-gates]
status: executed
process_record:
arch_spec:
human_plan:
session_of:
session: 2026-12-23-0911-qg-refusing-checks-refuse-at-commit
tags: [plan, quality, gates, commit-gate, drivers]
---

# refusing-checks-refuse-at-commit — plan

## Task

A check that stops on purpose, because a commit or a planted tool would switch it off, refuses the
commit; a check whose tool is broken still only warns.

Keywords: `refused`, `qg_fail`, `QG_REFUSED`, `guard_run_driver`, `guard-baseline-growth`, `checkstyle`.

## Open & deferred

- needs the operator: `/home/kdabrow/workspace/vault-quality-gates` runs the gate of every repo on
  this machine and still holds the old engine. After this change merges, run there
  `rm vault/handoffs/2026-10-20-2330-qg-recycling-api-v2-closeout.md vault/reports/2026-11-23-1830-measured-record-read-prints-error.md`,
  then `git pull --no-rebase origin main`. Undo: `git reset --hard c774617`.
- accepted: `dart pub get --offline --enforce-lockfile` fails alike for a `dependency_overrides`
  entry the lock does not record and for a stale `pubspec.lock`, so both warn at commit.
- accepted: a commit that breaks a tool's input makes the row warn. In recycling-api a corrupt
  `composer.lock` turns off the 7 commit rows that run through `quality/bin/in-tree.sh`, and
  `guard_protected_paths` there does not list the lock.
- accepted: a symlink committed at a folder a driver declares in `writes` stays a tool fault
  (`lib/qg-sandbox.sh` `qg_sandbox_grant`). No live commit row reaches it.
- accepted: a merge of two branches that both hold the same foreign baseline line, and each removed an
  entry, counts 1 in `bin/guard-baseline-growth.sh`, because the merged file equals neither side.
  Deleting that line clears it. None of recycling-api's baselines holds such a line.
- deferred: `drivers/dart-analyze.sh` skips every folder named `build`, so a committed
  `lib/build/analysis_options.yaml` is not refused. Repair: also list the tracked ones with
  `git ls-files` or `git ls-tree`. Trigger: the first commit row that uses `dart-analyze`; the mobile
  app's two rows run on push.
- needs the operator: agent-control passes a release whose row got worse. `judged` in
  `/home/kdabrow/workspace/agent-control/agent_control/quality_gate.py` looks for the status `worse`,
  and `lib/guard-status.jq` writes `fail` for it. Until that is fixed, a refused release row passes
  there without the note that a row which could not run gets today.
- deferred: a staged `.py` file that does not parse turns off 3 commit rows of agent-control
  (`quality/bin/pyguard.py` `parse`) and 5 of the factory (`quality/bin/pyguard/core.py` `parse`,
  `quality/bin/pyguard/ruff.py` `ruff_hits`). Repair: count the file as one finding. Owner: those two
  repos. Trigger: their next gate change; a human commits it, because both repos protect that folder.

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q-1 | Do the checks that refuse on purpose warn or refuse at commit? | yes (`contradicts`) | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md`; `vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md` | answered | they refuse: the operator's choice of 2026-12-23 |
| Q-2 | Does such a check count one finding, or report its own status? | no | `lib/guard-metrics.sh` `guard_compare`; the mobile app's `quality/checks.tsv` | defaulted | its own status: a `kind: repo` row with a baseline above 1, and an `up` row, would pass on a count of 1 |
| Q-3 | Does a row whose `gate` is `warn` or `record` refuse too? | no | `lib/guard-metrics.sh` `guard_compare` | defaulted | yes: the row judged nothing because something switched it off, and it refused before ADR-002 |
| Q-4 | Does recycling-api need an edit? | no | `git show origin/master:quality/bin/in-tree.sh`; commit `52224b39` | defaulted | no: its owner removed the lock-tools check on 2026-12-11 |
| Q-6 | Does a line or lock the parent commit already holds refuse a later commit? | no | `bin/guard-baseline-growth.sh`; `drivers/dart-lock.sh` | defaulted | a baseline line or a lock: no, only a commit that changes the file is refused. A committed report, a nested options file, `pubspec_overrides.yaml`, a tracked `.dart_tool` and a name `doc-lint` cannot carry: yes, until it is removed. Their rows can be skipped for the commit that adds them (`guard_commit_paths`), so a warning on the next one would switch the check off in two commits |
| Q-5 | Does the mobile app need an edit? | no | `git show origin/master:quality/config`, `origin/develop`, `origin/release/1.19.0` | defaulted | no: `guard_protected_paths` lists `pubspec_overrides.yaml` and `.dart_tool`, and `drivers/checkstyle.sh` makes the `flutter` check before its runner starts |

## Success criteria

| id | criterion | kind | how | check | expect | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|----------|
| SC-1 | WHEN a staged tool baseline holds a line its generator never writes THE SYSTEM SHALL count the changed file as one grown entry and refuse the commit, while a crashed reader stays a row that could not run | unit | command | `checks/qg-rf-SC-1.sh` | exit 0 | MET | `checks/qg-rf-SC-1.sh` exited 0 · 6 of 6 cases passing · 2026-12-23 |
| SC-2 | WHEN a driver writes `status: refused` THE SYSTEM SHALL record the row `worse` with its reason and exit 1 at commit, verify and push, whatever the row's `gate`, `kind` or `direction` | unit | command | `checks/qg-rf-SC-2.sh` | exit 0 | MET | `checks/qg-rf-SC-2.sh` exited 0 · 7 of 7 cases passing · 2026-12-23 |
| SC-3 | WHEN a built-in driver stops because of a committed report, a planted `flutter`, repo-chosen packages, nested analysis options, an unreadable lock or an unlintable path THE SYSTEM SHALL write `status: refused`, and `status: error` for a broken tool | unit | command | `checks/qg-rf-SC-3.sh` | exit 0 | MET | `checks/qg-rf-SC-3.sh` exited 0 · 25 of 25 cases passing · 2026-12-23 |
| SC-4 | WHEN `qg run commit` runs on this host THE SYSTEM SHALL exit 1 for a hand-written baseline line, for a committed checkstyle report and for a planted `flutter`, and exit 0 with the warning for a runner that crashes | delivery | command | `checks/qg-rf-SC-4.sh` | exit 0 | MET | `checks/qg-rf-SC-4.sh` exited 0 · a hand-written baseline line, a committed report and a planted flutter refuse; a crashed runner warns · 2026-12-23 |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D-1 | `./tests/run.sh tests/unit` passes | met | `./tests/run.sh` on each of the 73 files of `tests/unit` on 2026-12-23: 1070 ok, 0 not ok, 1 skip (the framework's doc-lint is not mounted in the test image) |
| D-2 | lint | absent: no linter in this repo; doc-lint covers its markdown | |
| D-3 | every review finding is fixed or recorded | met | fixed: T-12 to T-14; recorded: Q-6 and `## Open & deferred` |
| D-4 | the pages the change invalidates are updated | met | W-21 to W-27 and W-35 |
| D-5 | the commit holds only the files of `## Work items` | met | `git status --short` lists those files and this plan |

## Verified current state

- A shell row takes its number from its last output line and ignores the exit code, so
  `bin/guard-baseline-growth.sh` can only refuse by printing a number · `lib/guard-metrics.sh`
  `guard_run_shell` · 2026-12-23
- Eleven live mobile rows run Dart drivers on push only, and most are `kind: repo` with `direction`
  `down` · `git show origin/master:quality/checks.tsv` · 2026-12-23
- `flutter-test` and `dart-code-linter` pass `QG_ERROR` to `qg_fail` themselves; the other Dart
  drivers go through `qg_dart_prepare` · `drivers/flutter-test.sh`, `drivers/dart-code-linter.sh` · 2026-12-23
- The gate's `PATH` holds two user-writable folders, so an agent can plant a `flutter` there ·
  `<git-common-dir>/qg-tool-path` · 2026-12-23
- agent-control reads a refused row by the pattern `^\s+\S+\s+(worse|could not run):` ·
  `agent_control/verify_refusal.py` `ROW` · 2026-12-23

## Decisions

| decision | reason | record |
|----------|--------|--------|
| The driver contract gains `status: refused` with a reason in `error`; the engine records the row `worse` | the engine must tell a refusal from a fault, and the commit, verify and push gates already refuse on `worse` | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` |
| A refused row refuses whatever its `gate` cell says | see Q-3 | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` |
| `QG_REFUSED` holds the reason of a refusal, and `qg_fail` writes `refused` only for that exact reason | two drivers report the shared Dart error themselves, and a later fault must stay `error` | local |
| `bin/guard-baseline-growth.sh` counts a changed file with a foreign line as one grown entry and exits 0; a file equal to a base's counts 0 | the row reads a number, and an unchanged file did not grow | local |
| `drivers/checkstyle.sh` makes the shared Dart checks when `guard_flutter_root` is set and a `.dart` file changed | its runner in the mobile app exits 2 for them, which reads as a broken tool | local |
| The base side of a lock comparison stays `error` | the commit under judgement did not write it | local |

## Scope & non-goals

Covers the driver contract, the engine's reading of it, the baseline-growth helper, the drivers that
stop on purpose, their tests, and the pages that describe them.

Not covered:
- `migrations/recycling-api/in-tree.sh`: no repo runs its lock-tools check any more;
- the commit gate's rule that a broken tool warns;
- a commit that breaks a tool's input or configuration;
- agent-control and the factory: see Open & deferred.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| `status: refused` in `result.json` | `guard_run_driver` in `lib/qg-driver.sh` | `qg_refuse` and `qg_fail` in `lib/qg-driver-kit.sh`, or a repo driver under `quality/drivers/` | `_guard_run_row` in `lib/guard-metrics.sh` | no reason in `error`: the row still refuses, with `driver <name> refused and gave no reason`; a misspelled status: the row is `unmeasurable` |
| `QG_REFUSED` | `qg_fail` in `lib/qg-driver-kit.sh` | `qg_dart_path_check` and `qg_dart_tree_check` in `lib/qg-dart.sh` | `qg_fail` | empty, or another text than the reason: the driver writes `error`, a warning at commit |
| the row line `worse: refused by the check itself`, then the reason in brackets | `qg_print_refusal` in `lib/qg-refusal.sh` | `qg_print_refusal` | the person who commits; `ROW` in agent-control's `agent_control/verify_refusal.py` | without `worse:`, agent-control reads no refused row |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W-1 | `bin/guard-baseline-growth.sh` | a changed file with a foreign line adds 1 to the count and one `<path>:<line> <reason>` line to the list | Edit | a file equal to a base's adds 0; exit 2 stays for a reader that printed no `<line> <reason>`; tabs in the reason become spaces | SC-1, SC-4 | `checks/qg-rf-SC-1.sh` | DONE |
| W-2 | `lib/qg-driver.sh` | `guard_run_driver` returns 3 with the reason for `status: refused` | Edit | read before `error` | SC-2, SC-4 | `checks/qg-rf-SC-2.sh` | DONE |
| W-3 | `lib/guard-metrics.sh` | `_guard_run_row` records result 3 as `worse` and returns 1; the header names it | Edit | `gate` is not read | SC-2, SC-4 | `checks/qg-rf-SC-2.sh` | DONE |
| W-4 | `lib/qg-refusal.sh` | a `worse` row with no value prints `refused by the check itself` | Edit | the line keeps `worse:` | SC-2 | `checks/qg-rf-SC-2.sh` | DONE |
| W-5 | `lib/qg-driver-kit.sh` | add `qg_refuse`, which also writes one finding `<driver>.refused`; `qg_fail` honours `QG_REFUSED` | Edit | | SC-3, SC-4 | `checks/qg-rf-SC-3.sh` | DONE |
| W-6 | `lib/qg-dart.sh` | split out `qg_dart_path_check` and `qg_dart_tree_check`, which set `QG_REFUSED` | Edit | a missing key or SDK, `runner=` and the shim stay `error` | SC-3, SC-4 | `checks/qg-rf-SC-3.sh` | DONE |
| W-7 | `drivers/checkstyle.sh` | refuse a committed report; run both Dart checks when `guard_flutter_root` is set and a `.dart` file changed | Edit | the runner never starts, and its `PATH` holds no shim | SC-3, SC-4 | `checks/qg-rf-SC-3.sh` | DONE |
| W-8 | `drivers/dart-analyze.sh` | refuse nested analysis options | Edit | | SC-3 | `checks/qg-rf-SC-3.sh` | DONE |
| W-9 | `drivers/dart-lock.sh` | refuse a lock that is missing or unreadable in the measured commit | Edit | `error` when a base holds the same blob, and for the base side | SC-3 | `checks/qg-rf-SC-3.sh` | DONE |
| W-10 | `drivers/doc-lint.sh` | refuse a changed `.md` or skip-file path with a newline or tab, and a config path whose folder is a symlink or a file | Edit | a deleted path and any other file never refuse | SC-3 | `checks/qg-rf-SC-3.sh` | DONE |
| W-11 | `tests/unit/qg-driver-refused.bats` | new: the engine cases of the test plan | Write | every repo under `mktemp -d` | SC-2 | `./tests/run.sh tests/unit/qg-driver-refused.bats` | DONE |
| W-12 | `tests/unit/guard-baseline-growth.bats` | the foreign-line cases expect 1 and the list line; add the crashed-reader case | Edit | | SC-1 | `./tests/run.sh tests/unit/guard-baseline-growth.bats` | DONE |
| W-13 | `tests/unit/guard-commit-unmeasured.bats` | the foreign-line case expects a refusal | Edit | | SC-1 | `./tests/run.sh tests/unit/guard-commit-unmeasured.bats` | DONE |
| W-14 | `tests/unit/qg-driver-checkstyle.bats` | committed report, planted `flutter`, repo-chosen packages, no key set | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-driver-checkstyle.bats` | DONE |
| W-15 | `tests/unit/qg-dart.bats` | the refusing cases expect `refused`; a missing key expects `error` | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-dart.bats` | DONE |
| W-16 | `tests/unit/qg-driver-dart-analyze.bats` | the nested-options case expects `refused` | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-driver-dart-analyze.bats` | DONE |
| W-17 | `tests/unit/qg-driver-dart-lock.bats` | the measured side expects `refused`, the base side `error` | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-driver-dart-lock.bats` | DONE |
| W-18 | `tests/unit/qg-driver-doc-lint.bats` | both cases expect `refused` | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-driver-doc-lint.bats` | DONE |
| W-19 | `checks/qg-rf-SC-1.sh`, `checks/qg-rf-SC-2.sh`, `checks/qg-rf-SC-3.sh`, `checks/qg-rf-SC-4.sh` | new: one script per criterion | Write | executable | SC-1, SC-2, SC-3, SC-4 | each exits 0 | DONE |
| W-20 | `checks/qg-cu-SC-1.sh` | name the renamed case of W-13 | Edit | | SC-1 | the script exits 0 | DONE |
| W-28 | `checks/qg-s4-SC-2.sh` | name the renamed `flutter` case of W-15 | Edit | | SC-3 | the script exits 0 | DONE |
| W-29 | `tests/unit/qg-driver-flutter-test.bats` | a planted `flutter` is refused through the shared report | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-driver-flutter-test.bats` | DONE |
| W-30 | `tests/unit/qg-driver-dart-code-linter.bats` | a planted `flutter` is refused through the shared report | Edit | | SC-3 | `./tests/run.sh tests/unit/qg-driver-dart-code-linter.bats` | DONE |
| W-31 | `lib/qg-explain.sh` | a refused row says to undo what its reason names; no `qg accept` line | Edit | other rows print as before | SC-2 | `checks/qg-rf-SC-2.sh` | DONE |
| W-32 | `bin/guard-report-errors.sh` | the baseline-growth action says to fix the code and never grow or hand-edit the baseline | Edit | | SC-1 | `checks/qg-rf-SC-1.sh` | DONE |
| W-36 | `tests/unit/guard-report-errors.bats` | the baseline-growth case expects the new action text | Edit | | SC-1 | `./tests/run.sh tests/unit/guard-report-errors.bats` | DONE |
| W-33 | `lib/guard-baseline-neon.awk` | header: what a foreign line means | Edit | no code change | SC-1 | read | DONE |
| W-34 | `lib/guard-baseline-phpmd.awk` | header: the same | Edit | no code change | SC-1 | read | DONE |
| W-35 | `README.md` | the row of the two baseline readers | Edit | | SC-1 | `bin/doc-lint.sh` | DONE |
| W-21 | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` | the decision on refusing checks, its consequences and the cross-repo table | Edit | | SC-2 | `bin/doc-lint.sh` | DONE |
| W-22 | `vault/architecture/qg-driver-contract.md` | the `refused` status | Edit | the page stays at 200 lines | SC-2 | `bin/doc-lint.sh` | DONE |
| W-23 | `vault/architecture/guard-commit-unmeasured.md` | drop the checks that refuse on purpose from the failure modes; point at the contract | Edit | | SC-2 | `bin/doc-lint.sh` | DONE |
| W-24 | `vault/architecture/guard-commit-gate.md` | what `bin/guard-baseline-growth.sh` does with a foreign line | Edit | the page stays at 200 lines | SC-1 | `bin/doc-lint.sh` | DONE |
| W-25 | `vault/architecture/qg-dart-drivers.md` | which steps write `refused`, and the checks `checkstyle` shares | Edit | at most 200 lines | SC-3 | `bin/doc-lint.sh` | DONE |
| W-26 | `vault/architecture/qg-builtin-drivers.md` | the two cases `doc-lint` refuses | Edit | | SC-3 | `bin/doc-lint.sh` | DONE |
| W-27 | `vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md` | delete the settled operator item and correct the decision row on refusing checks | Edit | | - | `bin/doc-lint.sh` | DONE |

## Sequencing & dependencies

1. Every work item lands in one pull request.
2. The operator item of Open & deferred follows the merge.
3. A factory session takes the merge commit of this change as `QG_COMMIT` in row O-3b of
   `/home/kdabrow/vault/agent-control/plans/factory-r0-fixes/plan.md`.

## Rollback

Revert the merge commit through a new pull request. A driver that writes `refused` under the old
engine is `unmeasurable`, because `error` holds the reason. No data changes.

## Test plan

bats in Docker (`./tests/run.sh tests/unit/<file>`); every repo lives under `mktemp -d`. The delivery
script runs on the host with the real `bin/qg`.

| driver writes | row | commit | push |
|---|---|---|---|
| `refused` with a reason | `gate` `refuse`, `kind: diff`, `down` | exit 1, `worse` | exit 1 |
| `refused` with a reason | `gate` `warn` or `record` | exit 1, `worse` | exit 1 |
| `refused` with a reason | `kind: repo`, `down`, baseline 500 | exit 1, `worse` | exit 1 |
| `refused` with a reason | `direction` `up`, threshold 0 | exit 1, `worse` | exit 1 |
| `refused` with no reason | any | exit 1, a fixed reason | exit 1 |
| `error` with a reason | any | exit 0, the warning | exit 2 |

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T-1 | rows 1 to 4 | integration | `tests/unit/qg-driver-refused.bats` | a refused row refuses a commit, a verify and a push for every row shape | high | implement |
| T-2 | row 5 | integration | `tests/unit/qg-driver-refused.bats` | a refusal with no reason still refuses | medium | implement |
| T-3 | row 6 | integration | `tests/unit/qg-driver-refused.bats` | `error` still warns beside it, and the refusal lists both apart | high | implement |
| T-4 | SC-1 | unit | `tests/unit/guard-baseline-growth.bats` | a changed file with a foreign line counts 1 and lists the first such line; an unchanged one counts 0; a crashed reader exits 2 | high | implement |
| T-5 | SC-3 | unit | `tests/unit/qg-driver-checkstyle.bats` | a planted `flutter` refuses only where `guard_flutter_root` is set and a `.dart` file changed, and the runner never starts | high | implement |
| T-7 | SC-3 | unit | `tests/unit/qg-driver-flutter-test.bats` | the refusal survives `qg_shared_report` | high | implement |
| T-8 | SC-3 | unit | `tests/unit/qg-driver-dart-code-linter.bats` | the refusal survives `qg_shared_report` | high | implement |
| T-9 | SC-3 | unit | `tests/unit/qg-driver-doc-lint.bats` | a deleted path or a picture whose name holds a tab does not refuse | medium | implement |
| T-10 | Q-6 | unit | `tests/unit/qg-driver-dart-lock.bats` | an unreadable lock a base already holds stays `error` | medium | implement |
| T-11 | W-31 | integration | `tests/unit/qg-driver-refused.bats` | `qg explain` offers no `qg accept` for a refused row | low | implement |
| T-12 | SC-3 | unit | `tests/unit/qg-driver-dart-analyze.bats` | a linked nested options file refuses; under `files=changed` so does a commit that adds only one | high | implement |
| T-13 | SC-3 | unit | `tests/unit/qg-driver-checkstyle.bats` | a report behind a linked folder refuses; so does a commit that adds only `pubspec_overrides.yaml` or `.dart_tool` | high | implement |
| T-14 | SC-3 | unit | `tests/unit/qg-driver-dart-lock.bats` | with `QG_TARGET` a commit, its own lock decides, never the index | medium | implement |
| T-6 | SC-3 | unit | `tests/unit/qg-dart.bats` | an absent key or SDK stays `error` after a refusal in the same shell | high | implement |

## Refs

- `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` — the rule this plan completes.
- `vault/architecture/qg-driver-contract.md` — the contract W-22 extends.
- `vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md` — the change that made these checks warn.
