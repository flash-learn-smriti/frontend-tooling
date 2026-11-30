import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

class _RecordingLauncher implements SandboxLauncher {
  final timeouts = <Duration?>[];

  @override
  Future<ProcResult> run(
    List<String> command, {
    required String cwd,
    required Map<String, String> env,
    Duration? timeout,
  }) async {
    timeouts.add(timeout);
    return const ProcResult(0, '', '');
  }
}

void main() {
  const dir = 'docs/specs/topic/chains/01-first';

  Step stepWith(String id, String testFile) => Step.parse(
    '$dir/$id-first.md',
    stepFile2(
      id: id,
      fields: {'tests': '\n  - file: $testFile\n    cases: ["a case"]'},
    ),
  );

  late RunUnit u;
  late FakeGates gates;
  late GateRunner runner;

  void setUpUnit() {
    final plan = Plan(
      'topic',
      'docs/specs/topic',
      [
        Chain(1, dir, [
          stepWith('01-01', 'packages/demo/integration_test/flow_test.dart'),
          stepWith('01-02', 'packages/demo/test/unit_test.dart'),
        ]),
      ],
      {},
      [],
      format: 2,
    );
    u = RunUnit(plan: plan);
    gates = FakeGates();
    final support = MockRunSupport();
    final dependencies = MockDependencies();
    u.files.write('/w/.dart_tool/package_config.json', '{}');
    when(() => support.sleep(any(), key: any(named: 'key'))).thenAnswer(
      (i) async => u.clock.advance(i.positionalArguments[0] as Duration),
    );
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
  }

  setUpAll(() {
    registerFallbackValue(Duration.zero);
  });

  setUp(setUpUnit);

  test('a step gate of a step with an integration file is run with device true (A15)', () async {
    await runner.runGate(['red'], key: '01-01/red');
    expect(gates.calls, ['red']);
    expect(gates.devices, [true]);
  });

  test(
    'a step gate of a step without one is run with device false (A15)',
    () async {
      await runner.runGate(['red'], key: '01-02/red');
      expect(gates.calls, ['red']);
      expect(gates.devices, [false]);
    },
  );

  test(
    'a gate key that names no step is run with device false (A15)',
    () async {
      await runner.runGate(['chain-gate', 'topic', '01'], key: 'chain');
      expect(gates.calls, hasLength(1));
      expect(gates.devices, [false]);
    },
  );

  group('SandboxedGates', () {
    late _RecordingLauncher launcher;
    late SandboxedGates sandboxed;

    setUp(() {
      launcher = _RecordingLauncher();
      sandboxed = SandboxedGates(
        Workspace('/tmp', u.shell, files: u.files),
        launcher: launcher,
        bin: 'agentctl',
        env: const {},
        budgets: const Budgets(
          stepGateMinutes: 40,
          deviceGateMinutes: 75,
          workspaceGateMinutes: 45,
        ),
      );
    });

    test('SandboxedGates times a device step gate at device_gate_minutes and others at step_gate_minutes (A15)', () async {
      await sandboxed.run(['green', 'topic', '01-01'], device: true);
      await sandboxed.run(['green', 'topic', '01-02']);
      expect(launcher.timeouts, [
        const Duration(minutes: 75),
        const Duration(minutes: 40),
      ]);
    });

    test('SandboxedGates keeps workspace_gate_minutes for chain-gate even with device (A15)', () async {
      await sandboxed.run(['chain-gate', 'topic', '01'], device: true);
      expect(launcher.timeouts, [const Duration(minutes: 45)]);
    });
  });
}
