---
id: 01-01
title: "Failure gate and infra cases"
packages: [tool/agentctl]
tdd: strict
decisions: [D5, D23]
read: []
files:
  - tool/agentctl/lib/src/core/failure.dart
stubs: |
  // tool/agentctl/lib/src/core/failure.dart — two more cases of the freezed union
  const factory Failure.gate(String text, {@Default(false) bool isTransient}) = GateFailure;
  const factory Failure.infra(String what, String lastError) = RetriesExhausted;
  // message and transient: one arm each for the new cases
  //   GateFailure() => throw UnimplementedError('tdd-stub'),
  //   RetriesExhausted() => throw UnimplementedError('tdd-stub'),
tests:
  - file: tool/agentctl/test/core/failure_test.dart
    cases:
      - "a gate failure's message is its text unchanged (A1)"
      - "a gate failure is transient only when flagged (A1)"
      - "an infra failure's message reads '<what>: still failing after retries: <last>' (A2)"
      - "an infra failure is not transient (A2)"
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/failure_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): Failure gate and infra cases"
---
# 01-01 · Failure gate and infra cases

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/gate_error|GateError]] · [[specs/agentctl_repo/notes/infra_failure|InfraFailure]].

## Goal

`Failure` can carry today's exact `GateError` and `InfraFailure` texts, so an `Either` never changes a message ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.33.1` → `0.34.0` (first step of this chain).
- `lib/src/core/failure.dart`: add the two factories of `stubs:`; `message` returns `text` for a gate failure and `'$what: still failing after retries: $lastError'` for an infra one; `transient` returns `isTransient` and `false`.
- Add the cases to the existing `test/core/failure_test.dart`; keep its current cases as they are.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't name a field `message` or `transient`: they clash with the getters on the base class.
- Don't import `GateError` or `InfraFailure` here; the bridge comes in 01-02.
