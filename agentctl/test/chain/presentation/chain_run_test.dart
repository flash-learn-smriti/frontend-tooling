import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/core/infra_failure.dart';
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
    registerFallbackValue(RunUnit().step('01-01'));
  });

  setUp(() {
    u = RunUnit();
    order = [];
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
    when(() => pipeline.run(any())).thenAnswer((i) async {
      order.add('step ${(i.positionalArguments.first as Step).id}');
    });
    when(() => gate.runChainGate()).thenAnswer((_) async => order.add('gate'));
    when(() => gate.runBench()).thenAnswer((_) async => order.add('bench'));
    when(() => review.runReview(any())).thenAnswer(
      (i) async => order.add('review ${i.positionalArguments.first}'),
    );
    when(() => wrap.wrapUp()).thenAnswer((_) async => order.add('wrap'));
    when(() => halts.reportHalt(any())).thenAnswer((_) async {});
  });

  test('run brackets the ledger with run_start and a run_end carrying the exit code (A17)', () async {
    final code = await buildRun().run();

    expect(code, 0);
    final r = u.ledger.rows();
    expect(r.first, isA<RunStartRow>());
    expect(r.last, isA<RunEndRow>().having((e) => e.exit, 'exit', 0));
    expect(r.whereType<RunStartRow>(), hasLength(1));
    expect(r.whereType<RunEndRow>(), hasLength(1));
  });

  test('a passing run does preflight, each step through the pipeline, the chain gate, bench, the spec then quality review and wrap-up, sets status finished and returns 0 (A17)', () async {
    final code = await buildRun().run();

    expect(code, 0);
    expect(order, [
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
    final s = StatusFile.load(u.paths.status, files: u.files, clock: u.clock);
    expect(s?.state, 'finished');
    expect(s?.chain, u.ctx.tag);
  });

  test('preflight returning false returns 75 and runs no step (A17)', () async {
    when(() => preflight.preflight()).thenAnswer((_) async => false);

    final code = await buildRun().run();

    expect(code, 75);
    verifyNever(() => pipeline.run(any()));
    verifyNever(() => gate.runChainGate());
    verifyNever(() => wrap.wrapUp());
    expect(
      u.ledger.rows().last,
      isA<RunEndRow>().having((e) => e.exit, 'exit', 75),
    );
  });

  test('a Halt is reported and run returns 1 (A17)', () async {
    final halt = Halt('01-01 green', 'tests failed');
    when(() => pipeline.run(any())).thenThrow(halt);

    final code = await buildRun().run();

    expect(code, 1);
    verify(() => halts.reportHalt(halt)).called(1);
    verifyNever(() => gate.runChainGate());
    expect(
      u.ledger.rows().last,
      isA<RunEndRow>().having((e) => e.exit, 'exit', 1),
    );
  });

  test(
    'an InfraFailure is reported as an infra halt and run returns 3 (A17)',
    () async {
      final failure = InfraFailure('gh pr view', 'unreachable');
      final infra = Halt('preflight', 'infra', infra: true);
      when(() => preflight.preflight()).thenThrow(failure);
      when(() => halts.infraHalt(failure)).thenReturn(infra);

      final code = await buildRun().run();

      expect(code, 3);
      verify(() => halts.reportHalt(infra)).called(1);
      verifyNever(() => pipeline.run(any()));
    },
  );

  test(
    'an unexpected error is reported as a crash halt and run returns 3 (A17)',
    () async {
      final error = StateError('boom');
      final crash = Halt('01-01', 'crashed');
      when(() => pipeline.run(any())).thenThrow(error);
      when(() => halts.crashHalt(error, any())).thenReturn(crash);

      final code = await buildRun().run();

      expect(code, 3);
      verify(() => halts.crashHalt(error, any())).called(1);
      verify(() => halts.reportHalt(crash)).called(1);
    },
  );
}
