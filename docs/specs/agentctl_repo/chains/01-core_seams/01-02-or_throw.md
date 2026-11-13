---
id: 01-02
title: "orThrow and fromThrown"
packages: [tool/agentctl]
tdd: strict
decisions: [D6]
read: []
files:
  - tool/agentctl/lib/src/core/failure_bridge.dart
stubs: |
  // tool/agentctl/lib/src/core/failure_bridge.dart
  extension FailureOrThrow<T> on Either<Failure, T> {
    T orThrow() => throw UnimplementedError('tdd-stub');
  }
  extension FutureFailureOrThrow<T> on Future<Either<Failure, T>> {
    Future<T> orThrow() => throw UnimplementedError('tdd-stub');
  }
  /// A thrown GateError or InfraFailure as the Failure it came from; rethrows anything else.
  Failure fromThrown(Object error) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/core/failure_bridge_test.dart
    cases:
      - "orThrow returns the value of a Right, on an Either and on a Future of one"
      - "orThrow on a gate failure throws a GateError with its text and transient flag (A1)"
      - "orThrow on an infra failure throws an InfraFailure with its what and last error (A2)"
      - "orThrow on a process failure throws a GateError carrying the failure's message"
      - "fromThrown maps a GateError and an InfraFailure back to the failure they came from (A1, A2)"
      - "fromThrown rethrows an error that is neither"
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/failure_bridge_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): orThrow and fromThrown bridge"
---
# 01-02 · orThrow and fromThrown

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/gate_error|GateError]] · [[specs/agentctl_repo/notes/infra_failure|InfraFailure]].

## Goal

One place turns a `Left` back into today's exception and a thrown one into a `Failure` ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).

## Do

- `lib/src/core/failure_bridge.dart` as in `stubs:`, importing `GateError` from `lib/src/result.dart` and `InfraFailure` from `lib/src/orchestrator/retry.dart` (core may import legacy files).
- `orThrow` maps exactly as the note says; the `Future` form awaits and applies the `Either` form.
- `fromThrown`: an `InfraFailure` is checked before `GateError` (it is one); its `lastError` becomes a string with `'${e.lastError}'`.
- Test file under `test/core/`, mirroring the lib file.

## Don't

- Don't import an area from `core/`.
- Don't catch inside `orThrow`; it only throws.
