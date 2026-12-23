---
type: architecture
project: vault-quality-gates
slug: qg-cli
status: current
tags: [quality, gates, contract, cli]
---

# The `qg` command: every subcommand, its exit codes and its `--json` shape

`bin/qg` is the command a person or an agent types. `bin/guard.sh` stays the engine the git hooks
call; `qg` reads the same committed configuration and explains it. File formats are in
`vault/architecture/guard-file-formats.md`. Drivers are in `vault/architecture/qg-driver-contract.md`.

## How a person or an agent reaches `qg`

- Type bare `qg` when it is on `PATH`. `qg doctor` warns when it is not and prints the link command:
  `ln -s <plugin>/bin/qg ~/.local/bin/qg`.
- Otherwise call `<plugin>/bin/qg` by absolute path. Every refusal ends with `(qg is <path>)`.

**Constraint: an agent may run only the read subcommands, plus what a live grant names.**
`templates/claude-hooks/guard_bash.py` checks a bare `qg`, or a path whose real path is the plugin's
`bin/qg`. It allows the subcommands in `QG_READS`, `hooks status` (`--user` included) and
`grant --status`, and denies every other one before it runs:

```
help -h --help list explain last drivers doctor run report verify config   + hooks status, grant --status
```

`bin/qg` refuses `override`, `init`, `migrate`, `baseline`, `accept`, `grant --agent`,
`grant --revoke`, `hooks install` and `hooks remove` with exit 2 when `CLAUDECODE` or `AI_AGENT` is
set. The two checks are independent: an agent outside a guarded Claude Code session still meets the
second. Both lift `baseline` and `override` while the operator's grant names them, and guard-bash
lifts a `hotfix/*` push target under a `hotfix` grant (`## The agent grant`).

## The agent grant

**An operator lets agents run named gate-changing actions until a time:**
`qg grant --agent [<duration>] <action,action>`, from a separate terminal. `lib/qg-grant.sh` holds
the rules; `bin/qg`, `lib/guard-override.sh` and `templates/claude-hooks/guard_bash.py` read them.

| action | what an agent may then run |
|---|---|
| `baseline` | `qg baseline`, which writes the file but no acceptance record, so a looser value stays refused |
| `override` | `qg override --reason "<why>"`, and the agent's `git commit` consumes that token |
| `push` | `qg override --reason "<why>" --push <sha>`, and the agent's `git push` consumes that token |
| `hotfix` | `git push` of a `refs/heads/hotfix/*` branch, which runs no push row; `pre-push` refuses it otherwise (`vault/architecture/guard-push-pass.md` `## The hotfix refusal`) |

- **Duration:** `30m`, `2h`, or a plain number of minutes. The default is 1 hour, or 30 minutes
  when the actions name `hotfix`; the maximum is 8 hours. A `hotfix` grant covers every gated repo
  on the machine for its life. A new grant replaces the old one. `qg grant --revoke` ends it now.
- **Issuing and revoking are human only.** `qg grant --agent` and `--revoke` pass only the check
  `QG_SKIP_REASON` passes (`vault/architecture/guard-commit-gate.md`, `## The override`). A `!`
  command in Claude Code inherits `CLAUDECODE` and is refused, so the operator issues the grant in a
  separate terminal. While the grant is live, a `!` command is treated as an agent and is covered by it.
- **The file:** `<git-common-dir of the plugin checkout>/qg-grant`, beside `qg-tool-path`, which the
  agent guards deny writing. One line: `v1`, issued epoch, expiry epoch, actions, user, tab-separated.
- **No grant:** the file is absent, not a regular file, not owned by this user, writable by group or
  others, malformed, issued in the future, expired, longer than 8 hours, or names an unknown action.
  Every one of these refuses the agent exactly as without a grant.
- **Logging:** each granted use appends `agent grant (<action>, until <time>): <what>` to the repo's
  `<git-common-dir>/guard-bypass.log`, and the next `pre-push` prints it.
- **Never granted:** `qg grant` itself, `accept`, `init`, `migrate`, `hooks install` and
  `hooks remove` (`--user` included), and force or mirror pushes.
  The push gate rows and the baseline-loosening check still run on every push.
- **`qg grant --status`** prints `grant: <actions> until <time> (<N> minutes left)` or `no grant`,
  exit 0. Anyone may run it.

## Rules every subcommand follows

- `--json` may appear anywhere on the line. `last`, `config` and `override` ignore it.
- Every subcommand except `help` and the `hooks` forms with `--user` runs from inside a git
  repository and exits 2 otherwise.
- `qg` starts from the clean environment in `vault/architecture/guard-environment.md`, so no
  inherited variable, function or `PATH` entry steers it or the engine. Linux only.
- `list`, `explain` and `drivers` read the configuration committed at `HEAD`, never the working tree.
- An unknown subcommand prints the help on stderr and exits 2.

## Subcommands

