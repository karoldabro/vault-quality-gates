---
type: decision
project: vault-quality-gates
id: ADR-002
status: accepted
scope: cross-repo
tags: [adr, quality, gates, commit-gate]
---

# ADR-002: a commit row that could not run warns; a push row that could not run refuses

## Context

The commit gate exited 2 when one row could not run, and the commit hooks refused on that exit. A
missing tool or a crashed driver then stopped every commit in the repo until someone repaired the
check, although no row had measured anything wrong in the change.

The operator's rule of 2026-12-22 is ADR-026 of agent-control,
`/home/kdabrow/vault/agent-control/decisions/ADR-026-checks-block-only-named-harm.md`: a check
blocks only for a named harm, and a check that cannot run is a fault to repair, never a refusal.

The factory depends on the opposite at push. Its `.importlinter` sets
`unmatched_ignore_imports_alerting = error`, so `lint-imports` fails on a stale ignore and the
`imports-push` row cannot run. That push must be refused.

## Decision

1. **At commit and verify, a row whose status is `unmeasurable` prints a warning and never changes
   the exit.** `guard_gate` in `lib/guard-commit.sh` exits 1 for a worse row only.
2. **The row keeps the status `unmeasurable` in every record.** It is never recorded as passing.
3. **The push gate exits 2 for a push row that could not run.** `guard_run` in `bin/guard.sh` is
   unchanged, so `guard.sh release` and `qg run push` refuse as before.
4. **The commit gate still exits 2 when it cannot read its configuration.** No row ran, so nothing
   judged the commit.
5. **A refusal for a worse row lists the rows that could not run apart**, with no step to pass.

The printed text, the exit codes and the records: `vault/architecture/guard-commit-unmeasured.md`.

## Consequences

- A broken check stops no commit. Every commit prints the warning until the check is repaired.
- A change can switch off the commit row that judges it, by breaking the row's tool or its input.
  Three checks fail on purpose and now warn at commit: `bin/guard-baseline-growth.sh` exits 2 on a
  baseline line outside the generator's shape; `drivers/checkstyle.sh` reports an error for a
  committed `report=` file; `lib/qg-dart.sh` reports one for a `flutter` planted earlier on `PATH`.
- No git hook runs on a push. The push gate runs only where a repo calls `guard.sh release` or
  `qg run push`, as the factory's CI does. A check with a commit row and no push row is judged
  nowhere while it cannot run.
- A commit that passed with the warning holds the pass record `ok`. A reader that skips commits
  with that record never measures the commit again, also after the check is repaired.
- A guard-tree lock held longer than the wait lets a commit through with its tree rows not measured.
- A reader that discards the gate's output on exit 0 no longer sees the rows that could not run.

## Cross-repo impact

| repo | effect | action |
|---|---|---|
| every gated repo on this machine | takes effect when the main checkout of this plugin holds the change; the hook templates keep their bytes, so no `qg hooks install` is needed | none |
| agent-control | `commit_gate` in `agent_control/quality_gate.py` and `verify_or_refuse` in `agent_control/verify_refusal.py` read `could not run` rows only on a nonzero exit; their verdicts stay the same, and their line `rows that could not run did not block` no longer prints for commit rows. `judged` in `agent_control/quality_gate.py` already passes a release whose rows could not run | read the rows on exit 0 too, from the output or from `quality-reports/status.json` |
| factory | `qg run push` in `.github/workflows/ci.yml` exits 2 for a push row that could not run, as before; the workflow pins the plugin by `QG_COMMIT` | bump `QG_COMMIT` |
| recycling-api | `baseline-growth`, `baseline-growth-coupling` and `baseline-growth-strict` run at commit only, so a hand-shaped baseline line passes with a warning | the operator decides: accept it, or the shape check reports a measured finding |
