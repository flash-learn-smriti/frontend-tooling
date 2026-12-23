import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class GitRunner implements ProcessRunner {
  GitRunner({
    this.diff = '',
    this.untracked = '',
    this.shown = const <String, String>{},
  });

  final String diff;
  final String untracked;
  final Map<String, String> shown;
  final List<(List<String>, String)> calls = <(List<String>, String)>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add((<String>[executable, ...arguments], workingDirectory));
    if (executable != 'git') {
      return const ProcessOutput(1, 'not git');
    }
    switch (arguments.first) {
      case 'diff':
        return ProcessOutput(0, diff);
      case 'ls-files':
        return ProcessOutput(0, untracked);
      case 'show':
        final String? text = shown[arguments.last];
        return text == null
            ? const ProcessOutput(128, 'fatal: path does not exist')
            : ProcessOutput(0, text);
    }
    return const ProcessOutput(1, 'unexpected');
  }
}

String modify(String path) =>
    'diff --git a/$path b/$path\n'
    '--- a/$path\n'
    '+++ b/$path\n'
    '@@ -1 +1 @@\n'
    '-a\n'
    '+b\n';

void main() {
  setUpAll(kFixtureHost.applyLayout);
  group('stepAllowances', () {
    test('reads tests and ponytails from the frontmatter removes map', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'title: step\n'
        'removes:\n'
        '  tests: [first test, second test]\n'
        '  ponytails:\n'
        '    - no retry\n'
        '    - single page\n'
        'version: 1.2.0\n'
        '---\n'
        '# Body\n',
      );
      expect(a.tests, <String>['first test', 'second test']);
      expect(a.ponytails, <String>['no retry', 'single page']);
    });

    test('reads removes.files into removesFiles', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'files: [packages/a/lib/x.dart]\n'
        'removes:\n'
        '  files: [packages/a/test/old_test.dart, packages/a/test/b_test.dart]\n'
        '---\n',
      );
      expect(a.removesFiles, <String>[
        'packages/a/test/old_test.dart',
        'packages/a/test/b_test.dart',
      ]);
      expect(a.files, <String>['packages/a/lib/x.dart']);
    });

    test('removesFiles is empty without removes.files', () {
      expect(
        stepAllowances('---\nremoves:\n  tests: [a]\n---\n').removesFiles,
        isEmpty,
      );
    });

    test('reads block lists for tests', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'removes:\n'
        '  tests:\n'
        '    - one\n'
        '    - two\n'
        '---\n',
      );
      expect(a.tests, <String>['one', 'two']);
      expect(a.ponytails, isEmpty);
    });

    test('defaults the missing half of removes to empty', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'removes:\n'
        '  ponytails: [only this]\n'
        '---\n',
      );
      expect(a.tests, isEmpty);
      expect(a.ponytails, <String>['only this']);
    });

    test('is empty when the frontmatter has no removes', () {
      final StepAllowances a = stepAllowances('---\ntitle: step\n---\nbody\n');
      expect(a.tests, isEmpty);
      expect(a.ponytails, isEmpty);
    });

    test('is empty when there is no frontmatter', () {
      final StepAllowances a = stepAllowances('# Just a body\n');
      expect(a.tests, isEmpty);
      expect(a.ponytails, isEmpty);
    });

    test('is empty for empty content', () {
      final StepAllowances a = stepAllowances('');
      expect(a.tests, isEmpty);
      expect(a.ponytails, isEmpty);
    });

    test('ignores a removes block that appears only in the body', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'title: step\n'
        '---\n'
        'removes:\n'
        '  tests: [x]\n',
      );
      expect(a.tests, isEmpty);
    });
  });

  group('stepAllowances scope fields', () {
    String step(String frontmatter, [String body = '']) =>
        '---\n$frontmatter---\n$body';

    test('default every scope field to empty', () {
      final StepAllowances a = stepAllowances('# Body\n');
      expect(a.files, isEmpty);
      expect(a.testFiles, isEmpty);
      expect(a.goldens, isEmpty);
      expect(a.doDeletes, isEmpty);
      expect(a.dontPaths, isEmpty);
    });

    test('read files from the frontmatter files list', () {
      final StepAllowances a = stepAllowances(
        step('files:\n  - packages/a/lib/x.dart\n  - packages/a/lib/y.dart\n'),
      );
      expect(a.files, <String>[
        'packages/a/lib/x.dart',
        'packages/a/lib/y.dart',
      ]);
    });

    test('read testFiles from the file of each tests entry', () {
      final StepAllowances a = stepAllowances(
        step(
          'tests:\n'
          '  - file: packages/a/test/x_test.dart\n'
          '    cases: [one, two]\n'
          '  - file: packages/a/test/y_test.dart\n'
          '    cases: [three]\n',
        ),
      );
      expect(a.testFiles, <String>[
        'packages/a/test/x_test.dart',
        'packages/a/test/y_test.dart',
      ]);
    });

    test('read goldens from a frontmatter goldens list', () {
      final StepAllowances a = stepAllowances(
        step('goldens:\n  - packages/a/test/goldens/x.png\n'),
      );
      expect(a.goldens, <String>['packages/a/test/goldens/x.png']);
    });

    test('give empty goldens when goldens is a string', () {
      final StepAllowances a = stepAllowances(
        step('goldens: none — no visual change\n'),
      );
      expect(a.goldens, isEmpty);
    });

    test('keep reading removes next to the scope fields', () {
      final StepAllowances a = stepAllowances(
        step(
          'files: [packages/a/lib/x.dart]\n'
          'removes:\n'
          '  tests: [gone]\n'
          '  ponytails: [old]\n',
        ),
      );
      expect(a.files, <String>['packages/a/lib/x.dart']);
      expect(a.tests, <String>['gone']);
      expect(a.ponytails, <String>['old']);
    });

    test('read doDeletes from Delete, Remove and Drop bullets of Do', () {
      final StepAllowances a = stepAllowances(
        step(
          'title: s\n',
          '## Do\n'
              '\n'
              '- Delete `packages/a/lib/x.dart`.\n'
              '* Remove `packages/a/lib/y.dart` and `packages/a/lib/z/`\n'
              '- drop `packages/a/lib/w.dart`\n'
              '- **Delete** `packages/a/lib/v.dart`\n',
        ),
      );
      expect(a.doDeletes, <String>[
        'packages/a/lib/x.dart',
        'packages/a/lib/y.dart',
        'packages/a/lib/z/',
        'packages/a/lib/w.dart',
        'packages/a/lib/v.dart',
      ]);
    });

    test('skip Do bullets that do not start with a delete verb', () {
      final StepAllowances a = stepAllowances(
        step(
          'title: s\n',
          '## Do\n'
              '- Add `packages/a/lib/x.dart`\n'
              '- Update the docs after you delete `packages/a/lib/y.dart`\n',
        ),
      );
      expect(a.doDeletes, isEmpty);
    });

    test('skip backticked tokens without a slash in a delete bullet', () {
      final StepAllowances a = stepAllowances(
        step(
          'title: s\n',
          '## Do\n'
              '- Delete `OldClass` in `packages/a/lib/x.dart`\n',
        ),
      );
      expect(a.doDeletes, <String>['packages/a/lib/x.dart']);
    });

    test('end the Do section at the next heading of the same level', () {
      final StepAllowances a = stepAllowances(
        step(
          'title: s\n',
          '## Do\n'
              '- Delete `packages/a/lib/x.dart`\n'
              '### Notes\n'
              '- Delete `packages/a/lib/y.dart`\n'
              '## Verify\n'
              '- Delete `packages/a/lib/z.dart`\n',
        ),
      );
      expect(a.doDeletes, <String>[
        'packages/a/lib/x.dart',
        'packages/a/lib/y.dart',
      ]);
    });

    test('find the Do heading at any level', () {
      final StepAllowances a = stepAllowances(
        step('title: s\n', '# Do\n- Delete `packages/a/lib/x.dart`\n'),
      );
      expect(a.doDeletes, <String>['packages/a/lib/x.dart']);
    });

    test('ignore delete bullets outside the Do section', () {
      final StepAllowances a = stepAllowances(
        step(
          'title: s\n',
          '## Context\n'
              '- Delete `packages/a/lib/x.dart`\n'
              '## Doing\n'
              '- Delete `packages/a/lib/y.dart`\n',
        ),
      );
      expect(a.doDeletes, isEmpty);
    });

    test("read dontPaths from every Don't bullet", () {
      final StepAllowances a = stepAllowances(
        step(
          'title: s\n',
          "## Don't\n"
              '- Touch `packages/a/lib/x.dart` or `packages/a/lib/gen/`\n'
              '- Rename `Foo`, nor `packages/b/pubspec.yaml`\n'
              '## Do\n'
              '- Keep `packages/a/lib/z.dart`\n',
        ),
      );
      expect(a.dontPaths, <String>[
        'packages/a/lib/x.dart',
        'packages/a/lib/gen/',
        'packages/b/pubspec.yaml',
      ]);
    });

    test('read dontPaths under a curly-apostrophe Don’t heading', () {
      final StepAllowances a = stepAllowances(
        step('title: s\n', '## Don’t\n- Touch `packages/a/lib/x.dart`\n'),
      );
      expect(a.dontPaths, <String>['packages/a/lib/x.dart']);
    });
  });

  group('innerTests', () {
    const String innerStep =
        '---\n'
        'tests:\n'
        '  - file: packages/a/test/data/a_repository_test.dart\n'
        '    inner: the retry backoff has no effect visible through the page\n'
        '    cases: ["retries twice"]\n'
        '  - file: packages/a/test/boundary/a_flow_test.dart\n'
        '    cases: ["opens the deck"]\n'
        '---\n';

    test('maps each inner entry file to its reason', () {
      expect(stepAllowances(innerStep).innerTests, <String, String>{
        'packages/a/test/data/a_repository_test.dart':
            'the retry backoff has no effect visible through the page',
      });
    });

    test('is empty when no entry is inner', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'tests:\n'
        '  - file: packages/a/test/boundary/a_flow_test.dart\n'
        '    cases: ["opens the deck"]\n'
        '---\n',
      );
      expect(a.innerTests, isEmpty);
    });

    test('ignores an empty inner reason', () {
      final StepAllowances a = stepAllowances(
        '---\n'
        'tests:\n'
        '  - file: packages/a/test/data/a_repository_test.dart\n'
        '    inner: ""\n'
        '    cases: ["retries twice"]\n'
        '  - file: packages/a/test/data/b_repository_test.dart\n'
        '    inner:\n'
        '    cases: ["loads the page"]\n'
        '---\n',
      );
      expect(a.innerTests, isEmpty);
    });

    test('keeps testFiles listing inner entries too', () {
      expect(stepAllowances(innerStep).testFiles, <String>[
        'packages/a/test/data/a_repository_test.dart',
        'packages/a/test/boundary/a_flow_test.dart',
      ]);
    });
  });

  group('readChangeSet', () {
    late Directory tmp;
    late String root;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('change_reader_');
      root = tmp.path;
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('records the base and has no step without a step path', () async {
      final ChangeSet c = await readChangeSet(
        root,
        'origin/dev',
        runner: GitRunner(),
      );
      expect(c.base, 'origin/dev');
      expect(c.step, isNull);
      expect(c.files, isEmpty);
    });

    test(
      'diffs the base with rename detection and no context, from the root',
      () async {
        final GitRunner r = GitRunner();
        await readChangeSet(root, 'abc123', runner: r);
        final (List<String>, String) diff = r.calls.firstWhere(
          ((List<String>, String) c) => c.$1.contains('diff'),
        );
        expect(diff.$1.first, 'git');
        expect(
          diff.$1,
          equals(<String>[
            'git',
            'diff',
            '-M',
            '--no-color',
            '--no-ext-diff',
            '--src-prefix=a/',
            '--dst-prefix=b/',
            '--unified=0',
            'abc123',
          ]),
        );
        expect(diff.$2, root);
      },
    );

    test('parses the diff into file changes', () async {
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(diff: modify('packages/a/lib/x.dart')),
      );
      expect(c.files.single.path, 'packages/a/lib/x.dart');
      expect(c.files.single.removed.single.text, 'a');
      expect(c.files.single.added.single.text, 'b');
    });

    test('reads each base source with git show of base:path', () async {
      final GitRunner r = GitRunner(
        diff: modify('packages/a/lib/x.dart'),
        shown: <String, String>{'main:packages/a/lib/x.dart': 'a\nrest\n'},
      );
      final ChangeSet c = await readChangeSet(root, 'main', runner: r);
      expect(c.files.single.baseSource, 'a\nrest\n');
      expect(
        r.calls.any(
          ((List<String>, String) c) =>
              c.$1.first == 'git' &&
              c.$1.contains('show') &&
              c.$1.contains('main:packages/a/lib/x.dart'),
        ),
        isTrue,
      );
    });

    test('keeps a binary change but never reads its base source', () async {
      const String png = 'packages/a/test/goldens/x.png';
      final GitRunner r = GitRunner(
        diff:
            'diff --git a/$png b/$png\n'
            'index 1..2 100644\n'
            'Binary files a/$png and b/$png differ\n',
        shown: <String, String>{'main:$png': 'unused'},
      );
      final ChangeSet c = await readChangeSet(root, 'main', runner: r);
      expect(c.files.single.path, png);
      expect(c.files.single.binary, isTrue);
      expect(c.files.single.baseSource, isNull);
      expect(
        r.calls.any(((List<String>, String) c) => c.$1.contains('show')),
        isFalse,
      );
    });

    test('reads the base source of a renamed file from its old path', () async {
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(
          diff:
              'diff --git a/packages/a/lib/old.dart b/packages/a/lib/new.dart\n'
              'similarity index 100%\n'
              'rename from packages/a/lib/old.dart\n'
              'rename to packages/a/lib/new.dart\n',
          shown: <String, String>{'main:packages/a/lib/old.dart': 'old body\n'},
        ),
      );
      expect(c.files.single.oldPath, 'packages/a/lib/old.dart');
      expect(c.files.single.baseSource, 'old body\n');
    });

    test('has a null base source when git show fails', () async {
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(diff: modify('packages/a/lib/x.dart')),
      );
      expect(c.files.single.baseSource, isNull);
    });

    test(
      'adds untracked files as created files with every line added',
      () async {
        File(p.join(root, 'packages', 'a', 'lib', 'n.dart'))
          ..createSync(recursive: true)
          ..writeAsStringSync('one\ntwo\n');
        final ChangeSet c = await readChangeSet(
          root,
          'main',
          runner: GitRunner(untracked: 'packages/a/lib/n.dart\n'),
        );
        final FileChange f = c.files.single;
        expect(f.path, 'packages/a/lib/n.dart');
        expect(f.created, isTrue);
        expect(f.deleted, isFalse);
        expect(f.baseSource, isNull);
        expect(f.removed, isEmpty);
        expect(
          f.added.map((ChangedLine l) => (l.line, l.text, l.hunk)),
          <(int, String, int)>[(1, 'one', 0), (2, 'two', 0)],
        );
      },
    );

    test('asks git for untracked files that are not ignored', () async {
      final GitRunner r = GitRunner();
      await readChangeSet(root, 'main', runner: r);
      final (List<String>, String) ls = r.calls.firstWhere(
        ((List<String>, String) c) => c.$1.contains('ls-files'),
      );
      expect(
        ls.$1,
        equals(<String>['git', 'ls-files', '--others', '--exclude-standard']),
      );
      expect(ls.$2, root);
    });

    test('keeps only paths under apps, packages and tool', () async {
      for (final String f in <String>['docs/x.dart', 'packages/a/lib/u.dart']) {
        File(p.join(root, f))
          ..createSync(recursive: true)
          ..writeAsStringSync('x\n');
      }
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(
          diff: <String>[
            modify('apps/smriti/lib/a.dart'),
            modify('packages/a/lib/b.dart'),
            modify('tool/ws_runner/lib/c.dart'),
            modify('docs/guides/d.md'),
            modify('pubspec.yaml'),
          ].join(),
          untracked: 'docs/x.dart\npackages/a/lib/u.dart\n',
        ),
      );
      expect(c.files.map((FileChange f) => f.path), <String>[
        'apps/smriti/lib/a.dart',
        'packages/a/lib/b.dart',
        'tool/ws_runner/lib/c.dart',
        'packages/a/lib/u.dart',
      ]);
    });

    test('parses the step file at the step path into allowances', () async {
      final File step = File(p.join(root, 'plan', '01-01.md'))
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '---\n'
          'removes:\n'
          '  tests: [gone test]\n'
          '  ponytails: [old limit]\n'
          '---\n',
        );
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(),
        stepPath: step.path,
      );
      expect(c.step, isNotNull);
      expect(c.step!.tests, <String>['gone test']);
      expect(c.step!.ponytails, <String>['old limit']);
    });

    test('gives an empty step, not null, for a step without removes', () async {
      final File step = File(p.join(root, 'step.md'))
        ..writeAsStringSync('---\ntitle: x\n---\n');
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(),
        stepPath: step.path,
      );
      expect(c.step, isNotNull);
      expect(c.step!.tests, isEmpty);
      expect(c.step!.ponytails, isEmpty);
    });

    test('reads refactor true from a tdd: refactor step file', () async {
      final File step = File(p.join(root, 'refactor.md'))
        ..writeAsStringSync('---\ntdd: refactor\n---\n');
      final ChangeSet c = await readChangeSet(
        root,
        'main',
        runner: GitRunner(),
        stepPath: step.path,
      );
      expect(c.step, isNotNull);
      expect(c.step!.refactor, isTrue);
    });
  });

  group('stepAllowances refactor flag', () {
    test('is true for tdd: refactor', () {
      expect(
        stepAllowances('---\ntdd: refactor\n---\nbody\n').refactor,
        isTrue,
      );
    });

    test('is false for other tdd modes', () {
      for (final String mode in <String>['none', 'red', 'characterize']) {
        expect(
          stepAllowances('---\ntdd: $mode\n---\nbody\n').refactor,
          isFalse,
          reason: 'tdd: $mode',
        );
      }
    });

    test('is false without a tdd key', () {
      expect(stepAllowances('---\ntitle: step\n---\nbody\n').refactor, isFalse);
    });

    test('is false without frontmatter', () {
      expect(stepAllowances('tdd: refactor\n').refactor, isFalse);
    });

    test('is false for unterminated frontmatter', () {
      expect(stepAllowances('---\ntdd: refactor\nbody\n').refactor, isFalse);
    });

    test('is false for invalid YAML', () {
      expect(
        stepAllowances('---\ntdd: [refactor\n---\nbody\n').refactor,
        isFalse,
      );
    });

    test('is false when tdd: refactor appears only in the body', () {
      expect(
        stepAllowances('---\ntitle: step\n---\ntdd: refactor\n').refactor,
        isFalse,
      );
    });
  });
}
