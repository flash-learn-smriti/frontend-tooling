---
tags:
  - spec-note
topic: orchestrator_v3
kind: term
---
# Human chain

A chain whose steps all carry `runner: human` in their frontmatter. `run-chain` refuses it ("chain NN is run by hand", A7) and `plan-check` rejects a chain that mixes runners (A8).

Why: agents can never write `tool/`, `.claude/`, `docs/`, `justfile` or the root `pubspec.yaml` (`protectedPaths` in `agent_settings.dart`, `pre_edit.sh`, the commit scope). Work there is planned the same way and done by you in an interactive Claude Code session.

How to run one (chains 01–04 of this feature):

1. `git switch -c feat-orchestrator_v3--NN origin/feat-orchestrator_v3` (after the previous chain PR is merged).
2. Per step, in order: write the listed tests, watch them fail, implement, run the step's `verify:`; commit with the step's `commit:` subject and trailers `Agent-Topic: orchestrator_v3`, `Agent-Chain: NN`, `Agent-Step: CC-SS`, `Agent-Phase: human`.
3. At the end of every goal: `just agentctl-test`, `just docs-check`, `just plan-check TOPIC=orchestrator_v3` all green (plus `just test` / `just lint` when a package under `packages/` changed).
4. Push, open a PR into `feat-orchestrator_v3` (not draft), merge it with a **merge commit**.
