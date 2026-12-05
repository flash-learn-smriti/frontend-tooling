import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show Role, role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec.dart' show Chain;
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

typedef _Brief = String Function(int, List<GateOutcome>, String?);
typedef _HaltIf = Halt? Function(GateOutcome);

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockCommitter committer;
  late MockGateDisputes disputes;
  late RedPhase phase;
  late Step step;

  setUpAll(() {
    registerFallbackValue(role('test-writer'));
    registerFallbackValue(RunUnit().step('01-01'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(0, <String, Object?>{}, ''));
  });

  void build(String tdd) {
    final String? text = tdd == 'strict'
        ? null
        : stepFile(id: '01-01', tdd: tdd, stubs: '');
    final RunUnit base = RunUnit();
    step = text == null
        ? base.step('01-01')
        : Step.parse(base.step('01-01').path, text);
    u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[step, base.step('01-02')],
      ]),
    )..seed(step, text);
    ladder = MockLadder();
    committer = MockCommitter();
    disputes = MockGateDisputes();
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer((_) async => const LadderResult(rung: 2));
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((_) async => 'abcdef123456');
    phase = RedPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ladder: ladder,
      committer: committer,
      disputes: disputes,
    );
  }

  Future<({_Brief brief, _HaltIf? haltIf})> runAndCapture() async {
    await phase.run(step);
    final List<dynamic> c = verify(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: captureAny(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: captureAny(named: 'haltIf'),
        inlined: any(named: 'inlined'),
      ),
    ).captured;
    return (brief: c[0] as _Brief, haltIf: c[1] as _HaltIf?);
  }

  test('a strict step climbs 01-01/red as test-writer and commits the pin step as red (A13)', () async {
    build('strict');
    await phase.run(step);

    final List<dynamic> climb = verify(
      () => ladder.climb(
        key: captureAny(named: 'key'),
        role: captureAny(named: 'role'),
        gate: captureAny(named: 'gate'),
        phase: captureAny(named: 'phase'),
        step: captureAny(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: captureAny(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
      ),
    ).captured;
    expect(climb[0], '01-01/red');
    expect((climb[1] as Role).name, 'test-writer');
    expect(climb[2], <String>['red', 'topic', '01-01']);
    expect(climb[3], 'red');
    expect(climb[4], '01-01');
    expect(climb[5], u.ws.packageDir('demo'));

    final List<dynamic> commit = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).captured;
    expect(commit[0], 'test(demo): 01-01 pin step 01-01');
    expect(commit[1], containsPair('Phase', 'red'));
    expect(commit[1], containsPair('Step', '01-01'));
    expect(commit[1], containsPair('Rung', '2'));
  });

  test('the strict red brief asks for tdd-stub stubs and names the red self-check (A13)', () async {
    build('strict');
    final String text = (await runAndCapture()).brief(1, <GateOutcome>[], null);

    expect(text, contains('tdd-stub'));
    expect(text, contains('red topic 01-01'));
  });

  test('the characterize red brief calls a failing case a finding and names no red self-check (A13)', () async {
    build('characterize');
    final String text = (await runAndCapture()).brief(1, <GateOutcome>[], null);

    expect(text, contains('finding'));
    expect(text, isNot(contains('tdd-stub')));
    expect(text, isNot(contains('red topic 01-01')));
  });

  test("strict and characterize red briefs keep versions the plan's and name test_dispute (A13)", () async {
    for (final String tdd in <String>['strict', 'characterize']) {
      build(tdd);
      final String text = (await runAndCapture()).brief(
        1,
        <GateOutcome>[],
        null,
      );

      expect(
        text,
        contains("Dependencies and versions are the plan's"),
        reason: tdd,
      );
      expect(text, contains('test_dispute'), reason: tdd);
      expect(text, contains('no `pubspec.yaml`'), reason: tdd);
      expect(
        text,
        contains('A **Do** bullet that bumps a version'),
        reason: tdd,
      );
    }
  });

  test('the characterize haltIf halts at 01-01/red for failing cases and is null when none fail (A13)', () async {
    build('characterize');
    final _HaltIf haltIf = (await runAndCapture()).haltIf!;

    final Halt? halt = haltIf(
      GateOutcome(1, <String, Object?>{
        'summary': '1 characterize case failed',
        'characterize_failing': <String>['answers 42'],
      }, ''),
    );
    expect(halt, isNotNull);
    expect(halt!.where, '01-01/red');
    expect(halt.reason, '1 characterize case failed');
    expect(halt.step, '01-01');
    expect(halt.details, contains('answers 42'));

    expect(
      haltIf(
        GateOutcome(0, <String, Object?>{
          'characterize_failing': <String>[],
        }, ''),
      ),
      isNull,
    );
  });

  test('appliesTo covers strict and characterize only; isDone needs a red commit in the chain (A13)', () {
    build('strict');
    for (final String tdd in <String>[
      'strict',
      'characterize',
      'refactor',
      'none',
    ]) {
      final Step s = Step.parse(
        step.path,
        stepFile(id: '01-01', tdd: tdd, stubs: ''),
      );
      expect(
        phase.appliesTo(s),
        tdd == 'strict' || tdd == 'characterize',
        reason: tdd,
      );
    }

    expect(phase.isDone(step), isFalse);
    u.commit('aaaaaaaa1', '01-01', 'red');
    expect(phase.isDone(step), isTrue);
    expect(phase.isDone(u.step('01-02')), isFalse);
  });

  const LadderResult dispute = LadderResult(
    rung: 2,
    dispute: AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{'summary': 'already passes'},
    ),
  );

  List<List<Object?>> climbs() {
    final List<dynamic> c = verify(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: captureAny(named: 'brief'),
        gateFirst: captureAny(named: 'gateFirst'),
        arbitrated: captureAny(named: 'arbitrated'),
        startRung: captureAny(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
      ),
    ).captured;
    return <List<Object?>>[
      for (int i = 0; i < c.length; i += 4) c.sublist(i, i + 4),
    ];
  }

  void climbAnswers(List<LadderResult> results) {
    final List<LadderResult> queue = <LadderResult>[...results];
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer((_) async => queue.removeAt(0));
  }

  void settleAnswers(Future<String?> Function() answer) {
    when(
      () => disputes.settle(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    ).thenAnswer((_) => answer());
  }

  test('red climbs arbitrated, and a test_dispute is settled through GateDisputes for the red gate (A29)', () async {
    build('strict');
    climbAnswers(<LadderResult>[dispute, const LadderResult(rung: 2)]);
    settleAnswers(() async => 'keep going');

    await phase.run(step);

    verify(
      () => disputes.settle(
        step,
        dispute,
        phase: 'red',
        gate: <String>['red', 'topic', '01-01'],
      ),
    ).called(1);
    final List<List<Object?>> c = climbs();
    expect(c, hasLength(2));
    expect(c.map((List<Object?> x) => x[2]), everyElement(isTrue));
    verify(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).called(1);
  });

  test('after an amendment red climbs again from the gate on the amended step (A30)', () async {
    build('strict');
    climbAnswers(<LadderResult>[dispute, const LadderResult(rung: 0)]);
    final Step amended = Step.parse(
      step.path,
      stepFile2(fields: <String, String>{'title': 'Amended red title'}),
    );
    settleAnswers(() async {
      u.store.update(
        (RunState s) => s.copyWith(
          chain: Chain(s.chain!.number, s.chain!.dir, <Step>[
            amended,
            ...s.chain!.steps.skip(1),
          ]),
        ),
      );
      return null;
    });

    await phase.run(step);

    final List<List<Object?>> c = climbs();
    expect(c, hasLength(2));
    expect(c[0][1], isFalse);
    expect(c[1][1], isTrue);
    expect(
      (c[0][0]! as _Brief)(1, <GateOutcome>[], null),
      isNot(contains('Amended red title')),
    );
    expect(
      (c[1][0]! as _Brief)(1, <GateOutcome>[], null),
      contains('Amended red title'),
    );
  });

  test('after any other ruling red climbs again from the disputed rung with the ruling in its brief (A31)', () async {
    build('strict');
    climbAnswers(<LadderResult>[dispute, const LadderResult(rung: 3)]);
    settleAnswers(() async => 'the cases are fine, keep them');

    await phase.run(step);

    final List<List<Object?>> c = climbs();
    expect(c, hasLength(2));
    expect(c[1][1], isFalse);
    expect(c[1][3], dispute.rung);
    final String first = (c[0][0]! as _Brief)(1, <GateOutcome>[], null);
    final String second = (c[1][0]! as _Brief)(1, <GateOutcome>[], null);
    expect(first, isNot(contains('the cases are fine, keep them')));
    expect(second, contains('Arbiter ruling on your gate dispute'));
    expect(second, contains('the cases are fine, keep them'));
  });

  test('a red that passes without a dispute commits as today (A29)', () async {
    build('strict');

    await phase.run(step);

    verifyNever(
      () => disputes.settle(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    );
    final List<dynamic> commit = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).captured;
    expect(commit[0], 'test(demo): 01-01 pin step 01-01');
    expect(commit[1], containsPair('Phase', 'red'));
  });
}
