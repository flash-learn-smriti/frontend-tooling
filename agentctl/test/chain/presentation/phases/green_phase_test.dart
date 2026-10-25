import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/orchestrator/roles.dart' show Role, role;
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/fake_github.dart';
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
    registerFallbackValue(GateOutcome(0, {}, ''));
    registerFallbackValue(RunUnit().step('01-01'));
  });

  LadderResult dispute(int rung) => LadderResult(
    rung: rung,
    dispute: const AgentOutcome(
      sessionId: 's',
      structured: {
        'dispute': {'claim': 'the case is wrong', 'test_file': 't.dart'},
      },
    ),
  );

  Map<String, Object?> ruling(String verdict) => {
    'verdict': verdict,
    'authority': 'spec',
    'reasoning': 'because',
    'instructions': 'do it',
  };

  void build({
    String tdd = 'strict',
    Budgets budgets = const Budgets(),
    required List<LadderResult> results,
    List<Map<String, Object?>> rulings = const [],
  }) {
    final base = RunUnit();
    final text = tdd == 'strict'
        ? null
        : stepFile(id: '01-01', tdd: tdd, stubs: '');
    step = text == null
        ? base.step('01-01')
        : Step.parse(base.step('01-01').path, text);
    u = RunUnit(
      plan: planOf([
        [step, base.step('01-02')],
      ]),
      budgets: budgets,
    );
    u.seed(step, text);
    ladder = MockLadder();
    arbiter = MockArbiter();
    committer = MockCommitter();
    climbs = [];
    events = [];
    scopes = [];
    trailers = [];
    final queue = [...results];
    final verdicts = [...rulings];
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
      ),
    ).thenAnswer((i) async {
      final n = i.namedArguments;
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
    ).thenAnswer((i) async {
      events.add('commit ${i.namedArguments[#subject]}');
      trailers.add(i.namedArguments[#trailers] as Map<String, String>);
      scopes.add(i.namedArguments[#scope] as CommitScope);
      return 'abcdef123456';
    });
    phase = GreenPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      repo: MockRepo(),
      github: FakeGitHub(),
      ledger: u.ledger,
      ladder: ladder,
      arbiter: arbiter,
      committer: committer,
      records: RunRecords(ctx: u.ctx, store: u.store, ws: u.ws, paths: u.paths),
      reporter: MockGitHubReporter(),
    );
  }

  test("a passing arbitrated climb of 01-01/green commits 'feat(demo): 01-01 green' with phase green and the rung (A13)", () async {
    build(results: [const LadderResult(rung: 2)]);
    await phase.run(step);

    expect(climbs, hasLength(1));
    expect(climbs.single.key, '01-01/green');
    expect(climbs.single.role, 'implementer');
    expect(climbs.single.gate, ['green', 'topic', '01-01']);
    expect(events, ['climb 01-01/green', 'commit feat(demo): 01-01 green']);
    expect(trailers.single, containsPair('Phase', 'green'));
    expect(trailers.single, containsPair('Step', '01-01'));
    expect(trailers.single, containsPair('Rung', '2'));
    verifyNever(() => arbiter.arbitrate(any(), any()));
  });

  test("a test_wrong ruling climbs 01-01/green/red-fix as test-writer with red --fix, commits 'test(demo): 01-01 correct a pinned test' staging only test files, records the ruling and the dispute, then climbs green again (A13)", () async {
    build(
      results: [
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: [ruling('test_wrong')],
    );
    await phase.run(step);

    expect(events, [
      'climb 01-01/green',
      'arbitrate',
      'climb 01-01/green/red-fix',
      'commit test(demo): 01-01 correct a pinned test',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    final fix = climbs[1];
    expect(fix.role, 'test-writer');
    expect(fix.gate, ['red', 'topic', '01-01', '--fix']);
    expect(trailers.first, containsPair('Phase', 'red-fix'));
    final include = scopes.first.include!;
    expect(
      include(const Change('M', 'packages/demo/test/a_test.dart')),
      isTrue,
    );
    expect(include(const Change('M', 'packages/demo/lib/demo.dart')), isFalse);

    final rows = u.ledger.rows().whereType<RulingRow>().toList();
    expect(rows, hasLength(1));
    expect(rows.single.step, '01-01');
    expect(rows.single.verdict, 'test_wrong');
    final saved = RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
    ).disputes();
    expect(saved['01-01'], [
      {
        'dispute': {'claim': 'the case is wrong', 'test_file': 't.dart'},
        'ruling': ruling('test_wrong'),
      },
    ]);
  });

  test('an implementer_wrong ruling climbs again from the disputed rung with the ruling in the brief, and only the first climb gets gateFirst (A13)', () async {
    build(
      results: [dispute(2), const LadderResult(rung: 2)],
      rulings: [ruling('implementer_wrong')],
    );
    await phase.run(step, gateFirst: true);

    expect(climbs.map((c) => c.key), ['01-01/green', '01-01/green']);
    expect(climbs.map((c) => c.gateFirst), [true, false]);
    expect(climbs.map((c) => c.startRung), [null, 2]);
    final again = climbs[1].brief(1, [], null);
    expect(again, contains('Arbiter ruling on your test dispute'));
    expect(again, contains('**implementer_wrong** (spec): because'));
    expect(again, contains('do it'));
    expect(events.where((e) => e.startsWith('commit')), [
      'commit feat(demo): 01-01 green',
    ]);
  });

  test("with disputes_per_step 2 the third dispute throws 'test dispute 3 in one step' after two arbitrations, and with 1 the second does (A13)", () async {
    build(
      results: [dispute(1), dispute(1), dispute(1)],
      rulings: [ruling('implementer_wrong'), ruling('implementer_wrong')],
    );
    await expectLater(
      phase.run(step),
      throwsA(
        isA<Halt>().having(
          (h) => h.reason,
          'reason',
          contains('test dispute 3 in one step'),
        ),
      ),
    );
    verify(() => arbiter.arbitrate(any(), any())).called(2);

    build(
      budgets: const Budgets(disputesPerStep: 1),
      results: [dispute(1), dispute(1)],
      rulings: [ruling('implementer_wrong')],
    );
    await expectLater(
      phase.run(step),
      throwsA(
        isA<Halt>().having(
          (h) => h.reason,
          'reason',
          contains('test dispute 2 in one step'),
        ),
      ),
    );
    verify(() => arbiter.arbitrate(any(), any())).called(1);
  });

  test('appliesTo is false only for a characterize step; isDone once a green commit of the step exists (A13)', () {
    build(results: []);
    final base = RunUnit();
    for (final tdd in ['strict', 'behaviour', 'refactor', 'none']) {
      final s = Step.parse(
        base.step('01-01').path,
        stepFile(id: '01-01', tdd: tdd, stubs: ''),
      );
      expect(phase.appliesTo(s), isTrue, reason: tdd);
    }
    final characterize = Step.parse(
      base.step('01-01').path,
      stepFile(id: '01-01', tdd: 'characterize', stubs: ''),
    );
    expect(phase.appliesTo(characterize), isFalse);

    expect(phase.isDone(step), isFalse);
    u.commit('aaaaaaaa1', '01-01', 'red');
    u.commit('bbbbbbbb2', '01-02', 'green');
    expect(phase.isDone(step), isFalse);
    u.commit('cccccccc3', '01-01', 'green');
    expect(phase.isDone(step), isTrue);
  });

  test('the refactor green brief allows moving and splitting tests and forbids changing an assertion (A13)', () async {
    build(tdd: 'refactor', results: [const LadderResult(rung: 1)]);
    await phase.run(step);

    final text = climbs.single.brief(1, [], null);
    expect(text, contains('you may move and split code and test files'));
    expect(text, contains('Every test case keeps its exact name'));
    expect(text, contains('never change, weaken or delete an assertion'));
  });
}
