---
id: 01-04
title: "Dangling note links and orphan notes"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D12, D13]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/note_link_rules.dart
stubs: |
  // lib/src/plan/domain/note_link_rules.dart
  /// Note links of the spec that resolve to no file, and behaviour or
  /// decision notes that nothing links.
  List<String> noteLinkIssues(
    Plan plan,
    List<LinkedNote> notes,
    Map<String, String> bodies,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/note_link_rules_test.dart
    cases:
      - "reports a link to a missing note in requirements.md, plan.md and a step body (A9)"
      - "reports nothing for a link whose note exists, with a heading or an alias (A9)"
      - "ignores a link to another spec's notes, a guide or the spec's own plan (A9)"
      - "reports a behaviour note requirements.md does not link (A10)"
      - "reports a decision note plan.md does not link, even when a step links it (A10)"
      - "reports nothing for an unlinked entity, component, rule or term note (A10)"
exemplar: tool/agentctl/test/plan/domain/versions_table_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/note_link_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): dangling note links and orphan notes"
---
# 01-04 · Links and orphans

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/note_ids|note ids]].

## Goal

Every note link of a spec resolves, and no behaviour or decision note sits unreferenced (A9,
A10).

## Do

- `lib/src/plan/domain/note_link_rules.dart`: `noteLinkIssues` of the stubs, with the dangling
  and the two orphan messages of the note ids note; the dangling issue is prefixed with the file
  it was found in and the orphan ones with `plan.dir`.
- Find the links with `linkedNotes(body, plan.topic)` from `spec_text.dart`, which already
  returns the spec's own note names in first-appearance order and ignores every other link; a
  name with no note of that `name` is dangling, reported once per file, in `bodies` order.
- Orphans: a note whose `kind` is `behaviour` must appear in the links of
  `bodies[plan.requirements]`, one whose `kind` is `decision` in those of
  `bodies['${plan.dir}/plan.md']`; a missing entry in `bodies` links nothing. Report them in the
  order `notes` arrives, after the dangling issues.
- Tests build the notes with `noteOf` and the bodies as a literal map keyed by
  `docs/specs/topic/requirements.md`, `docs/specs/topic/plan.md` and a step path; plans come
  from `planOf([])`.
- Link texts the tests use: `[[specs/topic/notes/missing]]`,
  `[[specs/topic/notes/a3_x#Facts]]`, `[[specs/topic/notes/a3_x\|A3 — x]]`,
  `[[specs/other/notes/a3_x]]`, `[[testing]]` and `[[specs/topic/plan|plan]]`.

## Don't

- Don't write a new wikilink regex: `linkedNotes` is the one the briefs use.
- Don't report an orphan entity, component, rule or term note — the identifier rule covers
  those, and a note may be written ahead of the step that needs it.
