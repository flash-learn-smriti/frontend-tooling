---
id: 04-04
title: "Briefs stop asking for pubspec changes"
packages: [tool/agentctl]
tdd: strict
decisions: [D13]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/red_phase.dart
  - tool/agentctl/lib/src/agents/domain/brief_fragments.dart
tests:
  - file: tool/agentctl/test/chain/presentation/phases/red_phase_test.dart
    cases:
      - "the test-writer's red brief asks for no pubspec change or version bump (A19)"
      - "the test-writer's red brief says the workflow applied deps: and version: and names test_dispute (A19)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/red_phase_test.dart"
forbid: ['\bprint\(', 'version bump', 'resolves dependencies for you']
commit: "feat(agentctl): briefs say dependencies and versions are the plan's"
---
# 04-04 · Briefs

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

No brief tells an agent to touch a pubspec, and every writer's ground rules say what to do about
a missing dependency (A19).

## Do

- `red_phase.dart`: delete the sentence "Apply the step's `pubspec.yaml` bullets (a dev dependency
  the tests need, the version bump)." from both branches of the test-writer's task.
- `brief_fragments.dart`: in `groundRules`, replace "Editing a `pubspec.yaml` resolves
  dependencies for you." with the pubspec guard note's sentence, word for word.
- Tests use the file's characterize case setup and `calls(runner, 'test-writer')`: both briefs
  (characterize 01-01, strict 01-02) lack `` `pubspec.yaml` bullets `` and `version bump`, and
  contain `Dependencies and versions are the plan's` and `test_dispute`. The existing
  `contains('pubspec.yaml')` assertions (:78, :81) still hold through the new sentence.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change the prompts under `prompts/`; 04-05 and 04-06 do.
- Don't change any other ground rule.
