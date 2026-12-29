import 'package:test/test.dart';
import 'package:ws_runner/src/quality/cognitive_complexity.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  group('cognitive complexity', () {
    test('reports a function above 15 with its actual score', () {
      const String source = '''void tooComplex(bool a, bool b, bool c, bool d) {
  if (a) { if (b) { if (c) { if (d) {} } } }
  if (a) { if (b) { if (c) { if (d) {} } } }
  if (a) { if (b) { if (c) { if (d) {} } } }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });

      checkCognitiveComplexity(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/a.dart');
      expect(context.findings.single.line, 1);
      expect(context.findings.single.message, contains('tooComplex'));
      expect(context.findings.single.message, contains('> 15'));
    });

    test('does not report complexity at the limit', () {
      const String source =
          '''void atLimit(bool a, bool b, bool c, bool d, bool e) {
  if (a) { if (b) { if (c) { if (d) { if (e) {} } } } }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });

      checkCognitiveComplexity(context);

      expect(context.findings, isEmpty);
    });

    test('counts else-if linearly, logical sequences, switch once, catch, ternary, and loops', () {
      const String source =
          '''void structural(bool a, bool b, bool c, int value, Object error) {
  if (a) {} else if (b) {} else if (c) {}
  if (a && b && c || a) {}
  switch (value) { case 0: break; case 1: break; default: break; }
  try {} on StateError catch (_) {}
  final result = a ? (b ? 1 : 2) : 3;
  while (a) { for (var i = 0; i < 1; i++) { do {} while (b); } }
  print(result);
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });

      checkCognitiveComplexity(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('structural'));
      expect(context.findings.single.message, contains('> 15'));
    });

    test('scores collection else-if elements linearly', () {
      const String source = '''void elements(bool a, bool b, bool c) {
  final values = [if (a) 1 else if (b) 2 else if (c) 3 else 4];
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/elements.dart': source,
      });
      expect(
        cognitiveComplexity(context.functions('lib/elements.dart').single),
        4,
      );
    });

    test('counts collection if elements', () {
      const String source = '''void elements(bool value) {
  final values = [if (value) 1, if (value) 2];
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/elements.dart': source,
      });
      expect(
        cognitiveComplexity(context.functions('lib/elements.dart').single),
        2,
      );
    });

    test('scores six nested ternary pairs as 18', () {
      const String source =
          '''int score(bool a, bool b, bool c, bool d, bool e, bool f) {
  return (a ? (b ? 1 : 2) : 3)
      + (c ? (d ? 4 : 5) : 6)
      + (e ? (f ? 7 : 8) : 9)
      + (a ? (c ? 10 : 11) : 12)
      + (b ? (d ? 13 : 14) : 15)
      + (c ? (e ? 16 : 17) : 18);
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });

      expect(cognitiveComplexity(context.functions('lib/a.dart').single), 18);
    });

    test('counts each changed logical operator sequence', () {
      const String source =
          '''void mixed(bool a, bool b, bool c) { if (a && b || c) {} }
void sameAnd(bool a, bool b, bool c) { if (a && b && c) {} }
void sameOr(bool a, bool b, bool c) { if (a || b || c) {} }
void changedTwice(bool a, bool b, bool c, bool d) { if (a && b || c && d) {} }
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });

      expect(
        context.functions('lib/a.dart').map(cognitiveComplexity).toList(),
        <int>[3, 2, 2, 4],
      );
    });

    test('includes nesting from catch clauses and conditional expressions', () {
      const String source = '''void score(bool a, bool b, Object error) {
  try {
    if (a) {
      try {} on StateError catch (_) {
        final value = b ? 1 : 2;
      }
    }
  } catch (_) {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });

      expect(cognitiveComplexity(context.functions('lib/a.dart').single), 7);
    });

    test('isolates nested functions and only reports targeted paths', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/ignored.dart': '''
void outer() {
  void nested(bool a, bool b, bool c, bool d) {
    if (a) { if (b) { if (c) { if (d) {} } } }
    if (a) { if (b) { if (c) { if (d) {} } } }
    if (a) { if (b) { if (c) { if (d) {} } } }
  }
}
''',
          'lib/target.dart': 'void simple() {}',
        },
        targets: <String>{'lib/target.dart'},
      );

      checkCognitiveComplexity(context);

      expect(context.findings, isEmpty);
    });

    test('counts logical operators in if-case guards', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart':
            'void f(Object x, bool a, bool b) { ${'if (x case int _ when a && b) {} ' * 8} }',
      });
      checkCognitiveComplexity(context);
      expect(context.findings.single.message, contains('complexity 16'));
    });
  });
}
