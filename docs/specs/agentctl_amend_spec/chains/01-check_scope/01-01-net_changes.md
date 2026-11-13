---
id: 01-01
title: "The check gate judges what the step's agents changed, net of the step base"
packages: [tool/agentctl]
tdd: strict
version: 0.84.0
decisions: [D22]
read: []
files:
  - tool/agentctl/lib/src/step_context.dart
stubs: |
  // lib/src/step_context.dart — not a tdd-stub: `agentChanges` keeps its
  // signature and returns net changes.
tests:
  - file: tool/agentctl/test/step_context_test.dart
    cases:
      - "a file an agent commit changed and a later agent commit restored is no agent change (A20)"
      - "a file an agent changed and a human commit restored is no agent change (A20)"
      - "a file an agent added and later deleted is no agent change (A20)"
      - "a path's status is its status against the step base (A20)"
      - "a file only a human or a deps commit changed is no agent change (A20)"
      - "uncommitted and untracked package files are agent changes, sandbox placeholders are not (A20)"
passes_at_red:
  - "a file only a human or a deps commit changed is no agent change (A20)"
  - "uncommitted and untracked package files are agent changes, sandbox placeholders are not (A20)"
exemplar: tool/agentctl/test/commands/green_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/step_context_test.dart test/check_gate_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "fix(agentctl): the check gate judges the step's net change"
---
# 01-01 · Net changes

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/agent_changes|agent changes]].

## Goal

A file an agent changed and then put back no longer keeps `outside_files` red for the rest of
the step: the check gate judges where the step's agents left the tree, not every file they ever
touched (A20).

## Do

- `step_context.dart`, `agentChanges`: the result is the entries of
  `changesSince(await base())` whose path the step's agents touched, minus protected and
  gate-ignored paths as today. A path is touched when a step commit that is neither `human` nor
  `deps` changed it (`changesIn`), or `trackedChanges` or the filtered `untracked` hold it.
- Rewrite the method's comment to say both: touched by an agent, and changed against the base.
- `test/step_context_test.dart`, a new file over `MemoryFileStore` and
  `MockGitRepositoryInterface`, as the exemplar sets them up. `trailerCommits` answers newest
  first, `out(['rev-parse', '<sha>^'])` answers the base, and `changesSince(base)` the net change.
- The status case: an agent commit adds `packages/demo/lib/a.dart` and a later one modifies it;
  the result is `A packages/demo/lib/a.dart`.

## Don't

- Don't change `base()`, `trailerBase()` or `touchedTests()`.
- Don't drop the untracked filter: an untracked file outside `packages/`, `apps/` (and
  `tool/agentctl/` under self hosting) is still a sandbox placeholder.
