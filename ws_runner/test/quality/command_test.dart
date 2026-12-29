import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/src/commands/quality_command.dart';

void main() {
  late Directory root;
  late StringSink out;
  late StringSink err;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ws-quality-');
    out = StringBuffer();
    err = StringBuffer();
  });

  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String source) {
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(source);
  }

  test('runs selected checks and reports only target Dart sources', () async {
    write('packages/app/lib/a.dart', '''
void crowded(int a, int b, int c, int d, int e, int f) {
  if (a > 0) {}
  if (b > 0) {}
  if (c > 0) {}
  if (d > 0) {}
}
''');
    write(
      'packages/app/lib/b.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );
    write(
      'packages/app/lib/generated.g.dart',
      'void generated(int a, int b, int c, int d, int e, int f) {}',
    );

    final int status = await runQuality(
      root.path,
      out: out,
      err: err,
      files: <String>['packages/app/lib/a.dart'],
      rules: <String>['parameter-count', 'cyclomatic-complexity'],
    );

    expect(status, 0);
    expect(out.toString(), contains('packages/app/lib/a.dart'));
    expect(out.toString(), isNot(contains('packages/app/lib/b.dart')));
    expect(out.toString(), isNot(contains('generated.g.dart')));
    expect(err.toString(), isEmpty);
  });

  test(
    'dead-code uses test, bin, tool and generated callers in scoped checks',
    () async {
      write('pkg/pubspec.yaml', 'name: real_name');
      write(
        'pkg/analysis_options.yaml',
        'analyzer:\n  exclude: [test/*.g.dart]',
      );
      write('pkg/.dart_tool/package_config.json', '''
{"configVersion":2,"packages":[{"name":"real_name","rootUri":"../","packageUri":"lib/"}]}
''');
      write('pkg/lib/api.dart', '''
void fromTest() { _helper(); }
void _helper() { indirect(); }
void indirect() {}
void fromTool() {}
void fromBin() {}
void fromGenerated() {}
void unused() {}
''');
      for (final String dir in <String>['test', 'bin', 'tool']) {
        final String suffix = dir[0].toUpperCase() + dir.substring(1);
        write('pkg/$dir/use.dart', '''
import 'package:real_name/api.dart';
void main() { from$suffix(); }
void callerOnly() {}
''');
      }
      write(
        'pkg/test/generated.g.dart',
        "import 'package:real_name/api.dart'; void main() { fromGenerated(); }",
      );
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>['pkg/lib/api.dart'],
          rules: <String>['dead-code'],
        ),
        1,
        reason: err.toString(),
      );
      expect(out.toString().trim().split('\n'), <String>[
        'dead-code: pkg/lib/api.dart:7: Unused declaration unused',
      ]);
    },
  );

  test('cycles follow pubspec names for root and nested packages', () async {
    write('pubspec.yaml', 'name: client');
    write('packages/core/pubspec.yaml', 'name: shared_core');
    write('lib/a.dart', "import 'package:shared_core/b.dart';");
    write('packages/core/lib/b.dart', "import 'package:client/a.dart';");

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['dependency-cycles'],
      ),
      1,
    );
    expect(out.toString(), contains('packages/core/lib/b.dart'));
  });

  test('external package imports do not create local cycles', () async {
    write('pubspec.yaml', 'name: client');
    write('lib/a.dart', "import 'package:external/b.dart';");
    write('lib/b.dart', "import 'a.dart';");

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['dependency-cycles'],
      ),
      0,
    );
    expect(out.toString(), isEmpty);
  });

  test('root scans skip generated localizations and hidden files', () async {
    write('lib/l10n/app_localizations.dart', 'broken(');
    write('lib/.hidden.dart', 'broken(');
    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['parameter-count'],
      ),
      0,
    );
  });

  test('explicit scopes cannot follow links outside the root', () async {
    final Directory other = Directory.systemTemp.createTempSync('ws-outside-');
    addTearDown(() => other.deleteSync(recursive: true));
    File('${other.path}/a.dart').writeAsStringSync('void f() {}');
    Link('${root.path}/lib').createSync(other.path);
    for (final String scope in <String>['lib', 'lib/a.dart']) {
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>[scope],
          rules: <String>['parameter-count'],
        ),
        2,
      );
    }
  }, skip: Platform.isWindows);

  test('a missing host root is not a successful empty scan', () async {
    expect(await runQuality('${root.path}/missing', out: out, err: err), 2);
    expect(err.toString(), contains('missing'));
  });

  test(
    'malformed package manifests are input errors for package imports',
    () async {
      write('pubspec.yaml', 'name: [');
      write('lib/a.dart', "import 'package:client/b.dart';");
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          rules: <String>['dependency-cycles'],
        ),
        2,
      );
      expect(err.toString(), contains('pubspec.yaml'));
    },
  );

  test('root scope and nonexistent scopes cannot be combined', () async {
    write('lib/a.dart', 'void okay() {}');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['.', 'missing.dart'],
        rules: <String>['parameter-count'],
      ),
      2,
    );
  });

  test(
    'rejects explicitly selected hidden Dart files for local rules',
    () async {
      write('lib/.internal/a.dart', 'void okay() {}');

      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>['lib/.internal/a.dart'],
          rules: <String>['parameter-count'],
        ),
        2,
      );
    },
  );

  test(
    'rejects explicitly selected hidden Dart files for global rules',
    () async {
      write('lib/.internal/a.dart', "import 'b.dart'; void a() {}");
      write('lib/.internal/b.dart', "import 'a.dart'; void b() {}");

      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>['lib/.internal/a.dart'],
          rules: <String>['dependency-cycles'],
        ),
        2,
      );
    },
  );

  test('explicit dot selects the whole root', () async {
    write(
      'packages/app/lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['.'],
        rules: <String>['parameter-count'],
      ),
      0,
    );
    expect(out.toString(), contains('packages/app/lib/a.dart'));
  });

  test('absolute file paths resolve within the root', () async {
    final String path = '${root.path}/lib/a.dart';
    write(
      'lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>[path],
        rules: <String>['parameter-count'],
      ),
      0,
    );
  });

  test('directory scope recurses through handwritten Dart sources', () async {
    write(
      'packages/app/lib/src/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );
    write(
      'packages/app/lib/src/generated.g.dart',
      'void generated(int a, int b, int c, int d, int e, int f) {}',
    );

    final int status = await runQuality(
      root.path,
      out: out,
      err: err,
      files: <String>['packages/app'],
      rules: <String>['parameter-count'],
    );

    expect(status, 0);
    expect(out.toString(), contains('packages/app/lib/src/a.dart'));
    expect(out.toString(), isNot(contains('generated.g.dart')));
  });

  test(
    'rejects paths outside root and unknown rule ids as usage errors',
    () async {
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>['../outside.dart'],
        ),
        2,
      );
      expect(err.toString(), isNotEmpty);

      out = StringBuffer();
      err = StringBuffer();
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          rules: <String>['not-a-rule'],
        ),
        2,
      );
      expect(err.toString(), contains('not-a-rule'));
    },
  );

  test(
    'boolean-complexity findings fail quality checks without fatal warnings',
    () async {
      write('lib/a.dart', '''
void f(bool a, bool b, bool c, bool d, bool e) {
  if (a && b && c && d && e) {}
}
''');

      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>['lib/a.dart'],
          rules: <String>['boolean-complexity'],
        ),
        1,
      );
      expect(out.toString(), contains('boolean-complexity: lib/a.dart:2:'));
      expect(err.toString(), isEmpty);
    },
  );

  test('missing evidence is a review warning unless required', () async {
    write('lib/a.dart', 'void okay() {}');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['branch-coverage'],
      ),
      0,
    );
    expect(out.toString(), contains('branch-coverage'));
    expect(out.toString(), contains('missing'));

    out = StringBuffer();
    err = StringBuffer();
    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['branch-coverage'],
        requireEvidence: true,
      ),
      1,
    );
  });

  test(
    '--fatal-warnings promotes review findings and --list lists rule ids',
    () async {
      write(
        'lib/a.dart',
        'void crowded(int a, int b, int c, int d, int e, int f) {}',
      );
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          rules: <String>['parameter-count'],
        ),
        0,
      );
      expect(out.toString(), contains('parameter-count'));

      out = StringBuffer();
      err = StringBuffer();
      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          rules: <String>['parameter-count'],
          fatalWarnings: true,
        ),
        1,
      );

      out = StringBuffer();
      expect(await runQuality(root.path, out: out, err: err, list: true), 0);
      expect(out.toString(), contains('cyclomatic-complexity'));
    },
  );

  test('default selection runs checks and evidence rules', () async {
    write(
      'lib/a.dart',
      'void main() { crowded(0, 0, 0, 0, 0, 0); }\n'
          'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(await runQuality(root.path, out: out, err: err), 0);
    expect(out.toString(), contains('parameter-count'));
    expect(out.toString(), contains('branch-coverage'));
  });

  test(
    'cross-file checks inspect the project but report only target files',
    () async {
      write('lib/a.dart', "import 'b.dart';\nvoid a() {}");
      write('lib/b.dart', "import 'a.dart';\nvoid b() {}");

      final int status = await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['lib/a.dart'],
        rules: <String>['dependency-cycles'],
      );

      expect(status, 1);
      expect(out.toString(), contains('lib/a.dart'));
      expect(out.toString(), isNot(contains('lib/b.dart')));
    },
  );

  test('reads evidence JSON input and rejects malformed JSON', () async {
    write('lib/a.dart', 'void okay() {}');
    write('evidence.json', '{}');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['branch-coverage'],
        evidence: 'evidence.json',
      ),
      0,
    );
    expect(out.toString(), contains('branch-coverage'));

    write('broken.json', '{not json');
    expect(
      await runQuality(root.path, out: out, err: err, evidence: 'broken.json'),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('malformed evidence section type is reported as unavailable', () async {
    write('lib/a.dart', 'void okay() {}');
    write('evidence.json', '{"branch-coverage":[]}');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['branch-coverage'],
        evidence: 'evidence.json',
      ),
      0,
    );
    expect(out.toString(), contains('branch-coverage'));
  });

  test('repeated rule ids do not duplicate findings', () async {
    write(
      'lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['parameter-count', 'parameter-count'],
      ),
      0,
    );
    expect(RegExp('parameter-count').allMatches(out.toString()), hasLength(1));
  });

  test('malformed Dart source is an input error', () async {
    write('lib/broken.dart', 'void broken( {');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['parameter-count'],
      ),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('real CLI lists all 19 quality rule ids', () async {
    final ProcessResult result = await Process.run(
      Platform.resolvedExecutable,
      <String>['bin/ws.dart', '--root', root.path, 'quality', '--list'],
    );

    expect(result.exitCode, 0, reason: '${result.stderr}');
    final List<String> ids = (result.stdout as String).trim().split(
      RegExp(r'\s+'),
    );
    expect(ids, hasLength(19));
    expect(ids, contains('cyclomatic-complexity'));
  });

  test(
    'root scope cannot be combined with an existing non-Dart file',
    () async {
      write('README.md', '# Project');

      expect(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: <String>['.', 'README.md'],
          rules: <String>['parameter-count'],
        ),
        2,
      );
      expect(err.toString(), isNotEmpty);
    },
  );

  test('explicit existing non-Dart file is not a valid scope', () async {
    write('README.md', '# Project');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['README.md'],
        rules: <String>['parameter-count'],
      ),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('combined root and outside file scopes are rejected', () async {
    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['.', '../outside.dart'],
      ),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('explicit test directory does not scan nested lib sources', () async {
    write(
      'test/fixtures/lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['test'],
        rules: <String>['parameter-count'],
      ),
      0,
      reason: err.toString(),
    );
    expect(out.toString(), isEmpty);
  });

  test('explicit handwritten-looking test fixture file is rejected', () async {
    write('test/fixtures/lib/a.dart', 'void okay() {}');

    final List<int> statuses = <int>[];
    final List<String> errors = <String>[];
    for (final (List<String>, List<String>) selection
        in <(List<String>, List<String>)>[
          (<String>['test/fixtures/lib/a.dart'], <String>['parameter-count']),
          (<String>['test/fixtures/lib/a.dart'], <String>['dependency-cycles']),
          (
            <String>['.', 'test/fixtures/lib/a.dart'],
            <String>['parameter-count'],
          ),
        ]) {
      statuses.add(
        await runQuality(
          root.path,
          out: out,
          err: err,
          files: selection.$1,
          rules: selection.$2,
        ),
      );
      errors.add(err.toString());
      out = StringBuffer();
      err = StringBuffer();
    }
    expect(statuses, <int>[2, 2, 2]);
    expect(errors, everyElement(contains('not a handwritten Dart source')));
  });

  test('explicit lib/build Dart source is a valid file scope', () async {
    write('lib/build/a.dart', 'void main() {}');

    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['lib/build/a.dart'],
      ),
      0,
      reason: err.toString(),
    );
  });

  test('an incomplete dead-code scan still prints other findings', () async {
    write('lib/a.dart', '''
import 'missing.dart';
void two(int a, int b, int c, int d, int e, int f) {}







void ten(int a, int b, int c, int d, int e, int f) {}
''');
    expect(
      await runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['dead-code', 'parameter-count'],
      ),
      2,
    );
    expect(err.toString(), contains('dead-code: lib/a.dart:1'));
    expect(
      out
          .toString()
          .trim()
          .split('\n')
          .map((String line) => line.split(':')[2]),
      <String>['2', '10'],
    );
  });

  test('critical entries for missing sources are missing evidence, unselected ones are not', () async {
    write('lib/a.dart', 'void a() {}');
    write('lib/b.dart', 'void b() {}');
    Future<int> check(String critical, StringSink sink) {
      write(
        'evidence.json',
        '{"critical": {"$critical": [{"name": "x", "line": 1, "scales": false}]}, "benchmarks": {}}',
      );
      return runQuality(
        root.path,
        out: sink,
        err: err,
        rules: <String>['benchmark-coverage'],
        files: <String>['lib/a.dart'],
        evidence: 'evidence.json',
        requireEvidence: true,
      );
    }

    expect(await check('lib/b.dart', out), 0);
    for (final String stale in <String>['lib/gone.dart', './lib/a.dart']) {
      final StringBuffer sink = StringBuffer();
      expect(await check(stale, sink), 1);
      expect(sink.toString(), contains('unknown sources: $stale'));
    }
  });
}
