import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/ladder_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kKey = '01-01/green';

void main() {
  late LadderHarness h;
  late RunUnit u;
  late MockArbiter arbiter;
  late MockAgentLauncher agents;
  late MockGateRunner gateRunner;
  late List<int> rungs;

  setUpAll(LadderHarness.registerFallbacks);

  setUp(() {
    h = LadderHarness()..stubCollaborators();
    u = h.u;
    rungs = h.rungs;
    arbiter = h.arbiter;
    agents = h.agents;
    gateRunner = h.gateRunner;
  });

  void gateReturns({required bool passes}) {
    when(() => gateRunner.runGate(any(), key: any(named: 'key'))).thenAnswer(
      (_) async =>
          GateOutcome(passes ? 0 : 1, <String, Object?>{'summary': 'x'}, ''),
    );
  }

  void script({bool passes = false}) => h.script(passes: passes);

  Future<LadderResult> climb({
    String Function(int, List<GateOutcome>, String?)? brief,
    bool gateFirst = false,
    int? maxRung,
    bool diagnoseLast = true,
  }) => h.build().climb(
    key: _kKey,
    role: roles['implementer']!,
    gate: <String>['green'],
    phase: 'green',
    step: '01-01',
    brief: brief ?? (int r, List<GateOutcome> f, String? n) => 'BRIEF',
    gateFirst: gateFirst,
    maxRung: maxRung,
    diagnoseLast: diagnoseLast,
  );

  Matcher exhausted(int rung) => ladderExhausted(rung);

  void retry() => u.store.update(
    (RunState s) => s.copyWith(retryUnit: _kKey, retryExhausted: true),
  );

  void verifyNoAgent() {
    expect(rungs, isEmpty);
    verifyNever(
      () => agents.spec(any(), any(), any(), any(), any(), any(), any(), any()),
    );
  }

  test('a retried spent ladder launches once at the last rung, undiagnosed, '
      'with prior work (A12)', () async {
    retry();
    gateReturns(passes: false);
    script(passes: true);
    final List<String?> notes = <String?>[];
    final LadderResult result = await climb(
      brief: (int r, List<GateOutcome> f, String? n) {
        notes.add(n);
        return 'BRIEF';
      },
    );
    expect(result, const LadderResult(rung: 5));
    expect(rungs, <int>[5]);
    expect(notes, <void>[null]);
    verifyNever(() => arbiter.diagnose(any(), any()));
    final String prompt =
        verify(
              () => agents.spec(
                any(),
                any(),
                any(),
                any(),
                any(),
                any(),
                any(),
                captureAny(),
              ),
            ).captured.single
            as String;
    expect(prompt, startsWith('BRIEF\n\nWORK'));
  });

  test('a retried unit whose gate now passes returns rung 0 without '
      'launching (A12)', () async {
    retry();
    gateReturns(passes: true);
    script();
    expect(await climb(), const LadderResult(rung: 0));
    verify(() => gateRunner.runGate(<String>['green'], key: _kKey)).called(1);
    verifyNoAgent();
  });

  test('the retry is taken once: retryUnit is cleared, so a second failure '
      'climbs a fresh ladder (A12)', () async {
    retry();
    gateReturns(passes: false);
    script();
    await expectLater(climb(), exhausted(5));
    expect(rungs, <int>[5]);
    expect(u.store.value.retryUnit, isNull);
    expect(u.store.value.retryExhausted, isFalse);
    rungs.clear();
    await expectLater(climb(), exhausted(5));
    expect(rungs, <int>[1, 1, 2, 2, 3, 3, 4, 4, 5, 5]);
    verify(() => gateRunner.runGate(any(), key: any(named: 'key'))).called(1);
  });

  test('a pending override for the key runs the gate before any agent and '
      'returns rung 0 (A12)', () async {
    h.u = u = RunUnit(gateOverride: GateOverride(_kKey, 'a human judged it'));
    gateReturns(passes: true);
    script();
    expect(await climb(), const LadderResult(rung: 0));
    verify(() => gateRunner.runGate(<String>['green'], key: _kKey)).called(1);
    verifyNoAgent();
  });

  test('with gateFirst the gate runs before any agent and a pass returns '
      'rung 0 (A12)', () async {
    gateReturns(passes: true);
    script();
    expect(await climb(gateFirst: true), const LadderResult(rung: 0));
    verify(() => gateRunner.runGate(<String>['green'], key: _kKey)).called(1);
    verifyNoAgent();
  });

  test('maxRung 2, diagnoseLast false: rungs 1, 1, 2, 2 then a deferrable '
      'halt at rung 2 (A12)', () async {
    script();
    await expectLater(climb(maxRung: 2, diagnoseLast: false), exhausted(2));
    expect(rungs, <int>[1, 1, 2, 2]);
    verifyNever(() => arbiter.diagnose(any(), any()));
  });
}
