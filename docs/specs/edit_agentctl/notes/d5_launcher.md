---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D5
---
# D5 · Launcher

`tool/agentctl_trusted.sh <topic> <args…>` (protected, outside `tool/agentctl`; `<topic>` is consumed, the rest passed on). Reads the flag from `git show HEAD:docs/specs/<topic>/requirements.md` with exactly `frontmatterFlag`'s rule; off → `exec dart run tool/agentctl/bin/agentctl.dart "$@"`. On: `git fetch origin dev` (failure → exit 3), merge-base, `git worktree prune`, a detached worktree at `<state>/agentctl/<topic>/trusted` (`checkout --force --detach` + `git clean -fd` to move it), `flutter pub get --enforce-lockfile`, `dart compile exe` into `<state>/agentctl/<topic>/trusted-bin/agentctl` unless its `.sha` matches, exec with `AGENT_TRUSTED_ROOT`. `feature-finish` removes the root with `git worktree remove --force` (A7). *(planner: name, layout, hardening)*
