---
type: plan
project: vault-quality-gates
slug: commit-unmeasured-doctor-ci
repos: [vault-quality-gates]
status: executed
process_record:
arch_spec:
human_plan:
session_of:
session: 2026-12-23-0124-qg-commit-unmeasured-doctor-ci
tags: [plan, quality, gates, commit-gate, doctor]
---

# commit-unmeasured-doctor-ci — plan

## Task

The commit gate prints a row that could not run as a warning and lets the commit through, and
`qg doctor --ci` checks a CI runner's install without the checks of a local machine.

Keywords: `unmeasurable`, `could not run`, `guard_gate`, `qg_print_refusal`, `qg_doctor`, `--ci`.

## Open & deferred

- needs the operator: these checks refuse on purpose by reporting that they could not run, so at
  commit each now prints a warning: `bin/guard-baseline-growth.sh` (a baseline line outside the
  generator's shape), `drivers/checkstyle.sh` (a committed `report=` file), `lib/qg-dart.sh` (a
  `flutter` planted earlier on `PATH`), `migrations/recycling-api/in-tree.sh` (`lock_check_tools`)
  and `migrations/recycling_mobile_app/commit-lint.sh` (`pubspec_overrides.yaml` in the tree).
  recycling-api runs `baseline-growth`, `baseline-growth-coupling` and `baseline-growth-strict` at
  commit only. Decide before the main checkout takes `origin/main`: accept the warning, or have
  each check report a measured finding, which the gate scores `worse`.
- deferred: a commit that passed with the warning holds the pass record `ok`, so
  `guard.sh verify --skip-passed` never measures it again. Owner: `lib/guard-hook.sh`
  `guard_commit_hook` and `lib/guard-commit.sh` `guard_verify`. Trigger: the first repaired check
  whose earlier commits must be measured.
- deferred: `templates/git-hooks/pre-commit`, `templates/git-hooks/pre-merge-commit` and
  `templates/git-hooks/pre-applypatch` say on line 4 that the hook refuses an unmeasurable row.
  Trigger: the next change to a hook template. A changed byte makes `qg doctor` fail in every gated
  repo until a human runs `qg hooks install` there.
- needs the operator: the installed hooks of every gated repo on this machine call the main
  checkout `/home/kdabrow/workspace/vault-quality-gates`, which runs the old gate until its `main`
  takes `origin/main`. That `main` holds three commits GitHub lacks (`02d07d9`, `a0afb62`,
  `c774617`), and two untracked notes there are byte-identical to files `origin/main` adds, so git
  refuses the merge until they are removed. In that checkout run
  `rm vault/handoffs/2026-10-20-2330-qg-recycling-api-v2-closeout.md vault/reports/2026-11-23-1830-measured-record-read-prints-error.md`,
  then `git pull --no-rebase origin main`, then `git push origin main`.
  Undo: `git reset --hard c774617`.
- deferred: agent-control prints `rows that could not run did not block` only when `guard.sh` exits
  nonzero, so it prints nothing for a commit row that could not run. When a range holds a refused
  commit, `findings` in `agent_control/verify_refusal.py` adds the `could not run` line of a later
  passing commit to the refused commit's reason. Owner: agent-control,
  `agent_control/quality_gate.py` `commit_gate` and `agent_control/verify_refusal.py`
  `verify_or_refuse`. Trigger: the next agent-control session.
- deferred: the clean start drops `GUARD_LOCK_WAIT`, so the guard-tree lock wait is always 120 s.
  `lib/qg-clean-env.sh` `QG_KEPT_NAMES` does not list it; `lib/guard-commit.sh` `guard_gate_tree`
  reads it. Trigger: the next change to `lib/qg-clean-env.sh`.

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q-1 | Does the commit gate's exit code change for agent-control, which reads it? | yes (`public_contract`) | `agent_control/quality_gate.py` `commit_gate`; `agent_control/verify_refusal.py` `verify_or_refuse` | answered | yes, by the owner's choice of 2026-12-22; agent-control already passes a refusal whose rows all could not run, so its verdicts stay the same |
| Q-2 | Does `guard.sh verify` warn as `guard.sh commit` does? | no | `lib/guard-commit.sh` `guard_verify`; `lib/guard-hook.sh` `guard_post_rewrite` | defaulted | yes: both run `guard_gate`, and a commit made with the warning must not be refused when it is verified |
| Q-3 | Does an unreadable gate configuration still exit 2 at commit? | no | `lib/guard-commit.sh` `guard_gate_config`; `tests/unit/guard-commit-tree.bats` | defaulted | yes: no row ran, so nothing judged the commit |
| Q-4 | How does a workflow choose the CI mode? | no | `lib/qg-clean-env.sh` `QG_KEPT_NAMES`; `bin/qg` | defaulted | the flag `--ci`; the clean start drops `CI` and `GITHUB_ACTIONS`, so `qg` cannot detect a runner |
| Q-5 | Which commit does the branch start from? | no | `git log --left-right main...origin/main` in the main checkout | defaulted | `origin/main`, so the pull request publishes this change only |

