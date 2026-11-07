import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockRepo repo;

  RunSupport support() => RunSupport(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    repo: repo,
    infra: InfraRetry(clock: u.clock),
    status: u.status,
    clock: u.clock,
  );

  void protectedIs(List<String> changed) =>
      when(() => repo.protectedChanges(selfHosting: any(named: 'selfHosting')))
          .thenAnswer((_) async => changed);

  setUp(() {
    u = RunUnit();
    repo = MockRepo();
  });

  test("requireProtected throws a Halt 'a protected path was modified' at the key, with the step, whose details list each change (A17)", () async {
    protectedIs(['justfile', 'run.sh']);
    await expectLater(
      support().requireProtected('01-01/green', step: '01-01'),
      throwsA(
        isA<Halt>()
            .having((h) => h.where, 'where', '01-01/green')
            .having((h) => h.reason, 'reason', 'a protected path was modified')
            .having((h) => h.step, 'step', '01-01')
            .having(
              (h) => h.details,
              'details',
              allOf(contains('- `justfile`'), contains('- `run.sh`')),
            ),
      ),
    );
  });

  test("requireProtected asks for the protected changes with the run's selfHosting and returns when there are none (A17)", () async {
    u = RunUnit(selfHosting: true);
    protectedIs([]);
    await support().requireProtected('01-01/green');
    verify(() => repo.protectedChanges(selfHosting: true)).called(1);
  });

  test('sleep writes status sleeping with chain, key and the time it sleeps until, then sleeps that long on the clock (A17)', () async {
    final before = u.clock.now();
    await support().sleep(const Duration(minutes: 5), key: '01-01/green');
    final record = StatusFile.load(
      u.paths.status,
      files: u.files,
      clock: u.clock,
    )!;
    expect(record.state, 'sleeping');
    expect(record.chain, u.ctx.tag);
    expect(record.key, '01-01/green');
    expect(record.until, before.add(const Duration(minutes: 5)));
    expect(u.clock.slept, [const Duration(minutes: 5)]);
  });

  test('display of a write that throws a GateError returns false, logs that it could not update, and writes needs-sync (A17)', () async {
    final ok = await support().display(
      'the PR body',
      () async => throw GateError('boom'),
    );
    expect(ok, isFalse);
    expect(u.log, contains('  (could not update the PR body: boom)'));
    expect(u.files.exists(u.paths.needsSync), isTrue);
  });

  test('display runs the write inside the display budget and returns true, leaving needs-sync absent (A17)', () async {
    var inside = false;
    final ok = await support().display('the PR body', () async {
      inside = InfraRetry.inDisplay;
    });
    expect(ok, isTrue);
    expect(inside, isTrue);
    expect(InfraRetry.inDisplay, isFalse);
    expect(u.files.exists(u.paths.needsSync), isFalse);
  });

  test(
    "markGatePhase writes the gate's in-progress record through ws.files (A17)",
    () {
      support().markGatePhase('chain-gate');
      final record = InProgress.load(
        u.paths.inProgress,
        files: u.files,
        clock: u.clock,
      )!;
      expect(record.chain, u.ctx.tag);
      expect(record.key, 'chain-gate');
      expect(record.role, 'gate');
    },
  );
}
