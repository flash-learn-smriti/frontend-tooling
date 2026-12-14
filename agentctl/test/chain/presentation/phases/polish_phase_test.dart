import 'package:agentctl/src/agents/domain/roles.dart' show Role, role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/phases/polish_phase.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockRunSupport support;
  late MockCommitter committer;
  late MockGateRunner gateRunner;
  late MockArbiter arbiter;
  late PolishPhase phase;
  late List<List<String>> gates;
  late List<String> subjects;
  late List<Map<String, String>> trailers;

  setUpAll(() {
    registerFallbackValue(role('lint-fixer'));
    registerFallbackValue(RunUnit().step('01-01'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
  });

  void build({required GateOutcome outcome, int rung = 1}) {
    u = RunUnit();
    u.seed(u.step('01-01'));
    ladder = MockLadder();
    support = MockRunSupport();
    when(() => support.clock).thenReturn(u.clock);
    committer = MockCommitter();
    gateRunner = MockGateRunner();
    arbiter = MockArbiter();
    gates = <List<String>>[];
    subjects = <String>[];
    trailers = <Map<String, String>>[];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((Invocation i) async {
          gates.add(i.positionalArguments.first as List<String>);
          return outcome;
        });
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        prior: any(named: 'prior'),
        packages: any(named: 'packages'),
        inlined: any(named: 'inlined'),
        settleDispute: any(named: 'settleDispute'),
      ),
    ).thenAnswer((_) async => LadderResult(rung: rung));
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((Invocation i) async {
      subjects.add(i.namedArguments[#subject] as String);
      trailers.add(i.namedArguments[#trailers] as Map<String, String>);
      return 'abcdef123456';
    });
    phase = PolishPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      ladder: ladder,
      support: support,
      committer: committer,
      gateRunner: gateRunner,
      arbiter: arbiter,
      ledger: u.ledger,
    );
  }

  test("a passing polish gate commits 'style(demo): 01-01 polish' with no rung and no climb (A13)", () async {
    build(outcome: GateOutcome(0, <String, Object?>{}, ''));
    await phase.run(u.step('01-01'));

    verify(() => support.markGatePhase('01-01/polish')).called(1);
    expect(gates, <List<String>>[
      <String>['polish', 'topic', '01-01', '--then-verify'],
    ]);
    expect(subjects, <String>['style(demo): 01-01 polish']);
    expect(trailers.single, containsPair('Phase', 'polish'));
    expect(trailers.single.containsKey('Rung'), isFalse);
    verifyNever(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        prior: any(named: 'prior'),
        packages: any(named: 'packages'),
        inlined: any(named: 'inlined'),
        settleDispute: any(named: 'settleDispute'),
      ),
    );
  });

  test('a failing polish gate climbs the lint-fixer with the failure as prior and commits its rung (A13)', () async {
    final GateOutcome failed = GateOutcome(1, <String, Object?>{
      'summary': 'lints remain',
    }, '');
    build(outcome: failed, rung: 2);
    await phase.run(u.step('01-01'));

    final VerificationResult call = verify(
      () => ladder.climb(
        key: captureAny(named: 'key'),
        role: captureAny(named: 'role'),
        gate: captureAny(named: 'gate'),
        phase: captureAny(named: 'phase'),
        step: captureAny(named: 'step'),
        brief: any(named: 'brief'),
        prior: captureAny(named: 'prior'),
        packages: any(named: 'packages'),
        inlined: any(named: 'inlined'),
        settleDispute: any(named: 'settleDispute'),
      ),
    )..called(1);
    final List<dynamic> args = call.captured;
    expect(args[0], '01-01/polish');
    expect((args[1] as Role).name, 'lint-fixer');
    expect(args[2], <String>['polish', 'topic', '01-01', '--verify']);
    expect(args[3], 'polish');
    expect(args[4], '01-01');
    expect(args[5], <GateOutcome>[failed]);
    expect(gates, <List<String>>[
      <String>['polish', 'topic', '01-01', '--then-verify'],
    ]);
    expect(subjects, <String>['style(demo): 01-01 polish']);
    expect(trailers.single, containsPair('Rung', '2'));
  });

  Future<Future<LadderResult?> Function(GateOutcome)> captureSettle() async {
    build(outcome: GateOutcome(1, <String, Object?>{'summary': 'x'}, ''));
    await phase.run(u.step('01-01'));
    final List<dynamic> c = verify(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        prior: any(named: 'prior'),
        packages: any(named: 'packages'),
        inlined: any(named: 'inlined'),
        settleDispute: captureAny(named: 'settleDispute'),
      ),
    ).captured;
    return c.single as Future<LadderResult?> Function(GateOutcome);
  }

  GateOutcome disputed() => GateOutcome(1, <String, Object?>{
    'summary': 'lints remain',
    'agent_dispute': 'the lint is caused by a frozen test',
  }, '');

  test('the polish climb passes a settleDispute that runs the polish arbiter '
      'once with the verify gate (A3)', () async {
    final Future<LadderResult?> Function(GateOutcome) settle =
        await captureSettle();
    when(
      () => arbiter.arbitrateGate(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    ).thenAnswer(
      (_) async => <String, Object?>{
        'verdict': 'defer',
        'rule': 'smriti/comments',
        'file': 'lib/a.dart',
        'reason': 'frozen by the 01-01 tests',
      },
    );

    await settle(disputed());

    final VerificationResult v = verify(
      () => arbiter.arbitrateGate(
        any(),
        any(),
        phase: captureAny(named: 'phase'),
        gate: captureAny(named: 'gate'),
      ),
    )..called(1);
    expect(v.captured[0], 'polish');
    expect(v.captured[1], <String>['polish', 'topic', '01-01', '--verify']);
  });

  test('an arbiter ruling to defer records a deferred polish row with rule '
      'and file and ends the climb (A3)', () async {
    final Future<LadderResult?> Function(GateOutcome) settle =
        await captureSettle();
    when(
      () => arbiter.arbitrateGate(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    ).thenAnswer(
      (_) async => <String, Object?>{
        'verdict': 'defer',
        'rule': 'smriti/comments',
        'file': 'lib/a.dart',
        'reason': 'frozen by the 01-01 tests',
      },
    );

    final LadderResult? r = await settle(disputed());

    expect(r, isNotNull);
    final DeferredRow row = u.ledger.rows().whereType<DeferredRow>().single;
    expect(row.stage, 'polish');
    expect(row.id, '01-01');
    expect(row.rule, 'smriti/comments');
    expect(row.file, 'lib/a.dart');
    expect(row.reason, contains('frozen'));
  });

  test('an arbiter ruling that the agent is wrong records nothing and returns '
      'null so the ladder halts (A3)', () async {
    final Future<LadderResult?> Function(GateOutcome) settle =
        await captureSettle();
    when(
      () => arbiter.arbitrateGate(
        any(),
        any(),
        phase: any(named: 'phase'),
        gate: any(named: 'gate'),
      ),
    ).thenAnswer(
      (_) async => <String, Object?>{'verdict': 'implementer_wrong'},
    );

    final LadderResult? r = await settle(disputed());

    expect(r, isNull);
    expect(u.ledger.rows().whereType<DeferredRow>(), isEmpty);
  });
}
