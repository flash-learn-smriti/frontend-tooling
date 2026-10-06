---
id: 01-08
title: "edit and post-edit hooks under the flag"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D8, D18, D27]
read: ["tool/agentctl/hooks/pre_edit.sh", "tool/agentctl/hooks/post_edit.sh", "tool/agentctl/test/read_hooks_test.dart"]
files:
  - tool/agentctl/hooks/pre_edit.sh
  - tool/agentctl/hooks/post_edit.sh
tests:
  - file: tool/agentctl/test/edit_hook_test.dart
    cases:
      - "pre_edit allows tool/agentctl/lib/x.dart under AGENT_SELF_HOSTING with AGENT_PACKAGES=tool/agentctl (A11)"
      - "pre_edit denies tool/agentctl/analysis_options.yaml, tool/setup/x.sh and justfile under AGENT_SELF_HOSTING (A11)"
      - "pre_edit denies tool/agentctl/lib/x.dart without AGENT_SELF_HOSTING (A11, A28)"
      - "pre_edit lets the implementer edit a test file when AGENT_TDD is refactor (A24)"
      - "pre_edit denies the implementer a test file otherwise"
      - "post_edit resolves tool/agentctl/pubspec.yaml through deps under AGENT_SELF_HOSTING (A15)"
passes_at_red: ["pre_edit denies tool/agentctl/lib/x.dart without AGENT_SELF_HOSTING (A11, A28)", "pre_edit denies the implementer a test file otherwise"]
exemplar: tool/agentctl/test/read_hooks_test.dart
verify: ["cd tool/agentctl && dart test test/edit_hook_test.dart test/read_hooks_test.dart"]
forbid: []
commit: "feat(agentctl): hooks honour self hosting and refactor"
---
# 01-08 · edit and post-edit hooks under the flag

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]] · [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

## Goal

The edit hooks let a [[specs/edit_agentctl/notes/self_hosting|self hosting]] agent work in `tool/agentctl`, and a [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]] implementer move tests.

## Do

- `pre_edit.sh`: keep the `*/analysis_options.yaml`, env, docs and `.dart_tool` denies **before** a new `tool/agentctl/*` arm that, when `AGENT_SELF_HOSTING=1`, falls through to the package checks; the `tool/*` deny follows. The test-writer's red allowlist takes `tool/agentctl/pubspec.yaml` then.
- `pre_edit.sh` implementer branch: no test deny when `AGENT_TDD=refactor`.
- `post_edit.sh`: `tool/agentctl/pubspec.yaml` joins the deps branch and `tool/agentctl/*` the analyze branch when `AGENT_SELF_HOSTING=1`.
- New `test/edit_hook_test.dart`: feed hook JSON on stdin as `test/read_hooks_test.dart` does; stub `AGENT_BIN` with a script that records its arguments.

## Don't

- Don't loosen anything when `AGENT_SELF_HOSTING` is unset.
- Don't let `docs/specs/*` through for any role.
