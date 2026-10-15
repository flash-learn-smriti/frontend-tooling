---
id: 05-08
title: "agentctl.dart and briefs on the repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/orchestrator/briefs.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/launcher_test.dart test/guide_docs_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(', '(Budgets|LadderConfig|AgentctlConfig|ForbidRule)\.load\(', 'ConfigReader']
commit: "refactor(agentctl): commands and briefs on ConfigRepository"
---
# 05-08 · agentctl.dart and briefs on the repository

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] · [[specs/agentctl_filesys/notes/trusted_root|TrustedRoot]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

Every command reads config through one repository built once per run; no `lib/` caller of a `load(ws, read:)` shim is left.

## Do

- `agentctl.dart` `run`: `final root = _topicCommands.contains(command) ? await topicRoot(ws, arg(0, 'topic')) : null;` keeps `final String Function(String)? read = root?.read` for the two template `read:` arguments (gh-sync, publish-plan) — typed as a plain function, not `ConfigReader` — and builds `final config = ConfigRepository(p.join(root?.dir ?? ws.root, 'tool/agentctl/config.yaml'), files: ws.files);` — the lazy `retry` uses `config.budgets().orThrow().infraRetry`; every `AgentctlConfig.load(ws, read: agentctlRead)` becomes `config.board().orThrow()` and the three `AgentctlConfig.load(ws)` (feature-start, publish-milestone, estimates) a `ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files).board().orThrow()` (publish-milestone keeps its `'… not found — publish-milestone needs the board config'` throw on null).
- `briefs.dart`: `(budgets ?? ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files).budgets().orThrow()).lessonsMax`.
- After this step `grep -rnE '(Budgets|LadderConfig|AgentctlConfig|ForbidRule)\.load\(' tool/agentctl/lib` is empty.

## Don't

- Don't change which commands read the trusted root's config and which the worktree's: the `_topicCommands` set decides, as today.
