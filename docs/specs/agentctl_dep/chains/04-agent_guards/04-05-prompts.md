---
id: 04-05
title: "Prompts lose the version bump"
packages: [tool/agentctl]
tdd: strict
decisions: [D13]
read: []
files:
  - tool/agentctl/prompts/implementer.md
  - tool/agentctl/prompts/test-writer.md
  - tool/agentctl/prompts/quality-reviewer.md
tests:
  - file: tool/agentctl/test/prompts_test.dart
    cases:
      - "the implementer prompt asks for no version bump (A19)"
      - "the test-writer prompt asks for no pubspec change and disputes a missing fuzz_support (A19)"
      - "the quality reviewer does not judge version bumps (A19)"
exemplar: tool/agentctl/test/chain/domain/chain_titles_test.dart
verify:
  - "cd tool/agentctl && dart test test/prompts_test.dart"
forbid: ['version bump']
commit: "feat(agentctl): prompts no longer ask for version bumps"
---
# 04-05 · Prompts

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

The implementer, test-writer and quality-reviewer prompts say nothing about bumping versions or
editing pubspecs (A19).

## Do

- `prompts/implementer.md` (**Implement**): drop "— the version bump if this is the chain's
  first step in that package"; the sentence ends after the gen command.
- `prompts/test-writer.md` (**Property cases**): replace the last sentence with "The step's
  `deps:` adds `fuzz_support` where its property cases need it; if the package lacks it, end with
  `test_dispute` naming it."
- `prompts/quality-reviewer.md` (**Conventions**): drop "version bumps, " from the list.
- `test/prompts_test.dart` (new) reads `File('prompts/<name>.md')` from the package directory:
  the implementer lacks `version bump`; the test-writer lacks `` `pubspec.yaml` bullets `` and
  `version bump` and contains `` `test_dispute` naming it ``; the quality reviewer lacks
  `version bumps`.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change `arbiter.md`; 04-06 does.
- Don't reword anything else in these prompts.