| subcommand | purpose | exit codes | agent |
|---|---|---|---|
| `qg help [<command>]` | the overview, or one subcommand's options | 0 | yes |
| `qg list [--on commit\|push\|baseline]` | every row: id, driver, gate, when it runs, why | 0; 2 when `HEAD` has no loadable `quality/checks.tsv`, or `--on` names another event | yes |
| `qg list --on push --ref <ref> [--rev <rev>]` | the push rows that run when `<ref>` is pushed, selected by `qg_row_runs_on` as `guard.sh release` selects them, from `quality/checks.tsv` at `<rev>` (default `HEAD`); a v1 file resolves through `guard_release_pattern` at `<rev>`. `--ref` with another `--on` is refused. agent-control's `check-config --online` probes it | 0, also when no row runs; 2 when `<rev>` is no commit or has no loadable `quality/checks.tsv` | yes |
| `qg run commit [--only id,id]` | the commit gate on what is staged now, without committing | 0 pass, 1 a row is worse, 2 the gate configuration could not be read; a row that could not run is a warning (`vault/architecture/guard-commit-unmeasured.md`) | yes |
| `qg run push [--ref refs/heads/<b>] [--only id,id]` | the push gate on `HEAD` for that ref, without pushing; no `--ref` runs every push row; with `--ref` and no `--only`, a pass is recorded for `git push` (`vault/architecture/guard-push-pass.md`) | 0 pass, 1 a row is worse, 2 a row could not be measured | yes |
| `qg explain <id>` | one row: why, when, driver, limit, last result and output, how to reproduce and pass | 0; 2 for no id or an unknown id | yes |
| `qg last` | the last refusal, in full, from `<git-common-dir>/qg-last/REFUSAL.txt` | 0, also when none is recorded | yes |
| `qg drivers [<name>]` | the drivers this repo can use, or one driver's `describe` and `explain` | 0; 2 for an unknown name | yes |
| `qg doctor [--ci]` | checks the setup; `--ci` is the mode for a CI runner | 0 healthy (warnings allowed), 1 something is broken, 2 `--ci` with another option | yes |
| `qg config get <key>` | a gate key as committed: `quality/config`, else `VAULT.md` | 0 and the value; 1 when unset; 2 on bad usage | yes |
| `qg override --reason "<why>" [--push <sha>]` | lets the next commit of what is staged now, or the push of `<sha>`, through once within 10 minutes | 0 token written; 1 no terminal, nothing staged (commit token), or a bad `--push` sha; 2 no reason or an agent | with a grant naming `override`, or `push` for `--push` |
| `qg grant --agent [<duration>] <action,action>`, `qg grant --revoke`, `qg grant --status` | issues, ends or shows the agent grant (`## The agent grant`) | 0; 2 on a bad duration or action, without a terminal, or for an agent | `--status` only |
| `qg init --profile docs\|php\|nuxt\|flutter\|hugo [--force]` | writes `quality/checks.tsv`, `rules.tsv`, `baseline.tsv` and `config` from `templates/init/<profile>.tsv`. `config` protects the five gate files by exact path, plus every tracked `.doc-lint` for docs, which also gets `guard_doc_lint`. An existing `config` is kept, with a warning naming what it lacks. Next: `qg hooks install`, commit, `qg doctor` | 0; 2 on a bad profile or an existing `checks.tsv` without `--force` | no |
| `qg migrate [--draft]` | rewrites a v1 `checks.tsv` as v2 and writes `quality/config` from the `VAULT.md` keys | 1 without `--draft`, listing rows with no why; 0 with `--draft`; 2 when there is nothing to migrate | no |
| `qg hooks`, `qg hooks status [--user [--config-dir <dir>]...]` | what is installed (`vault/architecture/guard-agent-hooks.md`) | 0 | yes |
| `qg hooks install [--claude [--user [--config-dir <dir>]...]]`, `qg hooks remove [--claude [--user ...]]` | installs or removes the git hooks or the guard entries (`vault/architecture/guard-agent-hooks.md`) | 0; 2 from a linked worktree (`--user`) or on invalid settings JSON | no |
| `qg report`, `qg verify <range>` | pass through to `guard.sh report` and `guard.sh verify` | from `guard.sh` | yes |
| `qg baseline [--skip <regex> \| --only <id,id>] [--reason "<why>"]`, `qg accept <id> --reason "<why>"` | pass through to `guard.sh baseline` and `guard.sh accept`; `baseline` at a terminal also accepts the file it wrote (`vault/architecture/guard-baseline-accept.md`) | from `guard.sh` | `baseline` with a grant naming it; `accept` never |

**`qg run push` with no `--ref`** prints the refusal under the heading `the push gate failed (run by
hand, every push row)` and skips the accept-limit check, which binds a named ref only. `qg run
commit` writes no pass record, so a later `git commit` runs the gate again.

**`qg override` details** (token binding, lifetime, the `QG_SKIP_REASON` alternative) are in
`vault/architecture/guard-commit-gate.md`.

