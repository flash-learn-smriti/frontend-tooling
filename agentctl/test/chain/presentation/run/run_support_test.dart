import 'package:agentctl/src/chain/domain/entities/status_record.dart';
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

  test("requireProtected halts 'a protected path was modified' with the step and changed paths (A17)", () async {
    protectedIs(<String>['justfile', 'run.sh']);
    await expectLater(
      support().requireProtected('01-01/green', step: '01-01'),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01/green')
            .having(
              (Halt h) => h.reason,
              'reason',
              'a protected path was modified',
            )
            .having((Halt h) => h.step, 'step', '01-01')
            .having(
              (Halt h) => h.details,
              'details',
              allOf(contains('- `justfile`'), contains('- `run.sh`')),
            ),
      ),
    );
  });

  test("requireProtected asks for protected changes with the run's selfHosting, returns when none (A17)", () async {
    u = RunUnit(selfHosting: true);
    protectedIs(<String>[]);
    await support().requireProtected('01-01/green');
    verify(() => repo.protectedChanges(selfHosting: true)).called(1);
  });

  test('sleep writes sleeping status with chain, key and wake time, then sleeps that long (A17)', () async {
    final DateTime before = u.clock.now();
    await support().sleep(const Duration(minutes: 5), key: '01-01/green');
    final StatusRecord record = StatusFile.load(
      u.paths.status,
      files: u.files,
      clock: u.clock,
    )!;
    expect(record.state, 'sleeping');
    expect(record.chain, u.ctx.tag);
    expect(record.key, '01-01/green');
    expect(record.until, before.add(const Duration(minutes: 5)));
    expect(u.clock.slept, <Duration>[const Duration(minutes: 5)]);
  });

  test('display of a GateError write returns false, logs it could not update, writes needs-sync (A17)', () async {
    final bool ok = await support().display(
      'the PR body',
      () async => throw GateError('boom'),
    );
    expect(ok, isFalse);
    expect(u.log, contains('  (could not update the PR body: boom)'));
    expect(u.files.exists(u.paths.needsSync), isTrue);
  });

  test('display runs the write inside the display budget and returns true, leaving needs-sync absent (A17)', () async {
    bool inside = false;
    final bool ok = await support().display('the PR body', () async {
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
      final InProgress record = InProgress.load(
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
