import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/cyclomatic_complexity.dart';

void main() {
  group('cyclomatic complexity', () {
    test('accepts the threshold and reports complexity above ten', () {
      const String source = '''
void atLimit(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
}
void overLimit(int value) {
  if (value > 0) {}
  if (value > 1) {}
  if (value > 2) {}
  if (value > 3) {}
  if (value > 4) {}
  if (value > 5) {}
  if (value > 6) {}
  if (value > 7) {}
  if (value > 8) {}
  if (value > 9) {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/a.dart');
      expect(context.findings.single.message, contains('overLimit'));
      expect(context.findings.single.message, contains('11'));
    });

    test(
      'counts loops, ternary, short circuit, catches, and switch branches',
      () {
        const String source = '''
int paths(int x, bool a, bool b) {
  if (x > 0 && a || b) {}
  for (var i = 0; i < x; i++) {}
  while (x > 0) { x--; }
  do { x--; } while (x > 0);
  final y = x > 0 ? 1 : 0;
  try { throw StateError('x'); } on StateError { } catch (_) { }
  switch (x) { case 0: return y; case 1: return y; default: return y; }
  return y;
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/paths.dart': source,
        });
        checkCyclomaticComplexity(context);
        expect(context.findings, hasLength(1));
        expect(context.findings.single.message, contains('paths'));
        expect(context.findings.single.message, contains('> 10'));
      },
    );

    test('counts collection control-flow elements', () {
      const String source = '''
void elements(bool value) {
  final values = [if (value) 1, if (value) 2, if (value) 3, if (value) 4,
    if (value) 5, if (value) 6, if (value) 7, if (value) 8, if (value) 9,
    if (value) 10];
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/elements.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('elements'));
    });

    test('does not count simple exhaustive enum value mappings', () {
      const String source = '''
enum Mode { first, second, third }
int value(Mode mode) => switch (mode) {
  Mode.first => 1,
  Mode.second => 2,
  Mode.third => 3,
};
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/mapping.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, isEmpty);
    });

    test('nested functions do not inflate their enclosing function', () {
      const String source = '''
void outer() {
  void inner(int x) {
    if (x > 0) {}
    if (x > 1) {}
    if (x > 2) {}
    if (x > 3) {}
    if (x > 4) {}
    if (x > 5) {}
    if (x > 6) {}
    if (x > 7) {}
    if (x > 8) {}
    if (x > 9) {}
  }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/nested.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('inner'));
    });

    test('reports an anonymous closure with ten decisions', () {
      const String source = '''
void register() {
  final callback = (int value) {
    if (value > 0) {}
    if (value > 1) {}
    if (value > 2) {}
    if (value > 3) {}
    if (value > 4) {}
    if (value > 5) {}
    if (value > 6) {}
    if (value > 7) {}
    if (value > 8) {}
    if (value > 9) {}
  };
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/closure.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('<closure>'));
      expect(context.findings.single.message, contains('11'));
    });

    test('counts guarded switch cases in callable body', () {
      const String source = '''
int guarded(int value) => switch (value) {
  0 when value > -1 => 0,
  1 when value > 0 => 1,
  2 when value > 1 => 2,
  3 when value > 2 => 3,
  4 when value > 3 => 4,
  5 when value > 4 => 5,
  6 when value > 5 => 6,
  7 when value > 6 => 7,
  8 when value > 7 => 8,
  9 when value > 8 => 9,
};
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/guarded.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('guarded'));
      expect(context.findings.single.message, contains('21'));
    });

    test('counts switch expression guards at the threshold boundary', () {
      const String source = '''
int atLimit(int value) => switch (value) {
  0 when value > -1 => 0,
  1 when value > 0 => 1,
  2 when value > 1 => 2,
  3 when value > 2 => 3,
  _ => -1,
};
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/expression_boundary.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, isEmpty);
    });

    test('reports switch expression with five guarded arms and wildcard', () {
      const String source = '''
int overLimit(int value) => switch (value) {
  0 when value > -1 => 0,
  1 when value > 0 => 1,
  2 when value > 1 => 2,
  3 when value > 2 => 3,
  4 when value > 3 => 4,
  _ => -1,
};
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/expression_regression.dart': source,
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('overLimit'));
      expect(context.findings.single.message, contains('> 10'));
    });

    test('only reports target files', () {
      const String source = '''
void tooComplex(int x) {
  if (x > 0) {} if (x > 1) {} if (x > 2) {} if (x > 3) {}
  if (x > 4) {} if (x > 5) {} if (x > 6) {} if (x > 7) {}
  if (x > 8) {} if (x > 9) {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': source,
      }, targets: <String>{});
      checkCyclomaticComplexity(context);
      expect(context.findings, isEmpty);
    });

    test('names unnamed constructors', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'class A { A(int x) { ${'if (x > 0) {} ' * 10} } }',
      });
      checkCyclomaticComplexity(context);
      expect(
        context.findings.single.message,
        contains('<constructor> has cyclomatic complexity 11'),
      );
    });
    test('counts if-case guards', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart':
            'void f(Object x, bool a) { ${'if (x case int _ when a) {} ' * 5} }',
      });
      checkCyclomaticComplexity(context);
      expect(context.findings.single.message, contains('complexity 11'));
    });
    test('scores wildcard arms like default branches', () {
      final String arms = List<String>.generate(
        9,
        (int i) => '$i => f()',
      ).join(', ');
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'int g(int x) => switch (x) { $arms, _ => f() };',
      });
      checkCyclomaticComplexity(context);
      expect(context.findings, isEmpty);
    });
  });
}
