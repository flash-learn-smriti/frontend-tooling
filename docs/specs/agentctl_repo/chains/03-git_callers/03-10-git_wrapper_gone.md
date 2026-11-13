---
id: 03-10
title: "Delete the Git wrapper"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19]
read: []
files:
  - tool/agentctl/lib/src/git.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
  - tool/agentctl/lib/src/step_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/estimates_test.dart test/polish_test.dart test/red_gate_test.dart test/repo_retry_test.dart test/self_hosting_paths_test.dart"
forbid: ['\bprint\(', '\bGit\(ws', '\brepo\.git\.']
commit: "refactor(agentctl): delete the Git wrapper"
---
# 03-10 · Delete the Git wrapper

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

No `Git` class is left; `Repo` gets its git injected ([[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]]).

## Do

- Delete the `Git` class; `lib/src/git.dart` keeps only its `export` of the git entities.
- `Repo` takes `required GitRepositoryInterface git` (no default) and drops its `git` field; `StepContext` drops its `git` field.
- Every `Repo(` construction in `lib/` and `test/` passes `git:` (most already do since 03-01 to 03-04).
- Tests: `Git(f.ws).addedLines(...)` and `repo.git.dirty()` in `test/workflow_git_test.dart` become `GitRepository(...)`/`repo.gitRepository` calls with `.orThrow()`; a `Repo(f.ws)` inside an `expect(...)` (`estimates_test`, `self_hosting_paths_test`) gets `git:`. Only the receiver changes, never the matcher (D14).

## Don't

- Don't touch the raw `ws.git` calls D17 leaves (gate_cache, spec, trusted_root, native_assets, deps, docs_check, entry, `Workspace.discover`).
