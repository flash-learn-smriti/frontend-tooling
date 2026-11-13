---
id: 06-03
title: "SecretSet and Repo require the environment"
packages: [tool/agentctl]
tdd: refactor
decisions: [D25]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/secrets.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/secrets_test.dart test/orchestrator/repo_test.dart test/orchestrator/fs_failures_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): secrets come from the passed environment"
---
# 06-03 · SecretSet and Repo require the environment

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

Secrets come only from the environment a caller passes (D25).

## Do

- `secrets.dart`: `SecretSet.load(..., {required Map<String, String> environment})`; drop `dart:io` and the "(default: the process's)" wording.
- `repo.dart`: `required this.environment`, `final Map<String, String> environment;`.
- Tests: every `Repo(` construction (about 15 in 13 files: `_fixture.dart`, `support/chain_run_harness.dart`, `orchestrator/repo_test.dart`, …) passes `environment: const {}`; the string literals in `test/core/layout/construction_rules_test.dart` stay.

## Don't

- Don't change which variables count as secrets.
