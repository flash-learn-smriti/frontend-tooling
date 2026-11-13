import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart';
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
  late ChainGate gate;

  setUpAll(() {
    registerFallbackValue(roles['implementer']!);
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(1, {}, ''));
  });

  setUp(() {
    u = RunUnit();
    git = MockGitRepositoryInterface();
    ladder = MockLadder();
    gateRunner = MockGateRunner();
    committer = MockCommitter();
    support = MockRunSupport();
    lessons = MockLessons();
    when(() => support.clock).thenReturn(u.clock);
    when(() => git.head()).thenAnswer((_) async => const Right('abc'));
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

  const chainArgs = ['chain-gate', 'topic', '01', '--base=base'];

  test("a green chain gate runs once with key chain-gate and commits 'chore(topic): chain 01 green' with phase chain-gate and no rung; an existing chain-gate commit skips it all (A14)", () async {
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => GateOutcome(0, {}, ''));

    await gate.runChainGate();

    verify(() => gateRunner.runGate(chainArgs, key: 'chain-gate')).called(1);
    final c = verify(
      () => committer.commitPhase(
        subject: captureAny(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).captured;
    expect(c[0], 'chore(topic): chain 01 green');
    final trailers = c[1] as Map<String, String>;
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

  test('a chain gate red only in tests climbs one fixer per failing package with that package and the quick gate since HEAD, then re-runs the gate and commits that rung (A14)', () async {
    stubClimb();
    final red = GateOutcome(1, {
      'checks': {'test': false, 'lint': true},
      'failing_packages': {
        'packages/demo': ['a fails'],
      },
    }, '');
    final outcomes = [red, GateOutcome(0, {}, '')];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => outcomes.removeAt(0));

    await gate.runChainGate();

    verify(
      () => ladder.climb(
        key: 'chain-gate/demo',
        role: any(named: 'role'),
        gate: ['quick', 'topic', '--since=abc'],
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
    final trailers =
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
    final red = GateOutcome(1, {
      'checks': {'test': true, 'lint': false},
    }, '');
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => red);

    await gate.runChainGate();

    final prior =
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
    expect(prior, [same(red)]);
    verify(() => gateRunner.runGate(chainArgs, key: 'chain-gate')).called(1);
  });

  test("runBench runs the bench gate and writes its JSON to the chain's bench file; an existing file or a broken outcome writes nothing (A14)", () async {
    const benchArgs = ['bench', 'topic'];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => GateOutcome(0, {'median': 3}, ''));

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
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => GateOutcome(2, {'median': 9}, ''));
    await gate.runBench();
    expect(u.files.exists(u.paths.bench('01')), isFalse);
  });

  Future<String> fixerBrief() async {
    stubClimb();
    final red = GateOutcome(1, {
      'checks': {'test': true, 'agentctl_coverage': false},
    }, '');
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => red);

    await gate.runChainGate();

    final brief =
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
    return brief(1, [red], null);
  }

  test("the chain-gate fixer's brief says a red agentctl_coverage means tool/agentctl's line coverage fell below its floor and asks for unit tests of the code the chain added or left untested (A8)", () async {
    final text = await fixerBrief();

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

  test("(guard) the chain-gate fixer's brief still asks for tests of the uncovered lines when diff coverage is below 90 % (A8)", () async {
    expect(await fixerBrief(), contains('Coverage below 90 %'));
  });
}
