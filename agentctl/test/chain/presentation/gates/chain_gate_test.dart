import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope;
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockGitRepositoryInterface git;
  late MockLadder ladder;
  late MockGateRunner gateRunner;
  late MockCommitter committer;
  late MockRunSupport support;
  late MockLessons lessons;
  late MockCloneStage clones;
  late ChainGate gate;

  setUpAll(() {
    registerFallbackValue(roles['implementer']);
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(1, <String, Object?>{}, ''));
  });

  setUp(() {
    u = RunUnit();
    git = MockGitRepositoryInterface();
    ladder = MockLadder();
    gateRunner = MockGateRunner();
    committer = MockCommitter();
    support = MockRunSupport();
    lessons = MockLessons();
    clones = MockCloneStage();
    when(() => clones.run()).thenAnswer((_) async {});
    when(() => support.clock).thenReturn(u.clock);
    when(() => git.head())
        .thenAnswer((_) async => const Right<Failure, String>('abc'));
    when(() => committer.chainBase()).thenAnswer((_) async => 'base');
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => 'sha');
    when(() => lessons.forRole(any())).thenReturn('');
    gate = ChainGate(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      git: git,
      ladder: ladder,
      gateRunner: gateRunner,
      committer: committer,
      support: support,
      lessons: lessons,
      clones: clones,
      ledger: u.ledger,
    );
  });

  Future<LadderResult> climbed(Invocation _) async =>
      const LadderResult(rung: 2);

  void stubClimb() {
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        prior: any(named: 'prior'),
        gateFirst: any(named: 'gateFirst'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        arbitrated: any(named: 'arbitrated'),
        haltIf: any(named: 'haltIf'),
        maxRung: any(named: 'maxRung'),
        diagnoseLast: any(named: 'diagnoseLast'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer(climbed);
  }

  const List<String> chainArgs = <String>[
    'chain-gate',
    'topic',
    '01',
    '--base=base',
  ];

  test("a green chain gate runs once and commits 'chore(topic): chain 01 green'; a rerun skips it (A14)", () async {
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => GateOutcome(0, <String, Object?>{}, ''));

    await gate.runChainGate();

    verify(() => gateRunner.runGate(chainArgs, key: 'chain-gate')).called(1);
    final List<dynamic> c = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).captured;
    expect(c[0], 'chore(topic): chain 01 green');
    final Map<String, String> trailers = c[1] as Map<String, String>;
    expect(trailers['Phase'], 'chain-gate');
    expect(trailers, isNot(contains('Rung')));

    u.commit('abcdef123', '', 'chain-gate');
    clearInteractions(gateRunner);
    clearInteractions(committer);
    await gate.runChainGate();
    verifyNever(() => gateRunner.runGate(any(), key: any(named: 'key')));
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    );
  });

  test(
    'the chain gate runs the clone stage once, before the workspace gate',
    () async {
      final List<String> order = <String>[];
      when(() => clones.run()).thenAnswer((_) async => order.add('clones'));
      when(() => gateRunner.runGate(any(), key: any(named: 'key')))
          .thenAnswer((_) async {
            order.add('gate');
            return GateOutcome(0, <String, Object?>{}, '');
          });

      await gate.runChainGate();

      expect(order, <String>['clones', 'gate']);
    },
  );

  test('(guard) a committed chain gate does not run the clone stage', () async {
    u.commit('abcdef123', '', 'chain-gate');

    await gate.runChainGate();

    verifyNever(() => clones.run());
  });

  test('a chain gate red only in tests climbs a fixer per failing package, then re-runs and commits (A14)', () async {
    stubClimb();
    final GateOutcome red = GateOutcome(1, <String, Object?>{
      'checks': <String, bool>{'test': false, 'lint': true},
      'failing_packages': <String, List<String>>{
        'packages/demo': <String>['a fails'],
      },
    }, '');
    final List<GateOutcome> outcomes = <GateOutcome>[
      red,
      GateOutcome(0, <String, Object?>{}, ''),
    ];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => outcomes.removeAt(0));

    await gate.runChainGate();

    verify(
      () => ladder.climb(
        key: 'chain-gate/demo',
        role: any(named: 'role'),
        gate: <String>['quick', 'topic', '--since=abc'],
        phase: 'fix',
        step: 'chain-gate',
        brief: any(named: 'brief'),
        packages: 'packages/demo',
        prior: any(named: 'prior'),
        gateFirst: any(named: 'gateFirst'),
        startRung: any(named: 'startRung'),
        arbitrated: any(named: 'arbitrated'),
        haltIf: any(named: 'haltIf'),
        maxRung: any(named: 'maxRung'),
        diagnoseLast: any(named: 'diagnoseLast'),
        inlined: any(named: 'inlined'),
      ),
    ).called(1);
    verify(() => gateRunner.runGate(chainArgs, key: 'chain-gate')).called(2);
    final Map<String, String> trailers =
        verify(
              () => committer.commitPhase(
                subject: any(named: 'subject'),
                trailers: captureAny(named: 'trailers'),
                scope: any(named: 'scope'),
                body: any(named: 'body'),
              ),
            ).captured.single
            as Map<String, String>;
    expect(trailers['Phase'], 'chain-gate');
    expect(trailers['Rung'], '2');
  });

  test('a chain gate red outside tests climbs one fixer with key chain-gate and the failure as prior (A14)', () async {
    stubClimb();
    final GateOutcome red = GateOutcome(1, <String, Object?>{
      'checks': <String, bool>{'test': true, 'lint': false},
    }, '');
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => red);

    await gate.runChainGate();

    final List<GateOutcome> prior =
        verify(
              () => ladder.climb(
                key: 'chain-gate',
                role: any(named: 'role'),
                gate: chainArgs,
                phase: 'fix',
                step: 'chain-gate',
                brief: any(named: 'brief'),
                prior: captureAny(named: 'prior'),
                gateFirst: any(named: 'gateFirst'),
                startRung: any(named: 'startRung'),
                packages: any(named: 'packages'),
                arbitrated: any(named: 'arbitrated'),
                haltIf: any(named: 'haltIf'),
                maxRung: any(named: 'maxRung'),
                diagnoseLast: any(named: 'diagnoseLast'),
                inlined: any(named: 'inlined'),
              ),
            ).captured.single
            as List<GateOutcome>;
    expect(prior, <Matcher>[same(red)]);
    verify(() => gateRunner.runGate(chainArgs, key: 'chain-gate')).called(1);
  });

  test('runBench writes the bench JSON once; an existing file or a broken outcome writes nothing (A14)', () async {
    const List<String> benchArgs = <String>['bench', 'topic'];
    when(() => gateRunner.runGate(any(), key: any(named: 'key'))).thenAnswer(
      (_) async => GateOutcome(0, <String, Object?>{'median': 3}, ''),
    );

    await gate.runBench();
    verify(() => gateRunner.runGate(benchArgs)).called(1);
    expect(
      u.files.read(u.paths.bench('01')),
      const Right<Object?, String>('{"median":3}'),
    );

    clearInteractions(gateRunner);
    await gate.runBench();
    verifyNever(() => gateRunner.runGate(any(), key: any(named: 'key')));
    expect(
      u.files.read(u.paths.bench('01')),
      const Right<Object?, String>('{"median":3}'),
    );

    u.files.delete(u.paths.bench('01'));
    when(() => gateRunner.runGate(any(), key: any(named: 'key'))).thenAnswer(
      (_) async => GateOutcome(2, <String, Object?>{'median': 9}, ''),
    );
    await gate.runBench();
    expect(u.files.exists(u.paths.bench('01')), isFalse);
  });

  Future<String> fixerBrief() async {
    stubClimb();
    final GateOutcome red = GateOutcome(1, <String, Object?>{
      'checks': <String, bool>{'test': true, 'agentctl_coverage': false},
    }, '');
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => red);

    await gate.runChainGate();

    final String Function(int, List<GateOutcome>, String?) brief =
        verify(
              () => ladder.climb(
                key: 'chain-gate',
                role: any(named: 'role'),
                gate: chainArgs,
                phase: 'fix',
                step: 'chain-gate',
                brief: captureAny(named: 'brief'),
                prior: any(named: 'prior'),
                gateFirst: any(named: 'gateFirst'),
                startRung: any(named: 'startRung'),
                packages: any(named: 'packages'),
                arbitrated: any(named: 'arbitrated'),
                haltIf: any(named: 'haltIf'),
                maxRung: any(named: 'maxRung'),
                diagnoseLast: any(named: 'diagnoseLast'),
                inlined: any(named: 'inlined'),
              ),
            ).captured.single
            as String Function(int, List<GateOutcome>, String?);
    return brief(1, <GateOutcome>[red], null);
  }

  test("the chain-gate fixer's brief explains a red agentctl_coverage and asks for unit tests (A8)", () async {
    final String text = await fixerBrief();

    expect(text, contains('agentctl_coverage'));
    expect(text, contains('fell below its floor'));
    expect(text, contains('add unit tests'));
  });

  test(
    "the chain-gate fixer's brief says never to lower coverage_floor (A8)",
    () async {
      expect(await fixerBrief(), contains('Never lower `coverage_floor`'));
    },
  );

  test("(guard) the chain-gate fixer's brief still asks for tests of uncovered lines below 90 % (A8)", () async {
    expect(await fixerBrief(), contains('Coverage below 90 %'));
  });

  Future<String> deferredBrief() async {
    stubClimb();
    final List<GateOutcome> outcomes = <GateOutcome>[
      GateOutcome(1, <String, Object?>{
        'checks': <String, bool>{'lint': false},
        'failing_packages': <String, List<String>>{},
      }, ''),
      GateOutcome(0, <String, Object?>{}, ''),
    ];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => outcomes.removeAt(0));

    await gate.runChainGate();

    final dynamic brief = verify(
      () => ladder.climb(
        key: 'chain-gate',
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: captureAny(named: 'brief'),
        prior: any(named: 'prior'),
        gateFirst: any(named: 'gateFirst'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        arbitrated: any(named: 'arbitrated'),
        haltIf: any(named: 'haltIf'),
        maxRung: any(named: 'maxRung'),
        diagnoseLast: any(named: 'diagnoseLast'),
        inlined: any(named: 'inlined'),
      ),
    ).captured.single;
    return (brief as String Function(int, List<GateOutcome>, String?))(
      1,
      <GateOutcome>[],
      null,
    );
  }

  test('the chain gate fixer brief lists every deferred polish item with its '
      'rule and file (A3)', () async {
    u.ledger.record(
      const LedgerRow.deferred(
        stage: 'polish',
        id: '01-01',
        reason: 'frozen by 01-02',
        rule: 'smriti/comments',
        file: 'lib/a.dart',
      ),
    );

    final String text = await deferredBrief();

    expect(text, contains('Deferred polish items'));
    expect(text, contains('01-01'));
    expect(text, contains('smriti/comments'));
    expect(text, contains('lib/a.dart'));
  });

  test('(guard) without a deferred polish item the fixer brief has no such '
      'section (A3)', () async {
    u.ledger.record(
      const LedgerRow.deferred(stage: 'quality', id: 'Q2', reason: 'later'),
    );

    final String text = await deferredBrief();

    expect(text, isNot(contains('Deferred polish items')));
  });
}
