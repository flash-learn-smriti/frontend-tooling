---
title: Self hosting
aliases:
  - self hosting
  - self_hosting
  - trusted root
  - coverage floor
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_enforcement]]"
  - "[[workflow_gates]]"
  - "[[workflow_chain_run]]"
---
# Self hosting

A feature that changes the workflow's own code, `tool/agentctl`, runs with a flag that opens that one directory to its agents. The run then cannot trust `HEAD` for its tooling, so it executes a checkout no agent wrote, and the chain gate checks `tool/agentctl` as well. The rules a plan follows under the flag are in [[planning#Self hosting]]; this note says what the run does.

## The flag

`self_hosting: true` in the committed `requirements.md` frontmatter turns it on; absent or `false` is off, and nothing below applies. `just feature-start` with `SELF_HOSTING=1` writes it. Agents can never write `requirements.md`, so they cannot turn it on. The launcher, the orchestrator and the hooks all read the flag from the committed file, never from the worktree.

A host can also set `agentctl.self_hosting: true` in `tooling.yaml`, as `frontend-tooling` does for itself. There agentctl sits at `agentctl/`, so read `tool/agentctl` below as that path, and it may be the host's only tested package.

## What opens

Only `tool/agentctl` opens, for agent steps that name `packages: [tool/agentctl]`:

- Its agents may write it, except `tool/agentctl/analysis_options.yaml`. The rest of `tool/` and `analysis_options.yaml` under it stay read-only and checked ([[workflow_enforcement#Protected paths]]).
- `post_edit.sh` also analyzes its files, and `pre_edit.sh` allows the role's writes there.
- The orchestrator reads its pubspec like a package ([[workflow_dependencies]]) and runs `build_runner` in it when the pubspec lists it.
- `plan-check` accepts an agent step on it; without the flag it rejects one.

## Trusted root

The run executes the *trusted root*, never `HEAD`, for everything it runs: a detached worktree at `git merge-base HEAD origin/dev` under the topic's state dir. The orchestrator, gate binary, `run.sh`, hooks, `prompts/`, `templates/` (so phase commit messages cannot forge `Agent-Phase: human`) and `config.yaml`, including `forbid_global`, all come from it. Nothing an agent wrote reaches them until a human merged it into `dev`, so a raised `budgets:` has no effect before that either.

The launcher prepares the root, compiles the orchestrator there and starts it with `AGENT_TRUSTED_ROOT` set. The orchestrator only verifies it: it halts when the variable is set while the flag is off, or when the directory is not a git checkout. A root at an older merge-base than the run needs makes the run exit 75, and the launcher moves the root and starts again. If `dev` cannot be fetched the launcher exits 3, an infrastructure stop.

The snapshot the gate sandbox runs (`run.sh`, hooks) is taken from the trusted root, not from `HEAD` ([[workflow_enforcement]] has the rest of the trust boundary).

## Launcher and recipes

`tool/agentctl_trusted.sh <topic> <args>` is the launcher. It sits outside `tool/agentctl` so it stays protected. Without the flag it runs the worktree's own `agentctl`.

- `chain` runs `run-chain` through it and runs it once more when it exits 75 or 3.
- `feature-run` loops on 75 (a bounded number of times) and runs a chain once more on 3 inside the orchestrator.
- `restack`, `gh-sync`, `publish-plan`, `progress`, `status`, `rollback` and `feature-finish` go through it once, with no re-run. `feature-finish` removes the trusted root.
- `feature-start`, `plan-check` and `agentctl-test` run the worktree's own code on purpose.

## Chain gate

Under the flag the chain gate runs more when the chain changed `tool/agentctl` ([[workflow_gates#chain gate]]): `dart analyze --fatal-infos` there, then its whole test suite, and the coverage check in [[#Coverage floor]]. A red `tool/agentctl` goes to the chain-gate fixer; without the flag it halts with no fixer, since no agent may write it.

The platform tiers ([[workflow_gates#Platform tiers]]) run on a self-hosting chain only where the host opts in with `platforms:`; a host without it gets the single `chain-gate` tier, and a host with it also tests and builds `tool/agentctl`'s changes on its platform machines, with the same unreachable-host halt.

A step's `verify:` in `tool/agentctl` names test files (`dart test test/foo_test.dart` from `tool/agentctl`). A `dart test` or `flutter test` command with no `.dart` argument, and `just agentctl-test`, run the whole suite and `plan-check` rejects them. A package without a Flutter dependency runs with `dart test`, others with `flutter test`.

## Coverage floor

`feature-start` with `SELF_HOSTING=1` measures `tool/agentctl`'s line coverage and commits it as `coverage_floor:` in `requirements.md`. The chain gate runs the agentctl suite with coverage (`just agentctl-coverage` does the same by hand), reports the number as `agentctl_coverage` and fails below the floor minus a half point. Never lower `coverage_floor`.

## In the code

- `TrustedRoot`, `RestartNeeded` (`workspace/domain/trusted_root.dart`) and `tool/agentctl_trusted.sh` are the root and its launcher; `chainRestartCode` and `chainInfraCode` (`chain/domain/exit_codes.dart`) are the 75 and 3.
- `featureRun` (`feature/domain/stack.dart`) is the loop inside `feature-run`; the recipes are in the `justfile`.
- `isProtectedPath(selfHosting:)` is the opening; `snapshotTooling(root:)` (`gates/domain/gate_tooling.dart`) copies the tooling.
- `workspace_gate.dart` adds the `agentctl_coverage` check and the `--fatal-infos` run; `humanOnlyFailures` (`gates/domain/human_only_failures.dart`) is the halt without the flag.
- `_namesNoTestFile` (`plan/domain/step_size_rules.dart`) rejects a `verify:` that names no `.dart` file.

## Why

- A flag that lets the workflow rewrite its own tooling must not let a run trust what it just wrote: [[workflow_decisions#W58: The orchestrator runs only tooling from HEAD|W58]] is the rule, and the trusted root is how it holds when `HEAD` is not trusted.
- Design notes: self hosting, trusted root.
