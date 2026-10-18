---
id: 01-02
title: "Pin the review-state JSON"
packages: [tool/agentctl]
tdd: characterize
decisions: [D4, D14]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/domain/entities/review_state_test.dart
    cases:
      - "a review state written today reads and re-writes to the same JSON string (A4)"
      - "a finding's JSON keys are id, data, refuted, skeptic, challenged, source, deferred, defer_reason, replied in that order (A4)"
      - "a finding without challenged reads as challenged; without refuted, deferred or replied as false (A4)"
      - "a finding without source, skeptic or defer_reason reads them as empty strings (A4)"
      - "a review state without complete reads as complete and without posted as not posted (A4)"
      - "a review state without reviewed reads an empty list (A4)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/review_state_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "test(agentctl): pin the review-state JSON"
---
# 01-02 · Pin the review-state JSON

Part of [[specs/break_chain_runner/plan|plan]].

## Goal

Today's `review-<stage>.json` format is pinned by literal-string tests before `Finding` and `ReviewState` change (A4).

## Do

- `test/chain/domain/entities/review_state_test.dart`, importing `package:agentctl/src/orchestrator/run_chain.dart` (where [[specs/break_chain_runner/notes/finding|Finding]] and [[specs/break_chain_runner/notes/review_state|ReviewState]] live today) and `dart:convert`.
- Round trip: a fixture string with every key set (two findings, one refuted with a skeptic text, one deferred with a defer reason and `replied: true`, `reviewed: ["01-01"]`) — `jsonEncode(ReviewState.fromJson(jsonDecode(s)).toJson())` equals `s`.
- Key order: `Finding('S1', {'title': 't'}, source: '01-01').toJson().keys` equals `['id', 'data', 'refuted', 'skeptic', 'challenged', 'source', 'deferred', 'defer_reason', 'replied']`.
- Defaults: `{"id":"S1","data":{}}` reads as `challenged == true`, `refuted`, `deferred`, `replied` false, `source`, `skeptic`, `deferReason` `''`; `{"findings":[]}` reads as `complete == true`, `posted == false`, `reviewed` `[]`.
- Each case asserts with `expect(actual, literal)`; no `lib/` file and no pubspec change.

## Don't

- Don't write a case that needs a change in `lib/`: every case passes against today's code.
- Don't build fixtures through `toJson()`; write the JSON as string literals.
