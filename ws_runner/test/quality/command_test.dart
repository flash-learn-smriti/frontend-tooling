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

  test('runs selected checks and reports only target Dart sources', () {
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

    final int status = runQuality(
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

  test('root scope and nonexistent scopes cannot be combined', () {
    write('lib/a.dart', 'void okay() {}');

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['.', 'missing.dart'],
        rules: <String>['parameter-count'],
      ),
      2,
    );
  });

  test('rejects explicitly selected hidden Dart files for local rules', () {
    write('lib/.internal/a.dart', 'void okay() {}');

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['lib/.internal/a.dart'],
        rules: <String>['parameter-count'],
      ),
      2,
    );
  });

  test('rejects explicitly selected hidden Dart files for global rules', () {
    write('lib/.internal/a.dart', "import 'b.dart'; void a() {}");
    write('lib/.internal/b.dart', "import 'a.dart'; void b() {}");

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['lib/.internal/a.dart'],
        rules: <String>['dependency-cycles'],
      ),
      2,
    );
  });

  test('explicit dot selects the whole root', () {
    write(
      'packages/app/lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      runQuality(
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

  test('absolute file paths resolve within the root', () {
    final String path = '${root.path}/lib/a.dart';
    write(
      'lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>[path],
        rules: <String>['parameter-count'],
      ),
      0,
    );
  });

  test('directory scope recurses through handwritten Dart sources', () {
    write(
      'packages/app/lib/src/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );
    write(
      'packages/app/lib/src/generated.g.dart',
      'void generated(int a, int b, int c, int d, int e, int f) {}',
    );

    final int status = runQuality(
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

  test('rejects paths outside root and unknown rule ids as usage errors', () {
    expect(
      runQuality(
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
      runQuality(root.path, out: out, err: err, rules: <String>['not-a-rule']),
      2,
    );
    expect(err.toString(), contains('not-a-rule'));
  });

  test('missing evidence is a review warning unless required', () {
    write('lib/a.dart', 'void okay() {}');

    expect(
      runQuality(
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
      runQuality(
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
    () {
      write(
        'lib/a.dart',
        'void crowded(int a, int b, int c, int d, int e, int f) {}',
      );
      expect(
        runQuality(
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
        runQuality(
          root.path,
          out: out,
          err: err,
          rules: <String>['parameter-count'],
          fatalWarnings: true,
        ),
        1,
      );

      out = StringBuffer();
      expect(runQuality(root.path, out: out, err: err, list: true), 0);
      expect(out.toString(), contains('cyclomatic-complexity'));
    },
  );

  test('default selection runs checks and evidence rules', () {
    write(
      'lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(runQuality(root.path, out: out, err: err), 0);
    expect(out.toString(), contains('parameter-count'));
    expect(out.toString(), contains('branch-coverage'));
  });

  test(
    'cross-file checks inspect the project but report only target files',
    () {
      write('lib/a.dart', "import 'b.dart';\nvoid a() {}");
      write('lib/b.dart', "import 'a.dart';\nvoid b() {}");

      final int status = runQuality(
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

  test('reads evidence JSON input and rejects malformed JSON', () {
    write('lib/a.dart', 'void okay() {}');
    write('evidence.json', '{}');

    expect(
      runQuality(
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
      runQuality(root.path, out: out, err: err, evidence: 'broken.json'),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('malformed evidence section type is reported as unavailable', () {
    write('lib/a.dart', 'void okay() {}');
    write('evidence.json', '{"branch-coverage":[]}');

    expect(
      runQuality(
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

  test('repeated rule ids do not duplicate findings', () {
    write(
      'lib/a.dart',
      'void crowded(int a, int b, int c, int d, int e, int f) {}',
    );

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        rules: <String>['parameter-count', 'parameter-count'],
      ),
      0,
    );
    expect(RegExp('parameter-count').allMatches(out.toString()), hasLength(1));
  });

  test('malformed Dart source is an input error', () {
    write('lib/broken.dart', 'void broken( {');

    expect(
      runQuality(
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

  test('root scope cannot be combined with an existing non-Dart file', () {
    write('README.md', '# Project');

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['.', 'README.md'],
        rules: <String>['parameter-count'],
      ),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('explicit existing non-Dart file is not a valid scope', () {
    write('README.md', '# Project');

    expect(
      runQuality(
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

  test('combined root and outside file scopes are rejected', () {
    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['.', '../outside.dart'],
      ),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('explicit lib/build Dart source is a valid file scope', () {
    write('lib/build/a.dart', 'void okay() {}');

    expect(
      runQuality(
        root.path,
        out: out,
        err: err,
        files: <String>['lib/build/a.dart'],
      ),
      0,
      reason: err.toString(),
    );
  });
}
