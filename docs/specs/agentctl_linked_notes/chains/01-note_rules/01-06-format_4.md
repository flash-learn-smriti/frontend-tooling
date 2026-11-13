---
id: 01-06
title: "format 4 turns the note rules on"
packages: [tool/agentctl]
tdd: strict
decisions: [D1, D2, D11, D20]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/format4_rules.dart
  - tool/agentctl/lib/src/plan/domain/plan_rules.dart
stubs: |
  // lib/src/plan/domain/format4_rules.dart
  /// Everything `format: 4` adds: the notes hold the decisions and the
  /// acceptance examples, and no spec file copies their text.
  List<String> format4Issues(Workspace ws, Plan plan) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/format4_rules_test.dart
    cases:
      - "a format-4 plan reports a note whose kind is not one of the six (A12)"
      - "a format-4 plan reports a Decisions table row left in plan.md (A12)"
      - "a format-4 plan reports an inline acceptance bullet left in requirements.md (A12)"
      - "a format-4 plan reports a dangling note link and a copied line (A12)"
      - "a format-3 plan reports neither old form and no note issue, and still resolves its decision table (A13)"
      - "a format-4 plan still reports its version and Versions table issues (A13)"
passes_at_red:
  - "a format-3 plan reports neither old form and no note issue, and still resolves its decision table (A13)"
  - "a format-4 plan still reports its version and Versions table issues (A13)"
exemplar: tool/agentctl/test/plan/domain/format3_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/format4_rules_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): format 4 turns the note rules on"
---
# 01-06 · format 4

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/format_4|format 4]].

## Goal

`format: 4` in plan.md composes the note rules into `plan-check` and rejects the inline forms
they replace, while format 3 is judged exactly as before (A12, A13).

## Do

- `lib/src/plan/domain/format4_rules.dart`: `format4Issues` of the stubs. It reads the spec once
  with `specNotes` and `specBodies` and returns `noteIssues` + `noteIdIssues` + `noteLinkIssues`
  + `copiedLineIssues` + the two old-form issues, in that order.
- The old-form issues use the messages of the format 4 note: a line of plan.md matching the
  Decisions row regex (`^\|\s*\**(D\d+)\**\s*\|`) is reported with its id, and a line of
  requirements.md matching the acceptance bullet head (`^\s*[-*]\s*\**(A\d+)\**`) with its id;
  one issue per offending line.
- `lib/src/plan/domain/plan_rules.dart`: inside `planIssues`, after the existing
  `plan.format >= 3` block, add `if (plan.format >= 4) issues.addAll(format4Issues(ws, plan));`
  and nothing else.
- Add `plan4` to `test/_fixture.dart` beside `plan2`: plan.md with `format: 4` and a
  `## Decisions` list holding one link to `notes/d1_x.md`, and no table.
- Tests write `notes/d1_x.md` (`kind: decision`, `id: D1`, linked from `plan4`) so the fixture's
  steps resolve, then per case add the offending line: a note with `kind: decison`, a
  `| D7 | x | y |` row in plan.md, an `- **A1** — Given a thing, then another.` bullet in
  requirements.md, a `[[specs/topic/notes/missing]]` link, or a copied note line.
- Tests assert with `contains` on `planIssuesOf(f)`, keep one case on the fixture's untouched
  format-3 plan, and one on a format-4 plan whose step sets a `version:` with no Versions row.

## Don't

- Don't move any format-3 rule under the format-4 branch, and don't drop the format-3 `version:`
  and `deps:` rejection for format 2.
- Don't read the notes more than once per `format4Issues` call: each rule takes the lists.
