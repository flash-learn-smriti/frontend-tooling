import 'dart:io';

import 'package:agentctl/src/commands/commit.dart';
import 'package:agentctl/src/commands/plan_check.dart';
import 'package:agentctl/src/commands/preflight.dart';
import 'package:agentctl/src/commands/spec_docs.dart';
import 'package:agentctl/src/git.dart';
import 'package:agentctl/src/orchestrator/feature.dart';
import 'package:agentctl/src/orchestrator/repo.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/spec.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

import '_fixture.dart';

void main() {
  late Fixture f;
  setUp(() async => f = await Fixture.create());
  tearDown(() => f.dispose());

  group('plan-check', () {
    test('accepts a well-formed plan', () {
      expect(planCheck(f.ws, 'topic').data['issues'], isEmpty);
    });

    test('reports every malformed field', () {
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(id: '01-03', tdd: 'loose', redOk: true)
            .replaceFirst('decisions: [D1]', 'decisions: [D9]')
            .replaceFirst('packages: [demo]', 'packages: [demo, nope]')
            .replaceFirst(
              'commit: "feat(demo): step 01-03"',
              'commit: "did stuff [x]"',
            ),
      );
      final issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(issues, contains('id "01-03" should be "01-02"'));
      expect(issues, contains('tdd must be one of'));
      expect(issues, contains('last step of a chain must end green'));
      expect(issues, contains('unknown package "nope"'));
      expect(issues, contains('decision D9 is not in plan.md'));
      expect(issues, contains('not a conventional-commit subject'));
    });

    test('a strict step needs tests; a none step does not', () {
      final noTests = stepFile(
        id: '01-02',
        tdd: 'strict',
      ).replaceFirst(RegExp(r'tests:\n.*\n.*\n'), '');
      f.write('docs/specs/topic/chains/01-first/01-02-b.md', noTests);
      expect(
        planIssues(f.ws, Plan.load(f.ws, 'topic')).join(),
        contains('needs at least one tests entry'),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        noTests.replaceFirst('tdd: strict', 'tdd: none'),
      );
      expect(planIssues(f.ws, Plan.load(f.ws, 'topic')), isEmpty);
    });

    void humanStep(String id, String file, {String runner = 'human'}) =>
        f.write(
          'docs/specs/topic/chains/01-first/$file',
          stepFile(id: id, extra: 'runner: $runner\n'),
        );

    test('accepts a chain whose steps are all runner human (A8)', () {
      humanStep('01-01', '01-01-a.md');
      humanStep('01-02', '01-02-b.md');
      expect(planIssues(f.ws, Plan.load(f.ws, 'topic')), isEmpty);
    });

    test('rejects a chain that mixes runner human and agent steps (A8)', () {
      humanStep('01-01', '01-01-a.md');
      final issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(
        issues,
        contains(
          'docs/specs/topic/chains/01-first: mixes runner human and '
          'agent steps',
        ),
      );
    });

    test('rejects a runner value other than agent or human', () {
      humanStep('01-01', '01-01-a.md', runner: 'robot');
      final issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(issues, contains('runner must be one of agent|human'));
    });

    void characterizeStep({String stubs = ''}) => f.write(
      'docs/specs/topic/chains/01-first/01-02-b.md',
      stepFile(id: '01-02', tdd: 'characterize', stubs: stubs),
    );

    test('plan-check accepts a characterize step with tests and no stubs '
        '(A49)', () {
      characterizeStep();
      expect(planIssues(f.ws, Plan.load(f.ws, 'topic')), isEmpty);
    });

    test('plan-check rejects a characterize step that declares stubs '
        '(A49)', () {
      characterizeStep(stubs: 'int answer();');
      final issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(
        issues,
        contains(
          'docs/specs/topic/chains/01-first/01-02-b.md: '
          'tdd: characterize cannot declare stubs',
        ),
      );
    });
  });

  group('identifier rule', () {
    const req = 'docs/specs/topic/requirements.md';
    const planDoc = 'docs/specs/topic/plan.md';
    const step1 = 'docs/specs/topic/chains/01-first/01-01-a.md';
    const step2 = 'docs/specs/topic/chains/01-first/01-02-b.md';

    /// Appends [text] to each of [paths].
    void mention(
      String text, [
      List<String> paths = const [req, planDoc, step1],
    ]) {
      for (final path in paths) {
        f.write(path, '${f.ws.read(path)}\n$text\n');
      }
    }

    List<String> issues() => identifierIssues(f.ws, Plan.load(f.ws, 'topic'));

    void notesFolder() => f.write('docs/specs/topic/notes/other.md', 'x\n');

    test('an identifier backticked in three spec files with no linked note '
        'fails, naming it and the files (A1)', () {
      notesFolder();
      mention('Uses `FooBar` here.');
      final out = issues().join('\n');
      expect(out, contains('`FooBar` appears in 3 files'));
      expect(out, contains(req));
      expect(out, contains(planDoc));
      expect(out, contains(step1));
      expect(out, contains('no note specs/topic/notes/foo_bar is linked'));
      expect(
        planIssues(f.ws, Plan.load(f.ws, 'topic')).join(),
        contains('FooBar'),
      );
    });

    test('an identifier with a note linked from one of its files passes '
        '(A2)', () {
      f.write('docs/specs/topic/notes/foo_bar.md', 'about FooBar\n');
      mention('Uses `FooBar` here.');
      mention('See [[specs/topic/notes/foo_bar|FooBar]].', [planDoc]);
      expect(issues(), isEmpty);
    });

    test('a note that exists but is linked from none of the files still fails '
        '(A1)', () {
      f.write('docs/specs/topic/notes/foo_bar.md', 'about FooBar\n');
      mention('Uses `FooBar` here.');
      expect(issues().join(), contains('`FooBar` appears in 3 files'));
    });

    test("an identifier in two files' bodies passes even when step "
        'frontmatter repeats it (A3)', () {
      notesFolder();
      f.write(
        step1,
        stepFile(id: '01-01')
            .replaceFirst('int answer();', 'int answer(); // `FooBar`'),
      );
      f.write(
        step2,
        stepFile(id: '01-02').replaceFirst('int answer();', '`FooBar`'),
      );
      mention('Uses `FooBar` here.', [req, planDoc]);
      expect(issues(), isEmpty);
    });

    test('single-hump and dotted identifiers are ignored', () {
      notesFolder();
      mention('`Failure` `Foo.bar` `FORCE` `fooBar` `Foo Bar` `FooBar()`.');
      expect(issues(), isEmpty);
    });

    test('snakeCase maps DeckOptionsModel to deck_options_model and GitHub to '
        'git_hub', () {
      expect(snakeCase('DeckOptionsModel'), 'deck_options_model');
      expect(snakeCase('GitHub'), 'git_hub');
      expect(snakeCase('FsrsCard'), 'fsrs_card');
      expect(snakeCase('HTTPServer'), 'http_server');
      expect(snakeCase('UtcDateTimeConverter'), 'utc_date_time_converter');
    });

    test('a spec without a notes folder is exempt', () {
      mention('Uses `FooBar` here.');
      expect(issues(), isEmpty);
    });
  });

  group('preflight', () {
    test(
      'moves main onto feat/<topic>, commits a dirty plan, lists steps',
      () async {
        f.write('docs/specs/topic/plan.md', '| D1 | x | y |\n| D2 | x | y |\n');
        final r = await preflight(f.ws, 'topic', 1);
        expect(r.ok, isTrue, reason: r.summary);
        expect(
          await f.git(['rev-parse', '--abbrev-ref', 'HEAD']),
          'feat/topic',
        );
        expect(await f.lastSubject(), 'docs(topic): plan [topic plan]');
        final steps = r.data['steps']! as List<Map<String, Object?>>;
        expect(steps.map((s) => (s['id'], s['state'], s['last'])), [
          ('01-01', 'pending', false),
          ('01-02', 'pending', true),
        ]);
      },
    );

    test(
      'a plan file with spaces in its name still counts as plan-only',
      () async {
        f.write('docs/specs/topic/Mobile wireframe.png', 'png');
        final r = await preflight(f.ws, 'topic', 1);
        expect(r.ok, isTrue, reason: r.summary);
        expect(await f.git(['status', '--porcelain']), isEmpty);
      },
    );

    test('refuses a dirty tree and a foreign branch', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
      expect(
        (await preflight(f.ws, 'topic', 1)).summary,
        'working tree is not clean',
      );
      await f.git(['checkout', '-q', '--', '.']);
      await f.git(['switch', '-q', '-c', 'other']);
      expect(
        (await preflight(f.ws, 'topic', 1)).summary,
        contains('on "other"'),
      );
    });

    test('resumes: committed phases show up as step states', () async {
      await preflight(f.ws, 'topic', 1);
      f.write('packages/demo/test/answer_01_01_test.dart', '// test');
      await commitPhase(f.ws, 'topic', '01-01', 'red');
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      await commitPhase(f.ws, 'topic', '01-01', 'impl');
      f.write('packages/demo/test/answer_01_02_test.dart', '// test');
      await commitPhase(f.ws, 'topic', '01-02', 'red');
      final r = await preflight(f.ws, 'topic', 1);
      final steps = r.data['steps']! as List<Map<String, Object?>>;
      expect(steps.map((s) => s['state']), ['done', 'red_done']);
      expect(r.data['base'], await f.git(['rev-parse', 'HEAD~3']));
    });

    test('needs earlier chains reviewed', () async {
      f.write(
        'docs/specs/topic/chains/02-second/02-01-c.md',
        stepFile(id: '02-01'),
      );
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'chain 2']);
      expect(
        (await preflight(f.ws, 'topic', 2)).summary,
        contains('chain 01 has not finished'),
      );
    });
  });

  group('commit', () {
    setUp(() async => preflight(f.ws, 'topic', 1));

    test('red and impl subjects carry their tags and the trailer', () async {
      f.write('packages/demo/test/answer_01_01_test.dart', '// test');
      final red = await commitPhase(f.ws, 'topic', '01-01', 'red');
      expect(red.ok, isTrue);
      expect(
        await f.lastSubject(),
        'test(demo): pin step 01-01 [topic 01-01 red]',
      );
      expect(await f.git(['log', '-1', '--format=%b']), contains(trailer));

      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      await commitPhase(f.ws, 'topic', '01-01', 'impl');
      expect(await f.lastSubject(), 'feat(demo): step 01-01 [topic 01-01]');
    });

    test('red-fix commits only tests, leaving implementation work', () async {
      f.write('packages/demo/test/answer_01_01_test.dart', '// test');
      await commitPhase(f.ws, 'topic', '01-01', 'red');
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      f.write('packages/demo/test/answer_01_01_test.dart', '// fixed test');
      final r = await commitPhase(f.ws, 'topic', '01-01', 'red-fix');
      expect(r.data['files'], 1);
      expect(await f.lastSubject(), endsWith('[topic 01-01 red]'));
      expect(
        await f.git(['status', '--porcelain']),
        contains('packages/demo/lib/demo.dart'),
      );
    });

    test('stages files with spaces in their names', () async {
      f.write('packages/demo/test/golden input_test.dart', '// test');
      final r = await commitPhase(f.ws, 'topic', '01-01', 'red');
      expect(r.ok, isTrue, reason: r.summary);
      expect(await f.git(['status', '--porcelain']), isEmpty);
    });

    test('refuses files outside the step packages', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      f.write('README.md', 'stray');
      final r = await commitPhase(f.ws, 'topic', '01-01', 'impl');
      expect(r.ok, isFalse);
      expect(r.data['outside'], ['README.md']);
    });

    test('red may not delete files; empty phases are refused', () async {
      expect(
        (await commitPhase(f.ws, 'topic', '01-01', 'red')).summary,
        'nothing to commit for red',
      );
      f.delete('packages/demo/lib/demo.dart');
      expect(
        (await commitPhase(f.ws, 'topic', '01-01', 'red')).summary,
        contains('may not delete'),
      );
    });

    test('review commits even when there is nothing to fix', () async {
      final r = await commitPhase(f.ws, 'topic', '1', 'review');
      expect(r.ok, isTrue);
      expect(
        await f.lastSubject(),
        'fix(topic): chain 01 review [topic 01 review]',
      );
    });
  });

  test(
    'progress derives chain status from commits and keeps overrides',
    () async {
      final now = DateTime(2026, 9, 27);
      await preflight(f.ws, 'topic', 1);
      var r = await progress(f.ws, 'topic', now);
      expect(r.data['status'], 'Planned');

      await progress(f.ws, 'topic', now, chain: 1, status: 'halted');
      r = await progress(f.ws, 'topic', now);
      expect(r.data['chains'], {'01': 'Halted'});

      await commitPhase(f.ws, 'topic', '1', 'review');
      r = await progress(f.ws, 'topic', now);
      expect(r.data['status'], 'Done');
      expect(
        f.ws.read('docs/specs/topic/requirements.md'),
        contains('| **Last updated** | 2026-09-27 |'),
      );
    },
  );

  group('Git.addedLines', () {
    test(
      'skips ignore comments in generated files, keeps hand-written ones',
      () async {
        f.write(
          'packages/demo/lib/demo.freezed.dart',
          '// ignore_for_file: type=lint\n',
        );
        f.write(
          'packages/demo/lib/demo.dart',
          'int answer() => 0; // ignore: avoid_print\n',
        );
        final base = await f.git(['rev-parse', 'HEAD']);
        final lines = await Git(f.ws).addedLines(base);
        expect(lines, contains('int answer() => 0; // ignore: avoid_print'));
        expect(lines, isNot(contains('// ignore_for_file: type=lint')));
      },
    );

    test('skips generated files that are new and untracked', () async {
      final base = await f.git(['rev-parse', 'HEAD']);
      f.write(
        'packages/demo/lib/new.g.dart',
        '// ignore_for_file: type=lint\n',
      );
      final lines = await Git(f.ws).addedLines(base);
      expect(lines, isNot(contains('// ignore_for_file: type=lint')));
    });

    test('with dirs, ignores files outside the scoped packages', () async {
      f.write(
        'apps/smriti/lib/other.dart',
        'int x() => 0; // ignore: avoid_print\n',
      );
      f.write(
        'packages/demo/lib/demo.dart',
        'int answer() => 0; // ignore: avoid_print\n',
      );
      final base = await f.git(['rev-parse', 'HEAD']);
      final lines = await Git(f.ws).addedLines(base, dirs: ['packages/demo']);
      expect(lines, contains('int answer() => 0; // ignore: avoid_print'));
      expect(lines, isNot(contains('int x() => 0; // ignore: avoid_print')));
    });
  });

  test('new-spec renders the template with repository metadata', () async {
    await f.git(['remote', 'add', 'origin', 'git@github.com:o/r.git']);
    await f.git(['checkout', '-q', '-b', 'feat-my_feature']);
    final r = await newSpec(f.ws, 'my_feature', '7', DateTime(2026));
    expect(r.ok, isTrue);
    expect(
      f.ws.read('docs/specs/my_feature/requirements.md'),
      '# My feature 1.2.3+4 [#7](https://github.com/o/r/issues/7)\n',
    );
    expect(
      () => newSpec(f.ws, 'my_feature', null, DateTime(2026)),
      throwsA(anything),
    );
    expect(
      () => newSpec(f.ws, 'Bad-Name', null, DateTime(2026)),
      throwsA(anything),
    );
  });

  test('new-spec refuses the main and dev branches', () async {
    expect(
      () => newSpec(f.ws, 'my_feature', null, DateTime(2026)),
      throwsA(isA<GateError>()),
    );
    await f.git(['checkout', '-q', '-b', 'dev']);
    expect(
      () => newSpec(f.ws, 'my_feature', null, DateTime(2026)),
      throwsA(isA<GateError>()),
    );
    expect(f.ws.exists('docs/specs/my_feature/requirements.md'), isFalse);
  });

  group('Repo.merge', () {
    late Repo repo;
    setUp(() async {
      repo = Repo(f.ws);
      await f.git(['switch', '-q', '-c', 'side']);
      f.write('side.txt', 'side\n');
      f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'side work']);
      await f.git(['switch', '-q', 'main']);
    });

    test('merges a diverged branch with the given message', () async {
      f.write('main.txt', 'main\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'main work']);
      expect(
        await repo.merge('side', message: 'merge side'),
        MergeOutcome.merged,
      );
      expect(await f.lastSubject(), 'merge side');
      expect(f.ws.exists('side.txt'), isTrue);
      expect(f.ws.exists('main.txt'), isTrue);
    });

    test('reports a conflict and leaves no merge in progress', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 2;\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'conflicting work']);
      expect(
        await repo.merge('side', message: 'merge side'),
        MergeOutcome.conflict,
      );
      expect(
        (await f.ws.run('git', [
          'rev-parse',
          '-q',
          '--verify',
          'MERGE_HEAD',
        ])).ok,
        isFalse,
      );
      expect(await f.git(['status', '--porcelain']), isEmpty);
    });

    test('of an ancestor reports up to date', () async {
      await f.git(['merge', '-q', 'side']);
      final head = await f.git(['rev-parse', 'HEAD']);
      expect(
        await repo.merge('side', message: 'merge side'),
        MergeOutcome.upToDate,
      );
      expect(await f.git(['rev-parse', 'HEAD']), head);
    });
  });

  group('moveSpec', () {
    late Directory to;
    setUp(() => to = Directory.systemTemp.createTempSync('wk'));
    tearDown(() => to.deleteSync(recursive: true));

    test('moves an untracked spec out of the main checkout', () async {
      f.write('docs/specs/other/requirements.md', 'draft');
      final wt = Workspace(to.path, f.ws.shell);
      expect(await moveSpec(f.ws, wt, 'docs/specs/other'), isTrue);
      expect(wt.read('docs/specs/other/requirements.md'), 'draft');
      expect(f.ws.exists('docs/specs/other/requirements.md'), isFalse);
    });

    test('copies a tracked spec and leaves it in place', () async {
      final wt = Workspace(to.path, f.ws.shell);
      expect(await moveSpec(f.ws, wt, 'docs/specs/topic'), isFalse);
      expect(wt.exists('docs/specs/topic/requirements.md'), isTrue);
      expect(f.ws.exists('docs/specs/topic/requirements.md'), isTrue);
    });
  });
}
