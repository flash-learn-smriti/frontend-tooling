import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/src/commands/quality_command.dart';

const String _crowded =
    'void crowded(int a, int b, int c, int d, int e, int f) {}\n';

void main() {
  late Directory root;
  late StringBuffer out;
  late StringBuffer err;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ws-quality-cmd-');
    out = StringBuffer();
    err = StringBuffer();
  });

  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String source) {
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(source);
  }

  Future<int> run({
    List<String> files = const <String>[],
    List<String> rules = const <String>['parameter-count'],
    String? evidence,
    bool requireEvidence = false,
  }) => runQuality(
    root.path,
    out: out,
    err: err,
    files: files,
    rules: rules,
    evidence: evidence,
    requireEvidence: requireEvidence,
  );

  test('an absolute evidence path is read from where it points', () async {
    write('lib/a.dart', 'void okay() {}\n');
    write('ev/evidence.json', '{}');

    expect(
      await run(
        rules: <String>['branch-coverage'],
        evidence: '${root.path}/ev/evidence.json',
        requireEvidence: true,
      ),
      1,
      reason: err.toString(),
    );
    expect(err.toString(), isEmpty);
    expect(out.toString(), contains('branch-coverage: missing evidence'));
  });

  test('evidence that is not a JSON object is an input error', () async {
    write('lib/a.dart', 'void okay() {}\n');
    write('evidence.json', '[1]');

    expect(
      await run(rules: <String>['branch-coverage'], evidence: 'evidence.json'),
      2,
    );
    expect(err.toString(), 'evidence must be a JSON object\n');
  });

  test('an evidence file that does not exist is an input error', () async {
    write('lib/a.dart', 'void okay() {}\n');

    expect(
      await run(rules: <String>['branch-coverage'], evidence: 'absent.json'),
      2,
    );
    expect(err.toString(), isNotEmpty);
  });

  test('a scope that does not exist is named in the input error', () async {
    write('lib/a.dart', 'void okay() {}\n');

    expect(await run(files: <String>['lib/missing.dart']), 2);
    expect(err.toString(), 'scope does not exist: lib/missing.dart\n');
  });

  test(
    'a missing scope is reported even when the evidence file is bad',
    () async {
      write('lib/a.dart', 'void okay() {}\n');
      write('evidence.json', '[1]');

      expect(
        await run(
          files: <String>['lib/missing.dart'],
          evidence: 'evidence.json',
        ),
        2,
      );
      expect(err.toString(), 'scope does not exist: lib/missing.dart\n');
    },
  );

  test('a hidden directory scope is rejected by name', () async {
    write('lib/.internal/a.dart', 'void okay() {}\n');

    expect(await run(files: <String>['lib/.internal']), 2);
    expect(
      err.toString(),
      'hidden paths are not valid quality scopes: lib/.internal\n',
    );
  });

  test('a Dart file outside lib is not a handwritten source', () async {
    write('bin/a.dart', 'void okay() {}\n');

    expect(await run(files: <String>['bin/a.dart']), 2);
    expect(err.toString(), 'not a handwritten Dart source: bin/a.dart\n');
  });

  test('several scopes are unioned and nothing else is reported', () async {
    write('lib/a.dart', _crowded);
    write('lib/c.dart', _crowded);
    write('pkg/lib/b.dart', _crowded);

    expect(await run(files: <String>['lib/a.dart', 'pkg/lib']), 0);
    expect(
      out.toString(),
      'parameter-count: lib/a.dart:1: crowded has 6 formal parameters '
      '(limit: 5)\n'
      'parameter-count: pkg/lib/b.dart:1: crowded has 6 formal parameters '
      '(limit: 5)\n',
    );
  });

  test('findings are ordered by path, then line', () async {
    write('lib/b.dart', _crowded);
    write(
      'lib/a.dart',
      'void first(int a, int b, int c, int d, int e, int f) {}\n'
          '\n'
          'void second(int a, int b, int c, int d, int e, int f) {}\n',
    );

    expect(await run(files: <String>['.']), 0);
    expect(
      out.toString(),
      'parameter-count: lib/a.dart:1: first has 6 formal parameters '
      '(limit: 5)\n'
      'parameter-count: lib/a.dart:3: second has 6 formal parameters '
      '(limit: 5)\n'
      'parameter-count: lib/b.dart:1: crowded has 6 formal parameters '
      '(limit: 5)\n',
    );
  });

  test('an absolute root path scans the whole root', () async {
    write('lib/a.dart', _crowded);

    expect(await run(files: <String>[root.path]), 0);
    expect(
      out.toString(),
      'parameter-count: lib/a.dart:1: crowded has 6 formal parameters '
      '(limit: 5)\n',
    );
  });
}
