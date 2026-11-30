import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart' show Role, role;
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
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
        haltIf: any(named: 'haltIf'),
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
    specDisputes = MockSpecDisputes();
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
    );
  }

  const amendment = {'sha': 'abc12345deadbeef', 'summary': 's'};
  final disputeMap = {'claim': 'the case is wrong', 'test_file': 't.dart'};

  /// Stubs `amend` to answer the entry, with 01-01 replaced by an `Amended` one.
  Map<String, Object?> stubAmend() {
    final entry = {
      'dispute': disputeMap,
      'ruling': ruling('spec_wrong'),
      'amendment': amendment,
    };
    when(
      () => specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
    ).thenAnswer((_) async {
      events.add('amend');
      final text = stepFile2(fields: {'title': 'Amended'});
      final amended = Step.parse(step.path, text);
      u.seed(amended, text);
      u.store.update((v) {
        final c = v.chain!;
        return v.copyWith(
          chain: Chain(c.number, c.dir, [
            for (final x in c.steps) x.id == amended.id ? amended : x,
          ]),
        );
      });
      return entry;
    });
    return entry;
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
      clock: u.clock,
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

  test('a spec_wrong ruling hands the dispute to SpecDisputes for the green phase (A1)', () async {
    build(
      results: [
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: [ruling('spec_wrong')],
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
      results: [
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: [ruling('spec_wrong')],
    );
    final entry = stubAmend();
    await phase.run(step);

    expect(events.take(4), [
      'climb 01-01/green',
      'arbitrate',
      'amend',
      'climb 01-01/green/red-fix',
    ]);
    final brief = climbs[1].brief(1, [], null);
    expect(climbs[1].role, 'test-writer');
    expect(brief, contains('title: Amended'));
    expect(brief, contains(rulingText(entry)));
    expect(brief, contains('**Amendment** (`abc12345`): s'));
    expect(events, contains('commit test(demo): 01-01 correct a pinned test'));
  });

  test("after the amendment's red-fix green climbs again from the disputed rung with the ruling text and the corrected note (A4)", () async {
    build(
      results: [
        dispute(2),
        const LadderResult(rung: 1),
        const LadderResult(rung: 2),
      ],
      rulings: [ruling('spec_wrong')],
    );
    final entry = stubAmend();
    await phase.run(step);

    expect(climbs.map((c) => c.key), [
      '01-01/green',
      '01-01/green/red-fix',
      '01-01/green',
    ]);
    expect(climbs[2].startRung, 2);
    expect(climbs[2].gateFirst, isFalse);
    expect(
      climbs[2].brief(1, [], null),
      contains('${rulingText(entry)}\n\n$correctedNote'),
    );
    expect(events.last, 'commit feat(demo): 01-01 green');
  });

  test(
    'a halt from SpecDisputes stops green before any red-fix (A13)',
    () async {
      build(results: [dispute(2)], rulings: [ruling('spec_wrong')]);
      final h = Halt('01-01 green', 'the arbiter ruled the spec wrong');
      when(
        () =>
            specDisputes.amend(any(), any(), any(), phase: any(named: 'phase')),
      ).thenThrow(h);

      await expectLater(phase.run(step), throwsA(same(h)));

      expect(climbs.map((c) => c.key), ['01-01/green']);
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
        results: [
          dispute(2),
          const LadderResult(rung: 1),
          dispute(2),
          const LadderResult(rung: 2),
        ],
        rulings: [ruling('test_wrong'), ruling('implementer_wrong')],
      );
      await phase.run(step);

      expect(events.where((e) => e == 'arbitrate'), hasLength(2));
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

  Map<String, Object?> entryOf(String verdict, {bool amended = false}) => {
    'dispute': disputeMap,
    'ruling': ruling(verdict),
    if (amended) 'amendment': amendment,
  };

  /// The ruling section of the brief the first climb is given.
  String? rulingSection() {
    final brief = climbs.first.brief(1, [], null);
    final m = RegExp(
      r'## Arbiter ruling on your test dispute\n\n([\s\S]*?)\n\n## ',
    ).firstMatch(brief);
    return m?.group(1);
  }

  test("a step whose last commit is amend red-fixes with the last entry's ruling text before the first climb (A16)", () async {
    build(results: [const LadderResult(rung: 1), const LadderResult(rung: 2)]);
    final first = entryOf('implementer_wrong');
    final last = entryOf('spec_wrong', amended: true);
    recordsOf().saveDisputes({
      '01-01': [first, last],
    });
    u.commit('aaaaaaaa1', '01-01', 'red');
    u.commit('bbbbbbbb2', '01-01', 'amend');

    await phase.run(step);

    expect(events, [
      'climb 01-01/green/red-fix',
      'commit test(demo): 01-01 correct a pinned test',
      'climb 01-01/green',
      'commit feat(demo): 01-01 green',
    ]);
    expect(climbs.first.brief(1, [], null), contains(rulingText(last)));
  });

  test("with no dispute entry the pending red-fix's text names the amend commit's sha8 (A16)", () async {
    build(results: [const LadderResult(rung: 1), const LadderResult(rung: 2)]);
    u.commit('aaaaaaaa1', '01-01', 'red');
    u.commit('abc12345deadbeef', '01-01', 'amend');

    await phase.run(step);

    expect(climbs.first.key, '01-01/green/red-fix');
    expect(
      climbs.first.brief(1, [], null),
      contains('The step was amended in abc12345; correct the tests to it.'),
    );
  });

  test("a resumed green seeds its ruling with the last entry's text and the corrected note for test_wrong and an amended spec_wrong (A17)", () async {
    for (final entry in [
      entryOf('test_wrong'),
      entryOf('spec_wrong', amended: true),
    ]) {
      build(results: [const LadderResult(rung: 2)]);
      recordsOf().saveDisputes({
        '01-01': [entryOf('implementer_wrong'), entry],
      });
      u.commit('aaaaaaaa1', '01-01', 'red');

      await phase.run(step);

      expect(climbs.single.key, '01-01/green');
      expect(rulingSection(), '${rulingText(entry)}\n\n$correctedNote');
    }
  });

  test('for implementer_wrong and a refused spec_wrong the seeded ruling has no corrected note (A17)', () async {
    for (final entry in [entryOf('implementer_wrong'), entryOf('spec_wrong')]) {
      build(results: [const LadderResult(rung: 2)]);
      recordsOf().saveDisputes({
        '01-01': [entry],
      });
      u.commit('aaaaaaaa1', '01-01', 'red');

      await phase.run(step);

      expect(rulingSection(), rulingText(entry));
    }
  });

  test(
    'a step with no dispute entry starts with an empty ruling section (A17)',
    () async {
      build(results: [const LadderResult(rung: 2)]);
      u.commit('aaaaaaaa1', '01-01', 'red');

      await phase.run(step);

      expect(
        climbs.single.brief(1, [], null),
        isNot(contains('Arbiter ruling')),
      );
    },
  );

  test("a green entry followed by a later gate entry seeds the green entry's ruling text (A32)", () async {
    build(results: [const LadderResult(rung: 2)]);
    final green = entryOf('implementer_wrong');
    final gate = {
      'dispute': {...disputeMap, 'gate': 'check'},
      'ruling': {...ruling('test_wrong'), 'reasoning': 'gate reasoning'},
    };
    recordsOf().saveDisputes({
      '01-01': [green, gate],
    });
    u.commit('aaaaaaaa1', '01-01', 'red');

    await phase.run(step);

    expect(rulingSection(), rulingText(green));
  });
}
