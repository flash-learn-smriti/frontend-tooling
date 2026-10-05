import 'package:agentctl/src/commands/orchestrator_gates.dart';
import 'package:agentctl/src/step_context.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import '_flutter_shell.dart';

const _test = '''
import 'package:test/test.dart';

void main() {
  test('answers 42', () {
    expect(answer(), 42);
  });
}
''';

void main() {
  late Fixture f;
  setUp(() async {
    f = await Fixture.create();
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', extra: 'forbid: ["print\\\\("]\n'),
    );
    await f.git(['commit', '-qam', 'forbid']);
  });
  tearDown(() => f.dispose());

  Future<void> commitRed() async {
    f.write('packages/demo/test/answer_01_01_test.dart', _test);
    await f.git(['add', '.']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
  }

  Future<StepContext> ctx() => StepContext.load(f.ws, 'topic', '01-01');

  test('passes when cases exist, scope holds and tests are intact', () async {
    await commitRed();
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    final r = await check(await ctx());
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
  });

  group('what check judges', () {
    Future<void> humanCommit() async {
      f.write('tool/x', 'a human fixed the tooling\n');
      f.write('docs/y.md', 'a human fixed a doc\n');
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
    }

    test(
      "a human fix commit to tool/ and docs/ is not the step's change",
      () async {
        await commitRed();
        await humanCommit();
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        final r = await check(await ctx());
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(r.data['outside_packages'], isEmpty);
      },
    );

    test("an agent commit outside the step's packages still counts", () async {
      await commitRed();
      f.write('apps/smriti/lib/x.dart', 'void x() {}\n');
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'green\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: green',
      ]);
      final r = await check(await ctx());
      expect(r.data['outside_packages'], ['A apps/smriti/lib/x.dart']);
    });

    test("an uncommitted change to a protected path is a human's", () async {
      await commitRed();
      f.write('tool/x', 'edited\n');
      f.write('docs/specs/topic/requirements.md', 'edited\n');
      final r = await check(await ctx());
      expect(r.data['outside_packages'], isEmpty);
    });

    test('an untracked file at the root is a sandbox placeholder; one under '
        'another package is a change', () async {
      await commitRed();
      f.write('.bashrc', '');
      f.write('.claude/settings.json', '{}');
      f.write('packages/other/lib/x.dart', 'void x() {}\n');
      final r = await check(await ctx());
      expect(r.data['outside_packages'], ['A packages/other/lib/x.dart']);
    });
  });

  group('forbid', () {
    const colors = 'Colors.red';
    const pattern = r'Colors\\.\\w+';

    Future<void> step({String forbid = '', String forbidTests = ''}) async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra: [
            if (forbid.isNotEmpty) 'forbid: ["$forbid"]\n',
            if (forbidTests.isNotEmpty) 'forbid_tests: ["$forbidTests"]\n',
          ].join(),
        ),
      );
      await f.git(['commit', '-qam', 'forbid']);
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        _test.replaceFirst('answers 42', 'answers 42 $colors'),
      );
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
      ]);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    }

    test('a pattern that only a test file matches passes', () async {
      await step(forbid: pattern);
      final r = await check(await ctx());
      expect(r.data['forbidden'], isEmpty, reason: '${r.data}');
    });

    test('the same pattern in forbid_tests fails', () async {
      await step(forbidTests: pattern);
      final r = await check(await ctx());
      expect(r.ok, isFalse);
      expect(r.data['forbidden'], [contains('Colors')]);
    });

    test('a pattern that a lib/ line matches fails', () async {
      await step(forbid: pattern);
      f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
      final r = await check(await ctx());
      expect(r.data['forbidden'], [contains('Colors.blue')]);
    });

    test('forbid_tests also holds in lib/', () async {
      await step(forbidTests: pattern);
      f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
      final r = await check(await ctx());
      expect(r.data['forbidden'], isNotEmpty);
    });

    group('forbid_global', () {
      const config =
          'forbid_global:\n  - pattern: "Colors\\\\.\\\\w+"\n'
          '    why: use ColorScheme, never Colors\n';

      test(
        'a pattern matching an added lib/ line fails check with its why',
        () async {
          await step();
          f.write('tool/agentctl/config.yaml', config);
          f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
          final r = await check(await ctx());
          expect(r.ok, isFalse);
          expect(r.summary, contains('forbid pattern'));
          expect(r.data['forbidden'], [
            allOf(contains('Colors.blue'), contains('use ColorScheme')),
          ]);
        },
      );

      test('it does not match test files', () async {
        await step();
        f.write('tool/agentctl/config.yaml', config);
        final r = await check(await ctx());
        expect(r.data['forbidden'], isEmpty, reason: '${r.data}');
      });

      test('an empty or absent list changes nothing', () async {
        await step();
        f.write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
        expect((await check(await ctx())).data['forbidden'], isEmpty);
        f.write('tool/agentctl/config.yaml', 'forbid_global: []\n');
        expect((await check(await ctx())).data['forbidden'], isEmpty);
      });
    });

    test('generated lib/ files are never matched', () async {
      await step(forbid: pattern);
      f.write('packages/demo/lib/demo.g.dart', 'final c = Colors.blue;\n');
      final r = await check(await ctx());
      expect(r.data['forbidden'], isEmpty);
    });
  });

  test('finds a case whose name the formatter split in two', () async {
    f.write(
      'packages/demo/test/answer_01_01_test.dart',
      _test.replaceFirst("'answers 42'", "'answers '\n      '42'"),
    );
    await f.git(['add', '.']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
    final r = await check(await ctx());
    expect(r.data['missing_cases'], isEmpty);
  });

  test(
    'reports a missing case, out-of-scope files, forbid hits and drift',
    () async {
      await commitRed();
      f.write(
        'packages/demo/lib/demo.dart',
        'int answer() { print("x"); return 42; }\n',
      );
      f.write('apps/smriti/lib/x.dart', 'void x() {}\n');
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        _test
            .replaceFirst('answers 42', 'answers something')
            .replaceFirst('expect(answer(), 42);', ''),
      );
      final ws = Workspace(f.dir.path, FlutterShell(['answers something']));
      final r = await check(await StepContext.load(ws, 'topic', '01-01'));
      expect(r.ok, isFalse);
      expect(r.data['missing_cases'], [contains('"answers 42"')]);
      expect(r.data['outside_packages'], ['A apps/smriti/lib/x.dart']);
      expect(r.data['forbidden'], [contains('print')]);
      expect(r.data['test_drift'], isNotEmpty);
    },
  );

  test('a step that lists files: may change only those lib/ files, plus '
      'the barrel and generated output', () async {
    await commitRed();
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    f.write('packages/demo/lib/src/extra.dart', 'void extra() {}\n');
    f.write('packages/demo/lib/src/extra.g.dart', '// generated\n');
    f.write('packages/demo/lib/l10n/app_en.arb', '{}\n');
    f.write('packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.1\n');
    final r = await check(await ctx());
    expect(r.ok, isFalse);
    expect(r.data['outside_files'], ['A packages/demo/lib/src/extra.dart']);
    expect(r.summary, contains('lib/ files outside files:'));
  });

  test('a step without files: is not held to a file list', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(fields: {'files': ''}),
    );
    await f.git(['commit', '-qam', 'no files']);
    await commitRed();
    f.write('packages/demo/lib/src/extra.dart', 'void extra() {}\n');
    final r = await check(await ctx());
    expect(r.data['outside_files'], isEmpty);
  });

  group('a case the static scan cannot name', () {
    const interpolated = '''
import 'package:test/test.dart';

void main() {
  for (final n in [42]) {
    test('answers \$n', () {
      expect(answer(), n);
    });
  }
}
''';

    Future<void> commitInterpolatedRed() async {
      f.write('packages/demo/test/answer_01_01_test.dart', interpolated);
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
      ]);
    }

    test('is found by the test run, as the red gate finds it', () async {
      await commitInterpolatedRed();
      final shell = FlutterShell(['answers 42']);
      final ws = Workspace(f.dir.path, shell);
      final r = await check(await StepContext.load(ws, 'topic', '01-01'));
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(
        shell.flutterCalls.single,
        contains('test/answer_01_01_test.dart'),
      );
    });

    test('is still missing when the run does not report it', () async {
      await commitInterpolatedRed();
      final ws = Workspace(f.dir.path, FlutterShell(['answers 41']));
      final r = await check(await StepContext.load(ws, 'topic', '01-01'));
      expect(r.data['missing_cases'], [contains('"answers 42"')]);
    });

    test('costs no test run when the scan names every case', () async {
      await commitRed();
      final shell = FlutterShell([]);
      final ws = Workspace(f.dir.path, shell);
      final r = await check(await StepContext.load(ws, 'topic', '01-01'));
      expect(r.data['missing_cases'], isEmpty);
      expect(shell.flutterCalls, isEmpty);
    });
  });

  test('only the declared goldens may change their images', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(
        id: '01-01',
        extra: 'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
      ),
    );
    await f.git(['commit', '-qam', 'goldens']);
    f.write(
      'packages/demo/test/goldens/tile_golden_test.dart',
      "void main() { goldenTest('tile', fileName: 'tile', builder: x); }\n",
    );
    await commitRed();
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    f.write('packages/demo/test/goldens/linux/tile.png', 'png');
    f.write('packages/demo/test/goldens/ci/tile.png', 'png');
    final ok = await check(await ctx());
    expect(ok.ok, isTrue, reason: '${ok.summary} ${ok.data}');

    f.write('packages/demo/test/goldens/linux/other.png', 'png');
    final r = await check(await ctx());
    expect(r.ok, isFalse);
    expect(r.data['undeclared_images'], [
      'A packages/demo/test/goldens/linux/other.png',
    ]);
  });

  test(
    'the red commit is found by trailer and anchors the step base',
    () async {
      await commitRed();
      final c = await ctx();
      final red = await c.redCommit();
      expect(red, await f.git(['rev-parse', 'HEAD']));
      expect(await c.base(), await f.git(['rev-parse', 'HEAD^']));
    },
  );
}
