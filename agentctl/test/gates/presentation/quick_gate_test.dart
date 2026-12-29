import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/quick_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/flutter_shell.dart';
import '../../support/recording_shell.dart';

const String _kA = '''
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

const String _kB = '''
void test(String name, void Function() body) => body();
void expect(Object? actual, Object? matcher) {}

void main() {
  test('multiplies', () {
    expect(2 * 3, 6);
    expect(0 * 3, 0);
  });
}
''';

const String _kAPath = 'packages/demo/test/a_test.dart';
const String _kBPath = 'packages/demo/test/b_test.dart';

void main() {
  late Fixture f;
  late String since;
  late Workspace ws;

  setUp(() async {
    f = (await Fixture.create())
      ..write(_kAPath, _kA)
      ..write(_kBPath, _kB);
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'tests']);
    since = await f.git(<String>['rev-parse', 'HEAD']);
    ws = Workspace(
      f.dir.path,
      FlutterShell(<String>['adds', 'subtracts']),
      files: const IoFileStore(),
    );
  });
  tearDown(() => f.dispose());

  group('quick --require-new-test', () {
    test('fails when the package gained no test declaration', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        requireNewTest: 'packages/demo',
      );
      expect(r.ok, isFalse);
      expect(r.summary, contains('no test was added for the fix'));
    });

    test('passes when the package gained one', () async {
      f
        ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
        ..write(
          _kAPath,
          _kA.replaceFirst(
            "  test('subtracts'",
            "  test('divides', () {\n    expect(4 / 2, 2);\n  });\n"
                "  test('subtracts'",
          ),
        );
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        requireNewTest: 'packages/demo',
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('is not asked of a fix without the option', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await quick(ws, gitFor(ws), since);
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });
  });

  group('quick --allow-removed', () {
    test('deleting an allowed test file passes', () async {
      f.delete(_kBPath);
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        allowRemoved: <String>{_kBPath},
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('deleting a file that is not allowed still fails', () async {
      f.delete(_kBPath);
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        allowRemoved: <String>{_kAPath},
      );
      expect(r.ok, isFalse);
      expect(r.summary, contains('tests removed or weakened'));
    });

    test('renaming an allowed test passes', () async {
      f.write(_kAPath, _kA.replaceFirst("'adds'", "'adds two numbers'"));
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        allowRemoved: <String>{'adds'},
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('renaming a test that is not allowed still fails', () async {
      f.write(_kAPath, _kA.replaceFirst("'adds'", "'adds two numbers'"));
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        allowRemoved: <String>{'subtracts'},
      );
      expect(r.ok, isFalse);
      expect(r.summary, contains('tests removed or weakened'));
    });

    test('an assertion drop in an unrelated file still fails', () async {
      f
        ..write(_kAPath, _kA.replaceFirst("'adds'", "'adds two numbers'"))
        ..write(_kBPath, _kB.replaceFirst('    expect(0 * 3, 0);\n', ''));
      final GateResult r = await quick(
        ws,
        gitFor(ws),
        since,
        allowRemoved: <String>{'adds'},
      );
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
      final String dir = flutter ? 'packages/demo' : 'tool/agentctl';
      if (!flutter) {
        f
          ..write(
            'tool/agentctl/pubspec.yaml',
            'name: agentctl\nversion: 0.1.0\ndev_dependencies:\n  test: any\n',
          )
          ..write('tool/agentctl/lib/a.dart', 'int a() => 1;\n')
          ..write('tool/agentctl/test/touched_test.dart', '// touched\n')
          ..write('tool/agentctl/test/untouched_test.dart', '// untouched\n');
      }
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'base']);
      shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
      ws = Workspace(f.dir.path, shell, files: const IoFileStore());
      return dir;
    }

    Iterable<List<String>> runs(String exe) => <List<String>>[
      for (final (String e, List<dynamic> a) in shell.calls)
        if (e == exe && a.isNotEmpty && a.first == 'test')
          a.cast<String>().toList(),
    ];

    test('quick analyzes tool/agentctl and tests its touched test files when '
        'it changed (A20)', () async {
      await setUpPackage(flutter: false);
      final String base = await f.git(<String>['rev-parse', 'HEAD']);
      f
        ..write('tool/agentctl/lib/a.dart', 'int a() => 2;\n')
        ..write(
          'tool/agentctl/test/touched_test.dart',
          '// touched, changed\n',
        );

      final GateResult r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['packages'], <String>['tool/agentctl']);
      final int analyze = shell.calls.indexWhere(
        ((String, List<dynamic>) c) => c.$2.first == 'analyze',
      );
      expect(shell.cwds[analyze], endsWith('tool/agentctl'));
      expect(
        shell.calls.where(((String, List<dynamic>) c) => c.$1 == 'flutter'),
        isEmpty,
      );
      final List<String> run = runs('dart').single;
      expect(run.sublist(run.indexOf('60s') + 1), <String>[
        'test/touched_test.dart',
      ]);
    });

    test('quick reports an analyzer error in tool/agentctl when only its lib '
        'changed (A20)', () async {
      await setUpPackage(flutter: false);
      final String base = await f.git(<String>['rev-parse', 'HEAD']);
      f.write('tool/agentctl/lib/a.dart', 'int a() => "x";\n');
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
        ProcResult(
          0,
          'ERROR|COMPILE_TIME_ERROR|RETURN_OF_INVALID_TYPE|${f.dir.path}/'
              'tool/agentctl/lib/a.dart|1|13|3|A String is not an int.',
          '',
        ),
      );

      final GateResult r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isFalse);
      expect(r.summary, contains('1 analyzer diagnostic'));
      expect(runs('dart'), isEmpty);
    });

    test('(guard) quick still tests a whole Flutter package that changed '
        '(A28)', () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
      await setUpPackage(flutter: true);
      final String base = await f.git(<String>['rev-parse', 'HEAD']);
      f.write('packages/demo/lib/demo.dart', 'int answer() => 2;\n');

      final GateResult r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(runs('flutter').single, <String>[
        'test',
        '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '60s',
      ]);
    });

    test('a changed package is green by name and runs only its changed test '
        'files, sorted', () async {
      await setUpPackage(flutter: false);
      final String base = await f.git(<String>['rev-parse', 'HEAD']);
      f
        ..write('tool/agentctl/lib/a.dart', 'int a() => 2;\n')
        ..write('tool/agentctl/test/zeta_test.dart', '// zeta\n')
        ..write('tool/agentctl/test/alpha_test.dart', '// alpha\n')
        ..write('tool/agentctl/test/helper.dart', '// helper\n');
      await f.git(<String>['add', '.']);

      final GateResult r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.summary, 'quick: tool/agentctl green');
      final List<String> run = runs('dart').single;
      expect(run.sublist(run.indexOf('60s') + 1), <String>[
        'test/alpha_test.dart',
        'test/zeta_test.dart',
      ]);
    });

    test(
      'a package without a test directory is analyzed and runs no tests',
      () async {
        await setUpPackage(flutter: false);
        final String base = await f.git(<String>['rev-parse', 'HEAD']);
        f
          ..write(
            'packages/other/pubspec.yaml',
            'name: other\nversion: 0.1.0\n',
          )
          ..write('packages/other/lib/b.dart', 'int b() => 1;\n');
        await f.git(<String>['add', '.']);

        final GateResult r = await quick(ws, gitFor(ws), base);

        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(r.summary, 'quick: packages/other green');
        expect(runs('dart'), isEmpty);
      },
    );

    test('a failing test fails quick by package, and its name is kept in the '
        'data', () async {
      await setUpPackage(flutter: false);
      final String base = await f.git(<String>['rev-parse', 'HEAD']);
      f.write('tool/agentctl/test/touched_test.dart', '// touched, changed\n');
      shell.on(
        (String e, List<String> a) => e == 'dart' && a.first == 'test',
        ProcResult(
          1,
          <String>[
            '{"type":"suite","suite":{"id":0,"path":"test/touched_test.dart"}}',
            '{"type":"testStart","test":{"id":1,"name":"adds","suiteID":0}}',
            '{"type":"testDone","testID":1,"result":"failure"}',
          ].join('\n'),
          '',
        ),
      );

      final GateResult r = await quick(ws, gitFor(ws), base);

      expect(r.ok, isFalse);
      expect(r.summary, 'tool/agentctl: 1 test(s) fail');
      expect(r.data['tool/agentctl.failing'], <String>['adds']);
    });

    test(
      'a test file that does not load is reported as not compiling',
      () async {
        await setUpPackage(flutter: false);
        final String base = await f.git(<String>['rev-parse', 'HEAD']);
        f.write(
          'tool/agentctl/test/touched_test.dart',
          '// touched, changed\n',
        );
        shell.on(
          (String e, List<String> a) => e == 'dart' && a.first == 'test',
          const ProcResult(
            1,
            '{"type":"testStart","test":{"id":1,"name":"loading test/touched_test.dart","suiteID":0}}\n'
                '{"type":"testDone","testID":1,"result":"error"}',
            '',
          ),
        );

        final GateResult r = await quick(ws, gitFor(ws), base);

        expect(r.ok, isFalse);
        expect(r.summary, 'tool/agentctl: tests do not compile');
      },
    );

    test(
      'analyzer diagnostics come before a failing test in the summary',
      () async {
        await setUpPackage(flutter: false);
        final String base = await f.git(<String>['rev-parse', 'HEAD']);
        f.write(
          'tool/agentctl/test/touched_test.dart',
          '// touched, changed\n',
        );
        shell
          ..on(
            (String e, List<String> a) => e == 'dart' && a.first == 'analyze',
            ProcResult(
              0,
              'INFO|LINT|PREFER_FINAL_LOCALS|${f.dir.path}/tool/agentctl/lib/'
                  'a.dart|4|12|3|Local variables should be final.',
              '',
            ),
          )
          ..on(
            (String e, List<String> a) => e == 'dart' && a.first == 'test',
            const ProcResult(
              1,
              '{"type":"testStart","test":{"id":1,"name":"adds","suiteID":0}}\n'
                  '{"type":"testDone","testID":1,"result":"failure"}',
              '',
            ),
          );

        final GateResult r = await quick(ws, gitFor(ws), base);

        expect(r.ok, isFalse);
        expect(
          r.summary,
          '1 analyzer diagnostic(s); tool/agentctl: 1 test(s) fail',
        );
        expect(r.data['diagnostics'], <String>[
          'info prefer_final_locals tool/agentctl/lib/a.dart:4 Local variables should be final.',
        ]);
      },
    );
  });

  group('quick summary', () {
    test('nothing changed since the base is green with no packages', () async {
      final String head = await f.git(<String>['rev-parse', 'HEAD']);
      final GateResult r = await quick(ws, gitFor(ws), head);

      expect(r.ok, isTrue);
      expect(r.summary, 'quick: nothing changed green');
      expect(r.data['packages'], <String>[]);
      expect(r.data['test_drift'], <String>[]);
    });
  });

  group('readAllowRemoved', () {
    late File file;
    setUp(() => file = File('${f.dir.path}/allow.json'));

    test('reads the list of names and paths', () {
      file.writeAsStringSync('["adds", "packages/demo/test/b_test.dart"]');
      expect(readAllowRemoved(file.path, files: const IoFileStore()), <String>{
        'adds',
        _kBPath,
      });
    });

    test('a file that is not a list of strings is an error', () {
      file.writeAsStringSync('{"adds": true}');
      expect(
        () => readAllowRemoved(file.path, files: const IoFileStore()),
        throwsA(isA<GateError>()),
      );
    });

    test('a missing file is an error, not an empty list', () {
      expect(
        () => readAllowRemoved(
          '${f.dir.path}/nope.json',
          files: const IoFileStore(),
        ),
        throwsA(isA<GateError>()),
      );
    });
  });
}
