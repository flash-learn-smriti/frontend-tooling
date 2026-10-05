---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: tokens
priority: P1
depends_on: []
---
# 11. A harness kit in the test-writer's brief, and lessons that are scoped and capped

Read `README.md` in this folder first, then `docs/workflow/workflow_reporting_and_docs.md`
("Lessons log") and `docs/guides/testing.md`.

## What

1. Each step names one existing test as an **exemplar**; the brief inlines it.
2. The recurring test-harness knowledge moves from the lessons log into one curated guide
   section that every test-writer brief inlines.
3. Lessons get a tag, and a brief carries only the newest few that match the step.
4. Rules that keep being broken can become global `forbid` patterns.

## Why

- Red at rung 1 averages 476k to 525k tokens per run, more than green. The test-writer's
  prompt tells it to go and find "one existing test next to where yours go" and copy its
  harness: exploration turns, each re-sending the whole context.
- `docs/lessons/test-writer.md` is about 16 KB (4k tokens). `stepContext` puts the whole file
  in every test-writer brief, so it is re-sent on every turn: roughly 120k tokens of a
  30-turn run.
- It does not work. The same mistakes recur after the lesson is recorded: mocktail fallbacks
  (three chains), ink splash against `hasRunningAnimations` (four steps), the window drag
  double-tap timer (two chains), hard-coded layout values (five chains).
- About 17 of the 35 test-writer lessons are facts about the Flutter test harness, not
  judgement. Facts belong in a guide, once.

## How it works

### Exemplar

- New optional step field `exemplar:` (one repository path to an existing `*_test.dart`).
- `stepIssues` (`plan_check.dart`): the file exists, is a test file, and is at most 200 lines
  (the planner picks a short one).
- `stepContext` (`briefs.dart`): for the `test-writer` role only, a section
  "Exemplar test (copy its harness, not its cases)" with the file fenced.
- `prompts/test-writer.md` "Read first", item 2: "Your brief inlines an exemplar test when the
  step names one; only look for another if it doesn't."
- `.claude/skills/plan-feature/SKILL.md` and `.claude/agents/plan-critic.md`: every `strict`
  and `behaviour` step in a package that already has tests names an exemplar of the same kind
  (bloc test for a bloc step, widget test for a UI step).
- `briefTokens` already measures the implementer brief; add the exemplar's length to the
  test-writer brief check with the same budget.

### Harness section

- Add `## Harness pitfalls` to `docs/guides/testing.md`: at most 60 lines, one bullet per
  rule, written from the harness entries of `docs/lessons/test-writer.md` (fallback values in
  `flutter_test_config.dart`, theme extensions, localization delegates, GetIt registration,
  pump counts versus `pumpAndSettle`, tap ink animations and `hasRunningAnimations`, gesture
  timers, teardown order, finders that match more than one widget).
- Delete the lessons that the section now covers from the lessons file.
- `stepContext`: for the `test-writer` role and `tdd` `strict` or `behaviour`, inline that
  section through the existing `readEntry(ws, 'docs/guides/testing.md#Harness pitfalls')`.
- A test asserts the section exists and is under 5,000 characters, so it cannot grow back into
  a second lessons file.

### Tagged, capped lessons

- Lesson line format (`templates/lesson.md`) gains a tag after the date:
  `- **2026-10-04** · [harness] <what> **Rule:** <rule> (<link>)`.
  Tags: `harness`, `assertions`, `layout`, `scope`, `docs`, `async`, `general`. A line with no
  tag reads as `general`.
- `lesson-scribe` schema (`roles.dart`): each entry gets a required `tag` enum.
  `prompts/lesson-scribe.md`: one line per tag saying what belongs there.
- `lessonsFor(ws, role, {required Set<String> tags, int max})`:
  newest first, only matching tags plus `general`, at most `Budgets.lessonsMax`
  (`lessons_max: 8`) entries.
- Tags per brief, decided in code:

| Brief | Tags |
| --- | --- |
| test-writer, `strict` | `assertions`, `async` |
| test-writer, `behaviour` | `assertions`, `async`, `harness` |
| implementer, lint-fixer, fixer | `layout`, `scope`, `docs` |
| reviewers, skeptic, arbiter | `assertions`, `scope`, `docs` |

- Re-tag the existing entries of all four lessons files by hand in the same change.
- `capLessons` keeps working per file; lower its cap to 24.

### Global forbid patterns

- `tool/agentctl/config.yaml`: new top-level `forbid_global:` list of
  `{pattern, why}`. Default: empty.
- `check` applies them to added `lib/` lines of every step, reported under the existing
  `forbidden` key with the `why`. The existing check-fixer path handles a match.
- `planCheck` validates the regexes.
- `docs/guides/planning.md`: "when the same lesson is recorded a third time, turn it into a
  `forbid_global` pattern or a lint; lessons are for what code cannot check."

## Tests

- `orchestrator_units_test.dart`:
  - `stepContext` for the test-writer contains the exemplar and the harness section; for the
    implementer it contains neither;
  - `lessonsFor` returns the newest `max` entries, filters by tag, includes untagged lines as
    `general`;
  - a brief for a `strict` step contains no `[harness]` lesson.
- `plan_format2_test.dart`: a missing or over-long `exemplar` is a plan issue.
- `check_gate_test.dart`: a `forbid_global` pattern matching an added `lib/` line fails
  `check` with its `why`; it does not match test files.
- `spec_docs_test.dart` (or a new docs test): `docs/guides/testing.md` has
  `## Harness pitfalls` under the size limit.
- `config_test.dart`: `lessons_max` and `forbid_global` load and validate.

## Acceptance

- The test-writer brief for an existing `behaviour` step of `general_settings` is smaller in
  characters than before this change, measured with the code that builds it, even with the
  exemplar and harness section added. Put both numbers in the PR description.
- `just docs-check` clean.

## Do

- Write the harness section as rules with the reason in a clause ("register fallbacks in
  `flutter_test_config.dart`: `any()` on a non-nullable type throws before the test body").
- Keep lessons bullets plain text: `agentctl` parses them (see "Keep parsed places plain" in
  `docs/guides/documentation.md`).
- Update "Lessons log" in `workflow_reporting_and_docs.md` and W24 / W32.

## Don't

- Don't inline the exemplar or the harness section for roles other than the test-writer.
- Don't copy lessons into the guide verbatim; merge duplicates and drop feature-specific ones.
- Don't seed `forbid_global` with patterns in this change. The owner adds them.
- Don't raise `brief_tokens` to make a brief fit; pick a shorter exemplar.
