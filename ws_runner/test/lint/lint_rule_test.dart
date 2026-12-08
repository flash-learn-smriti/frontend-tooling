import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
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

class _Emit extends LintRule {
  _Emit(this.id, this.severity);

  @override
  final String id;
  final LintSeverity severity;

  @override
  String get guide => 'docs/guides/testing.md#Lint rules';

  @override
  bool appliesTo(String path) => path.startsWith('packages/');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[violation(path, 1, '$id reports', severity: severity)];
}

const Map<String, String> _kNoBase = <String, String>{'LINT_BASE': ''};

void main() {
  test('a violation is an error unless its rule says warning', () {
    const LintViolation plain = LintViolation(
      rule: 'smriti/a',
      path: 'packages/a/lib/x.dart',
      line: 1,
      message: 'm',
      guide: 'g',
    );
    expect(plain.severity, LintSeverity.error);
    expect(
      _Emit('smriti/a', LintSeverity.warning)
          .violation(
            'packages/a/lib/x.dart',
            1,
            'm',
            severity: LintSeverity.warning,
          )
          .severity,
      LintSeverity.warning,
    );
  });

  test('a warning is labelled as one, an error is printed as before', () {
    const LintViolation err = LintViolation(
      rule: 'smriti/a',
      path: 'packages/a/lib/x.dart',
      line: 1,
      message: 'm',
      guide: 'g',
    );
    const LintViolation warn = LintViolation(
      rule: 'smriti/a',
      path: 'packages/a/lib/x.dart',
      line: 1,
      message: 'm',
      guide: 'g',
      severity: LintSeverity.warning,
    );
    expect(err.toString(), 'packages/a/lib/x.dart:1 smriti/a: m (g)');
    expect(warn.toString(), contains('warning: m'));
  });

  group('runLint', () {
    late Directory tmp;
    late String root;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('ws_lint_sev_');
      root = tmp.path;
      Directory(p.join(root, 'packages', 'a', 'lib'))
          .createSync(recursive: true);
      File(p.join(root, 'pubspec.yaml'))
          .writeAsStringSync('name: root\nworkspace:\n  - packages/a\n');
      File(p.join(root, 'packages', 'a', 'pubspec.yaml'))
          .writeAsStringSync('name: a\n');
      File(p.join(root, 'packages', 'a', 'lib', 'x.dart'))
          .writeAsStringSync('final a = 1;\n');
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    Future<(int, String)> lint(
      List<LintRule> rules, {
      bool fatalWarnings = false,
    }) async {
      final StringBuffer out = StringBuffer();
      final int code = await runLint(
        root,
        runner: _OkRunner(),
        out: out,
        checks: const <LintCheck>[],
        rules: () => rules,
        changeRules: () => const <ChangeRule>[],
        environment: _kNoBase,
        fatalWarnings: fatalWarnings,
      );
      return (code, out.toString());
    }

    test('a warning-only run passes and still prints the warning', () async {
      final (int code, String out) = await lint(<LintRule>[
        _Emit('smriti/dead', LintSeverity.warning),
      ]);
      expect(code, 0);
      expect(out, contains('LINT PASSED'));
      expect(out, contains('smriti/dead reports'));
      expect(out, contains('warning'));
    });

    test('an error still fails the run and names its rule', () async {
      final (int code, String out) = await lint(<LintRule>[
        _Emit('smriti/bad', LintSeverity.error),
      ]);
      expect(code, 1);
      expect(out, contains('LINT FAILED: smriti/bad'));
    });

    test(
      'a warning among errors does not list itself as a failed job',
      () async {
        final (int code, String out) = await lint(<LintRule>[
          _Emit('smriti/bad', LintSeverity.error),
          _Emit('smriti/dead', LintSeverity.warning),
        ]);
        expect(code, 1);
        expect(out, contains('LINT FAILED: smriti/bad'));
        expect(out, isNot(contains('LINT FAILED: smriti/bad, smriti/dead')));
        expect(out, isNot(contains('LINT FAILED: smriti/dead')));
      },
    );

    test('a warning fails the run only with fatalWarnings', () async {
      final (int code, String out) = await lint(<LintRule>[
        _Emit('smriti/dead', LintSeverity.warning),
      ], fatalWarnings: true);
      expect(code, 1);
      expect(out, contains('LINT FAILED: smriti/dead'));
    });
  });

  group('runLintFiles', () {
    late Directory tmp;
    late String root;
    late String lib;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('ws_lint_sevf_');
      root = tmp.path;
      lib = p.join(root, 'packages', 'a', 'lib');
      Directory(lib).createSync(recursive: true);
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    test('a warning-only file returns 0 and prints the warning', () async {
      File(p.join(lib, 'x.dart')).writeAsStringSync('final a = 1;\n');
      final StringBuffer out = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(lib, 'x.dart')],
          out: out,
          err: StringBuffer(),
          rules: () => <LintRule>[_Emit('smriti/dead', LintSeverity.warning)],
        ),
        0,
      );
      expect(out.toString(), contains('smriti/dead reports'));
      expect(out.toString(), contains('warning'));
    });

    test('an error among warnings returns 1', () async {
      File(p.join(lib, 'x.dart')).writeAsStringSync('final a = 1;\n');
      expect(
        await runLintFiles(
          root,
          <String>[p.join(lib, 'x.dart')],
          out: StringBuffer(),
          err: StringBuffer(),
          rules: () => <LintRule>[
            _Emit('smriti/dead', LintSeverity.warning),
            _Emit('smriti/bad', LintSeverity.error),
          ],
        ),
        1,
      );
    });

    test('fatalWarnings turns a warning-only file into exit 1', () async {
      File(p.join(lib, 'x.dart')).writeAsStringSync('final a = 1;\n');
      expect(
        await runLintFiles(
          root,
          <String>[p.join(lib, 'x.dart')],
          out: StringBuffer(),
          err: StringBuffer(),
          rules: () => <LintRule>[_Emit('smriti/dead', LintSeverity.warning)],
          fatalWarnings: true,
        ),
        1,
      );
    });
  });

  group('fallback coverage through ws lint --file', () {
    late Directory tmp;
    late String root;
    late String testDir;

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('ws_lint_fb_');
      root = tmp.path;
      testDir = p.join(root, 'packages', 'foo', 'test');
      Directory(testDir).createSync(recursive: true);
      File(p.join(testDir, 'flutter_test_config.dart')).writeAsStringSync(
        'void main() {\n  registerFallbackValue(ThemeMode.dark);\n}\n',
      );
      File(p.join(testDir, 'a_test.dart')).writeAsStringSync(
        "void main() {\n  test('x', () async {\n"
        '    verifyNever(() => bus.add(any()));\n  });\n}\n',
      );
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    const String configPath = 'packages/foo/test/flutter_test_config.dart';
    const String testPath = 'packages/foo/test/a_test.dart';

    List<LintRule> rules(List<FallbackHit> missing, List<FallbackHit> dead) =>
        <LintRule>[
          FallbackCoverageRule(analyze: (_) => (missing: missing, dead: dead)),
        ];

    test('a dead registration alone is a warning and exits 0', () async {
      final StringBuffer out = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(testDir, 'flutter_test_config.dart')],
          out: out,
          err: StringBuffer(),
          rules: () => rules(const <FallbackHit>[], <FallbackHit>[
            (type: 'ThemeMode', path: configPath, line: 2),
          ]),
        ),
        0,
      );
      expect(out.toString(), contains('ThemeMode'));
      expect(out.toString(), contains('warning'));
    });

    test('an unregistered matched type is an error and exits 1', () async {
      final StringBuffer out = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(testDir, 'a_test.dart')],
          out: out,
          err: StringBuffer(),
          rules: () => rules(<FallbackHit>[
            (type: 'AnalyticsEvent', path: testPath, line: 3),
          ], const <FallbackHit>[]),
        ),
        1,
      );
      expect(out.toString(), contains('AnalyticsEvent'));
      expect(out.toString(), contains('packages/foo/test/a_test.dart:3'));
    });
  });
}
