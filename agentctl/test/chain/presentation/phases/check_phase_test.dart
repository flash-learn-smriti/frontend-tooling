import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec.dart' show Chain;
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

typedef Climb = ({
  String brief,
  Object? arbitrated,
  Object? startRung,
  Object? gateFirst,
  Object? haltIf,
  Object? gate,
});

Climb climbOf(Map<Symbol, Object?> n) => (
  brief: (n[#brief] as String Function(int, List<GateOutcome>, String?))(
    1,
    [],
    null,
  ),
  arbitrated: n[#arbitrated],
  startRung: n[#startRung],
  gateFirst: n[#gateFirst],
  haltIf: n[#haltIf],
  gate: n[#gate],
);

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockGateRunner gateRunner;
  late MockCommitter committer;
  late MockRunSupport support;
  late MockGitHubReporter reporter;
  late MockGateDisputes disputes;
  late List<String> events;
  late List<Map<String, Object?>> commitArgs;
  late List<List<GateOutcome>> priors;
  late List<Climb> recorded;

  setUpAll(() {
    registerFallbackValue(role('fixer'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(0, {}, ''));
    registerFallbackValue(RunUnit().step('01-01'));
  });

  Future<LadderResult> climbCall() => ladder.climb(
    key: any(named: 'key'),
    role: any(named: 'role'),
    gate: any(named: 'gate'),
    phase: any(named: 'phase'),
    step: any(named: 'step'),
    brief: any(named: 'brief'),
    packages: any(named: 'packages'),
    inlined: any(named: 'inlined'),
    prior: any(named: 'prior'),
    arbitrated: any(named: 'arbitrated'),
    startRung: any(named: 'startRung'),
    gateFirst: any(named: 'gateFirst'),
    haltIf: any(named: 'haltIf'),
  );

  CheckPhase build(GateOutcome outcome) {
    u = RunUnit();
    u.seed(u.step('01-01'));
    ladder = MockLadder();
    gateRunner = MockGateRunner();
    committer = MockCommitter();
    support = MockRunSupport();
    when(() => support.clock).thenReturn(u.clock);
    reporter = MockGitHubReporter();
    disputes = MockGateDisputes();
    events = [];
    commitArgs = [];
    priors = [];
    recorded = [];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => outcome);
    when(climbCall).thenAnswer((i) async {
      final n = i.namedArguments;
      events.add('climb ${n[#key]} ${n[#phase]}');
      priors.add(n[#prior] as List<GateOutcome>);
      recorded.add(climbOf(n));
      return const LadderResult(rung: 2);
    });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((i) async {
      final n = i.namedArguments;
      events.add('commit ${n[#subject]}');
      commitArgs.add({
        'subject': n[#subject],
        'body': n[#body],
        'trailers': n[#trailers],
      });
      return 'abcdef012';
    });
    when(() => reporter.syncGitHub(any())).thenAnswer((_) async {
      events.add('sync');
    });
    return CheckPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      ladder: ladder,
      gateRunner: gateRunner,
      committer: committer,
      support: support,
      reporter: reporter,
      disputes: disputes,
    );
  }

  GateOutcome red(String key) => GateOutcome(1, {
    key: ['x'],
    'summary': 'check red',
  }, '');

  void noClimbNoCommit() {
    verifyNever(climbCall);
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  }

  test("a check with missing cases climbs the fixer on 01-01/check with the gate as prior, commits 'fix(demo): 01-01 check' with phase check-fix and the rung, then the done commit (A13)", () async {
    final gate = red('missing_cases');
    final phase = build(gate);

    await phase.run(u.step('01-01'));

    expect(events, [
      'climb 01-01/check fix',
      'commit fix(demo): 01-01 check',
      'commit ${u.step('01-01').commit}',
      'sync',
    ]);
    expect(priors.single, [gate]);
    expect(commitArgs.first['trailers'], containsPair('Phase', 'check-fix'));
    expect(commitArgs.first['trailers'], containsPair('Rung', '2'));
    expect(commitArgs.first['trailers'], containsPair('Step', '01-01'));
    expect(commitArgs.last['trailers'], containsPair('Phase', 'done'));
  });

  test("outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)", () async {
    for (final key in [
      'outside_packages',
      'undeclared_images',
      'lost_cases',
      'weakened_tests',
      'pubspec_edits',
    ]) {
      final phase = build(red(key));

      await expectLater(
        phase.run(u.step('01-01')),
        throwsA(
          isA<Halt>()
              .having((h) => h.where, 'where', '01-01 check')
              .having((h) => h.overridable, 'overridable', isFalse),
        ),
        reason: key,
      );
      noClimbNoCommit();
    }
  });

  test(
    'a check that reports only a forbid match climbs the fixer (A13)',
    () async {
      final gate = red('forbidden');
      final phase = build(gate);

      await phase.run(u.step('01-01'));

      expect(events.first, 'climb 01-01/check fix');
      expect(priors.single, [gate]);
      expect(commitArgs.first['trailers'], containsPair('Phase', 'check-fix'));
    },
  );

  const dispute = LadderResult(
    rung: 2,
    dispute: AgentOutcome(
      sessionId: 's',
      structured: {'summary': 'Do forces a.dart'},
    ),
  );

  /// Each climb's `brief` (rendered when the climb is called), `arbitrated`,
  /// `startRung`, `gateFirst` and `haltIf`, read by name from the stub's
  /// `namedArguments` (mocktail's `captureAny` order is not the parameter
  /// order, and a second `verify` skips calls the first one verified).
  void climbAnswers(List<LadderResult> results) {
    final queue = [...results];
    when(climbCall).thenAnswer((i) async {
      recorded.add(climbOf(i.namedArguments));
      return queue.removeAt(0);
    });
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

  test('the fixer climbs arbitrated, and a test_dispute is settled through GateDisputes for the check gate (A29)', () async {
    final phase = build(red('outside_files'));
    climbAnswers([dispute, const LadderResult(rung: 2)]);
    settleAnswers(() async => 'undo it');

    await phase.run(u.step('01-01'));

    verify(
      () => disputes.settle(
        any(),
        dispute,
        phase: 'check',
        gate: any(named: 'gate', that: equals(recorded[0].gate)),
      ),
    ).called(1);
    final c = recorded;
    expect(c, hasLength(2));
    expect(c.map((x) => x.arbitrated), everyElement(isTrue));
    final haltIf = c[0].haltIf! as Halt? Function(GateOutcome);
    final halt = haltIf(red('outside_packages'));
    expect(halt, isA<Halt>());
    expect(halt!.where, '01-01 check');
    expect(haltIf(red('outside_files')), isNull);
  });

  test('after an amendment the check gate runs first and a pass commits the step done (A30)', () async {
    final phase = build(red('outside_files'));
    climbAnswers([dispute, const LadderResult(rung: 0)]);
    final amendedText = stepFile2(
      id: '01-01',
      fields: {'title': 'Amended check title'},
    );
    final amended = Step.parse(u.step('01-01').path, amendedText);
    settleAnswers(() async {
      u.seed(amended, amendedText);
      u.store.update(
        (s) => s.copyWith(
          chain: Chain(s.chain!.number, s.chain!.dir, [
            amended,
            ...s.chain!.steps.skip(1),
          ]),
        ),
      );
      return null;
    });

    await phase.run(u.step('01-01'));

    final c = recorded;
    expect(c, hasLength(2));
    expect(c[0].gateFirst, isFalse);
    expect(c[1].gateFirst, isTrue);
    expect(c[0].brief, isNot(contains('Amended check title')));
    expect(c[1].brief, contains('Amended check title'));
    expect(commitArgs.last['trailers'], containsPair('Phase', 'done'));
  });

  test('after any other ruling the fixer climbs again from the disputed rung with the ruling in its brief (A31)', () async {
    final phase = build(red('outside_files'));
    climbAnswers([dispute, const LadderResult(rung: 3)]);
    settleAnswers(() async => 'the file is not forced, undo it');

    await phase.run(u.step('01-01'));

    final c = recorded;
    expect(c, hasLength(2));
    expect(c[1].gateFirst, isFalse);
    expect(c[1].startRung, dispute.rung);
    expect(c[0].brief, isNot(contains('the file is not forced, undo it')));
    expect(c[1].brief, contains('Arbiter ruling on your gate dispute'));
    expect(c[1].brief, contains('the file is not forced, undo it'));
  });

  test(
    'the fixer brief names outside_files and when to dispute it (A31)',
    () async {
      final phase = build(red('outside_files'));

      await phase.run(u.step('01-01'));

      final text = recorded.single.brief;
      expect(text, contains('`outside_files`'));
      expect(text, contains('test_dispute'));
    },
  );

  test('outside_packages still halts before any fixer (A29)', () async {
    final phase = build(red('outside_packages'));

    await expectLater(phase.run(u.step('01-01')), throwsA(isA<Halt>()));

    noClimbNoCommit();
    verifyNever(
      () => disputes.settle(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    );
  });

  test("a passing check commits the step's commit subject with body 'Step 01-01: Step 01-01' and phase done, with no climb, then syncs GitHub as running (A13)", () async {
    final phase = build(GateOutcome(0, {}, ''));

    await phase.run(u.step('01-01'));

    expect(events, ['commit ${u.step('01-01').commit}', 'sync']);
    expect(commitArgs.single['body'], 'Step 01-01: Step 01-01');
    expect(commitArgs.single['trailers'], containsPair('Phase', 'done'));
    verify(() => reporter.syncGitHub('running')).called(1);
  });
}
