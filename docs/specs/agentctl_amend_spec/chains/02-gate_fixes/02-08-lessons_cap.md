---
id: 02-08
title: "Wrap-up keeps every lessons file within its cap"
packages: [tool/agentctl]
tdd: strict
decisions: [D28]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/lessons.dart
stubs: |
  // lib/src/chain/presentation/agents/lessons.dart — not a tdd-stub:
  // `capLessons` keeps its signature.
tests:
  - file: tool/agentctl/test/chain/presentation/agents/lessons_test.dart
    cases:
      - "a merge still over the cap keeps its newest cap entries (A27)"
      - "a merge that returns no fewer entries keeps the newest cap entries of the document (A27)"
      - "a merged line without a known tag is dropped (A27)"
      - "a document within the cap is kept unchanged and costs no merge (A27)"
passes_at_red:
  - "a document within the cap is kept unchanged and costs no merge (A27)"
exemplar: tool/agentctl/test/chain/presentation/agents/lessons_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/lessons_test.dart test/guide_docs_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "fix(agentctl): lessons files never pass their cap"
---
# 02-08 · Lessons cap

Part of [[specs/agentctl_amend_spec/plan|plan]].

## Goal

The wrap-up never leaves a lessons file over `lessonsFileCap`, so the next chain's gate doesn't
fail on the tested cap (A27).

## Do

- `lessons.dart`, `capLessons`: keep only merged lines that read
  `^- \*\*[\d-]+\*\* · \[(\w+)\] ` with a tag of `lessonTagList`. When they are still more than
  `cap`, or the merge gave none or no fewer than the document had, keep the newest `cap` entries
  (the last ones in the file) of the merged lines or of the document.
- Update the doc comment of `capLessons` to say the cap is a hard limit.
- Rewrite the existing case `capLessons keeps the document when the merge returns no fewer entries
  (A12)` as the second case above: its old expectation is what this step changes.
- Tests stub the `wrapup/lessons-merge` `runFixed` as the file does, with `cap: 3`.

## Don't

- Don't change `appendLessons` or the lesson template.
- Don't drop entries before asking for the merge: the scribe merges first.
