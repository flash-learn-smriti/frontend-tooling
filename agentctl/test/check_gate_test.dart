import 'dart:convert';

import 'package:agentctl/src/commands/orchestrator_gates.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/step_context.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

import '_fixture.dart';

const _test = '''
import 'package:test/test.dart';

void main() {
  test('answers 42', () {
    expect(answer(), 42);
  });
}
''';

/// Real git, and a `flutter test` that reports [names] as passing tests.
class _FlutterShell implements Shell {
  _FlutterShell(this.names);

  final List<String> names;
  final flutterCalls = <List<String>>[];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const {},
  }) async {
    if (executable != 'flutter') {
      return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
    }
    flutterCalls.add(args);
    final events = [
      {
        'type': 'suite',
        'suite': {'id': 0, 'path': 'test/answer_01_01_test.dart'},
      },
      for (final (i, n) in names.indexed) ...[
        {
          'type': 'testStart',
          'test': {'id': i + 1, 'name': n, 'suiteID': 0},
        },
        {'type': 'testDone', 'testID': i + 1, 'result': 'success'},
      ],
    ];
    return ProcResult(0, events.map(jsonEncode).join('\n'), '');
  }
}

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
      final ws = Workspace(f.dir.path, _FlutterShell(['answers something']));
      final r = await check(await StepContext.load(ws, 'topic', '01-01'));
      expect(r.ok, isFalse);
      expect(r.data['missing_cases'], [contains('"answers 42"')]);
      expect(r.data['outside_packages'], ['A apps/smriti/lib/x.dart']);
      expect(r.data['forbidden'], [contains('print')]);
      expect(r.data['test_drift'], isNotEmpty);
    },
  );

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
      final shell = _FlutterShell(['answers 42']);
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
      final ws = Workspace(f.dir.path, _FlutterShell(['answers 41']));
      final r = await check(await StepContext.load(ws, 'topic', '01-01'));
      expect(r.data['missing_cases'], [contains('"answers 42"')]);
    });

    test('costs no test run when the scan names every case', () async {
      await commitRed();
      final shell = _FlutterShell([]);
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
