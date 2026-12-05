import 'package:agentctl/src/agents/domain/roles.dart' show Role, role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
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
  late PolishPhase phase;
  late List<List<String>> gates;
  late List<String> subjects;
  late List<Map<String, String>> trailers;

  setUpAll(() {
    registerFallbackValue(role('lint-fixer'));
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
}
