---
type: session
project: vault-quality-gates
date: 2026-12-13
topic: qg-push-gate-opt-out
files_touched:
  - templates/claude-hooks/gated.py
  - templates/claude-hooks/guard_bash.py
  - tests/unit/qg-claude-hooks.bats
  - extend/init.sh
  - vault/architecture/guard-agent-hooks.md
decisions: []
tags: [session, claude-hooks, push-gate]
---

# qg-push-gate-opt-out

## Goal
Let agents push feature branches again from repos whose push rows have no vault-guard pre-push, through a per-repo operator switch that leaves every other push rule binding.

## Did
- Added `PUSH_GATE_KEY = 'vault-guard.pushGate'` to `templates/claude-hooks/gated.py`. `push_unguarded()` returns False when `git config --local --type=bool --get vault-guard.pushGate` prints `false`.
- Made `check_config()` in `templates/claude-hooks/guard_bash.py` raise `Unguarded` (binds in every repo) for any `git config` write or unset of the key, at any scope and in any case. Reads with `--get`, `get` or `--list` pass.
- Changed the `push_unguarded` deny step to name `git config vault-guard.pushGate off`. It used to name `qg hooks install`, which writes no pre-push since commit ddabd69.
- Added two tests to `tests/unit/qg-claude-hooks.bats`. The first covers an opted-out commit-gated repo and its worktree. The second covers agent writes of the key.
- Documented the switch in the hooks paragraph of the `quality/README.md` template in `extend/init.sh`, and in `vault/architecture/guard-agent-hooks.md`.
- The operator set `vault-guard.pushGate off` in `/home/kdabrow/workspace/app.givore.com`. Then `git -C /home/kdabrow/workspace/app.givore.com-tt-t6 push --dry-run origin HEAD` exited 0 through the live hook, and the same push to `HEAD:master` was denied.

## Learned
- Since ddabd69 `qg hooks install` never writes a pre-push. Every repo with push rows is therefore refused for agent pushes until the operator sets the switch.
- The branch, force, delete, mirror, `--no-verify`, `-o` and hotfix rules (`PushDeny`, `everywhere = False`) bind only in a gated repo. A repo with `core.hooksPath` set counts as gated. In a repo with no hooks at all, the switch removes the only push rule that binds.
- bats preprocesses test files when the run starts. Editing an assertion mid-run makes the live hook and the cached assertion disagree, which looks like a false failure.
- `~/.claude/settings.json` runs `templates/claude-hooks/guard-bash.sh` from this checkout, so a hook edit is live without a reinstall.

## Behaviors & rules
- repo opted out + push rows + no pre-push → feature-branch push allowed. Edge: a deploy-branch push stays denied in a gated repo.
- key unset, `on`, set only `--global`, or not a boolean → push with push rows and no pre-push is denied.
- agent writes or unsets `vault-guard.pushGate` with `git config`, at any scope → denied in every repo; edge: reads are allowed.
- worktree of an opted-out repo → allowed, because `--local` reads the common dir config.

## Next
- Operator opt-out pending (agents cannot set the key). Command to run: `for r in agent-control api.mistflare.studio creativevlc.com dashboard.givore.com digitally-core givore.com mistflare.studio recycling-api recycling_mobile_app vault-quality-gates; do git -C ~/workspace/$r config vault-guard.pushGate off; done`
- Commit not made: the changes sit uncommitted on `main` of vault-quality-gates, alongside unrelated in-progress driver edits.

## Refs
- [[../architecture/guard-agent-hooks]]
- [[2026-10-21-2330-qg-guard-scope]]
