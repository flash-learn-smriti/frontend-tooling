import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/orchestrator/roles.dart' show role;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockGateRunner gateRunner;
  late MockCommitter committer;
  late MockRunSupport support;
  late MockGitHubReporter reporter;
  late List<String> events;
  late List<Map<String, Object?>> commitArgs;
  late List<List<GateOutcome>> priors;

  setUpAll(() {
    registerFallbackValue(role('fixer'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(0, {}, ''));
  });

  CheckPhase build(GateOutcome outcome) {
    u = RunUnit();
    u.seed(u.step('01-01'));
    ladder = MockLadder();
    gateRunner = MockGateRunner();
    committer = MockCommitter();
    support = MockRunSupport();
    reporter = MockGitHubReporter();
    events = [];
    commitArgs = [];
    priors = [];
    when(() => gateRunner.runGate(any(), key: any(named: 'key')))
        .thenAnswer((_) async => outcome);
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        packages: any(named: 'packages'),
        inlined: any(named: 'inlined'),
        prior: any(named: 'prior'),
      ),
    ).thenAnswer((i) async {
      final n = i.namedArguments;
      events.add('climb ${n[#key]} ${n[#phase]}');
      priors.add(n[#prior] as List<GateOutcome>);
      return const LadderResult(rung: 2);
    });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((i) async {
      final n = i.namedArguments;
      events.add('commit ${n[#subject]}');
      commitArgs.add({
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
    );
  }

  GateOutcome red(String key) => GateOutcome(1, {
    key: ['x'],
    'summary': 'check red',
  }, '');

  void noClimbNoCommit() {
    verifyNever(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        packages: any(named: 'packages'),
        inlined: any(named: 'inlined'),
        prior: any(named: 'prior'),
      ),
    );
    verifyNever(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  }

  test("a check with missing cases climbs the fixer on 01-01/check with the gate as prior, commits 'fix(demo): 01-01 check' with phase check-fix and the rung, then the done commit (A13)", () async {
    final gate = red('missing_cases');
    final phase = build(gate);

    await phase.run(u.step('01-01'));

    expect(events, [
      'climb 01-01/check fix',
      'commit fix(demo): 01-01 check',
      'commit ${u.step('01-01').commit}',
      'sync',
    ]);
    expect(priors.single, [gate]);
    expect(commitArgs.first['trailers'], containsPair('Phase', 'check-fix'));
    expect(commitArgs.first['trailers'], containsPair('Rung', '2'));
    expect(commitArgs.first['trailers'], containsPair('Step', '01-01'));
    expect(commitArgs.last['trailers'], containsPair('Phase', 'done'));
  });

  test("outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)", () async {
    for (final key in [
      'outside_packages',
      'undeclared_images',
      'lost_cases',
      'weakened_tests',
      'pubspec_edits',
    ]) {
      final phase = build(red(key));

      await expectLater(
        phase.run(u.step('01-01')),
        throwsA(
          isA<Halt>()
              .having((h) => h.where, 'where', '01-01 check')
              .having((h) => h.overridable, 'overridable', isFalse),
        ),
        reason: key,
      );
      noClimbNoCommit();
    }
  });

  test(
    'a check that reports only a forbid match climbs the fixer (A13)',
    () async {
      final gate = red('forbidden');
      final phase = build(gate);

      await phase.run(u.step('01-01'));

      expect(events.first, 'climb 01-01/check fix');
      expect(priors.single, [gate]);
      expect(commitArgs.first['trailers'], containsPair('Phase', 'check-fix'));
    },
  );

  test("a passing check commits the step's commit subject with body 'Step 01-01: Step 01-01' and phase done, with no climb, then syncs GitHub as running (A13)", () async {
    final phase = build(GateOutcome(0, {}, ''));

    await phase.run(u.step('01-01'));

    expect(events, ['commit ${u.step('01-01').commit}', 'sync']);
    expect(commitArgs.single['body'], 'Step 01-01: Step 01-01');
    expect(commitArgs.single['trailers'], containsPair('Phase', 'done'));
    verify(() => reporter.syncGitHub('running')).called(1);
  });
}
