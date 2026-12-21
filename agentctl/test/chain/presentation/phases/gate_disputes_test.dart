import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/presentation/phases/gate_disputes.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockArbiter arbiter;
  late MockSpecDisputes specDisputes;
  late RunRecords records;
  late GateDisputes disputes;

  const List<String> gate = <String>['check', 'topic', '01-01'];
  const String claim = 'S\n\nN';
  const Map<String, Object?> dispute = <String, Object?>{
    'gate': 'check',
    'claim': claim,
  };
  const LadderResult r = LadderResult(
    rung: 2,
    dispute: AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{
        'status': 'test_dispute',
        'summary': 'S',
        'notes': 'N',
      },
    ),
  );

  Map<String, Object?> ruling(String verdict) => <String, Object?>{
    'verdict': verdict,
    'authority': 'a',
    'reasoning': 'because',
    'instructions': 'do this',
  };

  setUpAll(() {
    registerFallbackValue(RunUnit().step('01-01'));
    registerFallbackValue(<String, Object?>{});
  });

  void build({Budgets budgets = const Budgets()}) {
    u = RunUnit(budgets: budgets);
    u.seed(u.step('01-01'));
    arbiter = MockArbiter();
    specDisputes = MockSpecDisputes();
    records = RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    );
    disputes = GateDisputes(
      ctx: u.ctx,
      store: u.store,
      arbiter: arbiter,
      specDisputes: specDisputes,
      records: records,
      ledger: u.ledger,
    );
  }

  void rule(String verdict) {
    when(
      () => arbiter.arbitrateGate(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    ).thenAnswer((_) async => ruling(verdict));
  }

  Future<String?> settle({String phase = 'check'}) =>
      disputes.settle(u.step('01-01'), r, phase: phase, gate: gate);

  test("a dispute is arbitrated for its gate and saved with the gate's name in "
      "the step's disputes (A29)", () async {
    build();
    rule('test_wrong');

    await settle();

    verify(
      () => arbiter.arbitrateGate(any(), dispute, phase: 'check', gate: gate),
    ).called(1);
    expect(records.disputes()['01-01'], <Map<String, Map<String, Object?>>>[
      <String, Map<String, Object?>>{
        'dispute': dispute,
        'ruling': ruling('test_wrong'),
      },
    ]);
  });

  test(
    'implementer_wrong rulings do not count toward disputes_per_step (E3)',
    () async {
      build(budgets: const Budgets(disputesPerStep: 2));
      rule('test_wrong');
      records.saveDisputes(<String, Object?>{
        '01-01': <Map<String, Map<String, Object?>>>[
          for (int i = 0; i < 4; i++)
            <String, Map<String, Object?>>{
              'dispute': <String, String>{'claim': 'c$i'},
              'ruling': ruling('implementer_wrong'),
            },
          <String, Map<String, Object?>>{
            'dispute': <String, String>{'claim': 'x'},
            'ruling': ruling('test_wrong'),
          },
        ],
      });

      await settle(phase: 'red');

      verify(
        () => arbiter.arbitrateGate(any(), any(), phase: 'red', gate: gate),
      ).called(1);
    },
  );

  test('other rulings still count toward disputes_per_step beside '
      'implementer_wrong ones (E3)', () async {
    build(budgets: const Budgets(disputesPerStep: 2));
    rule('test_wrong');
    records.saveDisputes(<String, Object?>{
      '01-01': <Map<String, Map<String, Object?>>>[
        <String, Map<String, Object?>>{
          'dispute': <String, String>{'claim': 'a'},
          'ruling': ruling('implementer_wrong'),
        },
        <String, Map<String, Object?>>{
          'dispute': <String, String>{'claim': 'b'},
          'ruling': ruling('test_wrong'),
        },
        <String, Map<String, Object?>>{
          'dispute': <String, String>{'claim': 'c'},
          'ruling': ruling('spec_wrong'),
        },
      ],
    });

    await expectLater(
      settle(phase: 'red'),
      throwsA(
        isA<Halt>().having(
          (Halt h) => h.reason,
          'reason',
          contains('gate dispute 3'),
        ),
      ),
    );
  });

  test("a dispute past disputes_per_step halts before the arbiter, green's "
      'disputes counting too (A29)', () async {
    build();
    rule('test_wrong');
    records.saveDisputes(<String, Object?>{
      '01-01': <Map<String, Map<String, Object?>>>[
        for (int i = 0; i < 3; i++)
          <String, Map<String, Object?>>{
            'dispute': <String, String>{'claim': 'c$i'},
            'ruling': ruling('test_wrong'),
          },
      ],
    });

    await expectLater(
      settle(phase: 'red'),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01 red')
            .having((Halt h) => h.reason, 'reason', contains('gate dispute 4'))
            .having((Halt h) => h.overridable, 'overridable', isTrue)
            .having((Halt h) => h.deferrable, 'deferrable', isTrue),
      ),
    );
    verifyNever(
      () => arbiter.arbitrateGate(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    );
  });

  test('the ruling is recorded in the ledger (A29)', () async {
    build();
    rule('test_wrong');

    await settle();

    final List<RulingRow> rows = u.ledger
        .rows()
        .whereType<RulingRow>()
        .toList();
    expect(rows, hasLength(1));
    expect(rows.single.step, '01-01');
    expect(rows.single.verdict, 'test_wrong');
  });

  test('a spec_wrong ruling goes to SpecDisputes for the phase and settles '
      'to null (A30)', () async {
    build();
    rule('spec_wrong');
    when(
      () => specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
    ).thenAnswer((_) async => <String, Object?>{'dispute': dispute});

    final String? result = await settle(phase: 'red');

    expect(result, isNull);
    verify(
      () => specDisputes.amend(
        any(),
        dispute,
        ruling('spec_wrong'),
        phase: 'red',
      ),
    ).called(1);
  });

  LadderResult greenDispute() => LadderResult(
    rung: 2,
    lastFailure: GateOutcome(1, <String, Object?>{
      'summary': 'lib/ files outside files: M packages/demo/lib/x.dart',
      'outside_files': <String>['M packages/demo/lib/x.dart'],
    }, ''),
    dispute: const AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{
        'status': 'test_dispute',
        'summary': 'S',
        'notes': 'N',
        'dispute': <String, String>{'claim': 'C'},
      },
    ),
  );

  test('a green dispute after a static failure saves the earlier gate result with the claim (A33)', () async {
    build();
    rule('implementer_wrong');

    await disputes.settle(
      u.step('01-01'),
      greenDispute(),
      phase: 'green',
      gate: gate,
    );

    final Map<String, Object?> saved =
        (records.disputes()['01-01']! as List<Object?>).single!
            as Map<String, Object?>;
    final Map<String, Object?> saidDispute =
        saved['dispute']! as Map<String, Object?>;
    expect(
      saidDispute['earlier_gate_result'],
      'lib/ files outside files: M packages/demo/lib/x.dart',
    );
    expect(saidDispute['claim'], contains('C'));
  });

  test(
    'a check dispute with a static failure saves no earlier gate result (A33)',
    () async {
      build();
      rule('implementer_wrong');

      await disputes.settle(
        u.step('01-01'),
        greenDispute(),
        phase: 'check',
        gate: gate,
      );

      final Map<String, Object?> saved =
          (records.disputes()['01-01']! as List<Object?>).single!
              as Map<String, Object?>;
      final Map<String, Object?> saidDispute =
          saved['dispute']! as Map<String, Object?>;
      expect(saidDispute.containsKey('earlier_gate_result'), isFalse);
    },
  );

  test('any other ruling settles to its ruling text (A31)', () async {
    build();
    rule('implementation_wrong');

    final String? result = await settle();

    expect(
      result,
      rulingText(<String, Object?>{
        'dispute': dispute,
        'ruling': ruling('implementation_wrong'),
      }),
    );
    verifyNever(
      () => specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
    );
  });
}
