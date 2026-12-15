---
type: handoff
project: vault-quality-gates
slug: mutation-diff-operator-rows
date: 2026-12-13
status: open
continues: mutation-diff-gate
tags: [handoff, mutation]
---

# mutation-diff-operator-rows — handoff

The operator adds the `quality/checks.tsv` rows below; the guard-bash hook refuses an agent write to
`quality/checks.tsv` and to every `guard_protected_paths` entry. Plan:
`vault/plans/2026-12-13-1500-mutation-diff-gate.md`. Driver contract:
`vault/architecture/qg-mutation-diff.md`.

Each row is one line, fields joined by a TAB. Append it to the named file, then commit it with
`QG_SKIP_REASON="mutation-diff row"`. Rows with floor `TBD` wait for that repo's first nightly
score, read from `~/agent-factory/nightly/<repo>/<stamp>/qg/mutation/result.json` (`.metric`): the
floor is that score minus 1, rounded down.

## Left to do

| item | repo and file | action | verify | status |
|---|---|---|---|---|
| R-1 | `/home/kdabrow/workspace/recycling-api-worktrees/mutation-diff/quality/checks.tsv` (branch `chore/mutation-diff`) | append row R-1; add `infection.diff.json5`, already committed (fadb6274), to `guard_protected_paths` in `quality/config` | `qg run push --only mutation-diff` with one changed `app/` line prints a score | open |
| R-2 | `/home/kdabrow/workspace/worktrees/app.givore.com-mutation-diff/quality/checks.tsv` (branch `chore/mutation-diff`) | append row R-2 | as R-1 with one changed `utils/` line | open |
| R-3 | `/home/kdabrow/workspace/dashboard-worktrees/mutation-testing/quality/checks.tsv` (branch `chore/mutation-testing`) | append rows R-3a and R-3b; set the R-3b floor after the first nightly | `qg run baseline --only mutation` writes a score | open |
| R-4 | `/home/kdabrow/workspace/mistflare.studio-worktrees/mutation-testing/quality/checks.tsv` (branch `chore/mutation-testing`) | replace the `mutation … absent` row with R-4a; append R-4b; set the R-4b floor after the first nightly | as R-3 | open |
| R-5 | `/home/kdabrow/workspace/recycling_mobile_app/quality/checks.tsv` on the branch the factory builds from (`release/1.18.0` today) | append row R-5; never merge the release branch into master | as R-1 with one changed `lib/` line | blocked: floor waits on the first nightly |

## Rows

R-1, recycling-api, floor 98:

```
mutation-diff	push:!(refs/heads/hotfix/*)	diff	infection	runner=quality/bin/in-server.sh diff=yes exclude=^app/(Http/Docs|Providers)/|^app/Console/Kernel\.php$ summary=storage/infection/diff-summary.json log=storage/infection/diff.json bin=env -- XDEBUG_MODE=off vendor/bin/infection --configuration=infection.diff.json5 --threads=4 --coverage=storage/coverage --skip-initial-tests	up	98	refuse	The mutants on the lines a release changed must score at least 98, one point under the last whole-repo score.
```

R-2, app.givore.com, floor 73. `include` mirrors the coverage scope of `vitest.config.ts`:

```
mutation-diff	push:!(refs/heads/hotfix/*)	diff	stryker	runner=quality/bin/in-node.sh diff=yes include=^(composables|api|utils|components|middleware)/.*\.(ts|vue)$	up	73	refuse	The mutants on the lines a release changed must score at least 73, one point under the last whole-repo score.
```

R-3a and R-3b, dashboard.givore.com. `.vue` is left out: its vitest config has no Vue plugin.

```
mutation	baseline	repo	stryker	runner=quality/bin/in-node.sh	up	1	refuse	The Stryker mutation score may not drop more than one point below its baseline.
mutation-diff	push:!(refs/heads/hotfix/*)	diff	stryker	runner=quality/bin/in-node.sh diff=yes include=^app/.*\.ts$	up	TBD	refuse	The mutants on the lines a release changed must score at least the floor, one point under the last whole-repo score.
```

R-4a and R-4b, mistflare.studio, the same as R-3 with its own trigger. The row and
`stryker.config.json` leave out `app/utils/legalDocument.ts` and `app/api/index.ts`. Stryker rewrites
the literal inside their `import.meta.glob(...)`, and Vite then fails to parse them, which crashes
the whole run. The row restates the test-file exclusion because its `exclude=` replaces the driver
default.

```
mutation	baseline	repo	stryker	runner=quality/bin/in-node.sh	up	1	refuse	The Stryker mutation score may not drop more than one point below its baseline.
mutation-diff	push:refs/*	diff	stryker	runner=quality/bin/in-node.sh diff=yes include=^app/.*\.ts$ exclude=(\.spec|\.test)\.ts$|\.d\.ts$|^app/utils/legalDocument\.ts$|^app/api/index\.ts$	up	TBD	refuse	The mutants on the lines a release changed must score at least the floor, one point under the last whole-repo score.
```

R-5, recycling_mobile_app:

```
mutation-diff	push:!(refs/heads/hotfix/*)	diff	mutation-test	diff=yes rules=mutation_test.xml builtin=yes	up	TBD	refuse	The mutants on the lines a release changed must score at least the floor, one point under the last whole-repo score.
```

## Failure modes

- A Stryker `mutation-diff` run repeats the whole-suite coverage run before it mutates: 7 min 17 s on
  dashboard.givore.com. Each dashboard build gains at least that much.
- `stryker.config.json` sets `dryRunTimeoutMinutes: 30` in dashboard.givore.com and
  mistflare.studio; the 5-minute default fails the first run with `Initial test run timed out`.
- Rollback for any row: delete its line from `quality/checks.tsv` and commit with
  `QG_SKIP_REASON`.
