import 'package:agentctl/src/chain/domain/entities/status_record.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart' show ProcResult;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/chain_run_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late FakeGates gates;
  late MockRunSupport support;
  late MockDependencies dependencies;
  late GateRunner runner;

  setUp(() {
    u = RunUnit();
    gates = FakeGates();
    support = MockRunSupport();
    dependencies = MockDependencies();
    u.seed(u.step('01-01'));
    u.files.write('/w/.dart_tool/package_config.json', '{}');
    when(() => support.requireProtected(any())).thenAnswer((_) async {});
    when(() => dependencies.resolve(any())).thenAnswer((_) async {});
    runner = GateRunner(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ledger: u.ledger,
      gates: gates,
      status: u.status,
      clock: u.clock,
      support: support,
      dependencies: dependencies,
      git: GitRepository(u.ws, InfraRetry(clock: const SystemClock())),
    );
  });

  test('while a gate runs the status is gate with its key (A14)', () async {
    String? state;
    String? key;
    gates.onRun = (_) {
      final StatusRecord? record = StatusFile.load(
        u.paths.status,
        files: u.files,
        clock: u.clock,
      );
      state = record?.state;
      key = record?.key;
    };
    await runner.runGate(<String>['red'], key: '01-01/red');
    expect(state, 'gate');
    expect(key, '01-01/red');
  });

  test('after each gate run, requireProtected is asked for the key so a changed run.sh halts (A14)', () async {
    final Halt halt = Halt('01-01/red', 'a gate changed run.sh');
    when(() => support.requireProtected(any())).thenThrow(halt);
    await expectLater(
      runner.runGate(<String>['red'], key: '01-01/red'),
      throwsA(same(halt)),
    );
    expect(gates.calls, hasLength(1));
    verify(() => support.requireProtected('01-01/red')).called(1);
  });

  test('stale dependencies resolve before the gate runs, so an SDK changed mid-run halts first (A14)', () async {
    u.files.delete('/w/.dart_tool/package_config.json');
    final Halt halt = Halt('01-01/red', 'the SDK changed');
    when(() => dependencies.resolve(any())).thenThrow(halt);
    await expectLater(
      runner.runGate(<String>['red'], key: '01-01/red'),
      throwsA(same(halt)),
    );
    verify(() => dependencies.resolve('01-01/red')).called(1);
    expect(gates.calls, isEmpty);
  });

  test('a pubspec with a git dependency throws the dependency halt before any gate runs (A14)', () async {
    const String base = 'name: demo\nversion: 0.1.0\n';
    u.files.write(
      '/w/packages/demo/pubspec.yaml',
      '${base}dependencies:\n  evil:\n    git: https://example.com/x.git\n',
    );
    u.shell.on(
      (String exe, List<String> args) =>
          exe == 'git' && args.contains('HEAD:packages/demo/pubspec.yaml'),
      const ProcResult(0, base, ''),
    );
    final Halt halt = Halt('01-01/red', 'a git dependency');
    when(() => dependencies.dependencyHalt(any(), any())).thenReturn(halt);
    await expectLater(
      runner.runGate(<String>['red'], key: '01-01/red'),
      throwsA(same(halt)),
    );
    final List<Object?> problems =
        verify(() => dependencies.dependencyHalt('01-01/red', captureAny()))
                .captured
                .single
            as List<Object?>;
    expect(problems.single, contains('evil'));
    expect(gates.calls, isEmpty);
  });
}
