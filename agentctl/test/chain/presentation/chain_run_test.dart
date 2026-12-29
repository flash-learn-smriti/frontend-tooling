import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/status_record.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/run/preflight.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../support/chain_run_builders.dart';
import '../../support/mocks.dart';
import '../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockPreflight preflight;
  late MockStepPipeline pipeline;
  late MockChainGate gate;
  late MockReviewPipeline review;
  late MockWrapUp wrap;
  late MockHaltReporter halts;
  late MockBudgetGuard budget;
  late MockGitHubReporter reporter;
  late List<String> order;

  ChainRun buildRun() => buildChainRun(
    u,
    preflight: preflight,
    pipeline: pipeline,
    gate: gate,
    review: review,
    wrap: wrap,
    halts: halts,
    reporter: reporter,
    budget: budget,
  );

  setUpAll(() {
    registerFallbackValue(Halt('w', 'r'));
    registerFallbackValue(StackTrace.empty);
    registerFallbackValue(InfraFailure('gh', 'down'));
    registerFallbackValue(RunUnit().step('01-01'));
  });

  setUp(() {
    u = RunUnit();
    order = <String>[];
    preflight = MockPreflight();
    pipeline = MockStepPipeline();
    gate = MockChainGate();
    review = MockReviewPipeline();
    wrap = MockWrapUp();
    halts = MockHaltReporter();
    budget = MockBudgetGuard();
    reporter = MockGitHubReporter();
    when(() => preflight.preflight()).thenAnswer((_) async {
      order.add('preflight');
      return true;
    });
    when(() => budget.reconcileLedger())
        .thenAnswer((_) => order.add('reconcile'));
    when(() => pipeline.run(any())).thenAnswer((Invocation i) async {
      order.add('step ${(i.positionalArguments.first as Step).id}');
    });
    when(() => gate.runChainGate()).thenAnswer((_) async => order.add('gate'));
    when(() => gate.runBench()).thenAnswer((_) async => order.add('bench'));
    when(() => review.runReview(any())).thenAnswer(
      (Invocation i) async =>
          order.add('review ${i.positionalArguments.first}'),
    );
    when(() => wrap.wrapUp()).thenAnswer((_) async => order.add('wrap'));
    when(() => halts.reportHalt(any())).thenAnswer((_) async {});
  });

  test('run brackets the ledger with run_start and a run_end carrying the exit code (A17)', () async {
    final int code = await buildRun().run();

    expect(code, 0);
    final List<LedgerRow> r = u.ledger.rows();
    expect(
      r.first,
      isA<RunStartRow>().having(
        (RunStartRow e) => e.ts,
        'ts',
        DateTime.utc(2026, 10, 1, 9),
      ),
    );
    expect(r.last, isA<RunEndRow>().having((RunEndRow e) => e.exit, 'exit', 0));
    expect(r.whereType<RunStartRow>(), hasLength(1));
    expect(r.whereType<RunEndRow>(), hasLength(1));
  });

  test('a passing run runs preflight, steps, gate, bench, spec and quality review, wrap; returns 0 (A17)', () async {
    final int code = await buildRun().run();

    expect(code, 0);
    expect(order, <String>[
      'reconcile',
      'preflight',
      'step 01-01',
      'step 01-02',
      'gate',
      'bench',
      'review spec',
      'review quality',
      'wrap',
    ]);
    final StatusRecord? s = StatusFile.load(
      u.paths.status,
      files: u.files,
      clock: u.clock,
    );
    expect(s?.state, 'finished');
    expect(s?.chain, u.ctx.tag);
  });

  test('preflight returning false returns 75 and runs no step (A17)', () async {
    when(() => preflight.preflight()).thenAnswer((_) async => false);

    final int code = await buildRun().run();

    expect(code, 75);
    verifyNever(() => pipeline.run(any()));
    verifyNever(() => gate.runChainGate());
    verifyNever(() => wrap.wrapUp());
    expect(
      u.ledger.rows().last,
      isA<RunEndRow>().having((RunEndRow e) => e.exit, 'exit', 75),
    );
  });

  test('a Halt is reported and run returns 1 (A17)', () async {
    final Halt halt = Halt('01-01 green', 'tests failed');
    when(() => pipeline.run(any())).thenThrow(halt);

    final int code = await buildRun().run();

    expect(code, 1);
    verify(() => halts.reportHalt(halt)).called(1);
    verifyNever(() => gate.runChainGate());
    expect(
      u.ledger.rows().last,
      isA<RunEndRow>().having((RunEndRow e) => e.exit, 'exit', 1),
    );
  });

  test(
    'an InfraFailure is reported as an infra halt and run returns 3 (A17)',
    () async {
      final InfraFailure failure = InfraFailure('gh pr view', 'unreachable');
      final Halt infra = Halt('preflight', 'infra', infra: true);
      when(() => preflight.preflight()).thenThrow(failure);
      when(() => halts.infraHalt(failure)).thenReturn(infra);

      final int code = await buildRun().run();

      expect(code, 3);
      verify(() => halts.reportHalt(infra)).called(1);
      verifyNever(() => pipeline.run(any()));
    },
  );

  test(
    'an unexpected error is reported as a crash halt and run returns 3 (A17)',
    () async {
      final StateError error = StateError('boom');
      final Halt crash = Halt('01-01', 'crashed');
      when(() => pipeline.run(any())).thenThrow(error);
      when(() => halts.crashHalt(error, any())).thenReturn(crash);

      final int code = await buildRun().run();

      expect(code, 3);
      verify(() => halts.crashHalt(error, any())).called(1);
      verify(() => halts.reportHalt(crash)).called(1);
    },
  );

  group('a stage that fails after a stop was requested', () {
    MockSupervisor stopping() {
      final MockSupervisor sup = MockSupervisor();
      when(() => sup.stopping).thenReturn(true);
      return sup;
    }

    test('an InfraFailure is rethrown and reports no halt', () async {
      u = RunUnit(supervisor: stopping());
      final InfraFailure failure = InfraFailure('gh pr view', 'unreachable');
      when(() => pipeline.run(any())).thenThrow(failure);

      await expectLater(buildRun().run(), throwsA(same(failure)));

      verifyNever(() => halts.reportHalt(any()));
      verifyNever(() => halts.infraHalt(any()));
    });

    test(
      'a GateError after preflight is rethrown and reports no halt',
      () async {
        u = RunUnit(supervisor: stopping());
        final GateError error = GateError('fix the spec');
        when(() => pipeline.run(any())).thenThrow(error);

        await expectLater(buildRun().run(), throwsA(same(error)));

        verifyNever(() => halts.reportHalt(any()));
      },
    );
  });

  group('a halt from the chain stages', () {
    test('a Halt from the chain gate is reported, returns 1, and skips wrap-up and finished', () async {
      final Halt halt = Halt('chain', 'the chain gate is red');
      when(() => gate.runChainGate()).thenAnswer((_) async => throw halt);

      final int code = await buildRun().run();

      expect(code, 1);
      verify(() => halts.reportHalt(halt)).called(1);
      verifyNever(() => review.runReview(any()));
      verifyNever(() => wrap.wrapUp());
      expect(
        StatusFile.load(u.paths.status, files: u.files, clock: u.clock)?.state,
        isNot('finished'),
      );
    });

    test(
      'a HaltRepeated from the bench returns 1 and reports nothing',
      () async {
        when(() => gate.runBench())
            .thenAnswer((_) async => throw const HaltRepeated());

        final int code = await buildRun().run();

        expect(code, 1);
        verifyNever(() => halts.reportHalt(any()));
        verifyNever(() => wrap.wrapUp());
      },
    );
  });
}
