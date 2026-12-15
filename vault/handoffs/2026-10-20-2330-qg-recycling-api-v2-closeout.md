---
type: handoff
project: vault-quality-gates
slug: qg-recycling-api-v2-closeout
date: 2026-10-20
status: open
continues: qg-s6-agent-hooks
tags: [handoff]
---

# qg-recycling-api-v2-closeout — handoff

The v2 engine counts recycling-api correctly. All three rows that looked like v2 regressions on
recycling-api master (indication-checks 21→34, duplication-clones 392→396, insights-complexity
83.5→83.1) come from recycling-api itself. The v1 row commands, run on the same commit, give the
same numbers. recycling-api's release/1.19.0 already carries v2 correctly and passes every row with
the fixes on `fix/quality-1.19-regressions`. Master must not get its own v2 commit; it gets v2 when
release/1.19.0 merges into it.

## Left to do

| # | action | file (exact path) | done when |
|---|--------|-------------------|-----------|
| 1 | operator merges `fix/quality-1.19-regressions` (`611ea61f`, pushed to origin) into `release/1.19.0` | `~/workspace/recycling-api` | `git -C ~/workspace/recycling-api branch --contains 611ea61f` lists `release/1.19.0` |
| 2 | operator discards the unpushed master commit `558d8c6d` "chore(quality): gate config v2" instead of pushing it; recycling-api master gets v2 through the release/1.19.0 → master PR | `~/workspace/recycling-api-master` | `git -C ~/workspace/recycling-api-master log origin/master..master` prints nothing |
| 3 | in S6 item 6, mark recycling-api master as "v2 arrives with the next release merge" and stop running the runbook's `qg baseline` on it | `vault/plans/2026-10-20-1022-qg-s6-agent-hooks.rules.md` `## Branch cleanup runbook` | the runbook names the case in item "A branch whose code drifted from its committed baseline" below |
| 4 | decide gate change G1 (full shell-row output) | `lib/qg-driver.sh:37`, `lib/qg-driver.sh:49-54` | decision recorded in `vault/decisions/` |
| 5 | decide gate change G2 (tolerated drift versus `qg baseline`) | `lib/guard-baseline*.sh`, `bin/guard-baseline-growth.sh` | decision recorded in `vault/decisions/` |
| 6 | decide gate change G3 (lock wait message) | `lib/` guard-tree lock code | decision recorded in `vault/decisions/` |

Items 4 to 6 are improvements. None blocks closing S6.

## Do not touch

- `~/workspace/recycling-api` (main checkout, `release/1.19.0`): another session works there.
- `quality/baseline.tsv` on any recycling-api branch: release/1.19.0's is correct (21, 352, 83.7); master's is stale and is replaced by the release merge.
- Database `workspace_testing_q119` in the recycling-api `database` container: the fix branch's tests use it. Drop it after item 1 with `docker compose exec database dropdb -U root workspace_testing_q119`.

## Evidence

All values come from the same commit measured two ways: the v1 row command (from `f63fa818:quality/checks.tsv`) and `qg run push`. Baseline commit `25a4bc4d` reproduces the committed values 21 / 375 / 83.5 under the v1 commands.

| row | master baseline | v1 command on master | v2 on master | cause |
|---|---|---|---|---|
| indication-checks | 21 | 22 | 34 | +1: `docker/postgres/Dockerfile` used `postgres:16.14-bookworm`, not prod `postgis/postgis:16-3.4`. +12: master's v2 commit `558d8c6d` omitted the `tests/Quality/IndicationChecks/ParallelWorkersCappedCheck.php` change that release's v2 commit `2876c130` made, so the check read the driver column as the command and reported 12 rows without `nice -n` |
| duplication-clones | 392 | 396 | 396 | support-drafts code on master (`app/Services/Support/ReplayRunner.php` ×2, `SupportGuidanceVersion.php`, `SupportReplyExample.php`↔`SupportReplyOutcome.php`, `SupportChatReplyDraft.php`↔`SupportReplyJudge.php`) and `app/Http/Controllers/LocationRankController.php`; release removed the support clones in `8217e7ff` |
| insights-complexity | 83.5 | 83.1 | 83.1 | 70 new findings from dynamic screens, support drafts, observability and location rank code |

recycling-api `fix/quality-1.19-regressions` was measured with `qg run push --ref refs/heads/release/x`. The run covered every release row except `tests-failing`, `coverage`, `coverage-age-days` and `lazy-loads`. Every row equals or beats its baseline. The complexity score went from 83.3 to 83.8 against a baseline of 83.7. Commits: `5b84f843`, `ea37fb7f`, `41f94471`, `611ea61f`.

## Gate changes to decide

### G1 — a shell row keeps only its last 20 output lines

- Failure: indication-checks reported 34 findings, but `qg explain` and `qg last` showed 19 of them, and `qg run push --json` returned `findings: []`. The missing 15 were recoverable only by re-running the checks outside the gate.
- Cause: `GUARD_TAIL_LINES=20` in `lib/qg-driver.sh:37`; a `shell` row has no parser that fills `findings`.
- Change: keep the full output beside the 20-line tail (`qg-last/<id>/output-full.txt`), and have `qg explain` name that path when it cut lines.
- Verify: a shell row printing 40 lines leaves all 40 in `qg-last/<id>/output-full.txt`, and `qg explain <id>` names the file.

### G2 — tolerated drift cannot be baselined

- Failure: insights-complexity measured 83.1 against 83.5 with tolerance 0.5, so the push passed. `qg baseline` then wrote 83.1, and the push gate refused that lower floor even after an override. A branch can pass every push yet never refresh its baseline.
- Option (a): keep it. The ratchet is intended, and code must recover the value.
- Option (b): `qg baseline` keeps the old value of a row whose measurement is worse but within tolerance.
- Option (c): `qg baseline` prints which rows the push gate will refuse, and why.
- Recommendation: (c). It keeps the ratchet and replaces the surprise with a stated refusal before the commit.

### G3 — a held guard-tree lock reads as a broken environment

- Failure: a commit in a recycling-api worktree printed "could not run: guard-tree lock still held after 120 s" for all nine rows while another session committed. The same commit passed on retry.
- Change: name the lock holder (pid, repo, start time) and say "another commit is being measured; commit again when it ends".
- Verify: two concurrent `qg run commit` calls; the second prints the holder and the retry advice.

### Recorded, no change proposed

- `templates/claude-hooks/guard_bash.py` refuses an agent running a repo script whose text contains `git` (`quality/indication-checks.php`) and refuses running an extracted v1 `bin/guard.sh baseline`. `qg run push --only <id>` remains the agent's way to reproduce a row.

## Next command

```
git -C ~/workspace/recycling-api merge --no-ff fix/quality-1.19-regressions
```
Run it only when the other session in `~/workspace/recycling-api` has finished.

## Blockers

- Items 1 and 2 need the operator: item 1 writes the main checkout another session uses; item 2 discards a commit.
