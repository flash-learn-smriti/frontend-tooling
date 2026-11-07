---
id: 07-04
title: "inputHash lists through the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/gate_cache.dart
  - tool/agentctl/lib/src/gates/presentation/workspace_gate.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gate_cache_test.dart test/workspace_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the gate cache lists through the git port"
---
# 07-04 · inputHash lists through the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

The gate cache lists its inputs with `listFiles` (A10: `git ls-files failed: ` kept).

## Do

- `gate_cache.dart`: `inputHash(Workspace ws, GitRepositoryInterface git, String packageDir, …)` calls `await git.listFiles([packageDir, ...dependencyClosure(ws, packageDir), ..._sharedInputs]).orThrow()`; the filter and hash are unchanged.
- `workspace_gate.dart`: both `inputHash` calls pass its `git`.
- `test/gate_cache_test.dart`: its direct `inputHash` call passes `GitRepository(f.ws, InfraRetry(clock: const SystemClock()))` (or its existing repository).

## Don't

- Don't change the hashed set or its order.
