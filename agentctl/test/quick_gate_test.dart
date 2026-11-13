import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/quick_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import 'support/flutter_shell.dart';
import 'support/recording_shell.dart';

const _a = '''
// Stand-ins for package:test: the fixture package has no dependencies, and
// quick analyzes it for real.
void test(String name, void Function() body) => body();
void expect(Object? actual, Object? matcher) {}

void main() {
  test('adds', () {
    expect(1 + 1, 2);
  });
  test('subtracts', () {
    expect(2 - 1, 1);
  });
}
''';

const _b = '''
void test(String name, void Function() body) => body();
void expect(Object? actual, Object? matcher) {}

void main() {
  test('multiplies', () {
    expect(2 * 3, 6);
    expect(0 * 3, 0);
  });
}
''';

const _aPath = 'packages/demo/test/a_test.dart';
const _bPath = 'packages/demo/test/b_test.dart';

void main() {
  late Fixture f;
  late String since;
  late Workspace ws;

  setUp(() async {
    f = await Fixture.create();
    f.write(_aPath, _a);
    f.write(_bPath, _b);
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'tests']);
    since = await f.git(['rev-parse', 'HEAD']);
    ws = Workspace(
      f.dir.path,
      FlutterShell(['adds', 'subtracts']),
      files: const IoFileStore(),
    );
  });
  tearDown(() => f.dispose());

  group('quick --require-new-test', () {
    test('fails when the package gained no test declaration', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final r = await quick(
        ws,
        gitFor(ws),
        since,
        requireNewTest: 'packages/demo',
      );
      expect(r.ok, isFalse);
      expect(r.summary, contains('no test was added for the fix'));
    });

    test('passes when the package gained one', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      f.write(
        _aPath,
        _a.replaceFirst(
          '  test(\'subtracts\'',
          "  test('divides', () {\n    expect(4 / 2, 2);\n  });\n"
              "  test('subtracts'",
        ),
      );
      final r = await quick(
        ws,
        gitFor(ws),
        since,
        requireNewTest: 'packages/demo',
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('is not asked of a fix without the option', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final r = await quick(ws, gitFor(ws), since);
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });
  });

  group('quick --allow-removed', () {
    test('deleting an allowed test file passes', () async {
      f.delete(_bPath);
      final r = await quick(ws, gitFor(ws), since, allowRemoved: {_bPath});
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('deleting a file that is not allowed still fails', () async {
      f.delete(_bPath);
      final r = await quick(ws, gitFor(ws), since, allowRemoved: {_aPath});
      expect(r.ok, isFalse);
      expect(r.summary, contains('tests removed or weakened'));
    });

    test('renaming an allowed test passes', () async {
      f.write(_aPath, _a.replaceFirst("'adds'", "'adds two numbers'"));
      final r = await quick(ws, gitFor(ws), since, allowRemoved: {'adds'});
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('renaming a test that is not allowed still fails', () async {
      f.write(_aPath, _a.replaceFirst("'adds'", "'adds two numbers'"));
      final r = await quick(ws, gitFor(ws), since, allowRemoved: {'subtracts'});
      expect(r.ok, isFalse);
      expect(r.summary, contains('tests removed or weakened'));
    });

    test('an assertion drop in an unrelated file still fails', () async {
      f.write(_aPath, _a.replaceFirst("'adds'", "'adds two numbers'"));
      f.write(_bPath, _b.replaceFirst('    expect(0 * 3, 0);\n', ''));
      final r = await quick(ws, gitFor(ws), since, allowRemoved: {'adds'});
      expect(r.ok, isFalse);
      expect(
        '${r.data['test_drift']}',
        allOf(contains('b_test.dart'), isNot(contains('a_test.dart'))),
      );
    });
  });

  group('quick in tool/agentctl', () {
    late RecordingShell shell;

    Future<String> setUpPackage({required bool flutter}) async {
      final dir = flutter ? 'packages/demo' : 'tool/agentctl';
      if (!flutter) {
        f.write(
          'tool/agentctl/pubspec.yaml',
          'name: agentctl\nversion: 0.1.0\ndev_dependencies:\n  test: any\n',
        );
        f.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
        f.write('tool/agentctl/test/touched_test.dart', '// touched\n');
        f.write('tool/agentctl/test/untouched_test.dart', '// untouched\n');
      }
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'base']);
      shell = RecordingShell(passThrough: (exe, _) => exe == 'git');
      ws = Workspace(f.dir.path, shell, files: const IoFileStore());
      return dir;
    }

    Iterable<List<String>> runs(String exe) => [
      for (final (e, a) in shell.calls)
        if (e == exe && a.isNotEmpty && a.first == 'test') a,
    ];

    test('quick analyzes tool/agentctl and tests its touched test files when '
        'it changed (A20)', () async {
      await setUpPackage(flutter: false);
      final base = await f.git(['rev-parse', 'HEAD']);
      f.write('tool/agentctl/lib/a.dart', 'int a() => 2;\n');
      f.write('tool/agentctl/test/touched_test.dart', '// touched, changed\n');

      final r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['packages'], ['tool/agentctl']);
      final analyze = shell.calls.indexWhere((c) => c.$2.first == 'analyze');
      expect(shell.cwds[analyze], endsWith('tool/agentctl'));
      expect(shell.calls.where((c) => c.$1 == 'flutter'), isEmpty);
      final run = runs('dart').single;
      expect(run.sublist(run.indexOf('60s') + 1), ['test/touched_test.dart']);
    });

    test('quick reports an analyzer error in tool/agentctl when only its lib '
        'changed (A20)', () async {
      await setUpPackage(flutter: false);
      final base = await f.git(['rev-parse', 'HEAD']);
      f.write('tool/agentctl/lib/a.dart', 'int a() => "x";\n');
      shell.on(
        (e, a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          'ERROR|COMPILE_TIME_ERROR|RETURN_OF_INVALID_TYPE|${f.dir.path}/'
              'tool/agentctl/lib/a.dart|1|13|3|A String is not an int.',
          '',
        ),
      );

      final r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isFalse);
      expect(r.summary, contains('1 analyzer diagnostic'));
      expect(runs('dart'), isEmpty);
    });

    test('(guard) quick still tests a whole Flutter package that changed '
        '(A28)', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
      await setUpPackage(flutter: true);
      final base = await f.git(['rev-parse', 'HEAD']);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 2;\n');

      final r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(runs('flutter').single, [
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '60s',
      ]);
    });
  });

  group('readAllowRemoved', () {
    late File file;
    setUp(() => file = File('${f.dir.path}/allow.json'));

    test('reads the list of names and paths', () {
      file.writeAsStringSync('["adds", "packages/demo/test/b_test.dart"]');
      expect(readAllowRemoved(file.path, files: IoFileStore()), {
        'adds',
        _bPath,
      });
    });

    test('a file that is not a list of strings is an error', () {
      file.writeAsStringSync('{"adds": true}');
      expect(
        () => readAllowRemoved(file.path, files: IoFileStore()),
        throwsA(isA<GateError>()),
      );
    });

    test('a missing file is an error, not an empty list', () {
      expect(
        () => readAllowRemoved('${f.dir.path}/nope.json', files: IoFileStore()),
        throwsA(isA<GateError>()),
      );
    });
  });
}
