import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/status_record.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_runner.dart';
import '../../../support/launcher_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

const String _kKey = '01-01/green';

void main() {
  late RunUnit u;
  late FakeRunner runner;
  late MockRunSupport support;
  late AgentLauncher l;

  setUpAll(() => registerFallbackValue(Duration.zero));

  void build(AgentOutcome Function(AgentSpec spec) handler, {RunUnit? unit}) {
    u = unit ?? RunUnit();
    final LauncherHarness h = LauncherHarness(u, handler);
    runner = h.runner;
    support = h.support;
    l = h.launcher;
  }

  AgentSpec specOf() => implementerSpec(l, u);

  Future<AgentOutcome> run() =>
      l.runAgent(specOf(), key: _kKey, rung: 1, attempt: 1);

  AgentOutcome Function(AgentSpec) scripted(List<AgentOutcome> first) {
    final List<AgentOutcome> queue = <AgentOutcome>[...first];
    return (AgentSpec spec) =>
        queue.isEmpty ? doneOutcome(spec) : queue.removeAt(0);
  }

  test('a crashed agent before any API call is relaunched in a new session, '
      'not resumed (A12)', () async {
    build(
      scripted(<AgentOutcome>[
        const AgentOutcome(sessionId: 's', subtype: 'crash'),
      ]),
    );
    await run();

    expect(runner.calls, hasLength(2));
    final AgentSpec second = runner.calls[1];
    expect(runner.calls[0].sessionId, 'sess-1');
    expect(second.sessionId, isNot('sess-1'));
    expect(second.resume, isFalse);
    expect(second.prompt, 'the prompt');
    final InProgress? record = InProgress.load(
      u.paths.inProgress,
      files: u.files,
      clock: u.clock,
    );
    expect(record!.session, second.sessionId);
  });

  test('an agent that died after API calls is resumed in its own session '
      '(A12)', () async {
    build(
      scripted(<AgentOutcome>[
        const AgentOutcome(sessionId: 's', subtype: 'crash', calls: 3),
      ]),
    );
    await run();

    expect(runner.calls, hasLength(2));
    final AgentSpec second = runner.calls[1];
    expect(second.sessionId, 'sess-1');
    expect(second.resume, isTrue);
    expect(second.prompt, startsWith('The previous request failed.'));
  });

  test(
    'a watchdog-killed agent restarts in a new session with a stopped-session '
    'prompt (A12)',
    () async {
      build(
        scripted(<AgentOutcome>[
          const AgentOutcome(
            sessionId: 's',
            subtype: 'timeout',
            watchdog: 'idle',
            calls: 2,
          ),
        ]),
      );
      await run();

      expect(runner.calls, hasLength(2));
      final AgentSpec second = runner.calls[1];
      expect(second.sessionId, isNot('sess-1'));
      expect(second.resume, isFalse);
      expect(
        second.prompt,
        startsWith(
          'An earlier session at this task was stopped by the '
          'watchdog',
        ),
      );
      expect(second.prompt, endsWith('the prompt'));
      final List<WatchdogRow> rows = u.ledger
          .rows()
          .whereType<WatchdogRow>()
          .toList();
      expect(rows, hasLength(1));
      expect(rows.single.key, _kKey);
      expect(rows.single.limit, 'idle');
      verifyNever(() => support.sleep(any(), key: any(named: 'key')));
    },
  );

  test('a watchdog-killed agent on every launch is abandoned at the cap, '
      'never resumed (A12)', () async {
    build(
      (AgentSpec spec) => AgentOutcome(
        sessionId: spec.sessionId,
        subtype: 'timeout',
        watchdog: 'max',
      ),
    );
    final AgentOutcome o = await run();

    expect(o.subtype, 'timeout');
    expect(runner.calls, hasLength(3));
    expect(runner.calls.map((AgentSpec c) => c.resume), everyElement(isFalse));
    expect(
      runner.calls.map((AgentSpec c) => c.sessionId).toSet(),
      hasLength(3),
    );
    expect(u.ledger.rows().whereType<WatchdogRow>(), hasLength(3));
  });

  test("a launch for a step carries AGENT_TDD set to the step's tdd "
      '(A12)', () async {
    build(
      doneOutcome,
      unit: RunUnit(
        plan: planOf(<List<Step>>[
          <Step>[planStep(1, 1, 'demo', tdd: 'refactor')],
        ]),
      ),
    );
    await run();

    expect(runner.calls.single.env['AGENT_TDD'], 'refactor');
  });

  test('each launch sets the status to agent with its chain, key and role, '
      'then requires protection (A12)', () async {
    StatusRecord? seen;
    build((AgentSpec spec) {
      seen = StatusFile.load(u.paths.status, files: u.files, clock: u.clock);
      return doneOutcome(spec);
    });
    await run();

    expect(seen!.state, 'agent');
    expect(seen!.chain, '01');
    expect(seen!.key, _kKey);
    expect(seen!.role, 'implementer');
    verify(() => support.requireProtected(_kKey, step: '01-01')).called(1);
  });
}
