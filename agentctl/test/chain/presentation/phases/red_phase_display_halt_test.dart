import 'package:agentctl/src/agents/domain/roles.dart' show role;
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

typedef _HaltIf = Halt? Function(GateOutcome);

const String _kReason = 'Xvfb did not start (x); run mise run doctor';

GateOutcome _outcome(Map<String, Object?> json) =>
    GateOutcome(1, <String, Object?>{'summary': 'red failed', ...json}, '');

void main() {
  late RunUnit u;
  late MockLadder ladder;
  late MockCommitter committer;
  late MockRedProbe probe;
  late Step step;
  late Map<String, _HaltIf?> haltIfs;

  setUpAll(() {
    registerFallbackValue(role('test-writer'));
    registerFallbackValue(RunUnit().step('01-01'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
    registerFallbackValue((int r, List<GateOutcome> f, String? n) => '');
    registerFallbackValue(const LadderResult(rung: 0));
    registerFallbackValue(GateOutcome(0, <String, Object?>{}, ''));
  });

  void build(String tdd) {
    final String? text = tdd == 'strict'
        ? null
        : stepFile(id: '01-01', tdd: tdd, stubs: '');
    final RunUnit base = RunUnit();
    step = text == null
        ? base.step('01-01')
        : Step.parse(base.step('01-01').path, text);
    u = RunUnit(
      plan: planOf(<List<Step>>[
        <Step>[step, base.step('01-02')],
      ]),
    )..seed(step, text);
    ladder = MockLadder();
    committer = MockCommitter();
    probe = MockRedProbe();
    when(() => probe.run(any()))
        .thenAnswer((_) async => <Map<String, String>>[]);
    haltIfs = <String, _HaltIf?>{};
    when(
      () => ladder.climb(
        key: any(named: 'key'),
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
        prior: any(named: 'prior'),
      ),
    ).thenAnswer((Invocation i) async {
      haltIfs[i.namedArguments[#key] as String] =
          i.namedArguments[#haltIf] as _HaltIf?;
      return const LadderResult(rung: 2);
    });
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((_) async => 'abcdef123456');
  }

  Future<_HaltIf> redHaltIf(String tdd) async {
    build(tdd);
    await RedPhase(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ladder: ladder,
      committer: committer,
      disputes: MockGateDisputes(),
      probe: probe,
    ).run(step);
    verify(
      () => ladder.climb(
        key: '01-01/red',
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
        prior: any(named: 'prior'),
      ),
    ).called(1);
    verify(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).called(1);
    final _HaltIf? haltIf = haltIfs['01-01/red'];
    expect(haltIf, isNotNull);
    return haltIf!;
  }

  GreenPhase green() => GreenPhase(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    ledger: u.ledger,
    ladder: ladder,
    arbiter: MockArbiter(),
    committer: committer,
    records: RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    ),
    specDisputes: MockSpecDisputes(),
    gateDisputes: MockGateDisputes(),
    gateRunner: MockGateRunner(),
    paths: u.paths,
  );

  final GateOutcome unavailable = _outcome(<String, Object?>{
    'display_unavailable': <String>[_kReason],
  });

  test("red's haltIf: display_unavailable is a non-overridable 01-01/red halt naming mise run doctor (D14)", () async {
    final _HaltIf haltIf = await redHaltIf('strict');
    final Halt? halt = haltIf(unavailable);
    expect(halt, isNotNull);
    expect(halt!.where, '01-01/red');
    expect(halt.overridable, isFalse);
    expect(halt.details, contains('mise run doctor'));
  });

  test("green's haltIf turns display_unavailable into a non-overridable halt at 01-01/green (D14)", () async {
    build('strict');
    await green().run(step);
    verify(
      () => ladder.climb(
        key: '01-01/green',
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
        prior: any(named: 'prior'),
      ),
    ).called(1);
    verify(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).called(1);
    final _HaltIf? haltIf = haltIfs['01-01/green'];
    expect(haltIf, isNotNull);
    final Halt? halt = haltIf!(unavailable);
    expect(halt, isNotNull);
    expect(halt!.where, '01-01/green');
    expect(halt.overridable, isFalse);
    expect(halt.details, contains('mise run doctor'));
  });

  test('the red-fix climb inside green gets the same haltIf (D14)', () async {
    build('strict');
    await green().redFix(step, 'the ruling');
    verify(
      () => ladder.climb(
        key: '01-01/green/red-fix',
        role: any(named: 'role'),
        gate: any(named: 'gate'),
        phase: any(named: 'phase'),
        step: any(named: 'step'),
        brief: any(named: 'brief'),
        gateFirst: any(named: 'gateFirst'),
        arbitrated: any(named: 'arbitrated'),
        startRung: any(named: 'startRung'),
        packages: any(named: 'packages'),
        haltIf: any(named: 'haltIf'),
        inlined: any(named: 'inlined'),
        prior: any(named: 'prior'),
      ),
    ).called(1);
    verify(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).called(1);
    final _HaltIf? haltIf = haltIfs['01-01/green/red-fix'];
    expect(haltIf, isNotNull);
    final Halt? halt = haltIf!(unavailable);
    expect(halt, isNotNull);
    expect(halt!.where, '01-01/green/red-fix');
    expect(halt.overridable, isFalse);
    expect(haltIf(_outcome(<String, Object?>{})), isNull);
  });

  test("red's haltIf of a characterize step still halts on characterize_failing (D14)", () async {
    final _HaltIf haltIf = await redHaltIf('characterize');
    final Halt? halt = haltIf(
      _outcome(<String, Object?>{
        'characterize_failing': <String>['a case'],
      }),
    );
    expect(halt, isNotNull);
    expect(halt!.where, '01-01/red');
  });

  test("red's haltIf returns null for a plain failing verdict (D14)", () async {
    final _HaltIf haltIf = await redHaltIf('strict');
    expect(haltIf(_outcome(<String, Object?>{})), isNull);
  });
}
