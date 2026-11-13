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
import '../../../support/run_unit.dart';

const _basePrompt = 'BASE PROMPT';

void main() {
  late RunUnit u;
  late FakeRunner runner;
  var answer = doneOutcome;

  setUpAll(() => registerFallbackValue(Duration.zero));

  AgentLauncher launcher({Budgets budgets = const Budgets()}) {
    u = RunUnit(budgets: budgets);
    final h = LauncherHarness(
      u,
      (spec) => answer(spec),
      readAgentctl: (name) =>
          name == basePromptFile ? _basePrompt : 'PROMPT OF $name',
    );
    runner = h.runner;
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
    final r = InProgress(
      chain: '01',
      key: 'review/spec',
      role: role.name,
      rung: 1,
      attempt: 1,
      session: 'earlier-session',
      model: 'sonnet',
      effort: 'high',
      savedAt: timed ? u.clock.now().subtract(age) : null,
    );
    r.save(u.paths.inProgress, files: u.files);
    return r;
  }

  test('spec for a ladder role takes the rung\'s model and effort, '
      'budgets.maxTurns and runTokens, and points AGENT_CONTEXT_FILE and '
      'AGENT_INLINED_FILE at its session\'s brief and inlined files (A12)', () {
    final l = launcher(budgets: const Budgets(maxTurns: 17, runTokens: 1234));
    final rung = u.ctx.ladderConfig.rungs[3];
    final spec = specOf(l, roles['implementer']!, rung);
    expect(spec.model, rung.model);
    expect(spec.effort, rung.effort);
    expect(spec.maxTurns, 17);
    expect(spec.tokenLimit, 1234);
    expect(spec.env['AGENT_CONTEXT_FILE'], u.paths.brief('sess-1'));
    expect(spec.env['AGENT_INLINED_FILE'], u.paths.inlined('sess-1'));
  });

  test('under system_prompt replace the spec\'s system prompt is _base.md '
      'then the role\'s prompt; under append it is the role\'s prompt '
      'alone (A12)', () {
    final role = roles['implementer']!;
    final replaced = specOf(
      launcher(budgets: const Budgets(systemPrompt: 'replace')),
      role,
    );
    expect(replaced.replaceSystemPrompt, isTrue);
    expect(
      replaced.systemPrompt,
      '$_basePrompt\n\nPROMPT OF ${role.promptFile}',
    );
    final appended = specOf(launcher(), role);
    expect(appended.replaceSystemPrompt, isFalse);
    expect(appended.systemPrompt, 'PROMPT OF ${role.promptFile}');
  });

  test('warm is true for a record saved 2 minutes ago and false for one '
      'saved 20 minutes ago or with no savedAt, under the default window '
      '(A12)', () {
    final l = launcher();
    final role = roles['arbiter']!;
    expect(l.warm(record(role, const Duration(minutes: 2))), isTrue);
    expect(l.warm(record(role, const Duration(minutes: 20))), isFalse);
    expect(
      l.warm(record(role, const Duration(minutes: 2), timed: false)),
      isFalse,
    );
  });

  test('warm follows budgets.resumeWithin: a record 20 minutes old is warm '
      'under a 30-minute window (A12)', () {
    final l = launcher(budgets: const Budgets(resumeWithinMinutes: 30));
    expect(
      l.warm(record(roles['arbiter']!, const Duration(minutes: 20))),
      isTrue,
    );
  });

  test('runFixed over a cold in-progress record of its key and role starts '
      'a new session told the earlier one stopped when the previous run '
      'ended (A12)', () async {
    final l = launcher();
    final role = roles['spec-reviewer']!;
    final old = record(role, const Duration(minutes: 20));
    await l.runFixed(key: old.key, role: role, brief: 'THE BRIEF');
    final spec = runner.calls.single;
    expect(spec.resume, isFalse);
    expect(spec.sessionId, isNot(old.session));
    expect(spec.prompt, contains('when the previous run ended'));
    expect(spec.prompt, contains('THE BRIEF'));
  });

  test('runFixed over a warm record of its key and role resumes that '
      'session with the interrupted prompt, writes no brief and clears '
      'the record after (A12)', () async {
    final l = launcher();
    final role = roles['spec-reviewer']!;
    final old = record(role, const Duration(minutes: 2));
    await l.runFixed(key: old.key, role: role, brief: 'THE BRIEF');
    final spec = runner.calls.single;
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
        (spec) => AgentOutcome(sessionId: spec.sessionId, subtype: subtype);

    Future<AgentOutcome> run(AgentLauncher l, {bool? overrunOk}) =>
        overrunOk == null
        ? l.runFixed(
            key: 'review/spec',
            role: roles['spec-reviewer']!,
            brief: 'BRIEF',
          )
        : l.runFixed(
            key: 'review/spec',
            role: roles['spec-reviewer']!,
            brief: 'BRIEF',
            overrunOk: overrunOk,
          );

    test('runFixed with overrunOk returns a budget_exceeded outcome instead '
        'of halting (A28)', () async {
      answer = ends('budget_exceeded');
      final o = await run(launcher(), overrunOk: true);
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
            (h) => h.reason,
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
            (h) => h.reason,
            'reason',
            contains('budget_exceeded'),
          ),
        ),
      );
    });
  });
}
