---
id: 04-02
title: "post_edit.sh no longer resolves dependencies"
packages: [tool/agentctl]
tdd: strict
decisions: [D12, D27]
read: []
files:
  - tool/agentctl/hooks/post_edit.sh
  - tool/agentctl/lib/src/orchestrator/agent_settings.dart
tests:
  - file: tool/agentctl/test/edit_hook_test.dart
    cases:
      - "a package pubspec save runs nothing and says nothing (A8)"
      - "tool/agentctl/pubspec.yaml under AGENT_SELF_HOSTING runs nothing (A8)"
      - "a package .dart edit is still analyzed (A8)"
passes_at_red: ["a package .dart edit is still analyzed (A8)"]
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/edit_hook_test.dart test/deps_test.dart test/orchestrator_units_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): the post-edit hook stops resolving dependencies"
---
# 04-02 · post_edit.sh

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

Saving a pubspec does nothing any more; dependencies resolve only in the deps phase and the
run's own `pub get` (A8).

## Do

- `hooks/post_edit.sh`: delete `self_pubspec` and the pubspec `case` (through its `;;`/`esac`);
  rewrite the header comment without the dependency sentences. `.dart` analysis is unchanged.
- `agent_settings.dart`: the comment beside `allowedDomains: []` (about post_edit resolving
  through `agentctl deps`) says dependencies resolve in the orchestrator's deps phase and
  `pub get`; the 300 s timeout stays (D27).
- Test-writer: delete from `edit_hook_test.dart` the cases "resolves tool/agentctl/pubspec.yaml
  through deps under AGENT_SELF_HOSTING" and "ignores tool/agentctl/pubspec.yaml without
  AGENT_SELF_HOSTING", and from `deps_test.dart` the whole `post_edit.sh` group (its four cases);
  nothing else in either file.
- New cases join the `post_edit.sh` group of `edit_hook_test.dart` with its `post` helper: for
  `packages/demo/pubspec.yaml` and (self hosting) `tool/agentctl/pubspec.yaml` the `AGENT_BIN`
  args file is never written and stdout is empty; for `packages/demo/lib/x.dart` the stubbed
  `run.sh` is called.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change `lib/src/commands/deps.dart` or `agentctl deps`: the deps phase still uses it.
- Don't change the post-edit timeout or the test that pins it.
