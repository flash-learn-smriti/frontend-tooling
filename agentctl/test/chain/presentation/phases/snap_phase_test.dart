import 'package:agentctl/src/chain/presentation/phases/snap_phase.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockRunSupport support;
  late MockCommitter committer;
  late MockGateRunner gateRunner;
  late SnapPhase phase;
  late Step step;
  late List<List<String>> gates;
  late List<String> subjects;
  late List<Map<String, String>> trailers;

  setUpAll(() {
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  void build({required GateOutcome outcome}) {
    u = RunUnit();
    final String text = stepFile(
      id: '01-01',
      extra: 'goldens: [packages/demo/test/goldens/a_golden_test.dart]\n',
    );
    step = Step.parse(u.step('01-01').path, text);
    u.seed(step, text);
    support = MockRunSupport();
    committer = MockCommitter();
    gateRunner = MockGateRunner();
    gates = <List<String>>[];
    subjects = <String>[];
    trailers = <Map<String, String>>[];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((Invocation i) async {
          gates.add(i.positionalArguments.first as List<String>);
          return outcome;
        });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((Invocation i) async {
      subjects.add(i.namedArguments[#subject] as String);
      trailers.add(i.namedArguments[#trailers] as Map<String, String>);
      return 'abcdef123456';
    });
    phase = SnapPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      support: support,
      committer: committer,
      gateRunner: gateRunner,
    );
  }

  test(
    'appliesTo needs goldens:, isDone needs a snap commit, order is 30 (A13)',
    () {
      build(outcome: GateOutcome(0, <String, Object?>{}, ''));

      expect(phase.order, 30);
      expect(phase.appliesTo(step), isTrue);
      expect(phase.appliesTo(u.step('01-02')), isFalse);
      expect(phase.isDone(step), isFalse);
      u.commit('abcdef123456', '01-01', 'snap');
      expect(phase.isDone(step), isTrue);
      expect(phase.isDone(u.step('01-02')), isFalse);
    },
  );

  test('a passing snap marks the gate phase, runs the snap gate and commits the goldens (A13)', () async {
    build(outcome: GateOutcome(0, <String, Object?>{}, ''));
    await phase.run(step);

    verify(() => support.markGatePhase('01-01/snap')).called(1);
    expect(gates, <List<String>>[
      <String>['snap', 'topic', '01-01'],
    ]);
    expect(subjects, <String>['test(demo): 01-01 goldens']);
    expect(trailers.single, containsPair('Phase', 'snap'));
    expect(trailers.single, containsPair('Step', '01-01'));
  });

  test('a failing snap throws a non-overridable Halt carrying the summary and commits nothing (A13)', () async {
    build(
      outcome: GateOutcome(1, <String, Object?>{
        'summary': 'goldens unstable',
      }, ''),
    );

    await expectLater(
      phase.run(step),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01 snap')
            .having((Halt h) => h.reason, 'reason', 'goldens unstable')
            .having((Halt h) => h.step, 'step', '01-01')
            .having((Halt h) => h.overridable, 'overridable', isFalse),
      ),
    );
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  });
}
