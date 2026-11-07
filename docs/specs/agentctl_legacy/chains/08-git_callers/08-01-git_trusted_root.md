---
id: 08-01
title: "TrustedRoot.resolve uses the git port"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.8
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/trusted_root.dart
  - tool/agentctl/lib/src/chain/presentation/run/run_config.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/chain/presentation/run/preflight_restart_test.dart test/import_order_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the trusted root through the git port"
---
# 08-01 · TrustedRoot.resolve uses the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

The trusted root is checked with `mergeBase`, `head()` and `dirty()` (D12, A10).

## Do

- `trusted_root.dart`: `resolve(ws, {required GitFor gitFor, ...})`; `mergeBase('HEAD', 'origin/dev')` on `gitFor(ws)`; `head()` and `dirty()` on `gitFor(Workspace(dir, ws.shell, files: ws.files))`; delete `_git`.
- Errors keep their first lines: `no merge-base of HEAD with origin/dev:`, `AGENT_TRUSTED_ROOT <dir> is not a git checkout:`, `the trusted root <dir> is not clean:`, each followed by the Left's message (tailed as today) or, for dirt, the first ten dirty paths.
- `run_config.dart` and `entry.dart` pass `gitFor`.
- `test/trusted_root_test.dart`: its `resolve` helper passes `(w) => GitRepository(w, InfraRetry(clock: const SystemClock()))`.

## Don't

- Don't pin the trusted checkout's git dir (D12).
