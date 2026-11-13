---
id: 01-07
title: "The identifier rule reads the shared bodies"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/identifier_rules.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/workflow_git_test.dart test/plan/domain/spec_notes_test.dart"
forbid: ['\bprint\(', '_leadingFrontmatter']
commit: "refactor(agentctl): the identifier rule reads the shared spec bodies"
---
# 01-07 · One bodies map

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/linked_note|LinkedNote]].

## Goal

The identifier rule and the note rules read a spec's prose through the same function, so there
is one definition of what a spec's bodies are.

## Do

- `lib/src/plan/domain/identifier_rules.dart`: delete the private `bodies` map and the
  `_leadingFrontmatter` regex, and call `specBodies(ws, plan)` instead; keep the `notes/`
  exemption, the backticked-identifier scan, the three-file threshold, the link test and the
  message exactly as they are.
- Leave every test case name in `test/workflow_git_test.dart` as it is: the rule's behaviour does
  not change.

## Don't

- Don't change what counts as a body: `specBodies` already strips the frontmatter of
  requirements.md and plan.md and takes each step's `body`.
- Don't touch the note rules or `format4_rules.dart` here.
