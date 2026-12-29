import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec.dart' show Chain;
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/trailers.dart';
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
  brief: (n[#brief]! as String Function(int, List<GateOutcome>, String?))(
    1,
    <GateOutcome>[],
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
    registerFallbackValue(GateOutcome(0, <String, Object?>{}, ''));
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
    events = <String>[];
    commitArgs = <Map<String, Object?>>[];
    priors = <List<GateOutcome>>[];
    recorded = <Climb>[];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => outcome);
    when(climbCall).thenAnswer((Invocation i) async {
      final Map<Symbol, dynamic> n = i.namedArguments;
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
    ).thenAnswer((Invocation i) async {
      final Map<Symbol, dynamic> n = i.namedArguments;
      events.add('commit ${n[#subject]}');
      commitArgs.add(<String, Object?>{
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

  GateOutcome red(String key) => GateOutcome(1, <String, Object?>{
    key: <String>['x'],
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

  test('a missing-cases check climbs the fixer with the gate as prior, then commits fix and done (A13)', () async {
    final GateOutcome gate = red('missing_cases');
    final CheckPhase phase = build(gate);

    await phase.run(u.step('01-01'));

    expect(events, <String>[
      'climb 01-01/check fix',
      'commit fix(demo): 01-01 check',
      'commit ${u.step('01-01').commit}',
      'sync',
    ]);
    expect(priors.single, <GateOutcome>[gate]);
    expect(commitArgs.first['trailers'], containsPair('Phase', 'check-fix'));
    expect(commitArgs.first['trailers'], containsPair('Rung', '2'));
    expect(commitArgs.first['trailers'], containsPair('Step', '01-01'));
    expect(commitArgs.last['trailers'], containsPair('Phase', 'done'));
  });

  test("five non-overridable violations throw Halt at '01-01 check' with no climb or commit (A13)", () async {
    for (final String key in <String>[
      'outside_packages',
      'undeclared_images',
      'lost_cases',
      'weakened_tests',
      'pubspec_edits',
    ]) {
      final CheckPhase phase = build(red(key));

      await expectLater(
        phase.run(u.step('01-01')),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', '01-01 check')
              .having((Halt h) => h.overridable, 'overridable', isFalse),
        ),
        reason: key,
      );
      noClimbNoCommit();
    }
  });

  test(
    'a check that reports only a forbid match climbs the fixer (A13)',
    () async {
      final GateOutcome gate = red('forbidden');
      final CheckPhase phase = build(gate);

      await phase.run(u.step('01-01'));

      expect(events.first, 'climb 01-01/check fix');
      expect(priors.single, <GateOutcome>[gate]);
      expect(commitArgs.first['trailers'], containsPair('Phase', 'check-fix'));
    },
  );

  const LadderResult dispute = LadderResult(
    rung: 2,
    dispute: AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{'summary': 'Do forces a.dart'},
    ),
  );

  /// ponytail: Reads arguments by name because mocktail's `captureAny` order is
  /// not the parameter order, and a second `verify` skips calls the first one
  /// verified.
  void climbAnswers(List<LadderResult> results) {
    final List<LadderResult> queue = <LadderResult>[...results];
    when(climbCall).thenAnswer((Invocation i) async {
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

  test('the fixer climbs arbitrated; a test_dispute settles through GateDisputes for check (A29)', () async {
    final CheckPhase phase = build(red('outside_files'));
    climbAnswers(<LadderResult>[dispute, const LadderResult(rung: 2)]);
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
    final List<Climb> c = recorded;
    expect(c, hasLength(2));
    expect(c.map((Climb x) => x.arbitrated), everyElement(isTrue));
    final Halt? Function(GateOutcome) haltIf =
        c[0].haltIf! as Halt? Function(GateOutcome);
    final Halt? halt = haltIf(red('outside_packages'));
    expect(
      halt,
      isA<Halt>().having((Halt h) => h.where, 'where', '01-01 check'),
    );
    expect(haltIf(red('outside_files')), isNull);
  });

  test('after an amendment the check gate runs first and a pass commits the step done (A30)', () async {
    final CheckPhase phase = build(red('outside_files'));
    climbAnswers(<LadderResult>[dispute, const LadderResult(rung: 0)]);
    final String amendedText = stepFile2(
      fields: <String, String>{'title': 'Amended check title'},
    );
    final Step amended = Step.parse(u.step('01-01').path, amendedText);
    settleAnswers(() async {
      u.seed(amended, amendedText);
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

    await phase.run(u.step('01-01'));

    final List<Climb> c = recorded;
    expect(c, hasLength(2));
    expect(c[0].gateFirst, isFalse);
    expect(c[1].gateFirst, isTrue);
    expect(c[0].brief, isNot(contains('Amended check title')));
    expect(c[1].brief, contains('Amended check title'));
    expect(commitArgs.last['trailers'], containsPair('Phase', 'done'));
  });

  test('after any other ruling the fixer climbs again from the disputed rung with the ruling (A31)', () async {
    final CheckPhase phase = build(red('outside_files'));
    climbAnswers(<LadderResult>[dispute, const LadderResult(rung: 3)]);
    settleAnswers(() async => 'the file is not forced, undo it');

    await phase.run(u.step('01-01'));

    final List<Climb> c = recorded;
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
      final CheckPhase phase = build(red('outside_files'));

      await phase.run(u.step('01-01'));

      final String text = recorded.single.brief;
      expect(text, contains('`outside_files`'));
      expect(text, contains('test_dispute'));
    },
  );

  test(
    'the fixer brief names stub_drift, postconditions and test_dispute (A31)',
    () async {
      final CheckPhase phase = build(red('stub_drift'));

      await phase.run(u.step('01-01'));

      final String text = recorded.single.brief;
      expect(text, contains('`stub_drift`'));
      expect(text, contains('`postconditions`'));
      expect(text, contains('test_dispute'));
    },
  );

  test('outside_tests halts before any fixer (A29)', () async {
    final CheckPhase phase = build(red('outside_tests'));

    await expectLater(phase.run(u.step('01-01')), throwsA(isA<Halt>()));

    noClimbNoCommit();
  });

  test('outside_packages still halts before any fixer (A29)', () async {
    final CheckPhase phase = build(red('outside_packages'));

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

  test('a passing check commits the step subject as done with no climb, then syncs as running (A13)', () async {
    final CheckPhase phase = build(GateOutcome(0, <String, Object?>{}, ''));

    await phase.run(u.step('01-01'));

    expect(events, <String>['commit ${u.step('01-01').commit}', 'sync']);
    expect(commitArgs.single['body'], 'Step 01-01: Step 01-01');
    expect(commitArgs.single['trailers'], containsPair('Phase', 'done'));
    verify(() => reporter.syncGitHub('running')).called(1);
  });

  test('a broken gate (exit 2) halts at the check with its summary, before any fixer (A13)', () async {
    final CheckPhase phase = build(
      GateOutcome(2, <String, Object?>{'summary': 'gate crashed'}, ''),
    );

    await expectLater(
      phase.run(u.step('01-01')),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01 check')
            .having((Halt h) => h.reason, 'reason', 'gate crashed'),
      ),
    );

    noClimbNoCommit();
  });

  test('a fixer record in progress for this check skips the gate and climbs with no prior', () async {
    final CheckPhase phase = build(red('missing_cases'));
    InProgress(
      chain: u.ctx.tag,
      key: '01-01/check',
      role: 'fixer',
      rung: 0,
      attempt: 1,
      session: 's',
      model: 'm',
      effort: 'e',
    ).save(u.paths.inProgress, files: u.files);

    await phase.run(u.step('01-01'));

    verifyNever(() => gateRunner.runGate(any(), key: any(named: 'key')));
    expect(events.first, 'climb 01-01/check fix');
    expect(priors.single, isEmpty);
  });

  test(
    'a gate record in progress for this check runs the gate again first (A13)',
    () async {
      final GateOutcome gate = red('missing_cases');
      final CheckPhase phase = build(gate);
      InProgress(
        chain: u.ctx.tag,
        key: '01-01/check',
        role: 'gate',
        rung: 0,
        attempt: 1,
        session: 's',
        model: 'm',
        effort: 'e',
      ).save(u.paths.inProgress, files: u.files);

      await phase.run(u.step('01-01'));

      verify(() => gateRunner.runGate(any(), key: '01-01/check')).called(1);
      expect(priors.single, <GateOutcome>[gate]);
    },
  );

  test(
    'a dispute settled at rung 0 makes the next climb start from no rung',
    () async {
      final CheckPhase phase = build(red('outside_files'));
      climbAnswers(<LadderResult>[
        const LadderResult(
          rung: 0,
          dispute: AgentOutcome(
            sessionId: 's',
            structured: <String, Object?>{'summary': 'Do forces a.dart'},
          ),
        ),
        const LadderResult(rung: 2),
      ]);
      settleAnswers(() async => 'the file is not forced, undo it');

      await phase.run(u.step('01-01'));

      expect(recorded, hasLength(2));
      expect(recorded[1].startRung, isNull);
      expect(recorded[1].gateFirst, isFalse);
    },
  );

  test('a missing-cases brief without a red commit asks to add each listed case (A31)', () async {
    final CheckPhase phase = build(red('missing_cases'));

    await phase.run(u.step('01-01'));

    final String text = recorded.single.brief;
    expect(text, contains('add each listed case, named exactly as planned'));
    expect(text, isNot(contains('Restore those test files')));
  });

  test('a missing-cases brief with a red commit asks to restore tests from that commit (A31)', () async {
    final CheckPhase phase = build(red('missing_cases'));
    u.store.update(
      (RunState s) => s.copyWith(
        commits: <TrailerCommit>[
          const TrailerCommit('abc123', 'red 01-01', <String, String>{
            'Step': '01-01',
            'Phase': 'red',
          }),
        ],
      ),
    );

    await phase.run(u.step('01-01'));

    final String text = recorded.single.brief;
    expect(text, contains('Restore those test files from it'));
    expect(text, contains('git show abc123:<path>'));
    expect(text, isNot(contains('add each listed case')));
  });
}