**`qg migrate --draft`** copies the v1 file to `quality/checks.v1.tsv.bak` and writes each `why` as a
`TODO` sentence. The gate refuses to commit a `TODO` why. `qg init` and `qg migrate` never commit:
the commit that changes the gate configuration is a human's, made after `qg override`.

## `--json` shapes

**`qg list --json`**

```json
{"rows": [{"id": "", "on": "", "kind": "", "driver": "", "gate": "", "direction": "", "threshold": "", "why": ""}]}
```

**`qg run commit|push --json`**

```json
{"verdict": "pass|fail|error", "exit": 0, "rows": [{"id": "", "status": "", "value": "", "reference": "", "detail": "", "result": {}}]}
```

`verdict` follows `exit`: 0 `pass`, 1 `fail`, anything else `error`. `status` is one of `ok`,
`worse`, `warn`, `recorded`, `unmeasurable`, `skipped` or `absent`. `value` and `reference` are `-`
when there is none. `result` is the row's `qg.result/1` from `qg-last/<id>/result.json`, or `null`.
A `qg run commit` whose row could not run prints `verdict: pass` and that row as `unmeasurable`.

`rows` is read from `<git-common-dir>/qg-last/RESULTS.txt`, which `qg run` empties before the engine
starts. When the engine exits before it measures, such as a `checks.tsv` that does not load or a ref
no row runs on, `rows` is empty and `exit` carries the outcome.

**`qg explain <id> --json`**

| field | holds |
|---|---|
| `id`, `why`, `on`, `driver`, `gate` | the row's cells |
| `runs_on` | `on` in words, such as `every commit; pushes to refs/heads/release/*` |
| `driver_summary` | the driver's `describe` summary |
| `limit` | the limit in words, with the baseline value for a `kind: repo` row |
| `command` | the command of a `shell` row; `null` for any other driver |
| `last_result` | the last `qg.result/1`, or `null` |
| `last_status_line` | the row's last `id\|value\|reference\|status\|detail` line, or an empty string |
| `last_output` | the last 20 lines of the row's output |
| `reproduce` | `qg run commit --only <id>`, or `qg run push --only <id>` for a row with no `commit` token |
| `driver_explain` | the driver's `explain` text |

For a built-in check id, such as `gate-config-changed`, `qg explain` prints the id and its why;
under `--json` it prints `{"id", "why", "builtin": true}`.

**`qg drivers --json`**

```json
{"drivers": [{"name": "", "summary": "", "requires": [], "needs_tree": true, "source": "built-in"}]}
```

A repo driver is listed from `HEAD:quality/drivers/` as `{"name", "summary", "source": "repo"}`.
`qg drivers <name> --json` prints that driver's `describe` object.

**`qg doctor --json`**

```json
{"fails": 0, "warnings": 0, "checks": [{"level": "ok|warn|fail", "text": ""}]}
```

`qg doctor` checks `jq`, `python3`, `git` and `flock`; that `HEAD:quality/checks.tsv` loads; the
key source; and that `qg` is on `PATH`. It fails when an installed git hook differs from its
template or `core.hooksPath` is set, naming `qg hooks install`. It fails when
`$HOME/.claude/settings.json` lacks the three guard entries, or `~/.claude-factory` exists and its
settings lack them. It also fails when the machine tool-path file is absent or holds a bad entry.
Both name `qg hooks install --claude --user`. It warns once per guard entry left in the repo's own
`.claude/settings.json`. It also checks each driver's `describe`, `explain` and `requires`, and
that each `push:<glob>` matches a branch.

**`qg doctor --ci [--json]`** is for a CI runner, which runs no git hook and no agent and starts
`qg` by path. It leaves out the git hooks, `core.hooksPath`, both Claude Code settings checks and
`qg` on `PATH`, and runs every other check. Its last line names the mode and what it left out; the
`--json` object keeps its shape. A workflow calls it after it writes the tool-path file.

**`qg doctor --all-branches [--json]`** finds the branches that still carry an old gate config. It
reads every `refs/heads/*` and `refs/remotes/*/*` ref except symbolic ones, through one
`git cat-file --batch`. It lists each ref whose `quality/checks.tsv` is v1, has an unrecognised
header, or is v2 without `quality/config`. It never fetches and never writes.

| label | when | exit |
|---|---|---|
| `worktree` | the branch is checked out in any worktree, the main one included | 1 |
| `upstream` | a remote-tracking ref, or a branch whose upstream ref exists locally (for `remote = .`, the local branch) | 1 |
| `stale` | any other listed branch | 0 when every listed ref is stale |

Labels apply in that order, so a ref gets one line. The source is the v2 ref holding
`quality/config` with the newest tip committer date; with none, the doctor prints `no v2 source`.
Under `--json` it prints this object, with the same exit code:

```json
{"source": "<sha>|null", "refs": [{"ref": "", "sha": "", "state": "worktree|upstream|stale", "version": "v1|v2|unknown", "config": false}]}
```
