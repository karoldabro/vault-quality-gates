---
type: architecture
project: vault-quality-gates
slug: guard-commit-unmeasured
status: current
tags: [quality, gates, contract, commit-gate]
---

# A commit row that could not run: what the commit gate prints and returns

A commit row that could not run prints a warning and refuses nothing. A push row that could not run
makes the push gate exit 2. The decision and its cost: `vault/decisions/ADR-002-commit-rows-that-cannot-run-warn.md`.

A row could not run when its driver or command yields no number: the tool is missing or crashed, the
driver wrote no `result.json` or reported `status: error`, the parser printed no number, or the
guard-tree lock stayed held or the tree copy failed. The engine records the row with status
`unmeasurable` and its reason. A driver that stops on purpose reports `status: refused`, which is a
worse row and refuses (`vault/architecture/qg-driver-contract.md`, "Who decides pass or fail").

## Exit codes

| command | 0 | 1 | 2 |
|---|---|---|---|
| `guard.sh commit`, `guard.sh verify <range>`, `qg run commit` | no row is worse | a row is worse | the gate configuration could not be read, so no row ran |
| `guard.sh release`, `qg run push` | no row is worse and every row ran | a row is worse | a row could not run, or the configuration could not be read |

`guard_gate` in `lib/guard-commit.sh` sets the commit exit; `guard_run` in `bin/guard.sh` sets the
push exit. On exit 0 the commit hooks and `guard.sh verify` write the pass record `ok`, with or
without the warning.

## What prints

When no row is worse, `guard_commit_unmeasured` prints on stderr, after the `warn` rows:

```
vault-guard: 1 row could not run (the commit goes through)
  imports                  could not run: lint-imports exited 2
These rows judged nothing and refuse nothing at commit. Repair each check: qg explain <id>.
```

When a row is worse, the refusal lists the rows that could not run under `Could not run:`, after the
failing rows and before the first per-row block. Such a row gets no `why`, no reproduce command, no
output tail and no findings, and `How to pass:` does not count it.

`qg_unmeasured_line` in `lib/qg-refusal.sh` prints the row line `<id> could not run: <reason>` for
the warning, the commit refusal and the push refusal alike.

## What stays recorded

| where | what it holds for the row |
|---|---|
| `<git-common-dir>/qg-last/RESULTS.txt` | `<id>\|-\|-\|unmeasurable\|<reason>` |
| `quality-reports/REPORT.md` | a line under `## Unmeasurable` |
| `quality-reports/status.json` | `status: unmeasurable` |
| `qg run commit --json` | `verdict: pass`, `exit: 0`, the row with `status: unmeasurable` |
| `<git-common-dir>/qg-last/<id>/output.txt` | the last 20 lines the row printed, which `qg explain <id>` shows |

## Failure modes

| case | what happens |
|---|---|
| a change breaks the tool or the input of a commit row, so the row cannot run | the commit passes with the warning |
| a `shell` row's command, or a runner, exits non-zero to refuse a change | it reads as a fault, so the commit passes with the warning; make the command print a number over the row's `threshold`, or write a repo driver that reports `status: refused` |
| a check has a commit row and no push row | nothing refuses while the row cannot run; give the check a push row |
| a repo runs no push gate | nothing refuses: no git hook runs on a push, so the push rows run only where `guard.sh release` or `qg run push` is called, such as a CI job |
| a reader skips commits whose pass record is `ok` | a commit that passed with the warning is not measured again after the check is repaired; `guard.sh verify <sha>^!` measures it |
| the reader discards stderr on exit 0 | the warning is lost; the row stays in `RESULTS.txt`, `REPORT.md` and `status.json` |
| a non-numeric value in `quality/baseline.tsv` for a `kind: repo` row | the row is `unmeasurable`, and the built-in `baseline-loosened` row refuses the commit |
| `HEAD` has no `quality/checks.tsv`, or it does not load | exit 2 before any row runs; the commit is refused |
