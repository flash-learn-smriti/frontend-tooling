---
id: 04-13
title: "HaltRecord freezed"
packages: [tool/agentctl]
tdd: strict
decisions: [D15, D22, D28]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/halt_memory.dart
stubs: |
  // in halt_memory.dart, replacing the hand-written class (a `part` directive for its generated freezed file is added)
  @Freezed(fromJson: false, toJson: false) abstract class HaltRecord with _$HaltRecord {
    const HaltRecord._();
    const factory HaltRecord({required String key, required String where, required String reason, required String head, required String tree, required String plan, required String report, required bool exhausted, @Default(false) bool overridable}) = _HaltRecord;
    factory HaltRecord.fromJson(Map<String, Object?> j) => throw UnimplementedError('tdd-stub');
    Map<String, Object?> toJson() => throw UnimplementedError('tdd-stub');
    // save, load, matches keep today's signatures and bodies
  }
tests:
  - file: tool/agentctl/test/orchestrator/halt_record_test.dart
    cases:
      - "toJson writes key, where, reason, head, tree, plan, report, exhausted, overridable in order (A6)"
      - "overridable defaults to false and is written (A6)"
      - "fromJson reads bools as == true and round-trips a full record (A10)"
      - "save then load returns an equal record and load of a missing path is null (A10)"
      - "matches is true only when head, tree and plan all equal (A10)"
passes_at_red: ["matches is true only when head, tree and plan all equal (A10)"]
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/halt_record_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): HaltRecord freezed"
---
# 04-13 · HaltRecord freezed

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/halt_record|HaltRecord]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

`halt-NN.json`'s record is a value type with today's bytes and its first direct unit test (A6, A10).

## Do

- Replace the hand-written class in `halt_memory.dart` with the freezed one of `stubs:`; `toJson`/`fromJson` hand-written with today's bodies; `save`, `load` (with `files:` default) and `matches` unchanged; `HaltState` untouched.
- `halt_memory.dart` gets the `part` directive for its generated freezed file, committed; codegen run before the self-check.
- `run_chain_test.dart`'s halt-memory group keeps passing unchanged.

## Don't

- Don't move the class to an area (D15) and don't add json_serializable.
