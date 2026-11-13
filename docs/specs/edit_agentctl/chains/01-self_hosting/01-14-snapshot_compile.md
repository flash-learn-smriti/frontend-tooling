---
id: 01-14
title: "snapshot and compile from the trusted root"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D3]
read: ["tool/agentctl/lib/src/orchestrator/entry.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/orchestrator/paths.dart
tests:
  - file: tool/agentctl/test/trusted_root_test.dart
    cases:
      - "snapshotTooling under the flag writes the trusted run.sh and pre_edit.sh, not HEAD's (A4)"
      - "(guard) snapshotTooling without the flag writes HEAD's run.sh (A4, A28)"
      - "snapshotTooling under the flag copies the trusted config.yaml into the bin dir (A31)"
      - "compileAgentctl under the flag reuses the launcher binary stamped with the root ref and ignores worktree edits (A5)"
      - "(guard) compileAgentctl without the flag recompiles on a worktree lib edit (A28)"
passes_at_red: ["(guard) snapshotTooling without the flag writes HEAD's run.sh (A4, A28)", "(guard) compileAgentctl without the flag recompiles on a worktree lib edit (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/trusted_root_test.dart"]
forbid: []
commit: "feat(agentctl): tooling snapshot and gate binary from the trusted root"
---
# 01-14 · snapshot and compile from the trusted root

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

Under [[specs/edit_agentctl/notes/self_hosting|self hosting]] the hooks, `run.sh`, the gate binary and the gates' config come from the [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Do

- `snapshotTooling(ws, paths, {TrustedRoot? root})`: with a flagged root read each file through `root.read`, else `git show HEAD:` as today; also write `root.read('tool/agentctl/config.yaml')` to `<binDir>/config.yaml` (mounted read-only in the gate sandbox).
- `compileAgentctl(ws, paths, {TrustedRoot? root})`: with a flagged root copy `trustedBin` to `agentctlBin` when its `.sha` equals `root.ref`, else compile `root.dir/tool/agentctl` with `cwd: root.dir`; without it as today. `probeContext` and existing callers keep compiling.
- Update the comments that stop being true: "HEAD is trusted …" (`entry.dart`), `toolingDir` (`paths.dart`).
- Tests use the recording shell (`test/_recording_shell.dart`) for `dart compile exe`.

## Don't

- Don't compile into the trusted root.
