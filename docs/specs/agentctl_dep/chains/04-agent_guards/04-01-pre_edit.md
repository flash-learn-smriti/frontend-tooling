---
id: 04-01
title: "pre_edit.sh denies every pubspec file"
packages: [tool/agentctl]
tdd: strict
version: 0.79.0
decisions: [D12, D14, D17]
read: []
files:
  - tool/agentctl/hooks/pre_edit.sh
tests:
  - file: tool/agentctl/test/edit_hook_test.dart
    cases:
      - "denies every writer role a package pubspec.yaml, saying dependencies and versions are the plan's (A7)"
      - "denies pubspec_overrides.yaml and pubspec.lock (A7)"
      - "denies tool/agentctl/pubspec.yaml under AGENT_SELF_HOSTING (A7)"
      - "still lets the test-writer write dart_test.yaml at red (A7)"
passes_at_red: ["still lets the test-writer write dart_test.yaml at red (A7)"]
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/edit_hook_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): agents can no longer edit a pubspec"
---
# 04-01 · pre_edit.sh

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

No agent role can write a `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`, and the
denial tells it what to do instead (A7).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.78.0` → `0.79.0` (this chain's only bump).
- `hooks/pre_edit.sh`: the first arm of the path `case` and its message exactly as the pubspec
  guard note says; drop `pubspec.lock` from the `packages/*|apps/*` arm; drop
  `packages/*/pubspec.yaml|apps/*/pubspec.yaml|tool/agentctl/pubspec.yaml` from the test-writer's
  red arm and its deny text ("tests, lib stubs and dart_test.yaml only"); update the header
  comment's test-writer line.
- Test-writer: delete the existing case "lets the test-writer write the pubspec at red under
  AGENT_SELF_HOSTING only" from `edit_hook_test.dart`; the new cases join the `pre_edit.sh`
  group and use its `edit`/`env` helpers.
- Roles in the first case: `test-writer` at `red`, `implementer`, `lint-fixer`, `fixer`, each
  exit 2 with `dependencies and versions are the plan's` on stderr; the second case
  `packages/demo/pubspec_overrides.yaml` and `pubspec.lock`.
- `tool/agentctl/pubspec.yaml`'s version must not change again in this chain.

## Don't

- Don't change `post_edit.sh` or `pre_bash.sh`; 04-02 and 04-03 do.
- Don't loosen any other deny.
