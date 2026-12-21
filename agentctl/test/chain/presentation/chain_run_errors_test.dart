import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/run/preflight.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../support/chain_run_builders.dart';
import '../../support/mocks.dart';
import '../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockSupervisor supervisor;
  late MockPreflight preflight;
  late MockStepPipeline pipeline;
  late MockChainGate gate;
  late MockReviewPipeline review;
  late MockWrapUp wrap;
  late MockHaltReporter halts;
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
  );

  setUpAll(() {
    registerFallbackValue(Halt('w', 'r'));
    registerFallbackValue(StackTrace.empty);
    registerFallbackValue(InfraFailure('gh', 'down'));
    registerFallbackValue(Object());
    registerFallbackValue(RunUnit().step('01-01'));
  });

  setUp(() {
    supervisor = MockSupervisor();
    when(() => supervisor.stopping).thenReturn(false);
    u = RunUnit(supervisor: supervisor);
    order = <String>[];
    preflight = MockPreflight();
    pipeline = MockStepPipeline();
    gate = MockChainGate();
    review = MockReviewPipeline();
    wrap = MockWrapUp();
    halts = MockHaltReporter();
    when(() => gate.runChainGate()).thenAnswer((_) async {});
    when(() => gate.runBench()).thenAnswer((_) async {});
    when(() => review.runReview(any())).thenAnswer((_) async {});
    when(() => wrap.wrapUp()).thenAnswer((_) async {});
    reporter = MockGitHubReporter();
    when(() => preflight.preflight()).thenAnswer((_) async {
      order.add('preflight');
      return true;
    });
    when(() => pipeline.run(any())).thenAnswer((Invocation i) async {
      order.add('step ${(i.positionalArguments.first as Step).id}');
    });
    when(() => halts.reportHalt(any())).thenAnswer((_) async {});
    when(() => reporter.syncGitHub(any(), narrative: any(named: 'narrative')))
        .thenAnswer((Invocation i) async {
          order.add('sync ${i.positionalArguments.first}');
        });
  });

  test(
    'a GateError thrown by preflight is rethrown and no halt is reported (A17)',
    () async {
      final GateError error = GateError('no gh');
      when(() => preflight.preflight()).thenThrow(error);

      await expectLater(buildRun().run(), throwsA(same(error)));

      verifyNever(() => halts.reportHalt(any()));
      verifyNever(() => pipeline.run(any()));
    },
  );

  test('a GateError after preflight is reported as a halt with its message and run returns 1 (A17)', () async {
    when(() => pipeline.run(any())).thenThrow(GateError('fix the spec'));

    final int code = await buildRun().run();

    expect(code, 1);
    final Halt halt =
        verify(() => halts.reportHalt(captureAny())).captured.single as Halt;
    expect(halt.where, 'preflight');
    expect(halt.reason, 'fix the spec');
    expect(halt.infra, isFalse);
    verifyNever(() => halts.infraHalt(any()));
  });

  test('HaltRepeated returns 1 and reports nothing (A17)', () async {
    when(() => pipeline.run(any())).thenThrow(const HaltRepeated());

    final int code = await buildRun().run();

    expect(code, 1);
    verifyNever(() => halts.reportHalt(any()));
  });

  test('an Interrupted is rethrown and reports nothing, and run_end is recorded without an exit (A17)', () async {
    when(() => pipeline.run(any())).thenThrow(const Interrupted());

    await expectLater(buildRun().run(), throwsA(isA<Interrupted>()));

    verifyNever(() => halts.reportHalt(any()));
    expect(
      u.ledger.rows().last,
      isA<RunEndRow>().having((RunEndRow e) => e.exit, 'exit', isNull),
    );
  });

  test(
    'an error while the supervisor is stopping is rethrown, not reported (A17)',
    () async {
      final StateError error = StateError('child killed');
      when(() => supervisor.stopping).thenReturn(true);
      when(() => pipeline.run(any())).thenThrow(error);

      await expectLater(buildRun().run(), throwsA(same(error)));

      verifyNever(() => halts.reportHalt(any()));
      verifyNever(() => halts.crashHalt(any(), any()));
    },
  );

  test('needs-sync adds a GitHub running sync between preflight and the first step, else none (A17)', () async {
    u.files.write(u.paths.needsSync, '');

    await buildRun().run();

    expect(order, <String>[
      'preflight',
      'sync running',
      'step 01-01',
      'step 01-02',
    ]);

    order.clear();
    u.files.delete(u.paths.needsSync);
    await buildRun().run();

    expect(order, <String>['preflight', 'step 01-01', 'step 01-02']);
  });
}
