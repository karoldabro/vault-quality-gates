---
type: session
project: vault-quality-gates
date: 2026-12-23
topic: qg-commit-unmeasured-doctor-ci
files_touched:
  - lib/guard-commit.sh
  - lib/qg-refusal.sh
  - lib/qg-doctor.sh
  - lib/qg-explain.sh
  - lib/qg-migrate.sh
  - bin/qg
  - tests/unit/guard-commit-unmeasured.bats
  - tests/unit/qg-doctor-ci.bats
  - vault/architecture/guard-commit-unmeasured.md
  - vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md
decisions: [ADR-002]
tags: [session, commit-gate, doctor, unmeasurable]
---

# qg-commit-unmeasured-doctor-ci

## Goal
The commit gate prints a row that could not run as a warning and lets the commit through, and `qg doctor --ci` exits 0 on a CI runner whose install works.

## Did
- `lib/guard-commit.sh`: `guard_gate` counts only a row result of 1. `guard_commit_unmeasured` prints the warning on exit 0. `guard_commit_refusal` fetches findings for `worse` rows only.
- `lib/qg-refusal.sh`: `qg_print_refusal` lists a commit row that could not run under `Could not run:`, with no reproduce block. A push event prints as before.
- `lib/qg-doctor.sh` and `bin/qg`: `qg doctor --ci`. The git-hook and Claude Code guard checks moved into `qg_doctor_local`.
- `lib/qg-explain.sh`: `How to pass` says to repair the check when the last run could not run the row.
- Tests: `tests/unit/guard-commit-unmeasured.bats` and `tests/unit/qg-doctor-ci.bats` are new. `./tests/run.sh tests/unit` printed `1..1043` with 1043 ok.
- Pull request 8 merged into `main` on GitHub as `ccab82b`.
- Rows C-6 and O-3a of `/home/kdabrow/vault/agent-control/plans/factory-r0-fixes/plan.md` read `done`, and row O-3b names the factory change.
- A scratch clone merged `ccab82b`'s change into `c774617`, the unpublished `main` of `/home/kdabrow/workspace/vault-quality-gates`. `./tests/run.sh tests/unit` printed `1..1069` with 1069 ok there.

## Learned
- These checks report "could not run" on purpose, as a refusal, so each now warns at commit: `bin/guard-baseline-growth.sh`, `drivers/checkstyle.sh`, `lib/qg-dart.sh`, `migrations/recycling-api/in-tree.sh` and `migrations/recycling_mobile_app/commit-lint.sh`.
- No git hook runs on a push: `lib/guard-install.sh` lists `pre-push` in `GUARD_RETIRED_HOOK_NAMES`. The push gate runs only where `guard.sh release` or `qg run push` is called.
- The clean start in `lib/qg-clean-env.sh` drops `GUARD_LOCK_WAIT`, `CI` and `GITHUB_ACTIONS`. The guard-tree lock wait is always 120 s, and `qg` cannot detect a runner.
- `guard_baseline_diff` in `lib/guard-metrics.sh` scores a non-numeric baseline value as loosened, also when the file is unchanged.
- A shell row without `{{tree}}` reads the working tree. `guard.sh verify` over a range then judges an older commit against today's files.
- The agent guard refuses a Bash command that writes `quality/checks.tsv`, also in a scratch repo. A bats case under `mktemp -d` builds such a repo.
- `--run` belongs to `bin/gate.sh verdict`; `bin/gate.sh all` refuses it. A criterion is not due while a work item naming it in `covers` is open.

## Behaviors & rules
- a commit row could not run and no row is worse → `guard.sh commit` exits 0 and prints `vault-guard: <n> rows could not run (the commit goes through)`; the pass record is `ok`.
- a commit row could not run and another row is worse → exit 1; the row that could not run sits under `Could not run:` with no reproduce block.
- the gate configuration cannot be read → `guard.sh commit` exits 2.
- a push row could not run → `guard.sh release` and `qg run push` exit 2.
- a row that could not run keeps the status `unmeasurable` in `RESULTS.txt`, `REPORT.md`, `status.json` and `qg run commit --json`, whose verdict is `pass`.
- `qg doctor --ci` → leaves out the git hooks, `core.hooksPath`, the Claude Code guard entries and qg on PATH.
- `qg doctor --ci` with an absent tool-path file, an unloadable `quality/checks.tsv` or a driver whose tool is absent → exit 1.
- `qg doctor --ci` with another option → exit 2.

## Next
- The operator decides whether the checks that refuse on purpose keep the commit warning or report a measured finding: `vault/plans/2026-12-22-2358-commit-unmeasured-doctor-ci.md`, first item of `## Open & deferred`.
- The operator updates `/home/kdabrow/workspace/vault-quality-gates`, the engine every gated repo on this machine calls. The commands are in the same section.
- A factory session builds row O-3b: `QG_COMMIT` at `/home/kdabrow/workspace/factory/.github/workflows/ci.yml:15` and `qg doctor --ci` at line 52.
- agent-control prints no line for a commit row that could not run: `agent_control/quality_gate.py` `commit_gate` and `agent_control/verify_refusal.py` `verify_or_refuse` read rows only on a nonzero exit.

## Refs
- [[../decisions/ADR-002-commit-rows-that-cannot-run-warn]]
- [[../architecture/guard-commit-unmeasured]]
- [[../architecture/guard-commit-gate]]
- [[../architecture/qg-cli]]
- [[../plans/2026-12-22-2358-commit-unmeasured-doctor-ci]]
