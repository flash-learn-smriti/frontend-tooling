---
id: 01-05
title: "protected paths under the flag"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D8, D27, D29]
read: ["tool/agentctl/lib/src/protected_paths.dart", "tool/agentctl/lib/src/orchestrator/repo.dart", "tool/agentctl/lib/src/orchestrator/entry.dart"]
files:
  - tool/agentctl/lib/src/protected_paths.dart
  - tool/agentctl/lib/src/orchestrator/repo.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
tests:
  - file: tool/agentctl/test/self_hosting_paths_test.dart
    cases:
      - "isProtectedPath exempts tool/agentctl files only under the flag (A8)"
      - "isProtectedPath keeps tool/agentctl/analysis_options.yaml, tool/check_import_boundaries.sh and justfile protected under the flag (A8)"
      - "protectedChanges under the flag ignores a modified and an untracked file in tool/agentctl (A8)"
      - "protectedChanges under the flag reports tool/agentctl/analysis_options.yaml and a tool/setup file (A8)"
      - "run-chain reads the flag from HEAD before its startup protected check (A8)"
      - "(guard) protectedChanges without the flag reports a modified tool/agentctl file (A28)"
passes_at_red: ["(guard) protectedChanges without the flag reports a modified tool/agentctl file (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/self_hosting_paths_test.dart"]
forbid: []
commit: "feat(agentctl): tool/agentctl is unprotected under self hosting"
---
# 01-05 · protected paths under the flag

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

Under [[specs/edit_agentctl/notes/self_hosting|self hosting]] a change inside `tool/agentctl` is not a protected-path change; its analyzer config and everything else still are.

## Do

- `isProtectedPath(String path, {bool selfHosting = false})`: under the flag `tool/agentctl/**` is unprotected except `tool/agentctl/analysis_options.yaml`.
- `Repo.protectedChanges({bool selfHosting = false})`: same `git status` as today, then filter the entries in Dart with `isProtectedPath` (a git exclude pathspec would also hide `analysis_options.yaml`).
- `_runChain`: first thing, `final selfHosting = await selfHostingAtHead(ws, topic)`; pass it to the startup check and on to [[specs/edit_agentctl/notes/chain_run|ChainRun]] (field), whose `_requireProtected` passes it (one-line change in `run_chain.dart`).
- New `test/self_hosting_paths_test.dart` on a real temp git repo, as `test/repo_retry_test.dart` builds one.

## Don't

- Don't edit the `protectedPaths` list: `run.sh`'s copy is checked against it.
- Don't read the flag from the working tree at run time (D29).
