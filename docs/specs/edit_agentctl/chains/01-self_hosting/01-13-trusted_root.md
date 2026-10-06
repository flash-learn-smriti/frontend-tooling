---
id: 01-13
title: "the trusted root"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D3, D5, D29]
read: ["tool/agentctl/lib/src/orchestrator/entry.dart", "tool/agentctl/lib/src/orchestrator/paths.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/trusted_root.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/orchestrator/paths.dart
stubs: |
  // tool/agentctl/lib/src/orchestrator/trusted_root.dart
  class RestartNeeded implements Exception { final String reason; }
  class TrustedRoot {
    final String dir;
    final String? ref;
    String read(String rel);
    static Future<TrustedRoot> resolve(Workspace ws, {required bool selfHosting, required Map<String, String> env});
  }
tests:
  - file: tool/agentctl/test/trusted_root_test.dart
    cases:
      - "(guard) resolve without the flag reads the worktree and needs no env (A28)"
      - "resolve under the flag accepts a clean AGENT_TRUSTED_ROOT at the merge-base of HEAD with origin/dev (A7)"
      - "resolve under the flag fails when AGENT_TRUSTED_ROOT is unset (A7)"
      - "resolve fails when AGENT_TRUSTED_ROOT is set but the committed flag is off (A7)"
      - "resolve under the flag asks for a restart when the root is at an older merge-base (A7)"
      - "read returns a file from the trusted root, not the worktree (A6)"
passes_at_red: ["(guard) resolve without the flag reads the worktree and needs no env (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/trusted_root_test.dart"]
forbid: []
commit: "feat(agentctl): resolve the trusted root"
---
# 01-13 · the trusted root

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

A [[specs/edit_agentctl/notes/self_hosting|self hosting]] run knows its [[specs/edit_agentctl/notes/trusted_root|trusted root]] and refuses to start without one.

## Do

- New `trusted_root.dart`: `TrustedRoot` with `dir`, `ref` (`null` without the flag, the merge-base sha with it), `read(rel)`, `static Future<TrustedRoot> resolve(Workspace ws, {required bool selfHosting, required Map<String, String> env})`.
- With the flag: `git merge-base HEAD origin/dev` vs `git -C <root> rev-parse HEAD`, and `git -C <root> status --porcelain` empty. Unset root → `GateError('a self-hosted run starts through just chain')`; a different commit → `RestartNeeded` (`_runChain` returns 75). Root set but flag off → `GateError`.
- `paths.dart`: `trustedDir` = `<state>/trusted`, `trustedBin` = `<state>/trusted-bin/agentctl`.
- `_runChain`: resolve right after the flag read (01-05), before the protected check; keep `root` for 01-14–01-16.

## Don't

- Don't fetch or create the worktree in Dart: the launcher prepares, Dart verifies (D5).
