---
type: session
project: vault-quality-gates
date: 2026-12-23
topic: qg-refusing-checks-refuse-at-commit
continues: "[[2026-12-23-0124-qg-commit-unmeasured-doctor-ci]]"
files_touched:
  - lib/qg-driver.sh
  - lib/guard-metrics.sh
  - lib/qg-refusal.sh
  - lib/qg-explain.sh
  - lib/qg-driver-kit.sh
  - lib/qg-dart.sh
  - bin/guard-baseline-growth.sh
  - drivers/checkstyle.sh
  - drivers/dart-analyze.sh
  - drivers/dart-lock.sh
  - drivers/doc-lint.sh
  - tests/unit/qg-driver-refused.bats
  - vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md
  - vault/architecture/qg-driver-contract.md
decisions: [ADR-002]
tags: [session, commit-gate, drivers, refused]
---

# qg-refusing-checks-refuse-at-commit

## Goal
A check that stops because the commit, or a tool planted on the machine, would switch it off refuses the commit. A broken tool still only warns.

## Did
- `lib/qg-driver.sh` and `lib/guard-metrics.sh`: a driver result `status: refused` becomes a row result `worse` with the value `-`.
- `lib/qg-driver-kit.sh`: `qg_refuse <driver> <unit> <reason>` writes that result. `QG_REFUSED` carries a refusal out of a shared step such as `lib/qg-dart.sh`.
- `lib/qg-refusal.sh` and `lib/qg-explain.sh`: the refusal prints `worse: refused by the check itself (<reason>)`, and `qg explain` offers no `qg accept`.
- `bin/guard-baseline-growth.sh`: a changed baseline with a line its generator never writes counts as growth.
- `drivers/checkstyle.sh`, `drivers/dart-analyze.sh`, `drivers/dart-lock.sh` and `drivers/doc-lint.sh` write `refused` where they stop on purpose.
- `drivers/checkstyle.sh` refuses a report behind a linked folder. `drivers/dart-analyze.sh` refuses a nested options file that is a link.
- Tests: `tests/unit/qg-driver-refused.bats` is new. The 73 files of `tests/unit` gave 1070 ok, 0 not ok and 1 skip.
- Code commit: `0f95814` on `fix/refusing-checks-refuse-at-commit`.

## Learned
- agent-control passes a release whose row got worse. `judged` in `/home/kdabrow/workspace/agent-control/agent_control/quality_gate.py` looks for `worse`; `lib/guard-status.jq` writes `fail`.
- `guard_commit_paths` skips every row that needs the tree when no changed path matches. A check that only warned about a state the parent commit holds could then be switched off in two commits.
- `git ls-files -- out/x.xml` prints nothing when `out` is a committed link, so a tracked-file check needs a link check too.
- `qg_files` leaves out deleted paths and broken links.
- `.claude` hooks refuse a `git commit` with no pathspec. Name every file on the `git commit` command.

## Behaviors & rules
- a driver writes `status: refused` → commit, verify and push refuse, whatever the row's `gate`, `kind` or `direction`; edge: with no reason the row still refuses.
- a driver writes `status: error` → the commit warns and the push exits 2.
- a commit changes a baseline that holds a foreign line → it counts as growth; edge: a file one parent holds unchanged counts 0.
- a commit leaves `pubspec.lock` missing or unreadable → refused; edge: one parent holds it in that same state → `status: error`.
- a committed checkstyle report, a nested options file, `pubspec_overrides.yaml` or a tracked `.dart_tool` → refused on every later commit the row measures, until it is removed.
- a commit adds only a nested options file or `pubspec_overrides.yaml` and changes no `.dart` file → that commit is refused.
- a row is refused → `qg explain` prints no `qg accept` line.

## Next
- The operator merges the pull request, then updates `/home/kdabrow/workspace/vault-quality-gates`, the engine every gated repo on this machine calls. The commands are the first item of `## Open & deferred` in `vault/plans/2026-12-23-0930-refusing-checks-refuse-at-commit.md`.
- agent-control: make `judged` refuse on `fail`, before the live checkout is updated.
- Factory row O-3b in `/home/kdabrow/vault/agent-control/plans/factory-r0-fixes/plan.md`: `QG_COMMIT` takes this change's merge commit, not `ccab82b94e46389751d6bb03a78179a0512eacd4`.

## Refs
- [[../decisions/ADR-002-commit-rows-that-cannot-run-warn]]
- [[../architecture/qg-driver-contract]]
- [[../architecture/qg-dart-drivers]]
- [[../architecture/guard-commit-unmeasured]]
- [[../plans/2026-12-23-0930-refusing-checks-refuse-at-commit]]
