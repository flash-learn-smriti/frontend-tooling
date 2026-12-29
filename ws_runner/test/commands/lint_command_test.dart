import 'dart:async';
import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

class GateRunner implements ProcessRunner {
  GateRunner({this.fail = const <String>{}, this.gated = false});
  final Set<String> fail;
  final bool gated;
  final List<String> started = <String>[];
  final List<(List<String>, String)> calls = <(List<String>, String)>[];
  final Completer<void> gate = Completer<void>();

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add((<String>[executable, ...arguments], workingDirectory));
    started.add(
      executable == 'flutter' ? 'analyze' : arguments.firstOrNull ?? executable,
    );
    if (gated) {
      await gate.future;
    }
    final bool bad = fail.contains(executable);
    return ProcessOutput(bad ? 1 : 0, bad ? 'boom $executable' : 'fine');
  }
}

class RecordingChangeRule extends ChangeRule {
  RecordingChangeRule({this.flag = false});
  final bool flag;
  final List<ChangeSet> seen = <ChangeSet>[];

  @override
  String get id => 'smriti/fake-change';

  @override
  String get guide => 'docs/guides/testing.md#Lint rules';

  @override
  List<LintViolation> check(ChangeSet change) {
    seen.add(change);
    return <LintViolation>[
      if (flag)
        violation('packages/a/lib/x.dart', 1, 'changed against ${change.base}'),
    ];
  }
}

class EmitRule extends LintRule {
  EmitRule(this.id, this.lines);

  @override
  final String id;
  final Map<String, List<int>> lines;

  @override
  String get guide => 'docs/guides/testing.md#Lint rules';

  @override
  bool appliesTo(String path) => lines.containsKey(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final int l in lines[path]!) violation(path, l, '$id at $l'),
  ];
}

class WarnRule extends LintRule {
  @override
  String get id => 'smriti/warn';

  @override
  String get guide => 'docs/guides/testing.md#Lint rules';

  @override
  bool appliesTo(String path) => path.endsWith('x.dart');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    violation(path, 1, 'soft', severity: LintSeverity.warning),
  ];
}

class BaseRunner extends GateRunner {
  BaseRunner({this.originDev = true, this.diff = ''});
  final bool originDev;
  final String diff;

  bool ran(String subcommand) => calls.any(
    ((List<String>, String) c) =>
        c.$1.first == 'git' && c.$1.contains(subcommand),
  );

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    if (executable != 'git') {
      return super.run(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        environment: environment,
      );
    }
    calls.add((<String>[executable, ...arguments], workingDirectory));
    switch (arguments.first) {
      case 'rev-parse':
        return ProcessOutput(originDev ? 0 : 1, originDev ? 'abc\n' : '');
      case 'diff':
        return ProcessOutput(0, diff);
    }
    return const ProcessOutput(0, '');
  }
}

const Map<String, String> _kNoBase = <String, String>{'LINT_BASE': ''};

