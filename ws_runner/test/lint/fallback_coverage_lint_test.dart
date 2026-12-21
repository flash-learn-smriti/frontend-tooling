import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _OkRunner implements ProcessRunner {
  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async => const ProcessOutput(0, '');
}

const String _kRule = 'smriti/fallback-coverage';

const String _kLib = '''
class FreezedEvent {
  const FreezedEvent.start();
}

class Bus {
  void add(FreezedEvent event) {}
  void flag(bool b) {}
}

T any<T>() => throw UnimplementedError();

T captureAny<T>() => throw UnimplementedError();

void registerFallbackValue<T>(T value) {}

void verifyNever(void Function() body) {}
''';

late Directory _root;

String _write(String rel, String content) =>
    (File(p.join(_root.path, rel))
          ..createSync(recursive: true)
          ..writeAsStringSync(content))
        .path;

String _testFile(String body) =>
    '''
import '../lib/bus.dart';

void main() {
  final Bus bus = Bus();
$body
}
''';

String _config(String body) =>
    '''
import '../lib/bus.dart';

void registerFallbacks() {
$body
}
''';

int _lineOf(String content, String needle) =>
    content.split('\n').indexWhere((String l) => l.contains(needle)) + 1;

List<LintRule> _fallbackOnly() => <LintRule>[
  for (final LintRule r in defaultLintRules())
    if (r.id == _kRule) r,
];

Future<int> _lintFiles(List<String> files, StringBuffer out) async =>
    runLintFiles(
      _root.path,
      files,
      out: out,
      err: StringBuffer(),
      rules: _fallbackOnly,
    );

Future<(int, String)> _lintPackages({bool fatalWarnings = false}) async {
  final StringBuffer out = StringBuffer();
  final int code = await runLint(
    _root.path,
    runner: _OkRunner(),
    out: out,
    checks: const <LintCheck>[],
    rules: _fallbackOnly,
    changeRules: () => const <ChangeRule>[],
    environment: const <String, String>{'LINT_BASE': ''},
    fatalWarnings: fatalWarnings,
  );
  return (code, out.toString());
}

