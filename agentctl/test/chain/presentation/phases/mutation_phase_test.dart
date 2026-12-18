import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show Role, role;
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/phases/mutation_phase.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

typedef _Brief = String Function(int, List<GateOutcome>, String?);

class _MockSurvivors extends Mock implements MutationSurvivors {}

class _MockNotes extends Mock implements ReviewerNotes {}

class _Climb {
  _Climb(this.key, this.role, this.gate, this.phase, this.brief);

  final String key;
  final String role;
  final List<String> gate;
  final String phase;
  final _Brief brief;
}

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockCommitter committer;
  late _MockSurvivors survivors;
  late _MockNotes notes;
  late MutationPhase phase;
  late Step step;
  late List<_Climb> climbs;
  late List<Map<String, String>> trailers;
  late List<LadderResult> results;

  const MutationHunk clockHunk = MutationHunk(
    file: 'packages/demo/lib/src/stamp.dart',
    header: '@@ -3,1 +3,1 @@',
    removed: <String>['  final DateTime at = DateTime.now();'],
    added: <String>['  final DateTime at = clock.now();'],
  );
  const MutationHunk guardHunk = MutationHunk(
    file: 'packages/demo/lib/src/guard.dart',
    header: '@@ -9,0 +9,3 @@',
    removed: <String>[],
    added: <String>['  if (value < 0) {', '    return null;', '  }'],
  );

  setUpAll(() {
    registerFallbackValue(role('test-writer'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(RunUnit().step('01-01'));
  });

  void build({
    required List<List<MutationHunk>> survivorRounds,
    List<LadderResult>? climbResults,
    int cap = 3,
    int tried = 1,
    int seconds = 0,
    int dropped = 0,
  }) {
    u = RunUnit(budgets: Budgets(mutationHunksPerStep: cap));
    step = u.step('01-01');
    ladder = MockLadder();
    committer = MockCommitter();
    survivors = _MockSurvivors();
    notes = _MockNotes();
    climbs = <_Climb>[];
    trailers = <Map<String, String>>[];
    results = <LadderResult>[
      ...(climbResults ?? <LadderResult>[const LadderResult(rung: 1)]),
    ];
    final List<List<MutationHunk>> rounds = <List<MutationHunk>>[
      ...survivorRounds,
    ];
    when(() => survivors.survivors(any(), cap: any(named: 'cap'))).thenAnswer(
      (_) async => MutationScan(
        tried: tried,
        survivors: rounds.length > 1 ? rounds.removeAt(0) : rounds.first,
        seconds: seconds,
        dropped: dropped,
      ),
    );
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
          n[#phase] as String,
          n[#brief] as _Brief,
        ),
      );
      return results.removeAt(0);
    });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((Invocation i) async {
      trailers.add(i.namedArguments[#trailers] as Map<String, String>);
      return 'abcdef123456';
    });
    phase = MutationPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ledger: u.ledger,
      ladder: ladder,
      committer: committer,
      survivors: survivors,
      notes: notes,
    );
  }

  LadderResult untestable(String claim) => LadderResult(
    rung: 1,
    dispute: AgentOutcome(
      sessionId: 's',
      structured: <String, Object?>{
        'dispute': <String, String>{'claim': claim},
      },
    ),
  );

  test('the mutation phase runs at order 25, between green and snap (S4)', () {
    build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
    u.commit('aaaaaaaa1', '01-01', 'green');
    expect(phase.order, 25);
    expect(phase.appliesTo(step), isTrue);
  });

  test(
    'a step without survivors dispatches no agent and writes no note (S4)',
    () async {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      await phase.run(step);

      expect(climbs, isEmpty);
      verifyNever(() => notes.add(any(), any()));
      verifyNever(
        () => committer.commitPhase(
          subject: any(named: 'subject'),
          trailers: any(named: 'trailers'),
          scope: any(named: 'scope'),
        ),
      );
    },
  );

  test('a survivor triggers exactly one test-writer red-fix climb carrying the hunk text in the ruling (S4)', () async {
    build(
      survivorRounds: <List<MutationHunk>>[
        <MutationHunk>[clockHunk],
        const <MutationHunk>[],
      ],
    );
    await phase.run(step);

    expect(climbs, hasLength(1));
    final _Climb c = climbs.single;
    expect(c.role, 'test-writer');
    expect(c.phase, 'red-fix');
    expect(c.gate, <String>['red', 'topic', '01-01', '--fix']);
    final String brief = c.brief(1, <GateOutcome>[], null);
    expect(brief, contains('packages/demo/lib/src/stamp.dart'));
    expect(brief, contains('DateTime.now()'));
    expect(brief, contains('clock.now()'));
  });

  test(
    'a red-fix that kills the survivor is re-checked once and committed (S4)',
    () async {
      build(
        survivorRounds: <List<MutationHunk>>[
          <MutationHunk>[clockHunk],
          const <MutationHunk>[],
        ],
      );
      await phase.run(step);

      verify(() => survivors.survivors(any(), cap: any(named: 'cap')))
          .called(2);
      expect(climbs, hasLength(1));
      expect(trailers, hasLength(1));
      expect(trailers.single, containsPair('Phase', 'red-fix'));
      expect(trailers.single, containsPair('Step', '01-01'));
      verifyNever(() => notes.add(any(), any()));
    },
  );

  test(
    'each survivor gets its own climb with its own hunk text (S4)',
    () async {
      build(
        survivorRounds: <List<MutationHunk>>[
          <MutationHunk>[clockHunk, guardHunk],
          const <MutationHunk>[],
        ],
        climbResults: <LadderResult>[
          const LadderResult(rung: 1),
          const LadderResult(rung: 1),
        ],
      );
      await phase.run(step);

      expect(climbs, hasLength(2));
      final String first = climbs[0].brief(1, <GateOutcome>[], null);
      final String second = climbs[1].brief(1, <GateOutcome>[], null);
      expect(first, contains('stamp.dart'));
      expect(first, isNot(contains('guard.dart')));
      expect(second, contains('guard.dart'));
      expect(second, contains('return null;'));
      expect(climbs.map((_Climb c) => c.key).toSet(), hasLength(2));
    },
  );

  test('an untestable verdict becomes a reviewer note naming the hunk and does not halt (S4)', () async {
    build(
      survivorRounds: <List<MutationHunk>>[
        <MutationHunk>[guardHunk],
      ],
      climbResults: <LadderResult>[
        untestable('defensive branch, unreachable through the public API'),
      ],
    );

    await phase.run(step);

    final List<dynamic> args = verify(
      () => notes.add(captureAny(), captureAny()),
    ).captured;
    expect(args[0], '01-01');
    expect(args[1], contains('defensive branch'));
    expect(args[1], contains('guard.dart'));
    expect(climbs, hasLength(1));
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  });

  List<MutationRow> mutationRows() =>
      u.ledger.rows().whereType<MutationRow>().toList();

  test('the configured cap is handed to the scan so the impl takes at most '
      'that many hunks (S3)', () async {
    build(
      cap: 2,
      tried: 2,
      dropped: 3,
      survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]],
    );
    await phase.run(step);

    verify(() => survivors.survivors(any(), cap: 2)).called(1);
  });

  test(
    'five hunks under cap 3 record 3 tried, 2 skipped, one note (S3)',
    () async {
      build(
        tried: 3,
        dropped: 2,
        seconds: 95,
        survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]],
      );
      await phase.run(step);

      final MutationRow row = mutationRows().single;
      expect(row.key, '01-01/mutation');
      expect(row.hunksTried, 3);
      expect(row.skipped, 2);
      final List<dynamic> args = verify(
        () => notes.add(captureAny(), captureAny()),
      ).captured;
      expect(args[0], '01-01');
      expect(args[1], contains('2'));
      expect(args[1], anyOf(contains('dropped'), contains('skipped')));
    },
  );

  test('no dropped hunks means no cap note and skipped stays 0 (S3)', () async {
    build(
      tried: 2,
      survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]],
    );
    await phase.run(step);

    expect(mutationRows().single.skipped, 0);
    verifyNever(() => notes.add(any(), any()));
  });

  test(
    'exactly one mutation row per step, even on a red-fix recheck (S3)',
    () async {
      build(
        tried: 4,
        seconds: 95,
        survivorRounds: <List<MutationHunk>>[
          <MutationHunk>[clockHunk, guardHunk],
          const <MutationHunk>[],
        ],
        climbResults: <LadderResult>[
          const LadderResult(rung: 1),
          const LadderResult(rung: 1),
        ],
      );
      await phase.run(step);

      final List<MutationRow> rows = mutationRows();
      expect(rows, hasLength(1));
      expect(rows.single.key, '01-01/mutation');
      expect(rows.single.hunksTried, 4);
      expect(rows.single.survivors, 2);
      expect(rows.single.seconds, 95);
    },
  );

  test(
    'a ledger row is written for a step with zero survivors too (S3)',
    () async {
      build(
        tried: 5,
        seconds: 12,
        survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]],
      );
      await phase.run(step);

      final MutationRow row = mutationRows().single;
      expect(row.hunksTried, 5);
      expect(row.survivors, 0);
      expect(row.seconds, 12);
    },
  );

  group('applicability and done marker (S5)', () {
    void green() => u.commit('aaaaaaaa1', '01-01', 'green');

    test('the phase does not apply to a step without a green commit', () {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      u.commit('aaaaaaaa1', '01-01', 'red');

      expect(phase.appliesTo(step), isFalse);
    });

    test('the phase applies once the step has a green commit', () {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      green();

      expect(phase.appliesTo(step), isTrue);
    });

    test('a green commit of another step does not make it apply', () {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      u.commit('aaaaaaaa1', '01-02', 'green');

      expect(phase.appliesTo(step), isFalse);
    });

    test('a step without red (tdd none) never applies, green or not', () {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      final Step none = Step.parse(
        'docs/specs/topic/chains/01-first/01-01-first.md',
        stepFile(id: '01-01', tdd: 'none'),
      );
      green();

      expect(phase.appliesTo(none), isFalse);
    });

    test('isDone is false for a green step with no mutation row, whether '
        'its last commit is green or absent', () {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      expect(phase.isDone(step), isFalse);
      green();
      expect(phase.isDone(step), isFalse);
    });

    test('a step with no survivors and no commit is done after one run and '
        'is not rerun on resume', () async {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      green();

      expect(phase.isDone(step), isFalse);
      await phase.run(step);

      verifyNever(
        () => committer.commitPhase(
          subject: any(named: 'subject'),
          trailers: any(named: 'trailers'),
          scope: any(named: 'scope'),
        ),
      );
      expect(phase.isDone(step), isTrue);
    });

    test('a mutation row of another step does not mark this step done', () {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      green();
      u.ledger.record(
        const LedgerRow.mutation(
          key: '01-02/mutation',
          hunksTried: 1,
          survivors: 0,
          seconds: 1,
        ),
      );

      expect(phase.isDone(step), isFalse);
    });

    test('isDone does not depend on the last commit trailer', () async {
      build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
      green();
      await phase.run(step);
      u.commit('bbbbbbbb2', '01-01', 'red-fix');

      expect(phase.isDone(step), isTrue);
    });
  });

  test('the phase writes its reviewer notes onto the mutation row', () async {
    build(
      survivorRounds: <List<MutationHunk>>[
        <MutationHunk>[clockHunk],
        const <MutationHunk>[],
      ],
      climbResults: <LadderResult>[untestable('no seam to inject a clock')],
      dropped: 2,
    );
    await phase.run(step);

    final MutationRow row = mutationRows().single;
    expect(row.notes, hasLength(2));
    expect(
      row.notes.any((String n) => n.contains('2 hunks were skipped')),
      isTrue,
    );
    expect(
      row.notes.any(
        (String n) =>
            n.contains('01-01') &&
            n.contains('packages/demo/lib/src/stamp.dart') &&
            n.contains('no seam to inject a clock'),
      ),
      isTrue,
    );
  });

  test('a clean step writes a row with no notes', () async {
    build(survivorRounds: <List<MutationHunk>>[const <MutationHunk>[]]);
    await phase.run(step);

    expect(mutationRows().single.notes, isEmpty);
  });
}