## Success criteria

| id | criterion | kind | how | check | expect | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|----------|
| SC-1 | WHEN a commit row could not run THE SYSTEM SHALL print its reason as a warning and exit 0 at commit and verify, while a worse row, an unreadable configuration and a push row refuse as before | unit | command | `checks/qg-cu-SC-1.sh` | exit 0 | MET | `checks/qg-cu-SC-1.sh` exited 0 · 15 of 15 cases passing |
| SC-2 | WHEN `qg doctor --ci` runs THE SYSTEM SHALL leave out the git hooks, the Claude Code guards and qg on PATH, and fail on every other broken check | unit | command | `checks/qg-cu-SC-2.sh` | exit 0 | MET | `checks/qg-cu-SC-2.sh` exited 0 · 10 of 10 cases passing |
| SC-3 | WHEN `qg run commit` and `qg run push` run on this host in a repository whose row prints no number THE SYSTEM SHALL exit 0 with the warning at commit and exit 2 with the refusal at push | delivery | command | `checks/qg-cu-SC-3.sh` | exit 0 | MET | `checks/qg-cu-SC-3.sh` exited 0 · commit: a row that cannot run warns, exit 0; push: it refuses, exit 2 |
| SC-4 | WHEN `qg doctor --ci` runs on this host against an install with no git hooks and no `~/.claude` THE SYSTEM SHALL exit 0 where `qg doctor` exits 1 | delivery | command | `checks/qg-cu-SC-4.sh` | exit 0 | MET | `checks/qg-cu-SC-4.sh` exited 0 · qg doctor --ci: 0 broken, 0 warnings, 8 fine; git hooks, Claude Code guards and qg on PATH not checked |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D-1 | `./tests/run.sh tests/unit` passes | met | `./tests/run.sh tests/unit` on 2026-12-23: `1..1043`, 1043 ok, exit 0 |
| D-2 | lint | absent: no linter in this repo; doc-lint covers its markdown | |
| D-3 | every review finding is fixed or recorded | met | fixed: W-21 to W-24 and test backlog rows T-11 to T-14; recorded: `## Open & deferred` items 1 and 2 and the consequences of `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` |
| D-4 | the pages the change invalidates are updated | met | W-13 to W-18, W-20, W-22 to W-24; `grep -rn -e 'Exit 2 refuses\.' -e 'row refuses\.' -e 'refuses the commit or push and' README.md extend lib migrations vault/architecture` prints nothing |
| D-5 | the commit holds only the files of `## Work items` | met | `git status --short` lists those files and this plan |

## Verified current state

- `guard_gate` returns the highest row result, so one row returning 2 makes `guard.sh commit` exit 2 ·
  `lib/guard-commit.sh:116-117` · 2026-12-22
- The commit hooks exit 1 on any nonzero `guard.sh commit` · `lib/guard-hook.sh` `guard_commit_hook` ·
  2026-12-22
- The push gate takes its exit from `guard_run` in `bin/guard.sh`, which this plan leaves alone ·
  `bin/guard.sh` `guard_run`, `cmd_measure` · 2026-12-22
- agent-control reads a refusal's rows only when `guard.sh` exits nonzero, with the pattern
  `^\s+\S+\s+(worse|could not run):`, and discards the output on exit 0 ·
  `agent_control/verify_refusal.py` `ROW`, `agent_control/delivery.py` `run_check` · 2026-12-22
- A non-numeric `quality/baseline.tsv` value of a `kind: repo` row is refused by the built-in
  `baseline-loosened` row, also when the file is unchanged · `lib/guard-metrics.sh`
  `guard_baseline_diff` · 2026-12-23
- No git hook runs on a push: `pre-push` is retired, and the push gate runs only where
  `guard.sh release` or `qg run push` is called · `lib/guard-install.sh`
  `GUARD_RETIRED_HOOK_NAMES` · 2026-12-23
- Factory CI run 51182207604 printed five fails, four for git hooks and one for
  `/home/runner/.claude/settings.json`, and one warning, `qg is not on PATH`; ten checks were fine ·
  `gh run view 51182207604 --log` · 2026-12-22
