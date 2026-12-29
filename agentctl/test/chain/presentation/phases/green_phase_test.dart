import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show Role, role;
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec.dart' show Chain;
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

typedef _Brief = String Function(int, List<GateOutcome>, String?);

class _Climb {
  _Climb(
    this.key,
    this.role,
    this.gate,
    this.gateFirst,
    this.startRung,
    this.brief,
  );

  final String key;
  final String role;
  final List<String> gate;
  final bool gateFirst;
  final int? startRung;
  final _Brief brief;
}

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockArbiter arbiter;
  late MockCommitter committer;
  late GreenPhase phase;
  late MockSpecDisputes specDisputes;
  late MockGateDisputes gateDisputes;
  late MockGateRunner gateRunner;
  late Step step;
  late List<_Climb> climbs;
  late List<String> events;
  late List<CommitScope> scopes;
  late List<Map<String, String>> trailers;

  setUpAll(() {
    registerFallbackValue(role('implementer'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(0, <String, Object?>{}, ''));
    registerFallbackValue(RunUnit().step('01-01'));
  });

  LadderResult dispute(
    int rung, {
    String testFile = 't.dart',
    GateOutcome? lastFailure,
  }) => LadderResult(
    rung: rung,
    lastFailure: lastFailure,
    dispute: AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{
        'dispute': <String, String>{
          'claim': 'the case is wrong',
          'test_file': testFile,
        },
      },
    ),
  );

  GateOutcome staticFailure(String key, List<String> values) => GateOutcome(
    1,
    <String, Object?>{'summary': '$key violation', key: values},
    '',
  );

  Map<String, Object?> ruling(String verdict) => <String, Object?>{
    'verdict': verdict,
    'authority': 'spec',
    'reasoning': 'because',
    'instructions': 'do it',
  };

  void build({
    required List<LadderResult> results,
    String tdd = 'strict',
    Budgets budgets = const Budgets(),
    List<Map<String, Object?>> rulings = const <Map<String, Object?>>[],
    bool selfHosting = false,
    GateOutcome? atDispute,
  }) {
    final RunUnit base = RunUnit(selfHosting: selfHosting);
    final String? text = tdd == 'strict'
        ? null
        : stepFile(id: '01-01', tdd: tdd, stubs: '');
    step = text == null
        ? base.step('01-01')
        : Step.parse(base.step('01-01').path, text);
    u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[step, base.step('01-02')],
      ]),
      budgets: budgets,
      selfHosting: selfHosting,
    )..seed(step, text);
    ladder = MockLadder();
    arbiter = MockArbiter();
    committer = MockCommitter();
    gateRunner = MockGateRunner();
    when(() => gateRunner.runGate(any(), key: any(named: 'key'))).thenAnswer(
      (_) async => atDispute ?? GateOutcome(0, <String, Object?>{}, ''),
    );
    climbs = <_Climb>[];
    events = <String>[];
    scopes = <CommitScope>[];
    trailers = <Map<String, String>>[];
    final List<LadderResult> queue = <LadderResult>[...results];
    final List<Map<String, Object?>> verdicts = <Map<String, Object?>>[
      ...rulings,
    ];
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        arbitrated: any(named: 'arbitrated'),
        inlined: any(named: 'inlined'),
        haltIf: any(named: 'haltIf'),
      ),
    ).thenAnswer((Invocation i) async {
      final Map<Symbol, dynamic> n = i.namedArguments;
      climbs.add(
        _Climb(
          n[#key] as String,
          (n[#role] as Role).name,
          n[#gate] as List<String>,
          (n[#gateFirst] as bool?) ?? false,
          n[#startRung] as int?,
          n[#brief] as _Brief,
        ),
      );
      events.add('climb ${n[#key]}');
      return queue.removeAt(0);
    });
    when(() => arbiter.arbitrate(any(), any())).thenAnswer((_) async {
      events.add('arbitrate');
      return verdicts.removeAt(0);
    });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((Invocation i) async {
      events.add('commit ${i.namedArguments[#subject]}');
      trailers.add(i.namedArguments[#trailers] as Map<String, String>);
      scopes.add(i.namedArguments[#scope] as CommitScope);
      return 'abcdef123456';
    });
    specDisputes = MockSpecDisputes();
    gateDisputes = MockGateDisputes();
    phase = GreenPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ledger: u.ledger,
      ladder: ladder,
      arbiter: arbiter,
      committer: committer,
      records: RunRecords(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        clock: u.clock,
      ),
      specDisputes: specDisputes,
      gateDisputes: gateDisputes,
      gateRunner: gateRunner,
      paths: u.paths,
    );
  }

  const Map<String, String> amendment = <String, String>{
    'sha': 'abc12345deadbeef',
    'summary': 's',
  };
  final Map<String, String> disputeMap = <String, String>{
    'claim': 'the case is wrong',
    'test_file': 't.dart',
  };

  Map<String, Object?> stubAmend() {
    final Map<String, Map<String, Object?>> entry =
        <String, Map<String, Object?>>{
          'dispute': disputeMap,
          'ruling': ruling('spec_wrong'),
          'amendment': amendment,
        };
    when(
      () => specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
    ).thenAnswer((_) async {
      events.add('amend');
      final String text = stepFile2(
        fields: <String, String>{'title': 'Amended'},
      );
      final Step amended = Step.parse(step.path, text);
      u.seed(amended, text);
      u.store.update((RunState v) {
        final Chain c = v.chain!;
        return v.copyWith(
          chain: Chain(c.number, c.dir, <Step>[
            for (final Step x in c.steps)
              if (x.id == amended.id) amended else x,
          ]),
        );
      });
      return entry;
    });
    return entry;
  }

  test("a passing arbitrated climb commits 'feat(demo): 01-01 green' with phase green and the rung (A13)", () async {
    build(results: <LadderResult>[const LadderResult(rung: 2)]);
    await phase.run(step);

    expect(climbs, hasLength(1));
    expect(climbs.single.key, '01-01/green');
    expect(climbs.single.role, 'implementer');
    expect(climbs.single.gate, <String>['green', 'topic', '01-01']);
    expect(events, <String>[
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    expect(trailers.single, containsPair('Phase', 'green'));
    expect(trailers.single, containsPair('Step', '01-01'));
    expect(trailers.single, containsPair('Rung', '2'));
    verifyNever(() => arbiter.arbitrate(any(), any()));
  });

  test(
    'under self hosting the green gate gets the trusted --config flag (A13)',
    () async {
      build(
        results: <LadderResult>[const LadderResult(rung: 1)],
        selfHosting: true,
      );
      await phase.run(step);

      expect(climbs.single.gate, <String>[
        'green',
        'topic',
        '01-01',
        '--config=/state/bin/config.yaml',
      ]);
    },
  );

  test('a test_wrong ruling runs a test-writer red-fix, commits the test fix, then climbs green (A13)', () async {
    build(
      results: <LadderResult>[
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: <Map<String, Object?>>[ruling('test_wrong')],
    );
    await phase.run(step);

    expect(events, <String>[
      'climb 01-01/green',
      'arbitrate',
      'climb 01-01/green/red-fix',
      'commit test(demo): 01-01 correct a pinned test',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    final _Climb fix = climbs[1];
    expect(fix.role, 'test-writer');
    expect(fix.gate, <String>['red', 'topic', '01-01', '--fix']);
    expect(trailers.first, containsPair('Phase', 'red-fix'));
    final bool Function(Change change) include = scopes.first.include!;
    expect(
      include(const Change('M', 'packages/demo/test/a_test.dart')),
      isTrue,
    );
    expect(include(const Change('M', 'packages/demo/lib/demo.dart')), isFalse);

    final List<RulingRow> rows = u.ledger
        .rows()
        .whereType<RulingRow>()
        .toList();
    expect(rows, hasLength(1));
    expect(rows.single.step, '01-01');
    expect(rows.single.verdict, 'test_wrong');
    final Map<String, Object?> saved = RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    ).disputes();
    expect(saved['01-01'], <Map<String, Map<String, Object?>>>[
      <String, Map<String, Object?>>{
        'dispute': <String, String>{
          'claim': 'the case is wrong',
          'test_file': 't.dart',
        },
        'ruling': ruling('test_wrong'),
      },
    ]);
  });

  test(
    'an all-test-side green failure reaches red-fix with its errors (#905)',
    () async {
      const String error = "MissingStubError: 'lookup' was called with no stub";
      build(
        results: <LadderResult>[
          LadderResult(
            rung: 0,
            testFailure: GateOutcome(1, <String, Object?>{
              'failing_errors': <String>[error],
            }, ''),
          ),
          const LadderResult(rung: 1),
          const LadderResult(rung: 2),
        ],
      );
      await phase.run(step);

      expect(events, <String>[
        'climb 01-01/green',
        'climb 01-01/green/red-fix',
        'commit test(demo): 01-01 correct a pinned test',
        'climb 01-01/green',
        'commit feat(demo): 01-01 green',
      ]);
      expect(climbs.map((_Climb c) => c.key), <String>[
        '01-01/green',
        '01-01/green/red-fix',
        '01-01/green',
      ]);
      expect(climbs[1].role, 'test-writer');
      expect(climbs[1].brief(1, <GateOutcome>[], null), contains(error));
      verifyNever(() => arbiter.arbitrate(any(), any()));

      final List<GateRow> rows = u.ledger
          .rows()
          .whereType<GateRow>()
          .where((GateRow r) => r.gate == 'green/auto-red-fix')
          .toList();
      expect(rows, hasLength(1));
      expect(rows.single.ok, isFalse);
      expect(rows.single.key, '01-01/green');
      expect(u.ledger.rows().whereType<RulingRow>(), isEmpty);
    },
  );

  test('a test-side failure after an implementer rung red-fixes tests only and resumes green from that rung', () async {
    build(
      results: <LadderResult>[
        LadderResult(
          rung: 2,
          testFailure: GateOutcome(1, <String, Object?>{
            'failing_errors': <String>[
              "MissingStubError: 'lookup' was called with no stub",
            ],
          }, ''),
        ),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
    );
    await phase.run(step);

    expect(events, <String>[
      'climb 01-01/green',
      'climb 01-01/green/red-fix',
      'commit test(demo): 01-01 correct a pinned test',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    expect(climbs[0].startRung, isNull);
    expect(climbs[1].role, 'test-writer');
    expect(
      climbs[1].brief(1, <GateOutcome>[], null),
      contains("The implementer's work in `lib/` stays as it is."),
    );
    expect(climbs[2].startRung, 2);

    final bool Function(Change change) include = scopes.first.include!;
    expect(include(const Change('M', 'packages/demo/lib/demo.dart')), isFalse);
    final List<dynamic> subjects = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).captured;
    expect(subjects, hasLength(2));
    expect(
      subjects.join('\n'),
      isNot(anyOf(contains('revert'), contains('reset'), contains('checkout'))),
    );
    verifyNever(() => arbiter.arbitrate(any(), any()));
  });

  LadderResult testSideFailure() => LadderResult(
    rung: 0,
    testFailure: GateOutcome(1, <String, Object?>{
      'failing_errors': <String>[
        "MissingStubError: 'lookup' was called with no stub",
      ],
    }, ''),
  );

  test(
    'repeated test-side green failures halt past disputes_per_step (#905)',
    () async {
      build(
        budgets: const Budgets(disputesPerStep: 2),
        results: <LadderResult>[
          testSideFailure(),
          const LadderResult(rung: 1),
          testSideFailure(),
          const LadderResult(rung: 1),
          testSideFailure(),
          const LadderResult(rung: 2),
        ],
      );

      await expectLater(phase.run(step), throwsA(isA<Halt>()));

      expect(climbs.map((_Climb c) => c.key), <String>[
        '01-01/green',
        '01-01/green/red-fix',
        '01-01/green',
        '01-01/green/red-fix',
        '01-01/green',
      ]);
      expect(events.where((String e) => e.startsWith('commit')), <String>[
        'commit test(demo): 01-01 correct a pinned test',
        'commit test(demo): 01-01 correct a pinned test',
      ]);
      verifyNever(() => arbiter.arbitrate(any(), any()));
    },
  );

  test(
    'the auto red-fix cap follows a custom disputes_per_step budget (#905)',
    () async {
      build(
        budgets: const Budgets(disputesPerStep: 1),
        results: <LadderResult>[
          testSideFailure(),
          const LadderResult(rung: 1),
          testSideFailure(),
          const LadderResult(rung: 2),
        ],
      );

      await expectLater(phase.run(step), throwsA(isA<Halt>()));

      expect(climbs.map((_Climb c) => c.key), <String>[
        '01-01/green',
        '01-01/green/red-fix',
        '01-01/green',
      ]);
      verifyNever(() => arbiter.arbitrate(any(), any()));
    },
  );

  test(
    'a green failure with a product error keeps the arbiter path (#905)',
    () async {
      build(
        results: <LadderResult>[dispute(2), const LadderResult(rung: 2)],
        rulings: <Map<String, Object?>>[ruling('implementer_wrong')],
      );
      await phase.run(step);

      expect(events, <String>[
        'climb 01-01/green',
        'arbitrate',
        'climb 01-01/green',
        'commit feat(demo): 01-01 green',
      ]);
      expect(
        u.ledger.rows().whereType<GateRow>().where(
          (GateRow r) => r.gate == 'green/auto-red-fix',
        ),
        isEmpty,
      );
    },
  );

  test('implementer_wrong re-climbs from the disputed rung and only the first climb gets gateFirst (A13)', () async {
    build(
      results: <LadderResult>[dispute(2), const LadderResult(rung: 2)],
      rulings: <Map<String, Object?>>[ruling('implementer_wrong')],
    );
    await phase.run(step, gateFirst: true);

    expect(climbs.map((_Climb c) => c.key), <String>[
      '01-01/green',
      '01-01/green',
    ]);
    expect(climbs.map((_Climb c) => c.gateFirst), <bool>[true, false]);
    expect(climbs.map((_Climb c) => c.startRung), <int?>[null, 2]);
    final String again = climbs[1].brief(1, <GateOutcome>[], null);
    expect(again, contains('Arbiter ruling on your test dispute'));
    expect(again, contains('**implementer_wrong** (spec): because'));
    expect(again, contains('do it'));
    expect(events.where((String e) => e.startsWith('commit')), <String>[
      'commit feat(demo): 01-01 green',
    ]);
  });

  test('dispute limits throw on the dispute past disputes_per_step, after its arbitrations (A13)', () async {
    build(
      results: <LadderResult>[
        dispute(1),
        const LadderResult(rung: 1),
        dispute(1),
        const LadderResult(rung: 1),
        dispute(1),
        const LadderResult(rung: 1),
        dispute(1),
      ],
      rulings: <Map<String, Object?>>[
        ruling('test_wrong'),
        ruling('test_wrong'),
        ruling('test_wrong'),
      ],
    );
    await expectLater(
      phase.run(step),
      throwsA(
        isA<Halt>().having(
          (Halt h) => h.reason,
          'reason',
          contains('test dispute 4 in one step'),
        ),
      ),
    );
    verify(() => arbiter.arbitrate(any(), any())).called(3);
  });

  test(
    'dispute limit follows a custom disputes_per_step budget (A13)',
    () async {
      build(
        budgets: const Budgets(disputesPerStep: 1),
        results: <LadderResult>[
          dispute(1),
          const LadderResult(rung: 1),
          dispute(1),
        ],
        rulings: <Map<String, Object?>>[ruling('test_wrong')],
      );
      await expectLater(
        phase.run(step),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            contains('test dispute 2 in one step'),
          ),
        ),
      );
      verify(() => arbiter.arbitrate(any(), any())).called(1);
    },
  );

  test(
    'implementer_wrong rulings do not count toward disputes_per_step (E3)',
    () async {
      build(
        budgets: const Budgets(disputesPerStep: 1),
        results: <LadderResult>[
          dispute(1),
          dispute(1),
          dispute(1),
          dispute(1),
          const LadderResult(rung: 2),
        ],
        rulings: <Map<String, Object?>>[
          ruling('implementer_wrong'),
          ruling('implementer_wrong'),
          ruling('implementer_wrong'),
          ruling('implementer_wrong'),
        ],
      );

      await phase.run(step);

      verify(() => arbiter.arbitrate(any(), any())).called(4);
      expect(events.last, 'commit feat(demo): 01-01 green');
    },
  );

  test('appliesTo is false only for a characterize step; isDone once a green commit of the step exists (A13)', () {
    build(results: <LadderResult>[]);
    final RunUnit base = RunUnit();
    for (final String tdd in <String>[
      'strict',
      'behaviour',
      'refactor',
      'none',
    ]) {
      final Step s = Step.parse(
        base.step('01-01').path,
        stepFile(id: '01-01', tdd: tdd, stubs: ''),
      );
      expect(phase.appliesTo(s), isTrue, reason: tdd);
    }
    final Step characterize = Step.parse(
      base.step('01-01').path,
      stepFile(id: '01-01', tdd: 'characterize', stubs: ''),
    );
    expect(phase.appliesTo(characterize), isFalse);

    expect(phase.isDone(step), isFalse);
    u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-02', 'green');
    expect(phase.isDone(step), isFalse);
    u.commit('cccccccc3', '01-01', 'green');
    expect(phase.isDone(step), isTrue);
  });

  test('the refactor green brief allows moving and splitting tests and forbids changing an assertion (A13)', () async {
    build(
      tdd: 'refactor',
      results: <LadderResult>[const LadderResult(rung: 1)],
    );
    await phase.run(step);

    final String text = climbs.single.brief(1, <GateOutcome>[], null);
    expect(text, contains('you may move and split code and test files'));
    expect(text, contains('Every test case keeps its exact name'));
    expect(text, contains('never change, weaken or delete an assertion'));
  });

  test(
    'the no-red green brief allows deleting only tests of deleted code (A13)',
    () async {
      build(tdd: 'none', results: <LadderResult>[const LadderResult(rung: 1)]);
      await phase.run(step);

      final String text = climbs.single.brief(1, <GateOutcome>[], null);
      expect(text, contains('Carry out every bullet of **Do**.'));
      expect(
        text,
        contains(
          'This step has no red phase; you may delete test files that only '
          'covered deleted code, never edit one.',
        ),
      );
    },
  );

  test('the strict green brief freezes the committed tests and names the stubs (A13)', () async {
    build(results: <LadderResult>[const LadderResult(rung: 1)]);
    await phase.run(step);

    final String text = climbs.single.brief(1, <GateOutcome>[], null);
    expect(text, contains("The step's tests are committed and frozen."));
    expect(text, contains('without touching any test file.'));
    expect(text, contains('Replace every `tdd-stub`.'));
  });

  test(
    'a test-side failure at rung 0 resumes green without a start rung (A13)',
    () async {
      build(
        results: <LadderResult>[
          LadderResult(
            rung: 0,
            testFailure: GateOutcome(1, <String, Object?>{
              'failing_errors': <String>['MissingStubError: lookup'],
            }, ''),
          ),
          const LadderResult(rung: 1),
          const LadderResult(rung: 1),
        ],
      );
      await phase.run(step);

      expect(climbs.map((_Climb c) => c.role), <String>[
        'implementer',
        'test-writer',
        'implementer',
      ]);
      expect(climbs.map((_Climb c) => c.startRung), <int?>[null, null, null]);
      expect(events.last, 'commit feat(demo): 01-01 green');
    },
  );

  void stubSettle() {
    when(
      () => gateDisputes.settle(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    ).thenAnswer((_) async {
      events.add('settle');
      return 'undo the change to lib/x.dart';
    });
  }

  test(
    'a dispute after an earlier static failure settles as a gate dispute (A33)',
    () async {
      build(
        results: <LadderResult>[
          dispute(
            2,
            lastFailure: staticFailure('outside_files', <String>[
              'M packages/demo/lib/x.dart',
            ]),
          ),
          const LadderResult(rung: 2),
        ],
      );
      stubSettle();
      await phase.run(step);

      verify(
        () => gateDisputes.settle(
          step,
          any(),
          phase: 'green',
          gate: any(named: 'gate', that: isNotEmpty),
        ),
      ).called(1);
      verifyNever(() => arbiter.arbitrate(any(), any()));
      verifyNever(() => gateRunner.runGate(any(), key: any(named: 'key')));
      expect(climbs.map((_Climb c) => c.role), <String>[
        'implementer',
        'implementer',
      ]);
      expect(climbs.map((_Climb c) => c.gateFirst), <bool>[false, false]);
      expect(climbs.map((_Climb c) => c.startRung), <int?>[null, 2]);
      expect(
        climbs[1].brief(1, <GateOutcome>[], null),
        contains('undo the change to lib/x.dart'),
      );
    },
  );

  for (final String key in <String>[
    'outside_files',
    'forbidden',
    'postconditions',
    'stub_drift',
    'outside_tests',
  ]) {
    test(
      'a dispute on a test file settles as a gate dispute on a fresh $key (A33)',
      () async {
        build(
          results: <LadderResult>[
            dispute(2, testFile: 'packages/demo/test/x_test.dart'),
            const LadderResult(rung: 2),
          ],
          atDispute: staticFailure(key, <String>['packages/demo/lib/x.dart']),
        );
        stubSettle();
        await phase.run(step);

        verify(() => gateRunner.runGate(any(), key: '01-01/green/dispute'))
            .called(1);
        verify(
          () => gateDisputes.settle(
            step,
            any(),
            phase: 'green',
            gate: any(named: 'gate', that: isNotEmpty),
          ),
        ).called(1);
        verifyNever(() => arbiter.arbitrate(any(), any()));
        expect(climbs.where((_Climb c) => c.role == 'test-writer'), isEmpty);
      },
    );
  }

  test(
    'a lib file dispute on failing tests takes the arbiter path (A33)',
    () async {
      build(
        results: <LadderResult>[
          dispute(2, testFile: 'packages/demo/lib/x.dart'),
          const LadderResult(rung: 2),
        ],
        rulings: <Map<String, Object?>>[ruling('implementer_wrong')],
        atDispute: GateOutcome(1, <String, Object?>{
          'summary': '1 planned test(s) fail',
          'failing_tests': <String>['a'],
        }, ''),
      );
      stubSettle();
      await phase.run(step);

      expect(events, <String>[
        'climb 01-01/green',
        'arbitrate',
        'climb 01-01/green',
        'commit feat(demo): 01-01 green',
      ]);
      verifyNever(
        () => gateDisputes.settle(
          any(),
          any(),
          phase: any(named: 'phase'),
          gate: any(named: 'gate'),
        ),
      );
    },
  );

  test('a dispute after an earlier attempt that failed on tests takes the arbiter path (A33)', () async {
    final GateOutcome testsFailed = GateOutcome(1, <String, Object?>{
      'summary': '1 planned test(s) fail',
      'failing_tests': <String>['a'],
    }, '');
    build(
      results: <LadderResult>[
        dispute(2, lastFailure: testsFailed),
        const LadderResult(rung: 2),
      ],
      rulings: <Map<String, Object?>>[ruling('implementer_wrong')],
      atDispute: testsFailed,
    );
    stubSettle();
    await phase.run(step);

    expect(events, <String>[
      'climb 01-01/green',
      'arbitrate',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    verifyNever(
      () => gateDisputes.settle(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    );
  });

  test(
    'a test dispute with a stray static violation stays on the arbiter (A33)',
    () async {
      build(
        results: <LadderResult>[dispute(2), const LadderResult(rung: 2)],
        rulings: <Map<String, Object?>>[ruling('implementer_wrong')],
        atDispute: GateOutcome(1, <String, Object?>{
          'summary': '1 planned test(s) fail',
          'failing_tests': <String>['a'],
        }, ''),
      );
      stubSettle();
      await phase.run(step);

      expect(events, <String>[
        'climb 01-01/green',
        'arbitrate',
        'climb 01-01/green',
        'commit feat(demo): 01-01 green',
      ]);
      verifyNever(
        () => gateDisputes.settle(
          any(),
          any(),
          phase: any(named: 'phase'),
          gate: any(named: 'gate'),
        ),
      );
    },
  );

  test('a diff verdict key that is present but empty does not route a dispute to the gate (A33)', () async {
    build(
      results: <LadderResult>[dispute(2), const LadderResult(rung: 2)],
      rulings: <Map<String, Object?>>[ruling('implementer_wrong')],
      atDispute: GateOutcome(1, <String, Object?>{
        'summary': 'verify failed',
        'outside_files': <String>[],
        'forbidden': <String>[],
        'postconditions': <String>[],
        'stub_drift': <String>[],
        'outside_tests': <String>[],
      }, ''),
    );
    stubSettle();
    await phase.run(step);

    expect(events, <String>[
      'climb 01-01/green',
      'arbitrate',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
  });

  test('a display-unavailable fresh gate run at dispute halts before the arbiter or a gate settle (A33)', () async {
    build(
      results: <LadderResult>[dispute(2)],
      atDispute: GateOutcome(1, <String, Object?>{
        'summary': 'display unavailable: x',
        'display_unavailable': <String>['x'],
      }, ''),
    );
    stubSettle();

    await expectLater(phase.run(step), throwsA(isA<Halt>()));

    verifyNever(() => arbiter.arbitrate(any(), any()));
    verifyNever(
      () => gateDisputes.settle(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    );
  });

  test('a spec_wrong ruling hands the dispute to SpecDisputes for the green phase (A1)', () async {
    build(
      results: <LadderResult>[
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: <Map<String, Object?>>[ruling('spec_wrong')],
    );
    stubAmend();
    await phase.run(step);

    verify(
      () => specDisputes.amend(
        step,
        disputeMap,
        ruling('spec_wrong'),
        phase: 'green',
      ),
    ).called(1);
  });

  test("after an amendment the red-fix runs on the amended step with the entry's ruling text (A4)", () async {
    build(
      results: <LadderResult>[
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: <Map<String, Object?>>[ruling('spec_wrong')],
    );
    final Map<String, Object?> entry = stubAmend();
    await phase.run(step);

    expect(events.take(4), <String>[
      'climb 01-01/green',
      'arbitrate',
      'amend',
      'climb 01-01/green/red-fix',
    ]);
    final String brief = climbs[1].brief(1, <GateOutcome>[], null);
    expect(climbs[1].role, 'test-writer');
    expect(brief, contains('title: Amended'));
    expect(brief, contains(rulingText(entry)));
    expect(brief, contains('**Amendment** (`abc12345`): s'));
    expect(events, contains('commit test(demo): 01-01 correct a pinned test'));
  });

  test("after the amendment's red-fix, green re-climbs from the disputed rung with ruling and note (A4)", () async {
    build(
      results: <LadderResult>[
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: <Map<String, Object?>>[ruling('spec_wrong')],
    );
    final Map<String, Object?> entry = stubAmend();
    await phase.run(step);

    expect(climbs.map((_Climb c) => c.key), <String>[
      '01-01/green',
      '01-01/green/red-fix',
      '01-01/green',
    ]);
    expect(climbs[2].startRung, 2);
    expect(climbs[2].gateFirst, isFalse);
    expect(
      climbs[2].brief(1, <GateOutcome>[], null),
      contains('${rulingText(entry)}\n\n$correctedNote'),
    );
    expect(events.last, 'commit feat(demo): 01-01 green');
  });

  test(
    'a halt from SpecDisputes stops green before any red-fix (A13)',
    () async {
      build(
        results: <LadderResult>[dispute(2)],
        rulings: <Map<String, Object?>>[ruling('spec_wrong')],
      );
      final Halt h = Halt('01-01 green', 'the arbiter ruled the spec wrong');
      when(
        () =>
            specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
      ).thenThrow(h);

      await expectLater(phase.run(step), throwsA(same(h)));

      expect(climbs.map((_Climb c) => c.key), <String>['01-01/green']);
      verifyNever(
        () => committer.commitPhase(
          subject: any(named: 'subject'),
          trailers: any(named: 'trailers'),
          scope: any(named: 'scope'),
        ),
      );
    },
  );

  test(
    'test_wrong and implementer_wrong rulings never reach SpecDisputes (A14)',
    () async {
      build(
        results: <LadderResult>[
          dispute(2),
          const LadderResult(rung: 1),
          dispute(2),
          const LadderResult(rung: 2),
        ],
        rulings: <Map<String, Object?>>[
          ruling('test_wrong'),
          ruling('implementer_wrong'),
        ],
      );
      await phase.run(step);

      expect(events.where((String e) => e == 'arbitrate'), hasLength(2));
      verifyNever(
        () =>
            specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
      );
    },
  );

  RunRecords recordsOf() => RunRecords(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    clock: u.clock,
  );

  Map<String, Object?> entryOf(String verdict, {bool amended = false}) =>
      <String, Object?>{
        'dispute': disputeMap,
        'ruling': ruling(verdict),
        if (amended) 'amendment': amendment,
      };

  String? rulingSection() {
    final String brief = climbs.first.brief(1, <GateOutcome>[], null);
    final RegExpMatch? m = RegExp(
      r'## Arbiter ruling on your test dispute\n\n([\s\S]*?)\n\n## ',
    ).firstMatch(brief);
    return m?.group(1);
  }

  test("amend as last commit red-fixes with the last entry's ruling before the first climb (A16)", () async {
    build(
      results: <LadderResult>[
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
    );
    final Map<String, Object?> first = entryOf('implementer_wrong');
    final Map<String, Object?> last = entryOf('spec_wrong', amended: true);
    recordsOf().saveDisputes(<String, Object?>{
      '01-01': <Map<String, Object?>>[first, last],
    });
    u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-01', 'amend');

    await phase.run(step);

    expect(events, <String>[
      'climb 01-01/green/red-fix',
      'commit test(demo): 01-01 correct a pinned test',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    expect(
      climbs.first.brief(1, <GateOutcome>[], null),
      contains(rulingText(last)),
    );
  });

  test("with no dispute entry the pending red-fix's text names the amend commit's sha8 (A16)", () async {
    build(
      results: <LadderResult>[
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
    );
    u
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('abc12345deadbeef', '01-01', 'amend');

    await phase.run(step);

    expect(climbs.first.key, '01-01/green/red-fix');
    expect(
      climbs.first.brief(1, <GateOutcome>[], null),
      contains('The step was amended in abc12345; correct the tests to it.'),
    );
  });

  test("a resumed green seeds the last entry's ruling and note for each verdict kind (A17)", () async {
    for (final Map<String, Object?> entry in <Map<String, Object?>>[
      entryOf('test_wrong'),
      entryOf('spec_wrong', amended: true),
    ]) {
      build(results: <LadderResult>[const LadderResult(rung: 2)]);
      recordsOf().saveDisputes(<String, Object?>{
        '01-01': <Map<String, Object?>>[entryOf('implementer_wrong'), entry],
      });
      u.commit('aaaaaaaa1', '01-01', 'red');

      await phase.run(step);

      expect(climbs.single.key, '01-01/green');
      expect(rulingSection(), '${rulingText(entry)}\n\n$correctedNote');
    }
  });

  test('for implementer_wrong and a refused spec_wrong the seeded ruling has no corrected note (A17)', () async {
    for (final Map<String, Object?> entry in <Map<String, Object?>>[
      entryOf('implementer_wrong'),
      entryOf('spec_wrong'),
    ]) {
      build(results: <LadderResult>[const LadderResult(rung: 2)]);
      recordsOf().saveDisputes(<String, Object?>{
        '01-01': <Map<String, Object?>>[entry],
      });
      u.commit('aaaaaaaa1', '01-01', 'red');

      await phase.run(step);

      expect(rulingSection(), rulingText(entry));
    }
  });

  test(
    'a step with no dispute entry starts with an empty ruling section (A17)',
    () async {
      build(results: <LadderResult>[const LadderResult(rung: 2)]);
      u.commit('aaaaaaaa1', '01-01', 'red');

      await phase.run(step);

      expect(
        climbs.single.brief(1, <GateOutcome>[], null),
        isNot(contains('Arbiter ruling')),
      );
    },
  );

  test("a green entry followed by a later gate entry seeds the green entry's ruling text (A32)", () async {
    build(results: <LadderResult>[const LadderResult(rung: 2)]);
    final Map<String, Object?> green = entryOf('implementer_wrong');
    final Map<String, Map<String, Object?>> gate =
        <String, Map<String, Object?>>{
          'dispute': <String, String>{...disputeMap, 'gate': 'check'},
          'ruling': <String, Object?>{
            ...ruling('test_wrong'),
            'reasoning': 'gate reasoning',
          },
        };
    recordsOf().saveDisputes(<String, Object?>{
      '01-01': <Map<String, Object?>>[green, gate],
    });
    u.commit('aaaaaaaa1', '01-01', 'red');

    await phase.run(step);

    expect(rulingSection(), rulingText(green));
  });
}
