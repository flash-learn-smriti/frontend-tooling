---
id: 02-04
title: "The chain sub-issue's acceptance examples"
packages: [tool/agentctl]
tdd: strict
decisions: [D15, D22]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/chain_issue.dart
stubs: |
  // lib/src/feature/presentation/chain_issue.dart
  /// The chain's acceptance examples: the bodies of the behaviour notes its
  /// steps cite at format 4, the requirements.md bullets below it.
  String chainAcceptance(Workspace ws, Plan plan, Chain chain) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/feature/presentation/chain_acceptance_test.dart
    cases:
      - "holds the bodies of the behaviour notes the chain's steps cite at format 4 (A18)"
      - "holds the requirements.md bullets at format 3 (A18)"
      - "holds nothing at format 4 when no step of the chain cites an id (A18)"
exemplar: tool/agentctl/test/spec_frontmatter_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/feature/presentation/chain_acceptance_test.dart"
forbid: ['\bprint\(', '_acceptanceFor']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the chain issue holds the behaviour notes its steps cite"
---
# 02-04 · The chain issue

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]].

## Goal

A chain's GitHub sub-issue lists the acceptance examples its steps cite, from the notes at
format 4 and from the bullets below it (A18).

## Do

- `lib/src/feature/presentation/chain_issue.dart`: replace the private `_acceptanceFor` with the
  public `chainAcceptance` of the stubs and pass it as the template's `acceptance` value.
- At format 4 it is `noteSections(notesWithIds(specNotes(ws, plan), ids))`, and below it
  `acceptanceLines(ws.read(plan.requirements), ids)` as today, where `ids` is the union of
  `citedExamples(ws.read(step.path))` over the chain's steps, skipping a step whose file is
  missing.
- Tests build an in-memory workspace, take the chain's steps and their files from `planStep`
  and `writeStep` (`test/support/plan_builders.dart`), write the notes, and call
  `chainAcceptance` directly.
- Fixtures: at format 4 a step citing `(A3)` with an `a3_x` note, and one citing nothing; at
  format 3 a requirements.md holding two `- **A3** — …` bullets, of which the chain cites one.
  Every case writes requirements.md, so no read throws.

## Don't

- Don't change the `chain-issue` template or any other value it is rendered with.
- Don't read requirements.md at format 4: an inline bullet is rejected there.