- Nothing in agent-control, the factory or the vault framework reads the exit of `qg doctor` except
  the factory's `.github/workflows/ci.yml:52` · grep for `qg doctor` · 2026-12-22
- The main checkout and `origin/main` merge without conflict · `git merge-tree --write-tree main
  origin/main` · 2026-12-22

## Decisions

| decision | reason | record |
|----------|--------|--------|
| At commit and verify a row whose status is `unmeasurable` prints a warning and never changes the exit; a push row that could not run keeps exit 2 | a broken check is a fault to repair, not a fault of the commit; a push gate is the last measurement | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` |
| A check that reports `unmeasurable` on purpose warns at commit like any other | the gate reads one status and cannot tell a refusal from a fault; see Open & deferred | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` |
| A commit that passed with the warning keeps the pass record `ok` | the commit hooks read the gate's exit code only | local |
| The row keeps the status `unmeasurable` in `RESULTS.txt`, `REPORT.md` and `qg run commit --json` | the report must still say the row was not measured | local |
| The warning prints each row as the refusal does: `<id> could not run: <reason>` | people and agent-control already read that line | local |
| A refusal for a worse row lists the rows that could not run under their own line, without a reproduce block or output tail | they do not refuse, so the steps to pass must not name them | local |
| `qg doctor --ci` leaves out the git hooks, `core.hooksPath`, the user-level and per-repo Claude Code guard entries, and qg on PATH; it keeps every other check | a runner runs no hook and no agent, and its clean PATH never holds the folder a workflow links qg into | local |
| `qg doctor --json` keeps its shape under `--ci` | no reader needs a list of the checks left out | local |
| The hook templates keep their bytes | see Open & deferred | local |

## Scope & non-goals

Covers the commit gate's exit and output, `qg doctor --ci`, their tests, the pages that describe
both, and three rows of the factory's plan.

