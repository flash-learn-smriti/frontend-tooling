import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/fake_runner.dart';
import '../../../support/launcher_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kBasePrompt = 'BASE PROMPT';

void main() {
  late RunUnit u;
  late FakeRunner runner;
  late MockRunSupport support;
  AgentOutcome Function(AgentSpec spec) answer = doneOutcome;

  setUpAll(() => registerFallbackValue(Duration.zero));

  AgentLauncher launcher({Budgets budgets = const Budgets()}) {
    u = RunUnit(budgets: budgets);
    final LauncherHarness h = LauncherHarness(
      u,
      (AgentSpec spec) => answer(spec),
      readAgentctl: (String name) =>
          name == basePromptFile ? _kBasePrompt : 'PROMPT OF $name',
    );
    runner = h.runner;
    support = h.support;
    return h.launcher;
  }

  AgentSpec specOf(AgentLauncher l, Role role, [Rung? rung]) => l.spec(
    role,
    rung ?? u.ctx.ladderConfig.rungs.first,
    '01-01/green',
    'green',
    '01-01',
    'sess-1',
    'demo',
    'the prompt',
  );

  InProgress record(Role role, Duration age, {bool timed = true}) {
    final InProgress r = InProgress(
      chain: '01',
      key: 'review/spec',
      role: role.name,
      rung: 1,
      attempt: 1,
      session: 'earlier-session',
      model: 'sonnet',
      effort: 'high',
      savedAt: timed ? u.clock.now().subtract(age) : null,
    )..save(u.paths.inProgress, files: u.files);
    return r;
  }

  test("ladder spec takes the rung's model, effort, maxTurns, runTokens "
      'and brief files (A12)', () {
    final AgentLauncher l = launcher(
      budgets: const Budgets(maxTurns: 17, runTokens: 1234),
    );
    final Rung rung = u.ctx.ladderConfig.rungs[3];
    final AgentSpec spec = specOf(l, roles['implementer']!, rung);
    expect(spec.model, rung.model);
    expect(spec.effort, rung.effort);
    expect(spec.maxTurns, 17);
    expect(spec.tokenLimit, 1234);
    expect(spec.env['AGENT_CONTEXT_FILE'], u.paths.brief('sess-1'));
    expect(spec.env['AGENT_INLINED_FILE'], u.paths.inlined('sess-1'));
  });

  test("system_prompt replace prepends _base.md to the role's prompt; "
      'append uses it alone (A12)', () {
    final Role role = roles['implementer']!;
    final AgentSpec replaced = specOf(
      launcher(budgets: const Budgets(systemPrompt: 'replace')),
      role,
    );
    expect(replaced.replaceSystemPrompt, isTrue);
    expect(
      replaced.systemPrompt,
      '$_kBasePrompt\n\nPROMPT OF ${role.promptFile}',
    );
    final AgentSpec appended = specOf(launcher(), role);
    expect(appended.replaceSystemPrompt, isFalse);
    expect(appended.systemPrompt, 'PROMPT OF ${role.promptFile}');
  });

  test('default warm window: true at 2 minutes old, false at 20 or with '
      'no savedAt (A12)', () {
    final AgentLauncher l = launcher();
    final Role role = roles['arbiter']!;
    expect(l.warm(record(role, const Duration(minutes: 2))), isTrue);
    expect(l.warm(record(role, const Duration(minutes: 20))), isFalse);
    expect(
      l.warm(record(role, const Duration(minutes: 2), timed: false)),
      isFalse,
    );
  });

  test('warm follows budgets.resumeWithin: a record 20 minutes old is warm '
      'under a 30-minute window (A12)', () {
    final AgentLauncher l = launcher(
      budgets: const Budgets(resumeWithinMinutes: 30),
    );
    expect(
      l.warm(record(roles['arbiter']!, const Duration(minutes: 20))),
      isTrue,
    );
  });

  test('runFixed over a cold record starts a new session told the earlier '
      'one stopped (A12)', () async {
    final AgentLauncher l = launcher();
    final Role role = roles['spec-reviewer']!;
    final InProgress old = record(role, const Duration(minutes: 20));
    await l.runFixed(key: old.key, role: role, brief: 'THE BRIEF');
    final AgentSpec spec = runner.calls.single;
    expect(spec.resume, isFalse);
    expect(spec.sessionId, isNot(old.session));
    expect(spec.prompt, contains('when the previous run ended'));
    expect(spec.prompt, contains('THE BRIEF'));
  });

  test('runFixed over a warm record resumes its session, writes no brief '
      'and clears the record (A12)', () async {
    final AgentLauncher l = launcher();
    final Role role = roles['spec-reviewer']!;
    final InProgress old = record(role, const Duration(minutes: 2));
    await l.runFixed(key: old.key, role: role, brief: 'THE BRIEF');
    final AgentSpec spec = runner.calls.single;
    expect(spec.resume, isTrue);
    expect(spec.sessionId, old.session);
    expect(
      spec.prompt,
      'You were interrupted. Continue your task exactly where you left off.',
    );
    expect(u.files.exists(u.paths.brief(old.session)), isFalse);
    expect(u.files.exists(u.paths.inProgress), isFalse);
  });

  group('runFixed with a run that left no structured result', () {
    AgentOutcome Function(AgentSpec) ends(String subtype) =>
        (AgentSpec spec) =>
            AgentOutcome(sessionId: spec.sessionId, subtype: subtype);

    Future<AgentOutcome> run(AgentLauncher l, {bool? overrunOk}) =>
        overrunOk == null
        ? l.runFixed(
            key: 'review/spec',
            role: roles['diagnostician']!,
            brief: 'BRIEF',
          )
        : l.runFixed(
            key: 'review/spec',
            role: roles['diagnostician']!,
            brief: 'BRIEF',
            overrunOk: overrunOk,
          );

    test('runFixed with overrunOk returns a budget_exceeded outcome instead '
        'of halting (A28)', () async {
      answer = ends('budget_exceeded');
      final AgentOutcome o = await run(launcher(), overrunOk: true);
      expect(o.subtype, 'budget_exceeded');
      expect(o.structured, isNull);
      expect(runner.calls, hasLength(1));
    });

    test('runFixed with overrunOk still halts on a missing result of any '
        'other kind (A28)', () async {
      answer = ends('error_max_turns');
      await expectLater(
        run(launcher(), overrunOk: true),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            contains('error_max_turns'),
          ),
        ),
      );
    });

    test('runFixed without overrunOk halts on a budget_exceeded run as '
        'today (A28)', () async {
      answer = ends('budget_exceeded');
      await expectLater(
        run(launcher()),
        throwsA(
          isA<Halt>().having(
            (Halt h) => h.reason,
            'reason',
            contains('budget_exceeded'),
          ),
        ),
      );
    });
  });

  group('runAgent sleeps, retries and watchdog prompts', () {
    const String key = '01-01/green';

    void queue(List<AgentOutcome> first) {
      final List<AgentOutcome> pending = <AgentOutcome>[...first];
      answer = (AgentSpec spec) =>
          pending.isEmpty ? doneOutcome(spec) : pending.removeAt(0);
    }

    Future<AgentOutcome> runAgent(AgentLauncher l, [AgentSpec? spec]) =>
        l.runAgent(
          spec ?? specOf(l, roles['implementer']!),
          key: key,
          rung: 1,
          attempt: 1,
        );

    test('a crashed run quoting the usage limit with no reset time sleeps 15 '
        'minutes plus 90 seconds (A12)', () async {
      final AgentLauncher l = launcher();
      queue(<AgentOutcome>[
        const AgentOutcome(
          sessionId: 's',
          subtype: 'crash',
          text: 'You hit your usage limit',
        ),
      ]);

      await runAgent(l);

      verify(() => support.sleep(const Duration(seconds: 990), key: key))
          .called(1);
      expect(runner.calls, hasLength(2));
    });

    test('a usage-limit reset already in the past sleeps the one-minute '
        'floor (A12)', () async {
      final AgentLauncher l = launcher();
      queue(<AgentOutcome>[
        AgentOutcome(
          sessionId: 's',
          isError: true,
          subtype: 'error',
          text: 'usage limit',
          rateLimitedUntil: u.clock.now().subtract(const Duration(hours: 1)),
        ),
      ]);

      await runAgent(l);

      verify(() => support.sleep(const Duration(minutes: 1), key: key))
          .called(1);
      expect(runner.calls, hasLength(2));
    });

    test('a successful run with a reset time and no error does not sleep '
        '(A12)', () async {
      final AgentLauncher l = launcher();
      queue(<AgentOutcome>[
        AgentOutcome(
          sessionId: 's',
          subtype: 'success',
          text: 'usage limit',
          rateLimitedUntil: u.clock.now().add(const Duration(minutes: 10)),
          structured: const <String, Object?>{'status': 'done'},
        ),
      ]);

      await runAgent(l);

      expect(runner.calls, hasLength(1));
      verifyNever(() => support.sleep(any(), key: any(named: 'key')));
    });

    test('a paused resumed run continues its own session with the pause '
        'prompt (A12)', () async {
      final AgentLauncher l = launcher();
      queue(<AgentOutcome>[
        const AgentOutcome(
          sessionId: 's',
          isError: true,
          subtype: 'error',
          text: 'usage limit',
        ),
      ]);

      await runAgent(
        l,
        specOf(l, roles['implementer']!).copyWith(resume: true),
      );

      expect(runner.calls, hasLength(2));
      expect(runner.calls[1].resume, isTrue);
      expect(runner.calls[1].sessionId, 'sess-1');
      expect(
        runner.calls[1].prompt,
        'You were paused by a usage limit. Continue exactly where you left '
        'off.',
      );
    });

    test('transient API errors retry four times with growing waits, then the '
        'fifth outcome is returned (A12)', () async {
      final AgentLauncher l = launcher();
      const AgentOutcome outage = AgentOutcome(
        sessionId: 's',
        isError: true,
        subtype: 'error',
        apiErrorStatus: 529,
      );
      queue(<AgentOutcome>[outage, outage, outage, outage, outage]);

      final AgentOutcome o = await runAgent(l);

      expect(o.apiErrorStatus, 529);
      expect(runner.calls, hasLength(5));
      expect(
        runner.calls.map((AgentSpec c) => c.resume),
        everyElement(isFalse),
      );
      verify(() => support.sleep(const Duration(seconds: 30), key: key))
          .called(1);
      verify(() => support.sleep(const Duration(seconds: 120), key: key))
          .called(1);
      verify(() => support.sleep(const Duration(seconds: 270), key: key))
          .called(1);
      verify(() => support.sleep(const Duration(seconds: 480), key: key))
          .called(1);
    });

    test('a watchdog max kill names the run as too long in the next prompt '
        '(A12)', () async {
      final AgentLauncher l = launcher();
      queue(<AgentOutcome>[
        const AgentOutcome(sessionId: 's', subtype: 'timeout', watchdog: 'max'),
      ]);

      await runAgent(l);

      expect(runner.calls, hasLength(2));
      expect(
        runner.calls[1].prompt,
        contains('stopped by the watchdog (it ran too long)'),
      );
    });

    test('runFixed returns a budget_exceeded run that left a structured result '
        'instead of halting (A28)', () async {
      final AgentLauncher l = launcher(
        budgets: const Budgets(runTokens: 5000, phaseTokens: 100000),
      );
      queue(<AgentOutcome>[
        const AgentOutcome(
          sessionId: 's',
          subtype: 'budget_exceeded',
          structured: <String, Object?>{'status': 'done'},
        ),
      ]);

      final AgentOutcome o = await l.runFixed(
        key: key,
        role: roles['implementer']!,
        brief: 'BRIEF',
      );

      expect(o.subtype, 'budget_exceeded');
      expect(runner.calls, hasLength(1));
    });

    test('runFixed over a warm record of another role starts a new session '
        'with its brief (A12)', () async {
      final AgentLauncher l = launcher();
      record(roles['quality-reviewer']!, const Duration(minutes: 2));

      await l.runFixed(
        key: 'review/spec',
        role: roles['spec-reviewer']!,
        brief: 'THE BRIEF',
      );

      final AgentSpec spec = runner.calls.single;
      expect(spec.resume, isFalse);
      expect(spec.prompt, contains('THE BRIEF'));
      expect(spec.prompt, isNot(contains('when the previous run ended')));
    });
  });
}
