---
id: 01-07
title: "ProcessControl"
packages: [tool/agentctl]
tdd: strict
decisions: [D15, D16, D11]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/process_control.dart
  - tool/agentctl/lib/src/workspace/data/io_process_control.dart
stubs: |
  // tool/agentctl/lib/src/workspace/domain/process_control.dart
  abstract interface class ProcessControl {
    Future<void> killGroup(int pid, {Duration grace = const Duration(seconds: 5)});
    bool isAlive(int pid);
    Future<bool> nestedUsernsBlocked();
    Future<Either<Failure, int>> userId();
  }
  // tool/agentctl/lib/src/workspace/data/io_process_control.dart
  @LazySingleton(as: ProcessControl)
  class IoProcessControl implements ProcessControl {
    const IoProcessControl(this.clock);
    final Clock clock;
    // every member: => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/io_process_control_test.dart
    cases:
      - "killGroup stops every member of a setsid process group (A10)"
      - "killGroup stops a child that leads no group (A10)"
      - "isAlive is true for this process and false for an exited child (A10)"
      - "userId is the number id -u prints (A10)"
      - "nestedUsernsBlocked returns a bool where bwrap is missing or present"
      - "the container resolves ProcessControl to an IoProcessControl (A7)"
passes_at_red:
  - "the container resolves ProcessControl to an IoProcessControl (A7)"
exemplar: tool/agentctl/test/lock_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_process_control_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): ProcessControl"
---
# 01-07 · ProcessControl

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/process_control|ProcessControl]] · [[specs/agentctl_repo/notes/clock|Clock]] · [[specs/agentctl_repo/notes/test_support|test support]].

## Goal

Signals and process probes have one seam ([[specs/agentctl_repo/notes/process_control|ProcessControl]]).

## Do

- Copy the logic of `killGroup`/`_groupAlive` (`orchestrator/supervisor.dart`), `processAlive` (`orchestrator/status.dart`) and `probeNestedUserns` (`orchestrator/agent_settings.dart`) into `IoProcessControl`; the deadline loop reads `clock.now()` and waits with `clock.sleep`.
- `userId` runs `id -u` with `Process.run`; a non-zero exit is `Left(Failure.process('id -u', exitCode, stderr))`.
- Add `MockProcessControl` to `test/support/mocks.dart`.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't delete or rewire the old functions yet (01-08 to 01-10).
- Don't route these calls through `Shell`: `IoShell` uses this class to kill a timed-out group.
