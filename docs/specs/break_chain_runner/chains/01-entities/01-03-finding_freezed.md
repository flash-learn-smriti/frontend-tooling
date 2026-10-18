---
id: 01-03
title: "Finding freezed, review batches moved"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D14, D20, D30]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/finding.dart
  - tool/agentctl/lib/src/chain/domain/review_batches.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/entities/finding_test.dart test/chain/domain/review_batches_test.dart test/chain/domain/entities/review_state_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Finding freezed"
---
# 01-03 · Finding freezed, review batches moved

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/finding|Finding]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

[[specs/break_chain_runner/notes/finding|Finding]] is a freezed entity and `reviewBatches` a chain-domain function; review-state files are byte for byte today's (A3, A4).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/domain/entities/finding.dart`: the freezed `Finding` of the note, getters and hand-written `toJson`/`fromJson` moved word for word; commit the generated freezed part. `chain/domain/review_batches.dart`: `reviewBatches` moved unchanged.
- `run_chain.dart`: delete both; import the new files. `ReviewState` (still mutable here) gains `Finding put(Finding f)`, replacing the finding with the same `id` in `findings` and returning `f`.
- The three mutation sites (`_rule`, `_defer`, `_replyDeferred`) become `f = state.put(f.copyWith(…))` with the same values, threading `state` where a method lacks it; each returns the new copy and every later read uses it. `addFindings` builds `Finding(id: …, data: f, source: source)`.
- `challengeFindings` holds findings in local lists (`pending`, `group`, `chunk`, `byId`, `left`) and re-reads `f.challenged` after `_rule`: add a local `Finding current(Finding f) => state.findings.firstWhere((x) => x.id == f.id);` and make every `challenged` read there (`!f.challenged` in `ask`, both `left` filters) and every `_rule` argument go through `current(f)` — otherwise a stale copy launches a needless `-retry` skeptic and overwrites real verdicts with 'no verdict returned'.
- Move group 'findings' of `orchestrator_units_test.dart` to `test/chain/domain/entities/finding_test.dart` and group 'review batches' to `test/chain/domain/review_batches_test.dart`; switch their `Finding(` calls to named arguments. `review_state_test.dart` adds an import of `finding.dart` if it names `Finding`.

## Don't

- Don't change `toJson` or `fromJson` in any way: 01-02's assertions must pass unchanged (only its `Finding(` call switches to named arguments).
- Don't freeze `ReviewState` yet (01-04).
- Don't edit a moved test's assertions; only the constructor call shape and imports change.
