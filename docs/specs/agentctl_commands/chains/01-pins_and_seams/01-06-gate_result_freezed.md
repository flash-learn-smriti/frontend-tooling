---
id: 01-06
title: "GateResult freezed"
packages: [tool/agentctl]
tdd: refactor
decisions: [D7, D22, D23]
read: []
files:
  - tool/agentctl/lib/src/result.dart
  - tool/agentctl/lib/src/commands/polish.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/result_test.dart test/polish_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '\.(data|details)\[.*\]\s*=[^=]', '\.(data|details)\.(add|addAll|remove|clear|putIfAbsent)\(']
commit: "refactor(agentctl): GateResult is freezed"
---
# 01-06 · GateResult freezed

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_result|GateResult]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]].

## Goal

`GateResult` is an immutable freezed value whose JSON and report file are byte for byte today's (A1, A6).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (01-01 bumped it).
- `lib/src/result.dart`: `@Freezed(fromJson: false, toJson: false) abstract class GateResult with _$GateResult`, `const GateResult._();` (needed for the hand-written method), a redirecting `const factory GateResult._of(String gate, {required bool ok, required String summary, required Map<String, Object?> data, required Map<String, Object?> details}) = _GateResult;`, and a public `factory GateResult(String gate, {required bool ok, required String summary, Map<String, Object?>? data, Map<String, Object?>? details})` that calls `GateResult._of(…)` with `data ?? const {}` and `details ?? const {}`; keep `toJson({String? report})` byte for byte as a method; add `part 'result.freezed.dart';` and commit the generated part. `GateError` and `writeReport` don't change.
- `lib/src/commands/polish.dart`, `polishVerify`: instead of writing into `result.data` and `result.details`, return `result.copyWith(data: {...result.data, 'failing_tests': failing.take(20).toList(), if (broken.isNotEmpty) 'dependent_errors': broken.take(20).toList()}, details: {...result.details, ...details})`, so the keys come in today's order (A6).
- Every existing `GateResult(` call compiles unchanged; `test/result_test.dart` (01-04) and the 01-05 case in `test/polish_test.dart` pass unedited.

## Don't

- Don't freeze `GateOutcome` or `GateError`, and don't move `result.dart` (D2, D7).
- Don't change a `GateResult(` call site, a key name or a key's position.
