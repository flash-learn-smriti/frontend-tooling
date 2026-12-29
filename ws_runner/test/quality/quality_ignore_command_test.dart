import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/src/commands/quality_command.dart';

const String _crowded =
    'void crowded(int a, int b, int c, int d, int e, int f) {}';
const String _reason = 'the parser callers pass each argument separately';

void main() {
  late Directory root;
  late StringBuffer out;
  late StringBuffer err;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ws-quality-ignore-');
    out = StringBuffer();
    err = StringBuffer();
  });

  tearDown(() => root.deleteSync(recursive: true));

  void write(String path, String source) {
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(source);
  }

  Future<int> run(
    List<String> files, {
    List<String> rules = const <String>['parameter-count'],
    bool fatal = true,
  }) => runQuality(
    root.path,
    out: out,
    err: err,
    files: files,
    rules: rules,
    fatalWarnings: fatal,
  );

  test('a valid ignore drops the finding and counts it', () async {
    write(
      'lib/a.dart',
      '// quality-ignore: parameter-count — $_reason\n$_crowded\n',
    );

    expect(await run(<String>['lib/a.dart']), 0, reason: '$out $err');
    expect(out.toString(), '1 finding(s) ignored\n');
    expect(err.toString(), isEmpty);
  });

  test('an ignore for another rule silences nothing and is stale', () async {
    write(
      'lib/a.dart',
      '// quality-ignore: cyclomatic-complexity — $_reason\n$_crowded\n',
    );

    expect(
      await run(
        <String>['lib/a.dart'],
        rules: <String>['parameter-count', 'cyclomatic-complexity'],
      ),
      1,
    );
    expect(out.toString(), contains('parameter-count: lib/a.dart:2: '));
    expect(
      out.toString(),
      contains(
        'quality-ignore: lib/a.dart:1: silences nothing: no '
        'cyclomatic-complexity finding in this file',
      ),
    );
    expect(out.toString(), isNot(contains('ignored')));
  });

  test('an invalid ignore silences nothing and is a hard finding', () async {
    write(
      'lib/a.dart',
      '// quality-ignore: parameter-count — too hard\n$_crowded\n',
    );

    expect(await run(<String>['lib/a.dart'], fatal: false), 1);
    expect(out.toString(), contains('parameter-count: lib/a.dart:2: '));
    expect(
      out.toString(),
      contains('quality-ignore: lib/a.dart:1: a reason of at least 3 words'),
    );
  });

  test('a stale ignore is reported when its rule ran', () async {
    write(
      'lib/a.dart',
      '// quality-ignore: parameter-count — $_reason\nvoid f() {}\n',
    );

    expect(await run(<String>['lib/a.dart'], fatal: false), 1);
    expect(
      out.toString().trim(),
      'quality-ignore: lib/a.dart:1: silences nothing: no parameter-count '
      'finding in this file',
    );
  });

  test(
    'a stale ignore is not reported when its rule is not selected',
    () async {
      write(
        'lib/a.dart',
        '// quality-ignore: parameter-count — $_reason\nvoid f() {}\n',
      );

      expect(
        await run(
          <String>['lib/a.dart'],
          rules: <String>['cyclomatic-complexity'],
        ),
        0,
      );
      expect(out.toString(), isEmpty);
    },
  );

  test(
    'a library ignore is not stale when a part is outside the scope',
    () async {
      write(
        'lib/a.dart',
        '// quality-ignore: dependency-fan-out — the hub wires six collaborators\n'
            "part 'b.dart';\n",
      );
      write('lib/b.dart', _hub);

      expect(
        await run(
          <String>['lib/a.dart'],
          rules: <String>['dependency-fan-out'],
        ),
        0,
        reason: '$out',
      );
      expect(out.toString(), isNot(contains('silences nothing')));
    },
  );

  test('a directive inside a string literal is not an ignore', () async {
    write(
      'lib/a.dart',
      "const String note = '// quality-ignore: parameter-count — $_reason';\n"
          '$_crowded\n',
    );

    expect(await run(<String>['lib/a.dart']), 1);
    expect(out.toString(), contains('parameter-count: lib/a.dart:2: '));
    expect(out.toString(), isNot(contains('quality-ignore:')));
    expect(out.toString(), isNot(contains('ignored')));
  });

  test('a library ignore covers findings reported in its part', () async {
    write(
      'lib/a.dart',
      '// quality-ignore: dependency-fan-out — the hub wires six collaborators\n'
          "part 'b.dart';\n",
    );
    write('lib/b.dart', _hub);

    final List<String> rules = <String>['dependency-fan-out'];
    expect(await run(<String>['lib/b.dart'], rules: rules), 0, reason: '$out');
    expect(out.toString(), '1 finding(s) ignored\n');

    out = StringBuffer();
    expect(await run(<String>[], rules: rules), 0, reason: '$out');
    expect(out.toString(), '1 finding(s) ignored\n');
  });

  test('without the library ignore the part finding is reported', () async {
    write('lib/a.dart', "part 'b.dart';\n");
    write('lib/b.dart', _hub);

    expect(
      await run(<String>['lib/b.dart'], rules: <String>['dependency-fan-out']),
      1,
    );
    expect(out.toString(), contains('dependency-fan-out: lib/b.dart:'));
  });
}

const String _hub = '''
part of 'a.dart';

class Hub {
  Hub(this.one, this.two, this.three, this.four, this.five, this.six, this.seven);
  final Alpha one;
  final Beta two;
  final Gamma three;
  final Delta four;
  final Epsilon five;
  final Zeta six;
  final Eta seven;
}
''';