void main() {
  setUp(() {
    _root = Directory.systemTemp.createTempSync('fallback_lint_');
    _write(
      'pubspec.yaml',
      'name: root\nworkspace:\n  - packages/foo\n  - packages/bar\n',
    );
    for (final String pkg in <String>['foo', 'bar']) {
      _write('packages/$pkg/pubspec.yaml', 'name: $pkg\n');
      _write('packages/$pkg/lib/bus.dart', _kLib);
    }
  });

  tearDown(() => _root.deleteSync(recursive: true));

  group('ws lint --file', () {
    test(
      'an unregistered freezed-like match is an error at the match line',
      () async {
        final String src = _testFile('  verifyNever(() => bus.add(any()));');
        final String file = _write('packages/foo/test/bus_test.dart', src);
        final StringBuffer out = StringBuffer();

        expect(await _lintFiles(<String>[file], out), 1);
        expect(out.toString(), contains(_kRule));
        expect(out.toString(), contains('FreezedEvent'));
        expect(
          out.toString(),
          contains(
            'packages/foo/test/bus_test.dart:'
            '${_lineOf(src, 'bus.add(any())')}',
          ),
        );
      },
    );

    test(
      'the same match passes once the package config registers it',
      () async {
        _write(
          'packages/foo/test/flutter_test_config.dart',
          _config('  registerFallbackValue(const FreezedEvent.start());'),
        );
        final String file = _write(
          'packages/foo/test/bus_test.dart',
          _testFile('  verifyNever(() => bus.add(any()));'),
        );
        final StringBuffer out = StringBuffer();

        expect(await _lintFiles(<String>[file], out), 0);
        expect(out.toString(), isEmpty);
      },
    );

    test('the registration is read from the package config on disk when only '
        'the test file is passed', () async {
      _write(
        'packages/foo/test/flutter_test_config.dart',
        _config('  registerFallbackValue(const FreezedEvent.start());'),
      );
      final String file = _write(
        'packages/foo/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.add(any()));'),
      );

      expect(await _lintFiles(<String>[file], StringBuffer()), 0);
    });

    test('a captureAny() match needs a registration like any() does', () async {
      final String file = _write(
        'packages/foo/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.add(captureAny()));'),
      );
      final StringBuffer out = StringBuffer();

      expect(await _lintFiles(<String>[file], out), 1);
      expect(out.toString(), contains('FreezedEvent'));
    });

    test('a bool match is never a violation: mocktail defaults need no '
        'registration', () async {
      final String file = _write(
        'packages/foo/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.flag(any()));'),
      );

      expect(await _lintFiles(<String>[file], StringBuffer()), 0);
    });
  });

  group('ws lint over the workspace', () {
    test(
      'an unregistered matched type in a package test is an error',
      () async {
        _write(
          'packages/foo/test/flutter_test_config.dart',
          _config('  registerFallbackValue(const FreezedEvent.start());'),
        );
        final String src = _testFile('  verifyNever(() => bus.add(any()));');
        _write('packages/bar/test/bus_test.dart', src);

        final (int code, String out) = await _lintPackages();
        expect(code, 1);
        expect(out, contains('LINT FAILED: $_kRule'));
        expect(out, contains('FreezedEvent'));
        expect(
          out,
          contains(
            'packages/bar/test/bus_test.dart:'
            '${_lineOf(src, 'bus.add(any())')}',
          ),
        );
      },
    );

    test('a registration no test in its package matches is a warning that '
        'passes the run', () async {
      final String config = _config(
        '  registerFallbackValue(const FreezedEvent.start());',
      );
      _write('packages/foo/test/flutter_test_config.dart', config);
      _write(
        'packages/foo/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.flag(any()));'),
      );

      final (int code, String out) = await _lintPackages();
      expect(code, 0);
      expect(out, contains('LINT PASSED'));
      expect(out, contains('warning'));
      expect(out, contains('FreezedEvent'));
      expect(
        out,
        contains(
          'packages/foo/test/flutter_test_config.dart:'
          '${_lineOf(config, 'registerFallbackValue(')}',
        ),
      );
    });

    test('a dead registration fails the run with fatalWarnings', () async {
      _write(
        'packages/foo/test/flutter_test_config.dart',
        _config('  registerFallbackValue(const FreezedEvent.start());'),
      );
      _write(
        'packages/foo/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.flag(any()));'),
      );

      final (int code, String out) = await _lintPackages(fatalWarnings: true);
      expect(code, 1);
      expect(out, contains('LINT FAILED: $_kRule'));
    });

    test('a registration matched by another test file of the same package is '
        'not dead', () async {
      _write(
        'packages/foo/test/flutter_test_config.dart',
        _config('  registerFallbackValue(const FreezedEvent.start());'),
      );
      _write(
        'packages/foo/test/a_test.dart',
        _testFile('  verifyNever(() => bus.add(any()));'),
      );
      _write(
        'packages/foo/test/b_test.dart',
        _testFile('  verifyNever(() => bus.flag(any()));'),
      );

      final (int code, String out) = await _lintPackages();
      expect(code, 0);
      expect(out, isNot(contains('warning')));
      expect(out, isNot(contains('FreezedEvent')));
    });

    test(
      'a registration is dead per package, not kept alive elsewhere',
      () async {
        _write(
          'packages/foo/test/flutter_test_config.dart',
          _config('  registerFallbackValue(const FreezedEvent.start());'),
        );
        _write(
          'packages/foo/test/bus_test.dart',
          _testFile('  verifyNever(() => bus.flag(any()));'),
        );
        _write(
          'packages/bar/test/flutter_test_config.dart',
          _config('  registerFallbackValue(const FreezedEvent.start());'),
        );
        _write(
          'packages/bar/test/bus_test.dart',
          _testFile('  verifyNever(() => bus.add(any()));'),
        );

        final (int code, String out) = await _lintPackages();
        expect(code, 0);
        expect(out, contains('packages/foo/test/flutter_test_config.dart:'));
        expect(
          out,
          isNot(contains('packages/bar/test/flutter_test_config.dart:')),
        );
      },
    );
  });

  group('tool/ packages', () {
    void addToolPackage() {
      _write(
        'pubspec.yaml',
        'name: root\nworkspace:\n  - packages/foo\n  - packages/bar\n'
            '  - tool/baz\n',
      );
      _write('tool/baz/pubspec.yaml', 'name: baz\n');
      _write('tool/baz/lib/bus.dart', _kLib);
    }

    test('an unregistered matched type in a tool package test is not an '
        'error', () async {
      addToolPackage();
      _write(
        'tool/baz/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.add(any()));'),
      );

      final (int code, String out) = await _lintPackages();
      expect(code, 0);
      expect(out, isNot(contains('FreezedEvent')));
    });

    test('an unregistered matched type in a tool package test is not an error '
        'when linted by file', () async {
      addToolPackage();
      final String file = _write(
        'tool/baz/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.add(any()));'),
      );
      final StringBuffer out = StringBuffer();

      expect(await _lintFiles(<String>[file], out), 0);
      expect(out.toString(), isEmpty);
    });

    test('a registration no test matches in a tool package is not a warning '
        'that fails with fatalWarnings', () async {
      addToolPackage();
      _write(
        'tool/baz/test/flutter_test_config.dart',
        _config('  registerFallbackValue(const FreezedEvent.start());'),
      );
      _write(
        'tool/baz/test/bus_test.dart',
        _testFile('  verifyNever(() => bus.flag(any()));'),
      );

      final (int code, String out) = await _lintPackages(fatalWarnings: true);
      expect(code, 0);
      expect(out, isNot(contains('FreezedEvent')));
    });
  });
}
