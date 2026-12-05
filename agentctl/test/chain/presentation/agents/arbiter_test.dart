import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kTestFile = 'packages/demo/test/answer_01_01_test.dart';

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
    when(() => git.out(<String>['diff', '--stat', 'HEAD']))
        .thenAnswer((_) async => right(stat));
    when(() => git.out(<String>['ls-files', '--others', '--exclude-standard']))
        .thenAnswer((_) async => right(untracked));
    when(
      () => git.out(<String>[
        'diff',
        '--src-prefix=a/',
        '--dst-prefix=b/',
        'HEAD',
      ]),
    ).thenAnswer((_) async => right(diff));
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

  test('workSoFar lists the diff stat, untracked files outside .agent/ and the diff (A12)', () async {
    final String diff = fileDiff('lib/a.dart', 'changed');
    gitAnswers(
      stat: ' lib/a.dart | 1 +\n',
      untracked: 'lib/new.dart\n.agent/notes.md\n\n',
      diff: diff,
    );

    final String text = await sut().workSoFar('01-01/green');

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
    final String first = fileDiff('lib/a.dart', 'a' * 8000);
    final String second = fileDiff('lib/b.dart', 'b' * 8000);
    gitAnswers(stat: ' 2 files changed\n', diff: first + second);

    final String text = await sut().workSoFar('01-01/green');

    expect(text, contains('The diff is cut at 12000 characters'));
    expect(text, contains('- `lib/b.dart`'));
    expect(text, isNot(contains('- `lib/a.dart`')));
    expect(text, contains('+${'a' * 8000}'));
    expect(text, isNot(contains('b' * 100)));
  });

  test("diagnose runs the diagnostician as '<key>/diagnosis' and returns its "
      'notes (A12)', () async {
    runFixed().thenAnswer(
      (_) async => outcome(<String, Object?>{'notes': 'root cause: X'}),
    );
    final List<GateOutcome> failures = <GateOutcome>[
      GateOutcome(1, <String, Object?>{'summary': 'first failed'}, ''),
      GateOutcome(1, <String, Object?>{'summary': 'second failed'}, ''),
    ];

    final String notes = await sut().diagnose('01-01/green', failures);

    expect(notes, 'root cause: X');
    final List<dynamic> call = verify(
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

  test(
    'agentReport quotes the summary and notes, and is empty without them (A12)',
    () {
      final String report = Arbiter.agentReport(
        outcome(<String, Object?>{'summary': 'did it', 'notes': 'but flaky'}),
      );

      expect(report, contains('### What the last agent reported'));
      expect(report, contains('**Summary:** did it'));
      expect(report, contains('**Notes:** but flaky'));
      expect(Arbiter.agentReport(null), '');
      expect(
        Arbiter.agentReport(
          outcome(<String, Object?>{'summary': '', 'notes': ''}),
        ),
        '',
      );
      expect(Arbiter.agentReport(const AgentOutcome(sessionId: 's')), '');
    },
  );

  group('arbitrate', () {
    late List<List<String>> gateArgs;
    late List<String> gateKeys;

    setUp(() {
      u.seed(u.step('01-01'));
      gateArgs = <List<String>>[];
      gateKeys = <String>[];
      when(() => gateRunner.runGate(any(), key: any(named: 'key')))
          .thenAnswer((Invocation i) async {
            gateArgs.add(i.positionalArguments.first as List<String>);
            gateKeys.add(i.namedArguments[#key] as String);
            return GateOutcome(1, <String, Object?>{
              'gate': 't',
              'summary': 'disputed test output',
            }, '');
          });
      runFixed().thenAnswer(
        (_) async => outcome(<String, Object?>{'verdict': 'test_wrong'}),
      );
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

    test("arbitrate runs the t gate as '<id>/green/arbiter' and briefs the arbiter with its output (A12)", () async {
      final Map<String, String> dispute = <String, String>{
        'test_file': _kTestFile,
        'reason': 'wrong value',
      };

      final Map<String, Object?> verdict = await sut().arbitrate(
        u.step('01-01'),
        dispute,
      );

      expect(verdict, <String, String>{'verdict': 'test_wrong'});
      expect(gateArgs, <List<String>>[
        <String>['t', _kTestFile],
      ]);
      expect(gateKeys, <String>['01-01/green/arbiter']);
      final String brief = capturedBrief();
      expect(brief, contains('The dispute'));
      expect(brief, contains('wrong value'));
      expect(brief, contains('What the disputed test does now'));
      expect(brief, contains('disputed test output'));
      expect(brief, isNot(contains('"gate"')));
    });

    test('a dispute with no test file, or one the step does not own, runs '
        "the step's own test files (A12)", () async {
      await sut().arbitrate(u.step('01-01'), <String, Object?>{
        'reason': 'no file',
      });
      await sut().arbitrate(u.step('01-01'), <String, Object?>{
        'test_file': 'packages/other/test/foreign_test.dart',
      });

      expect(gateArgs, <List<String>>[
        <String>['t', _kTestFile],
        <String>['t', _kTestFile],
      ]);
    });
  });

  group('arbitrateGate', () {
    const List<String> gate = <String>['check', 'topic', '01-01'];
    const String key = '01-01/check/arbiter';
    late List<List<String>> gateArgs;
    late List<String> gateKeys;

    setUp(() {
      u.seed(u.step('01-01'));
      gateArgs = <List<String>>[];
      gateKeys = <String>[];
      when(() => gateRunner.runGate(any(), key: any(named: 'key')))
          .thenAnswer((Invocation i) async {
            gateArgs.add(i.positionalArguments.first as List<String>);
            gateKeys.add(i.namedArguments[#key] as String);
            return GateOutcome(1, <String, Object?>{
              'gate': 'check',
              'summary': 'gate result now',
            }, '');
          });
      runFixed().thenAnswer(
        (_) async => outcome(<String, Object?>{'verdict': 'spec_wrong'}),
      );
    });

    Future<Map<String, Object?>> rule() => sut().arbitrateGate(
      u.step('01-01'),
      <String, Object?>{'gate': 'check', 'claim': 'cannot pass'},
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

      expect(gateArgs, <List<String>>[gate]);
      expect(gateKeys, <String>[key]);
      final List<dynamic> call = launch().captured;
      expect(call[0], key);
      expect((call[1] as Role).name, 'arbiter');
    });

    test("the gate arbiter's brief holds the dispute and result JSON, without the gate name (A29)", () async {
      await rule();

      final String brief = launch().captured[2] as String;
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

      final String brief = launch().captured[2] as String;
      final Arbiter a = sut();
      final StepBrief ctx = stepContext(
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
      expect(await rule(), <String, String>{'verdict': 'spec_wrong'});
    });
  });
}
