---
id: 01-19
title: "the launcher and the recipes"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D5, D7]
read: ["justfile", "tool/agentctl/lib/src/orchestrator/paths.dart", "tool/agentctl/lib/src/orchestrator/feature.dart"]
files:
  - tool/agentctl_trusted.sh
  - justfile
  - tool/agentctl/lib/src/orchestrator/feature.dart
tests:
  - file: tool/agentctl/test/launcher_test.dart
    cases:
      - "the launcher execs dart run of the worktree when the committed spec has no flag (A7, A28)"
      - "the launcher under the flag checks out the merge-base into the trusted dir and execs the compiled binary with AGENT_TRUSTED_ROOT (A7)"
      - "the launcher reuses the binary when its stamp matches the merge-base and moves a dirty root"
      - "the launcher parses the same tricky frontmatter lines as frontmatterFlag"
      - "the launcher exits 3 when fetching dev fails"
      - "feature-finish removes the trusted worktree"
verify: ["cd tool/agentctl && dart test test/launcher_test.dart test/feature_finish_test.dart"]
forbid: []
commit: "feat(tool): trusted launcher for self-hosted recipes"
---
# 01-19 · the launcher and the recipes

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

Every `TOPIC` recipe starts a [[specs/edit_agentctl/notes/self_hosting|self hosting]] feature's agentctl from its [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Do

- New `tool/agentctl_trusted.sh <topic> <args…>` (bash, `set -euo pipefail`; shifts `<topic>`, passes the rest): flag from `git show HEAD:docs/specs/<topic>/requirements.md` with `frontmatterFlag`'s rule; off → `exec dart run tool/agentctl/bin/agentctl.dart "$@"`.
- On: `git fetch origin dev` (fail → exit 3); `mb=$(git merge-base HEAD origin/dev)`; `git worktree prune`; `<state>/agentctl/<topic>/trusted` via `git worktree add --detach` or `checkout --force --detach $mb` + `git clean -fd`; `flutter pub get --enforce-lockfile` there; `dart compile exe … -o <state>/agentctl/<topic>/trusted-bin/agentctl` unless `agentctl.sha` is `$mb`; `AGENT_TRUSTED_ROOT=<dir> exec <bin> "$@"`.
- `justfile`: every recipe taking `TOPIC` (chain, feature-run, restack, gh-sync, publish-plan, progress, status, rollback, …) calls the launcher, the exit-75 and exit-3 re-runs too; `plan-check` and `agentctl-test` stay as they are (D7).
- `feature.dart` `featureFinish`: `git worktree remove --force` the trusted dir before deleting the state dir.
- New `test/launcher_test.dart`: temp repo with an `origin` and a `dev` branch, `XDG_STATE_HOME` in a temp dir, `PATH` stubs for `dart` and `flutter` that record arguments.

## Don't

- Don't put the launcher under `tool/agentctl/`: it must stay protected under the flag.
