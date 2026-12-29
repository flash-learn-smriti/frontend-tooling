import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/duplication.dart';

void main() {
  group('duplication', () {
    test('reports cross-file clones of at least 80 normalized tokens', () {
      const String body = '''
void calculateAlpha(int inputAlpha) {
  var resultAlpha = inputAlpha;
  resultAlpha = resultAlpha + 2;
  resultAlpha = resultAlpha * 3;
  resultAlpha = resultAlpha - 4;
  resultAlpha = resultAlpha ~/ 5;
  resultAlpha = resultAlpha + 6;
  resultAlpha = resultAlpha * 7;
  resultAlpha = resultAlpha - 8;
  resultAlpha = resultAlpha ~/ 9;
  resultAlpha = resultAlpha + 10;
  resultAlpha = resultAlpha * 11;
  resultAlpha = resultAlpha - 12;
  resultAlpha = resultAlpha ~/ 13;
  resultAlpha = resultAlpha + 14;
  resultAlpha = resultAlpha * 15;
  resultAlpha = resultAlpha - 16;
  resultAlpha = resultAlpha ~/ 17;
  resultAlpha = resultAlpha + 18;
  resultAlpha = resultAlpha * 19;
  resultAlpha = resultAlpha - 20;
  resultAlpha = resultAlpha ~/ 21;
  resultAlpha = resultAlpha + 22;
  resultAlpha = resultAlpha * 23;
  resultAlpha = resultAlpha - 24;
  resultAlpha = resultAlpha ~/ 25;
  resultAlpha = resultAlpha + 26;
  resultAlpha = resultAlpha * 27;
  resultAlpha = resultAlpha - 28;
  resultAlpha = resultAlpha ~/ 29;
  resultAlpha = resultAlpha + 30;
  resultAlpha = resultAlpha * 31;
  resultAlpha = resultAlpha - 32;
  resultAlpha = resultAlpha ~/ 33;
  resultAlpha = resultAlpha + 34;
  resultAlpha = resultAlpha * 35;
  resultAlpha = resultAlpha - 36;
  resultAlpha = resultAlpha ~/ 37;
  resultAlpha = resultAlpha + 38;
  resultAlpha = resultAlpha * 39;
  resultAlpha = resultAlpha - 40;
  return;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/alpha.dart': body,
        'lib/beta.dart': body.replaceAll('Alpha', 'Beta'),
      });

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
      expect(
        context.findings.map((QualityFinding finding) => finding.path).toSet(),
        containsAll(<String>{'lib/alpha.dart', 'lib/beta.dart'}),
      );
    });

    test('ignores comments and identifier renames while finding clones', () {
      const String first = '''
void first(int source) {
  // Different comments do not make code distinct.
  var output = source;
  output = output + 1;
  output = output * 2;
  output = output - 3;
  output = output ~/ 4;
  output = output + 5;
  output = output * 6;
  output = output - 7;
  output = output ~/ 8;
  output = output + 9;
  output = output * 10;
  output = output - 11;
  output = output ~/ 12;
  output = output + 13;
  output = output * 14;
  output = output - 15;
  output = output ~/ 16;
  output = output + 17;
  output = output * 18;
  output = output - 19;
  output = output ~/ 20;
  output = output + 21;
  output = output * 22;
  output = output - 23;
  output = output ~/ 24;
  output = output + 25;
  output = output * 26;
  output = output - 27;
  output = output ~/ 28;
  output = output + 29;
  output = output * 30;
  output = output - 31;
  output = output ~/ 32;
  output = output + 33;
  output = output * 34;
  output = output - 35;
  output = output ~/ 36;
  output = output + 37;
  output = output * 38;
  output = output - 39;
  output = output ~/ 40;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/first.dart': first,
        'lib/second.dart': first
            .replaceAll('first', 'renamed')
            .replaceAll('source', 'value')
            .replaceAll('output', 'answer')
            .replaceAll('Different comments', 'Entirely unrelated comment'),
      });

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
    });

    test(
      'requires disjoint occurrences and avoids duplicate reports per run',
      () {
        const String snippet = '''
void one() { int value = 1; value += 2; value *= 3; value -= 4; }
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/one.dart': '$snippet$snippet',
          'lib/two.dart': snippet,
        });

        checkDuplication(context);
        final int firstRun = context.findings.length;
        checkDuplication(context);

        expect(firstRun, lessThanOrEqualTo(2));
        expect(context.findings.length, lessThanOrEqualTo(2));
      },
    );

    test(
      'does not flag imports and standard declaration boilerplate alone',
      () {
        final QualityContext context = QualityContext(<String, String>{
          'lib/one.dart': "import 'dart:math';\nclass One {}\n",
          'lib/two.dart': "import 'dart:math';\nclass Two {}\n",
        });

        checkDuplication(context);

        expect(context.findings, isEmpty);
      },
    );

    test('reports only a target occurrence in a workspace scan', () {
      const String repeated = '''
void shared(int value) {
  var result = value;
  result += 1; result *= 2; result -= 3; result ~/= 4;
  result += 5; result *= 6; result -= 7; result ~/= 8;
  result += 9; result *= 10; result -= 11; result ~/= 12;
  result += 13; result *= 14; result -= 15; result ~/= 16;
  result += 17; result *= 18; result -= 19; result ~/= 20;
  result += 21; result *= 22; result -= 23; result ~/= 24;
  result += 25; result *= 26; result -= 27; result ~/= 28;
  result += 29; result *= 30; result -= 31; result ~/= 32;
  result += 33; result *= 34; result -= 35; result ~/= 36;
  result += 37; result *= 38; result -= 39; result ~/= 40;
}
''';
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/a.dart': repeated,
          'lib/b.dart': repeated.replaceAll('shared', 'sharedElsewhere'),
        },
        targets: <String>{'lib/b.dart'},
      );

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
      expect(
        context.findings.map((QualityFinding finding) => finding.path),
        everyElement('lib/b.dart'),
      );
    });

    test('uses the 20-token threshold for changed-line evidence only', () {
      const String repeated = '''
void processValue(int inputValue) {
  var resultValue = inputValue;
  resultValue += 1; resultValue *= 2; resultValue -= 3; resultValue ~/= 4;
  resultValue += 5; resultValue *= 6; resultValue -= 7; resultValue ~/= 8;
  resultValue += 9; resultValue *= 10; resultValue -= 11; resultValue ~/= 12;
  resultValue += 13; resultValue *= 14; resultValue -= 15; resultValue ~/= 16;
  resultValue += 17; resultValue *= 18; resultValue -= 19; resultValue ~/= 20;
  resultValue += 21; resultValue *= 22; resultValue -= 23; resultValue ~/= 24;
  resultValue += 25; resultValue *= 26; resultValue -= 27; resultValue ~/= 28;
  resultValue += 29; resultValue *= 30; resultValue -= 31; resultValue ~/= 32;
  resultValue += 33; resultValue *= 34; resultValue -= 35; resultValue ~/= 36;
  resultValue += 37; resultValue *= 38; resultValue -= 39; resultValue ~/= 40;
}
''';
      final List<String> lines = repeated.split('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/a.dart': repeated,
          'lib/b.dart': repeated.replaceAll('processValue', 'processOther'),
        },
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/a.dart': List<int>.generate(
              lines.length,
              (int index) => index + 1,
            ),
            'lib/b.dart': List<int>.generate(
              lines.length,
              (int index) => index + 1,
            ),
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
    });

    test('uses a 20-to-79-token clone for changed-code evidence', () {
      const String repeated = '''
void transform(int input) {
  var result = input;
  result += 1;
  result *= 2;
  result -= 3;
  result += 4;
  result *= 5;
  result -= 6;
  result += 7;
  result *= 8;
}
''';
      const List<int> changed = <int>[2, 3, 4, 5, 6, 7, 8, 9, 10];
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/one.dart': repeated,
          'lib/two.dart': repeated.replaceAll('transform', 'convert'),
        },
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/one.dart': changed,
            'lib/two.dart': changed,
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
    });

    test('reports only the third target among three matching files', () {
      const String repeated = '''
void clone(int value) {
  var result = value;
  result += 1; result *= 2; result -= 3; result ~/= 4;
  result += 5; result *= 6; result -= 7; result ~/= 8;
  result += 9; result *= 10; result -= 11; result ~/= 12;
  result += 13; result *= 14; result -= 15; result ~/= 16;
  result += 17; result *= 18; result -= 19; result ~/= 20;
  result += 21; result *= 22; result -= 23; result ~/= 24;
  result += 25; result *= 26; result -= 27; result ~/= 28;
  result += 29; result *= 30; result -= 31; result ~/= 32;
  result += 33; result *= 34; result -= 35; result ~/= 36;
  result += 37; result *= 38; result -= 39; result ~/= 40;
}
''';
      final List<String> lines = repeated.split('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/first.dart': repeated,
          'lib/second.dart': repeated.replaceAll('clone', 'cloneSecond'),
          'lib/third.dart': repeated.replaceAll('clone', 'cloneThird'),
        },
        targets: <String>{'lib/third.dart'},
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/first.dart': List<int>.generate(
              lines.length,
              (int i) => i + 1,
            ),
            'lib/second.dart': List<int>.generate(
              lines.length,
              (int i) => i + 1,
            ),
            'lib/third.dart': List<int>.generate(
              lines.length,
              (int i) => i + 1,
            ),
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
      expect(
        context.findings.map((QualityFinding f) => f.path).toSet(),
        <String>{'lib/third.dart'},
      );
    });

    test('does not flag a 2.5 percent changed-token clone ratio', () {
      const String duplicate =
          'result += 1; result += 2; result += 3; result += 4; result += 5; result += 6;';
      final String source = <String>[
        'void source() {',
        '  $duplicate',
        ...List<String>.generate(39, (int i) => '  result += ${i + 7};'),
        '}',
      ].join('\n');
      final String target = <String>[
        'void target() {',
        '  $duplicate',
        ...List<String>.generate(39, (int i) => '  result += ${i + 47};'),
        '}',
      ].join('\n');
      final List<String> targetLines = target.split('\n');
      final QualityContext context = QualityContext(
        <String, String>{'lib/source.dart': source, 'lib/target.dart': target},
        targets: <String>{'lib/target.dart'},
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/target.dart': List<int>.generate(
              targetLines.length - 2,
              (int i) => i + 2,
            ),
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isEmpty);
    });

    test('counts changed comment lines in the changed-line ratio', () {
      const String repeated = '''
void stable(int value) {
  var result = value;
  result += 1; result += 2; result += 3;
  result += 4; result += 5; result += 6;
}
''';
      final List<String> lines = repeated.split('\n');
      final String target = <String>[
        ...lines.take(2),
        ...List<String>.filled(10, '  // changed comment'),
        ...lines.skip(2),
      ].join('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/source.dart': repeated,
          'lib/target.dart': target.replaceFirst('stable', 'changed'),
        },
        targets: <String>{'lib/target.dart'},
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/target.dart': List<int>.generate(12, (int i) => i + 2),
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
      expect(context.findings.single.message, contains('/12 changed lines'));
    });

    test('does not report when changed comment lines lower the ratio', () {
      const String repeated = '''
void stable(int value) {
  var result = value;
  result += 1; result += 2; result += 3;
  result += 4; result += 5; result += 6;
}
''';
      final List<String> lines = repeated.split('\n');
      final String target = <String>[
        ...lines.take(2),
        ...List<String>.filled(200, '  // changed comment'),
        ...lines.skip(2),
      ].join('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/source.dart': repeated,
          'lib/target.dart': target.replaceFirst('stable', 'changed'),
        },
        targets: <String>{'lib/target.dart'},
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/target.dart': List<int>.generate(202, (int i) => i + 2),
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isEmpty);
    });

    test('finds a changed duplicate against unchanged source', () {
      const String repeated = '''
void stable(int value) {
  var result = value;
  result += 1; result += 2; result += 3;
  result += 4; result += 5; result += 6;
}
''';
      final List<String> lines = repeated.split('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/unchanged.dart': repeated,
          'lib/changed.dart': repeated.replaceAll('stable', 'newCopy'),
        },
        targets: <String>{'lib/changed.dart'},
        evidence: <String, Object?>{
          'changedLines': <String, List<int>>{
            'lib/changed.dart': List<int>.generate(
              lines.length,
              (int i) => i + 1,
            ),
          },
        },
      );

      checkDuplication(context);

      expect(context.findings, isNotEmpty);
      expect(
        context.findings.map((QualityFinding f) => f.path).toSet(),
        <String>{'lib/changed.dart'},
      );
    });

    test('handles a doc comment attached to a function', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/documented.dart': '''
/// Documentation stays attached to this declaration.
void documented() {}
''',
      });

      expect(() => checkDuplication(context), returnsNormally);
    });

    test('runs the standard scan when changedLines evidence is invalid', () {
      final String body = <String>[
        'void clone(int value) {',
        '  var result = value;',
        ...List<String>.generate(40, (int i) => '  result += ${i + 1};'),
        '}',
      ].join('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/one.dart': body,
          'lib/two.dart': body.replaceFirst('clone', 'copy'),
        },
        evidence: <String, Object?>{
          'changedLines': <String, Object?>{
            'lib/one.dart': <Object?>['bad'],
          },
        },
      );

      checkDuplication(context);

      expect(context.missing.keys, contains('duplication'));
      expect(context.findings, isNotEmpty);
    });

    test('handles malformed changedLines evidence as unavailable, not an exception', () {
      final QualityContext context = QualityContext(
        <String, String>{},
        evidence: <String, Object?>{'changedLines': 'invalid'},
      );

      expect(() => checkDuplication(context), returnsNormally);
      expect(context.missing.keys, contains('duplication'));
    });

    test('ignores changed lines of files outside the scanned sources', () {
      final QualityContext context = QualityContext(
        <String, String>{'lib/a.dart': 'void f() {}'},
        evidence: <String, Object?>{
          'changedLines': <String, Object?>{
            'test/a_test.dart': <int>[1],
            'lib/a.dart': <int>[1],
          },
        },
      );
      checkDuplication(context);
      expect(context.missing, isEmpty);
    });
  });
}