Not covered:
- the factory's `.github/workflows/ci.yml`: row O-3b of the factory plan owns the change;
- the push gate: a push row that could not run refuses as before;
- an unreadable gate configuration: `guard.sh commit` still exits 2.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| the `could not run` warning block on stderr | `guard_gate` in `lib/guard-commit.sh`, after the rows run | `guard_commit_unmeasured` in `lib/guard-commit.sh` | the person or agent who commits | absent, or discarded by a reader on exit 0: the commit passes and nothing names the row; `quality-reports/REPORT.md` `## Unmeasurable` and `quality-reports/status.json` still list it |
| `vault/architecture/guard-commit-unmeasured.md` | the pointers in `vault/architecture/guard-commit-gate.md`, `vault/architecture/guard-file-formats.md` and `vault/architecture/qg-cli.md` | this session | a session that changes `guard_gate` or `qg_print_refusal` | absent: three pages point at a missing file |
| the `--ci` option of `qg doctor` | the `doctor` case of `bin/qg` | a workflow author, in `.github/workflows/ci.yml` of a gated repo | `qg_doctor` in `lib/qg-doctor.sh` | misspelled: `bin/qg` exits 2 naming the option; absent: every check runs and a runner fails |
| row O-3b of `/home/kdabrow/vault/agent-control/plans/factory-r0-fixes/plan.md` | that plan's `## Open & deferred` table | this session | the next factory session | absent: the factory's CI keeps the pinned commit and its warning |
| `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` | the `record` cell of `## Decisions` | this session | a session that changes `guard_gate` | absent: `bin/gate.sh decisions` refuses the plan |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W-1 | `lib/qg-refusal.sh` | add `qg_unmeasured_line`; in `qg_print_refusal` a commit event lists `unmeasurable` rows under their own line and keeps them out of the failing rows | Edit | a push event prints as before | SC-1, SC-3 | `checks/qg-cu-SC-1.sh` | DONE |
| W-2 | `lib/guard-commit.sh` | `guard_gate` counts only result 1; add `guard_commit_unmeasured`; `guard_commit_refusal` fetches findings for `worse` rows only | Edit | exit 2 stays for an unreadable configuration | SC-1, SC-3 | `checks/qg-cu-SC-1.sh` | DONE |
| W-3 | `lib/guard-metrics.sh` | header: say what exit 2 means at commit and at push | Edit | no code change | SC-1 | read | DONE |
| W-4 | `bin/guard.sh` | header: the same sentence for `commit` and `verify` | Edit | no code change | SC-1 | read | DONE |
| W-5 | `lib/qg-doctor.sh` | `qg_doctor [ci]`; move the git-hook and Claude Code checks into `qg_doctor_local`; the summary names the mode and what it left out | Edit | plain `qg doctor` prints and exits as before | SC-2, SC-4 | `checks/qg-cu-SC-2.sh` | DONE |
| W-6 | `bin/qg` | `doctor --ci`; help text of `doctor` and `run` | Edit | `--ci` with another option exits 2 | SC-2, SC-4 | `checks/qg-cu-SC-2.sh` | DONE |
| W-7 | `tests/unit/guard-commit-unmeasured.bats` | new: the cases of the test plan | Write | every repo under `mktemp -d` | SC-1 | `./tests/run.sh tests/unit/guard-commit-unmeasured.bats` | DONE |
| W-8 | `tests/unit/qg-doctor-ci.bats` | new: the cases of the test plan | Write | every repo under `mktemp -d` | SC-2 | `./tests/run.sh tests/unit/qg-doctor-ci.bats` | DONE |
| W-9 | `tests/unit/qg-refusal.bats` | the nothing-measured case runs push rows; the two cut cases use worse rows | Edit | each case keeps its assertions on the refusal text | SC-1 | `./tests/run.sh tests/unit/qg-refusal.bats` | DONE |
| W-10 | `tests/unit/guard-commit-tree.bats` | the held-lock case expects exit 0 and the warning | Edit | | SC-1 | `./tests/run.sh tests/unit/guard-commit-tree.bats` | DONE |
| W-11 | `tests/unit/qg-row-status.bats` | the malformed-result cases expect exit 0, the warning and the status `unmeasurable` | Edit | the status line must hold no value | SC-1 | `./tests/run.sh tests/unit/qg-row-status.bats` | DONE |
| W-12 | `checks/qg-cu-SC-1.sh`, `checks/qg-cu-SC-2.sh`, `checks/qg-cu-SC-3.sh`, `checks/qg-cu-SC-4.sh` | new: one script per success criterion | Write | executable | SC-1, SC-2, SC-3, SC-4 | each exits 0 | DONE |
| W-13 | `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` | new: the decision, its context and consequences | Write | | SC-1 | `bin/doc-lint.sh` | DONE |
| W-14 | `vault/architecture/guard-commit-unmeasured.md` | new: the exit codes, the printed text, the records and the failure modes of a commit row that could not run | Write | at most 200 lines | SC-1 | `bin/doc-lint.sh` | DONE |
| W-20 | `vault/architecture/guard-commit-gate.md` | the tree-row paragraph says the row is a warning and points at W-14 | Edit | the page stays at 200 lines | SC-1 | `bin/doc-lint.sh` | DONE |
| W-15 | `vault/architecture/guard-file-formats.md` | the exit-code sentence and `## What a refusal prints` | Edit | the page stays at 200 lines | SC-1 | `bin/doc-lint.sh` | DONE |
| W-16 | `vault/architecture/qg-cli.md` | the `qg run commit` exit codes, the `--json` verdict, and `qg doctor --ci` | Edit | | SC-1, SC-2 | `bin/doc-lint.sh` | DONE |
| W-17 | `README.md` | the exit-code sentence and the first bullet of `## What it does` | Edit | | SC-1 | `bin/doc-lint.sh` | DONE |
| W-18 | `extend/init.sh` | the exit-code sentence and the second rule of the `quality/README.md` it writes | Edit | | SC-1 | `./tests/run.sh tests/unit` | DONE |
| W-21 | `lib/qg-explain.sh` | `How to pass` says to repair the check when the last run could not run the row | Edit | a measured row prints as before | SC-1 | `checks/qg-cu-SC-1.sh` | DONE |
| W-22 | `vault/architecture/qg-driver-contract.md` | the sentence on what an unmeasurable row does at commit and at push | Edit | the page stays at 200 lines | SC-1 | `bin/doc-lint.sh` | DONE |
| W-23 | `migrations/app.givore.com/README.md` | the same sentence | Edit | | SC-1 | `bin/doc-lint.sh` | DONE |
| W-24 | `migrations/dashboard.givore.com/README.md` | the same sentence, and the exit-code line | Edit | | SC-1 | `bin/doc-lint.sh` | DONE |
| W-25 | `lib/qg-migrate.sh` | the `qg init` message for a missing Flutter SDK says no Dart row can run | Edit | the text only | SC-1 | `./tests/run.sh tests/unit/qg-migrate.bats` | DONE |
| W-19 | `/home/kdabrow/vault/agent-control/plans/factory-r0-fixes/plan.md` | rows C-6 and O-3a read `done`; add row O-3b | Edit | after the merge | - | `bin/doc-lint.sh` on that plan | DONE |

