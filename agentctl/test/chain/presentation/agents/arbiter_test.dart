import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/roles.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _testFile = 'packages/demo/test/answer_01_01_test.dart';

void main() {
  late RunUnit u;
  late MockGitRepositoryInterface git;
  late MockAgentLauncher agents;
  late MockGateRunner gateRunner;

  setUpAll(() {
    registerFallbackValue(role('arbiter'));
  });

  setUp(() {
    u = RunUnit();
    git = MockGitRepositoryInterface();
    agents = MockAgentLauncher();
    gateRunner = MockGateRunner();
  });

  Arbiter sut() => Arbiter(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    git: git,
    agents: agents,
    gateRunner: gateRunner,
  );

  void gitAnswers({String stat = '', String untracked = '', String diff = ''}) {
    when(() => git.out(['diff', '--stat', 'HEAD']))
        .thenAnswer((_) async => right(stat));
    when(() => git.out(['ls-files', '--others', '--exclude-standard']))
        .thenAnswer((_) async => right(untracked));
    when(() => git.out(['diff', '--src-prefix=a/', '--dst-prefix=b/', 'HEAD']))
        .thenAnswer((_) async => right(diff));
  }

  When<Future<AgentOutcome>> runFixed() => when(
    () => agents.runFixed(
      key: any(named: 'key'),
      role: any(named: 'role'),
      brief: any(named: 'brief'),
      inlined: any(named: 'inlined'),
    ),
  );

  AgentOutcome outcome(Map<String, Object?> structured) =>
      AgentOutcome(sessionId: 's', structured: structured);

  String fileDiff(String name, String body) =>
      'diff --git a/$name b/$name\n--- a/$name\n+++ b/$name\n@@ -1 +1 @@\n'
      '+$body\n';

  test('workSoFar lists the diff stat, the untracked files outside .agent/ '
      'and the fenced diff under Work so far (A12)', () async {
    final diff = fileDiff('lib/a.dart', 'changed');
    gitAnswers(
      stat: ' lib/a.dart | 1 +\n',
      untracked: 'lib/new.dart\n.agent/notes.md\n\n',
      diff: diff,
    );

    final text = await sut().workSoFar('01-01/green');

    expect(text, contains('Work so far'));
    expect(text, contains('`01-01/green`'));
    expect(text, contains('lib/a.dart | 1 +'));
    expect(text, contains('- `lib/new.dart`'));
    expect(text, isNot(contains('.agent/notes.md')));
    expect(text, contains('```diff\n$diff'));
    expect(text, isNot(contains('The diff is cut')));
  });

  test('workSoFar with a diff over the cap says where it was cut and names '
      'the files not shown (A12)', () async {
    final first = fileDiff('lib/a.dart', 'a' * 8000);
    final second = fileDiff('lib/b.dart', 'b' * 8000);
    gitAnswers(stat: ' 2 files changed\n', diff: first + second);

    final text = await sut().workSoFar('01-01/green');

    expect(text, contains('The diff is cut at 12000 characters'));
    expect(text, contains('- `lib/b.dart`'));
    expect(text, isNot(contains('- `lib/a.dart`')));
    expect(text, contains('+${'a' * 8000}'));
    expect(text, isNot(contains('b' * 100)));
  });

  test("diagnose runs the diagnostician as '<key>/diagnosis' and returns its "
      'notes (A12)', () async {
    runFixed().thenAnswer((_) async => outcome({'notes': 'root cause: X'}));
    final failures = [
      GateOutcome(1, {'summary': 'first failed'}, ''),
      GateOutcome(1, {'summary': 'second failed'}, ''),
    ];

    final notes = await sut().diagnose('01-01/green', failures);

    expect(notes, 'root cause: X');
    final call = verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: captureAny(named: 'role'),
        brief: captureAny(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    ).captured;
    expect(call[0], '01-01/green/diagnosis');
    expect((call[1] as Role).name, 'diagnostician');
    expect(call[2], contains('`01-01/green`'));
    expect(call[2], contains('second failed'));
  });

  test('agentReport quotes the summary and notes under '
      "'What the last agent reported' and is empty without them (A12)", () {
    final report = Arbiter.agentReport(
      outcome({'summary': 'did it', 'notes': 'but flaky'}),
    );

    expect(report, contains('### What the last agent reported'));
    expect(report, contains('**Summary:** did it'));
    expect(report, contains('**Notes:** but flaky'));
    expect(Arbiter.agentReport(null), '');
    expect(Arbiter.agentReport(outcome({'summary': '', 'notes': ''})), '');
    expect(Arbiter.agentReport(const AgentOutcome(sessionId: 's')), '');
  });

  group('arbitrate', () {
    late List<List<String>> gateArgs;
    late List<String> gateKeys;

    setUp(() {
      u.seed(u.step('01-01'));
      gateArgs = [];
      gateKeys = [];
      when(() => gateRunner.runGate(any(), key: any(named: 'key')))
          .thenAnswer((i) async {
            gateArgs.add(i.positionalArguments.first as List<String>);
            gateKeys.add(i.namedArguments[#key] as String);
            return GateOutcome(1, {
              'gate': 't',
              'summary': 'disputed test output',
            }, '');
          });
      runFixed().thenAnswer((_) async => outcome({'verdict': 'test_wrong'}));
    });

    String capturedBrief() =>
        verify(
              () => agents.runFixed(
                key: any(named: 'key'),
                role: any(named: 'role'),
                brief: captureAny(named: 'brief'),
                inlined: any(named: 'inlined'),
              ),
            ).captured.single
            as String;

    test('arbitrate runs the t gate on the disputed test file as '
        "'<id>/green/arbiter' and puts that run's output in the arbiter's "
        'brief (A12)', () async {
      final dispute = {'test_file': _testFile, 'reason': 'wrong value'};

      final verdict = await sut().arbitrate(u.step('01-01'), dispute);

      expect(verdict, {'verdict': 'test_wrong'});
      expect(gateArgs, [
        ['t', _testFile],
      ]);
      expect(gateKeys, ['01-01/green/arbiter']);
      final brief = capturedBrief();
      expect(brief, contains('The dispute'));
      expect(brief, contains('wrong value'));
      expect(brief, contains('What the disputed test does now'));
      expect(brief, contains('disputed test output'));
      expect(brief, isNot(contains('"gate"')));
    });

    test('a dispute with no test file, or one the step does not own, runs '
        "the step's own test files (A12)", () async {
      await sut().arbitrate(u.step('01-01'), {'reason': 'no file'});
      await sut().arbitrate(u.step('01-01'), {
        'test_file': 'packages/other/test/foreign_test.dart',
      });

      expect(gateArgs, [
        ['t', _testFile],
        ['t', _testFile],
      ]);
    });
  });

  group('arbitrateGate', () {
    const gate = ['check', 'topic', '01-01'];
    const key = '01-01/check/arbiter';
    late List<List<String>> gateArgs;
    late List<String> gateKeys;

    setUp(() {
      u.seed(u.step('01-01'));
      gateArgs = [];
      gateKeys = [];
      when(() => gateRunner.runGate(any(), key: any(named: 'key')))
          .thenAnswer((i) async {
            gateArgs.add(i.positionalArguments.first as List<String>);
            gateKeys.add(i.namedArguments[#key] as String);
            return GateOutcome(1, {
              'gate': 'check',
              'summary': 'gate result now',
            }, '');
          });
      runFixed().thenAnswer((_) async => outcome({'verdict': 'spec_wrong'}));
    });

    Future<Map<String, Object?>> rule() => sut().arbitrateGate(
      u.step('01-01'),
      {'gate': 'check', 'claim': 'cannot pass'},
      phase: 'check',
      gate: gate,
    );

    VerificationResult launch() => verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: captureAny(named: 'role'),
        brief: captureAny(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    );

    test('arbitrateGate runs the gate once and launches the arbiter, both '
        'under key 01-01/check/arbiter (A29)', () async {
      await rule();

      expect(gateArgs, [gate]);
      expect(gateKeys, [key]);
      final call = launch().captured;
      expect(call[0], key);
      expect((call[1] as Role).name, 'arbiter');
    });

    test("the gate arbiter's brief holds the dispute and the gate's result "
        'as JSON, without the gate name (A29)', () async {
      await rule();

      final brief = launch().captured[2] as String;
      expect(brief, contains('The dispute'));
      expect(brief, contains('cannot pass'));
      expect(brief, contains('What the gate reports now'));
      expect(brief, contains('```json'));
      expect(brief, contains('gate result now'));
      expect(brief, isNot(contains('"gate": "check",\n  "summary"')));
    });

    test("the gate arbiter's brief names the phase and holds the step's "
        'context (A29)', () async {
      await rule();

      final brief = launch().captured[2] as String;
      final a = sut();
      final ctx = stepContext(
        u.ws,
        a.plan,
        u.step('01-01'),
        role('arbiter'),
        budgets: a.budgets,
      );
      expect(brief, contains('dispute of the check gate in step 01-01'));
      expect(brief, contains('Ground rules'));
      expect(brief, contains(ctx.text));
    });

    test("arbitrateGate returns the arbiter's verdict (A29)", () async {
      expect(await rule(), {'verdict': 'spec_wrong'});
    });
  });
}
