---
id: 04-03
title: "Which paths an amendment may edit"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
stubs: |
  // lib/src/plan/domain/amendment_rules.dart
  /// One issue per path in [paths] that is neither [disputed]'s file nor the
  /// file of a later step of [disputed]'s chain in [plan].
  List<String> amendmentPathIssues(
    Plan plan,
    Step disputed,
    Iterable<String> paths,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "edits of the disputed step and a later step of its chain have no issue (A6)"
      - "requirements.md, a note and plan.md are not step files of the chain (A6)"
      - "an earlier step of the chain is refused (A6)"
      - "a step of another chain is refused (A6)"
      - "a path of no step is refused (A6)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/amendment_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an amendment edits only the chain's later steps"
---
# 04-03 · Amendment paths

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

An amendment can only edit the disputed step and the steps after it in the same chain (A6).

## Do

- `lib/src/plan/domain/amendment_rules.dart`, a new file: `amendmentPathIssues` of the stubs.
  The allowed paths are the `path` of every step of `plan.chain(disputed.chain)` from
  `disputed`'s index in its `steps` on. Every other path gets the path issue of the amendment
  limits, with `<CC>` being the chain number padded to two digits.
- Tests build steps with `planStep` and the plan with `planOf` (`test/support/plan_builders.dart`):
  chain 1 holds 01-01, 01-02 and 01-03, chain 2 holds 02-01, and 01-02 is disputed. The other
  paths are `docs/specs/topic/requirements.md`, `docs/specs/topic/notes/x.md`,
  `docs/specs/topic/plan.md` and `docs/specs/topic/chains/01-a/01-09-a.md`.
- Compare whole issue lists with `equals`.

## Don't

- Don't read the workspace: the rule works on the parsed plan alone.
- Don't add the frontmatter, body or size rules here: steps 04-04 to 04-08 add them to this file.
