---
id: 04-12
title: "InProgress freezed"
packages: [tool/agentctl]
tdd: strict
decisions: [D15, D22, D28]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/ledger.dart
stubs: |
  // in ledger.dart, replacing the hand-written class (a `part` directive for its generated freezed file is added)
  @Freezed(fromJson: false, toJson: false) abstract class InProgress with _$InProgress {
    const InProgress._();
    const factory InProgress({required String chain, required String key, required String role, required int rung, required int attempt, required String session, required String model, required String effort, DateTime? savedAt}) = _InProgress;
    factory InProgress.fromJson(Map<String, Object?> j) => throw UnimplementedError('tdd-stub');
    Map<String, Object?> toJson() => throw UnimplementedError('tdd-stub');
    // load, refresh, save, clear keep today's signatures (with files:/clock: defaults) and bodies
  }
tests:
  - file: tool/agentctl/test/orchestrator/in_progress_test.dart
    cases:
      - "toJson writes chain, key, role, rung, attempt, session, model, effort, savedAt in order with savedAt as UTC ISO (A6)"
      - "toJson omits savedAt when null (A6)"
      - "fromJson reads an old record without savedAt (A10)"
      - "fromJson then toJson round-trips a full record (A10)"
      - "two records with the same fields are equal and copyWith changes one field (A10)"
passes_at_red: ["two records with the same fields are equal and copyWith changes one field (A10)"]
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/in_progress_test.dart test/state_file_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): InProgress freezed"
---
# 04-12 · InProgress freezed

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/in_progress|InProgress]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

`current.json`'s record is a value type with today's bytes (A6, A10).

## Do

- Replace the hand-written class in `ledger.dart` with the freezed one of `stubs:` (same constructor parameters, so every caller compiles); `toJson` and `fromJson` are hand-written with today's bodies (lenient reads, `savedAt` only when non-null as UTC ISO); `load`, `refresh`, `save`, `clear` keep their current signatures and bodies, `refresh` using `copyWith(savedAt: now)`.
- `ledger.dart` gets the `part` directive for its generated freezed file, which is committed; run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root before your self-check.
- `test/state_file_test.dart`'s `InProgress` group keeps passing unchanged.

## Don't

- Don't move the class to an area (D15) and don't add json_serializable.
