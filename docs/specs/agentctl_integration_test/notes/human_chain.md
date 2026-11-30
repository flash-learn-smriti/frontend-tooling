---
tags:
  - spec-note
topic: agentctl_integration_test
kind: term
---
# human chain

Chains 01 and 06 change `tool/setup/`, `mise.toml`, `docs/` and `.claude/`, which no agent may write, so they are run by hand in an interactive session.

1. Chain 01 starts from `feat-agentctl_integration_test`: `git switch -c feat-agentctl_integration_test--01 origin/feat-agentctl_integration_test`. Chain 06 starts after chain 05's PR merged: `git switch -c feat-agentctl_integration_test--06 origin/feat-agentctl_integration_test`.
2. Per step, in order: run `just step-deps TOPIC=agentctl_integration_test STEP=<CC-SS>` first (it applies the step's `version:`; for the root `.` package it writes the bump and then refuses on its own root-pubspec guard, so commit that bump by hand as `build: <CC-SS> deps and version` with the trailers below), then make the changes the step lists, tests first where it has tests, and run its `verify:`; commit with the step's `commit:` subject and trailers `Agent-Topic: agentctl_integration_test`, `Agent-Chain: <CC>`, `Agent-Step: <CC-SS>`, `Agent-Phase: human`.
3. At the end: `just test`, `just lint`, `just format`, `just docs-check` and `just plan-check TOPIC=agentctl_integration_test` all green.
4. Push, open a PR into `feat-agentctl_integration_test` (not draft), merge it with a merge commit, then `just restack TOPIC=agentctl_integration_test`.