## Sequencing & dependencies

Pull request 8 merged into `main` on GitHub as `ccab82b`. What remains, in order:

1. The operator decides the first item of Open & deferred.
2. The operator updates the main checkout: the `needs the operator` item of Open & deferred that
   holds the commands.
3. A factory session builds row O-3b of
   `/home/kdabrow/vault/agent-control/plans/factory-r0-fixes/plan.md`.

## Rollback

Revert the merge commit `ccab82b` through a new pull request. When the main checkout
already took the change, run `git pull --no-rebase origin main` there after the revert merges. No
data changes.

## Test plan

bats in Docker (`./tests/run.sh tests/unit`); every repo lives under `mktemp -d`. The two delivery
scripts run on the host with the real `bin/qg`.

Decision table for the commit and push gates:

| event | rows | exit | prints |
|---|---|---|---|
| commit | one could not run, the rest pass | 0 | the warning |
| commit | one could not run, one worse | 1 | the refusal, with the row that could not run under its own line |
| verify | one could not run | 0, pass record `ok` | the warning |
| commit | the configuration cannot be read | 2 | the error |
| commit | a `kind: repo` row whose baseline value is not a number | 1 | the refusal, by `baseline-loosened` |
| commit | `bin/guard-baseline-growth.sh` exits 2 on a baseline line outside the generator's shape | 0 | the warning |
| verify over a range | one commit could not be measured, the next is worse | 1, pass record `ok` on the first only | the warning, then the refusal |
| push | one could not run | 2 | the refusal |

Each passing case has a fault that breaks it: a value on the status line, a missing warning, a
pass record on a refused commit, and a `--ci` run that hides a broken tool-path file.

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T-1 | decision table row 1 | integration | `tests/unit/guard-commit-unmeasured.bats` | exit 0, the warning, no refusal file; `status.json` keeps `unmeasurable` | high | implement |
| T-2 | decision table row 1 | integration | `tests/unit/guard-commit-unmeasured.bats` | a real `git commit` through the installed hook writes `ok` | high | implement |
| T-3 | decision table row 2 | integration | `tests/unit/guard-commit-unmeasured.bats` | exit 1; no reproduce block for the row that could not run | high | implement |
| T-4 | decision table row 3 | integration | `tests/unit/guard-commit-unmeasured.bats` | `guard.sh verify` exits 0 and records the pass | high | implement |
| T-5 | decision table row 8 | integration | `tests/unit/guard-commit-unmeasured.bats` | `guard.sh release` exits 2 | high | implement |
| T-6 | Decisions row 2 | integration | `tests/unit/guard-commit-unmeasured.bats` | `qg run commit --json`: `verdict` `pass`, status `unmeasurable` | medium | implement |
| T-7 | decision table row 5 | integration | `tests/unit/guard-commit-unmeasured.bats` | a non-numeric baseline value is refused by `baseline-loosened` | medium | implement |
| T-8 | SC-2 | integration | `tests/unit/qg-doctor-ci.bats` | exit 0 on a runner; exit 1 from plain doctor there | high | implement |
| T-9 | SC-2 | integration | `tests/unit/qg-doctor-ci.bats` | an absent tool-path file and a missing `checks.tsv` still fail | high | implement |
| T-10 | SC-2 | integration | `tests/unit/qg-doctor-ci.bats` | `--ci` with another option exits 2 | medium | implement |
| T-11 | decision table row 6 | integration | `tests/unit/guard-commit-unmeasured.bats` | the real `bin/guard-baseline-growth.sh` on a string entry: exit 0 and the warning | high | implement |
| T-12 | decision table row 7 | integration | `tests/unit/guard-commit-unmeasured.bats` | one `guard.sh verify` over two commits records the first and refuses the second | high | implement |
| T-13 | W-21 | integration | `tests/unit/guard-commit-unmeasured.bats` | `qg explain` says to repair a row that could not run, and says nothing for a measured row | medium | implement |
| T-14 | SC-2 | integration | `tests/unit/qg-doctor-ci.bats` | `--ci` reaches the driver and push-pattern checks, and fails on a driver whose tool is absent | high | implement |

## Refs

- `vault/architecture/guard-commit-gate.md` — the commit gate's contract, which W-20 changes.
- `vault/architecture/guard-commit-unmeasured.md` — what a commit row that could not run prints
  and returns.
- `vault/architecture/qg-cli.md` — the `qg` subcommands, which W-16 changes.
- `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md` — the decision this plan builds.