void main() {
  late Directory tmp;
  late String root;
  const List<LintCheck> checks = <LintCheck>[
    LintCheck('boundaries', 'bounds', <String>[]),
    LintCheck('motion', 'mot', <String>[]),
  ];

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_lint_');
    root = tmp.path;
    for (final String n in <String>['a', 'b']) {
      final Directory d = Directory(p.join(root, 'packages', n))
        ..createSync(recursive: true);
      File(p.join(d.path, 'pubspec.yaml')).writeAsStringSync('name: $n\n');
    }
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync(
      'name: root\nworkspace:\n  - packages/a\n  - packages/b\n',
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('starts analyze, boundaries and motion-check before any of them finishes (A13)', () async {
    final GateRunner r = GateRunner(gated: true);
    final Future<int> done = runLint(
      root,
      runner: r,
      out: StringBuffer(),
      checks: checks,
      environment: _kNoBase,
    );
    // lint-allow: smriti/wall-clock-wait — real processes run on the scheduler's event loop; gives the jobs time to start
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(r.calls, hasLength(3));
    r.gate.complete();
    expect(await done, 0);
  });

  test('runs flutter analyze with fatal infos and warnings once, at the root, over every member (A13)', () async {
    final GateRunner r = GateRunner();
    await runLint(
      root,
      runner: r,
      out: StringBuffer(),
      checks: checks,
      host: HostConfig.parse('sdk: flutter\n', root: root),
    );
    final List<(List<String>, String)> analyze = r.calls
        .where(((List<String>, String) c) => c.$1.first == 'flutter')
        .toList();
    expect(analyze, hasLength(1));
    expect(analyze.single.$1, <String>[
      'flutter',
      'analyze',
      '--no-pub',
      '--fatal-infos',
      '--fatal-warnings',
      'packages/a',
      'packages/b',
    ]);
    expect(analyze.single.$2, root);
  });

  test('reads the workspace through the injected HostFiles', () async {
    final RecordingHostFiles files = RecordingHostFiles();
    await runLint(
      root,
      runner: GateRunner(),
      out: StringBuffer(),
      checks: checks,
      environment: _kNoBase,
      hostFiles: files,
    );
    expect(files.paths, contains(p.join(root, 'pubspec.yaml')));
  });

  test("prints a failing check's output, names it in the verdict, returns 1 after the rest (A13)", () async {
    final GateRunner r = GateRunner(fail: <String>{'bounds'});
    final StringBuffer out = StringBuffer();
    final int code = await runLint(
      root,
      runner: r,
      out: out,
      checks: checks,
      environment: _kNoBase,
    );
    expect(code, 1);
    expect(r.calls, hasLength(3));
    expect(out.toString(), contains('boom bounds'));
    expect(out.toString(), contains('LINT FAILED: boundaries'));
  });

  test(
    'returns 0 with a passing verdict when every check passes (A13)',
    () async {
      final StringBuffer out = StringBuffer();
      expect(
        await runLint(root, runner: GateRunner(), out: out, checks: checks),
        0,
      );
      expect(out.toString(), contains('LINT PASSED'));
    },
  );

  test('runs the analytics-name check beside the others and names it in the verdict when it fails (A13, A22)', () async {
    final Directory lib = Directory(p.join(root, 'packages', 'a', 'lib'))
      ..createSync(recursive: true);
    File(p.join(lib.path, 'x.dart'))
        .writeAsStringSync('class X extends Cubit<int> {}\n');
    final StringBuffer out = StringBuffer();
    final int code = await runLint(
      root,
      runner: GateRunner(),
      out: out,
      checks: checks,
    );
    expect(code, 1);
    expect(
      out.toString(),
      contains(
        'output: smriti/analytics-name ----------------\n'
        'packages/a/lib/x.dart:1 smriti/analytics-name: X needs',
      ),
    );
    expect(out.toString(), contains('LINT FAILED: smriti/analytics-name'));
  });

  test('fails lint naming smriti/claude-symlink when a package CLAUDE.md is a regular file', () async {
    final String dir = p.join(root, 'packages', 'a');
    File(p.join(dir, 'AGENTS.md')).writeAsStringSync('notes\n');
    File(p.join(dir, 'CLAUDE.md')).writeAsStringSync('notes\n');
    final StringBuffer out = StringBuffer();
    final int code = await runLint(
      root,
      runner: GateRunner(),
      out: out,
      checks: checks,
    );
    expect(code, 1);
    expect(out.toString(), contains('LINT FAILED: smriti/claude-symlink'));
    expect(
      out.toString(),
      contains('packages/a/CLAUDE.md:1 smriti/claude-symlink'),
    );
  });

  test('passes lint when a package CLAUDE.md links to AGENTS.md', () async {
    final String dir = p.join(root, 'packages', 'a');
    File(p.join(dir, 'AGENTS.md')).writeAsStringSync('notes\n');
    Link(p.join(dir, 'CLAUDE.md')).createSync('AGENTS.md');
    final int code = await runLint(
      root,
      runner: GateRunner(),
      out: StringBuffer(),
      checks: checks,
    );
    expect(code, 0);
  });

  test('groups violations by rule, a broken lint-allow under smriti/lint-allow, skips generated Dart', () async {
    final Directory lib = Directory(p.join(root, 'packages', 'a', 'lib'))
      ..createSync(recursive: true);
    File(p.join(lib.path, 'x.dart')).writeAsStringSync(
      'final a = DateTime.now();\n'
      '// lint-allow: smriti/clock\n'
      'final b = DateTime.now();\n',
    );
    File(p.join(lib.path, 'gen.freezed.dart'))
        .writeAsStringSync('final c = DateTime.now();\n');
    final StringBuffer out = StringBuffer();
    final int code = await runLint(
      root,
      runner: GateRunner(),
      out: out,
      checks: checks,
    );
    expect(code, 1);
    final String text = out.toString();
    expect(text, contains('LINT FAILED: smriti/clock, smriti/lint-allow'));
    final int allowAt = text.indexOf('output: smriti/lint-allow');
    final String clock = text.substring(
      text.indexOf('output: smriti/clock'),
      allowAt,
    );
    expect(clock, contains('packages/a/lib/x.dart:1 smriti/clock'));
    expect(clock, contains('packages/a/lib/x.dart:3 smriti/clock'));
    expect(text, isNot(contains('gen.freezed.dart')));
    expect(
      text.substring(allowAt),
      contains('packages/a/lib/x.dart:2 smriti/lint-allow: needs a reason'),
    );
  });

  test('splits interleaved rule violations into one job output per rule, in emission order', () async {
    final Directory lib = Directory(p.join(root, 'packages', 'a', 'lib'))
      ..createSync(recursive: true);
    File(p.join(lib.path, 'x.dart')).writeAsStringSync('1\n2\n3\n');
    File(p.join(lib.path, 'y.dart')).writeAsStringSync('1\n2\n3\n');
    final StringBuffer out = StringBuffer();
    final int code = await runLint(
      root,
      runner: GateRunner(),
      out: out,
      checks: checks,
      environment: _kNoBase,
      rules: () => <LintRule>[
        EmitRule('smriti/aaa', <String, List<int>>{
          'packages/a/lib/x.dart': <int>[1, 3],
          'packages/a/lib/y.dart': <int>[2],
        }),
        EmitRule('smriti/bbb', <String, List<int>>{
          'packages/a/lib/x.dart': <int>[2],
          'packages/a/lib/y.dart': <int>[1, 3],
        }),
      ],
    );
    expect(code, 1);
    const String g = '(docs/guides/testing.md#Lint rules)';
    final String text = out.toString();
    expect(text, contains('LINT FAILED: smriti/aaa, smriti/bbb'));
    final int bbbAt = text.indexOf('output: smriti/bbb');
    final String aaa = text.substring(
      text.indexOf('output: smriti/aaa'),
      bbbAt,
    );
    final String bbb = text.substring(bbbAt);
    expect(
      aaa,
      contains(
        'packages/a/lib/x.dart:1 smriti/aaa: smriti/aaa at 1 $g\n'
        'packages/a/lib/x.dart:3 smriti/aaa: smriti/aaa at 3 $g\n'
        'packages/a/lib/y.dart:2 smriti/aaa: smriti/aaa at 2 $g',
      ),
    );
    expect(aaa, isNot(contains('smriti/bbb:')));
    expect(
      bbb,
      contains(
        'packages/a/lib/x.dart:2 smriti/bbb: smriti/bbb at 2 $g\n'
        'packages/a/lib/y.dart:1 smriti/bbb: smriti/bbb at 1 $g\n'
        'packages/a/lib/y.dart:3 smriti/bbb: smriti/bbb at 3 $g',
      ),
    );
    expect(bbb, isNot(contains('smriti/aaa:')));
  });

  group('runLintFiles', () {
    late String lib;
    setUp(() {
      lib = p.join(root, 'packages', 'a', 'lib');
      Directory(lib).createSync(recursive: true);
    });

    Future<int> lintFiles(
      List<String> files,
      StringBuffer out, [
      StringBuffer? err,
    ]) => runLintFiles(root, files, out: out, err: err ?? StringBuffer());

    test('prints nothing and returns 0 for a clean file, a generated file '
        'and a file outside the root', () async {
      File(p.join(lib, 'ok.dart')).writeAsStringSync('final a = 1;\n');
      File(p.join(lib, 'gen.freezed.dart'))
          .writeAsStringSync('final a = DateTime.now();\n');
      final Directory elsewhere = Directory.systemTemp.createTempSync(
        'ws_lint_out_',
      );
      addTearDown(() => elsewhere.deleteSync(recursive: true));
      final File outside = File(p.join(elsewhere.path, 'o.dart'))
        ..writeAsStringSync('final a = DateTime.now();\n');
      final StringBuffer out = StringBuffer();
      expect(
        await lintFiles(<String>[
          p.join(lib, 'ok.dart'),
          p.join(lib, 'gen.freezed.dart'),
          outside.path,
        ], out),
        0,
      );
      expect(out.toString(), isEmpty);
    });

    test("lists only the named files' violations with rule, line and guide, "
        'and returns 1', () async {
      File(p.join(lib, 'x.dart'))
          .writeAsStringSync('\nfinal a = DateTime.now();\n');
      File(p.join(lib, 'y.dart'))
          .writeAsStringSync('final b = DateTime.now();\n');
      final StringBuffer out = StringBuffer();
      expect(await lintFiles(<String>[p.join(lib, 'x.dart')], out), 1);
      expect(
        out.toString(),
        '1 custom lint violation(s); fix each as its guide says:\n'
        '- packages/a/lib/x.dart:2 smriti/clock: raw DateTime.now()/'
        'DateTime.timestamp(); use an injected Clock '
        '(docs/guides/dependency_injection.md#Adding a dependency)\n',
      );
    });

    test('resolves a cross-file rule against the whole workspace', () async {
      File(p.join(root, 'packages', 'b', 'lib', 'v.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'abstract class V extends Cubit<int> implements AnalyticsNamed {}\n',
        );
      File(p.join(lib, 'c.dart')).writeAsStringSync(
        'class C extends V {\n'
        '  @override\n'
        "  String get analyticsName => 'C';\n"
        '}\n'
        'class D extends V {}\n',
      );
      final StringBuffer out = StringBuffer();
      expect(await lintFiles(<String>[p.join(lib, 'c.dart')], out), 1);
      expect(
        out.toString(),
        contains('packages/a/lib/c.dart:5 smriti/analytics-name: D needs'),
      );
      expect(out.toString(), isNot(contains('c.dart:1 ')));
    });

    test('checks every hand-written Dart file under a directory', () async {
      File(p.join(lib, 'src', 'x.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('final a = DateTime.now();\n');
      File(p.join(lib, 'gen.freezed.dart'))
          .writeAsStringSync('final a = DateTime.now();\n');
      final StringBuffer out = StringBuffer();
      expect(await lintFiles(<String>[p.join(root, 'packages', 'a')], out), 1);
      expect(
        out.toString(),
        contains('packages/a/lib/src/x.dart:1 smriti/clock'),
      );
      expect(out.toString(), isNot(contains('gen.freezed.dart')));
    });

    test('returns 64 for a missing file', () async {
      final StringBuffer err = StringBuffer();
      expect(
        await lintFiles(
          <String>[p.join(lib, 'gone.dart')],
          StringBuffer(),
          err,
        ),
        64,
      );
      expect(err.toString(), contains('no such file'));
    });

    test('reads its files through the injected HostFiles', () async {
      final String target = p.join(lib, 'ok.dart');
      File(target).writeAsStringSync('final a = 1;\n');
      final RecordingHostFiles files = RecordingHostFiles();
      expect(
        await runLintFiles(
          root,
          <String>[target],
          out: StringBuffer(),
          err: StringBuffer(),
          hostFiles: files,
        ),
        0,
      );
      expect(
        files.paths,
        containsAll(<String>[target, p.join(root, 'pubspec.yaml')]),
      );
    });
  });
  group('runLintFiles outcomes', () {
    late String lib;
    setUp(() {
      lib = p.join(root, 'packages', 'a', 'lib');
      Directory(lib).createSync(recursive: true);
    });

    test('a warning alone passes unless warnings are fatal', () async {
      File(p.join(lib, 'x.dart')).writeAsStringSync('final a = 1;\n');
      const String report =
          '1 custom lint violation(s); fix each as its guide says:\n'
          '- packages/a/lib/x.dart:1 smriti/warn: warning: soft '
          '(docs/guides/testing.md#Lint rules)\n';
      final StringBuffer out = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(lib, 'x.dart')],
          out: out,
          err: StringBuffer(),
          rules: () => <LintRule>[WarnRule()],
        ),
        0,
      );
      expect(out.toString(), report);

      final StringBuffer fatal = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(lib, 'x.dart')],
          out: fatal,
          err: StringBuffer(),
          rules: () => <LintRule>[WarnRule()],
          fatalWarnings: true,
        ),
        1,
      );
      expect(fatal.toString(), report);
    });

    test('an injected rule list replaces the default rules', () async {
      File(p.join(lib, 'x.dart'))
          .writeAsStringSync('final a = DateTime.now();\n');
      final StringBuffer out = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(lib, 'x.dart')],
          out: out,
          err: StringBuffer(),
          rules: () => <LintRule>[],
        ),
        0,
      );
      expect(out.toString(), isEmpty);
    });

    test(
      'reports several violations of one rule in order, with a plural count',
      () async {
        File(p.join(lib, 'x.dart')).writeAsStringSync('1\n2\n');
        final StringBuffer out = StringBuffer();
        expect(
          await runLintFiles(
            root,
            <String>[p.join(lib, 'x.dart')],
            out: out,
            err: StringBuffer(),
            rules: () => <LintRule>[
              EmitRule('smriti/aaa', <String, List<int>>{
                'packages/a/lib/x.dart': <int>[1, 2],
              }),
            ],
          ),
          1,
        );
        expect(
          out.toString(),
          '2 custom lint violation(s); fix each as its guide says:\n'
          '- packages/a/lib/x.dart:1 smriti/aaa: smriti/aaa at 1 '
          '(docs/guides/testing.md#Lint rules)\n'
          '- packages/a/lib/x.dart:2 smriti/aaa: smriti/aaa at 2 '
          '(docs/guides/testing.md#Lint rules)\n',
        );
      },
    );

    test('a non-Dart file never reaches the rules', () async {
      File(p.join(root, 'packages', 'a', 'notes.txt'))
          .writeAsStringSync('notes\n');
      final StringBuffer out = StringBuffer();
      expect(
        await runLintFiles(
          root,
          <String>[p.join(root, 'packages', 'a', 'notes.txt')],
          out: out,
          err: StringBuffer(),
          rules: () => throw StateError('rules must not be built'),
        ),
        0,
      );
      expect(out.toString(), isEmpty);
    });
  });

  group('change rules', () {
    Future<(int, String)> lint(
      BaseRunner runner,
      RecordingChangeRule rule, {
      String? base,
      String? step,
      bool changesOnly = false,
      Map<String, String> environment = const <String, String>{},
    }) async {
      final StringBuffer out = StringBuffer();
      final int code = await runLint(
        root,
        runner: runner,
        out: out,
        checks: checks,
        changeRules: () => <ChangeRule>[rule],
        base: base,
        step: step,
        changesOnly: changesOnly,
        environment: environment,
      );
      return (code, out.toString());
    }

    test('uses --base over LINT_BASE and origin/dev', () async {
      final RecordingChangeRule rule = RecordingChangeRule();
      await lint(
        BaseRunner(),
        rule,
        base: 'feature',
        environment: <String, String>{'LINT_BASE': 'from-env'},
      );
      expect(rule.seen.single.base, 'feature');
    });

    test('uses LINT_BASE when no --base is given', () async {
      final RecordingChangeRule rule = RecordingChangeRule();
      await lint(
        BaseRunner(),
        rule,
        environment: <String, String>{'LINT_BASE': 'from-env'},
      );
      expect(rule.seen.single.base, 'from-env');
    });

    test('falls back to origin/dev when it exists', () async {
      final RecordingChangeRule rule = RecordingChangeRule();
      final BaseRunner r = BaseRunner();
      await lint(r, rule);
      expect(rule.seen.single.base, 'origin/dev');
      expect(
        r.calls.any(
          ((List<String>, String) c) =>
              c.$1.first == 'git' &&
              c.$1.contains('rev-parse') &&
              c.$1.contains('--verify') &&
              c.$1.contains('--quiet') &&
              c.$1.contains('origin/dev'),
        ),
        isTrue,
      );
    });

    test('runs no change rules without a base, origin/dev missing', () async {
      final RecordingChangeRule rule = RecordingChangeRule(flag: true);
      final BaseRunner r = BaseRunner(originDev: false);
      final (int, String) result = await lint(r, rule);
      expect(rule.seen, isEmpty);
      expect(result.$1, 0);
      expect(result.$2, contains('LINT PASSED'));
      expect(r.ran('diff'), isFalse);
    });

    test(
      'an empty LINT_BASE disables change rules without asking git',
      () async {
        final RecordingChangeRule rule = RecordingChangeRule(flag: true);
        final BaseRunner r = BaseRunner();
        final (int, String) result = await lint(
          r,
          rule,
          environment: <String, String>{'LINT_BASE': ''},
        );
        expect(rule.seen, isEmpty);
        expect(result.$1, 0);
        expect(r.ran('rev-parse'), isFalse);
        expect(r.ran('diff'), isFalse);
      },
    );

    test('an explicit --base still runs when LINT_BASE is empty', () async {
      final RecordingChangeRule rule = RecordingChangeRule();
      await lint(
        BaseRunner(),
        rule,
        base: 'feature',
        environment: <String, String>{'LINT_BASE': ''},
      );
      expect(rule.seen.single.base, 'feature');
    });

    test('a full run reports change violations as the changes job', () async {
      final (int, String) result = await lint(
        BaseRunner(),
        RecordingChangeRule(flag: true),
        base: 'main',
      );
      expect(result.$1, 1);
      expect(result.$2, contains('output: changes ----------------'));
      expect(
        result.$2,
        contains(
          'packages/a/lib/x.dart:1 smriti/fake-change: changed against main '
          '(docs/guides/testing.md#Lint rules)',
        ),
      );
      expect(result.$2, contains('LINT FAILED: changes'));
    });

    test('a full run passes when the change rules find nothing', () async {
      final RecordingChangeRule rule = RecordingChangeRule();
      final (int, String) result = await lint(BaseRunner(), rule, base: 'main');
      expect(rule.seen, hasLength(1));
      expect(result.$1, 0);
      expect(result.$2, contains('LINT PASSED'));
    });

    test('--changes-only runs only the change rules', () async {
      File(p.join(root, 'packages', 'a', 'lib', 'x.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('final a = DateTime.now();\n');
      final BaseRunner r = BaseRunner();
      final RecordingChangeRule rule = RecordingChangeRule();
      final (int, String) result = await lint(
        r,
        rule,
        base: 'main',
        changesOnly: true,
      );
      expect(result.$1, 0);
      expect(result.$2, contains('LINT PASSED'));
      expect(rule.seen, hasLength(1));
      expect(
        r.calls.where(((List<String>, String) c) => c.$1.first != 'git'),
        isEmpty,
      );
    });

    test('--changes-only fails with the change violations alone', () async {
      final (int, String) result = await lint(
        BaseRunner(),
        RecordingChangeRule(flag: true),
        base: 'main',
        changesOnly: true,
      );
      expect(result.$1, 1);
      expect(result.$2, contains('LINT FAILED: changes'));
      expect(result.$2, isNot(contains('analyze')));
    });

    test(
      '--changes-only without a base passes with nothing to check',
      () async {
        final RecordingChangeRule rule = RecordingChangeRule(flag: true);
        final (int, String) result = await lint(
          BaseRunner(originDev: false),
          rule,
          changesOnly: true,
        );
        expect(result.$1, 0);
        expect(rule.seen, isEmpty);
      },
    );

    test('--step hands the step allowances to the change rules', () async {
      final File stepFile = File(p.join(root, 'step.md'))
        ..writeAsStringSync('---\nremoves:\n  tests: [gone]\n---\n');
      final RecordingChangeRule rule = RecordingChangeRule();
      await lint(BaseRunner(), rule, base: 'main', step: stepFile.path);
      expect(rule.seen.single.step!.tests, <String>['gone']);
    });

    test('without --step the change set has no step', () async {
      final RecordingChangeRule rule = RecordingChangeRule();
      await lint(BaseRunner(), rule, base: 'main');
      expect(rule.seen.single.step, isNull);
    });
  });

  group('directive cache wiring', () {
    String run(String? hash) {
      final Directory root = Directory.systemTemp.createTempSync('lint_cache');
      addTearDown(() => root.deleteSync(recursive: true));
      File('${root.path}/pubspec.yaml')
          .writeAsStringSync('name: w\nworkspace:\n  - tool/t\n');
      File('${root.path}/tooling.yaml').writeAsStringSync(
        'member_roots: [tool/]\n'
        'lint:\n  pure_entry:\n    pure_roots: [tool/]\n',
      );
      File('${root.path}/tool/t/pubspec.yaml')
        ..createSync(recursive: true)
        ..writeAsStringSync('name: t\n');
      File('${root.path}/tool/t/lib/t.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync("import 'dart:async';\n");
      final ProcessResult r = Process.runSync(
        Platform.resolvedExecutable,
        <String>[
          '${Directory.current.path}/bin/ws.dart',
          'lint',
          '--file',
          'tool/t/lib/t.dart',
        ],
        workingDirectory: root.path,
        environment: <String, String>{
          'WS_ROOT': root.path,
          'WS_BUILD_HASH': ?hash,
        },
      );
      expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
      return '${root.path}/.dart_tool/ws_runner/cache';
    }

    test('lint --file opens a cache under the build hash', () {
      final String cache = run('h1');
      expect(File('$cache/h1/pure_entry_directives.json').existsSync(), isTrue);
    });

    test('lint --file without a build hash writes no cache', () {
      expect(Directory(run(null)).existsSync(), isFalse);
    });
  });
}
