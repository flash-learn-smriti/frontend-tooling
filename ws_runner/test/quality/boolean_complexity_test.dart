import 'package:test/test.dart';
import 'package:ws_runner/src/quality/boolean_complexity.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  test('reports conditions with more than three logical operators', () {
    const String path = 'packages/a/lib/src/a.dart';
    final QualityContext context = QualityContext(<String, String>{
      path: '''
void f(bool a, bool b, bool c, bool d, bool e) {
  if (a && b || c && d || e) {}
  while ((a && b) || (!c && d) || e) {}
  for (; a && b || c && d || e;) {}
  assert(a && b || c && d || e);
  final value = a && b || c && d || e ? 1 : 0;
  if (a && b && c && d) {}
}
''',
    });

    checkBooleanComplexity(context);

    expect(context.findings, hasLength(5));
    expect(
      context.findings.map((QualityFinding finding) => finding.line),
      <int>[2, 3, 4, 5, 6],
    );
    expect(
      context.findings.map((QualityFinding finding) => finding.path),
      everyElement(path),
    );
  });

  test('does not count nested function operators or duplicate a condition', () {
    const String path = 'packages/a/lib/src/a.dart';
    final QualityContext context = QualityContext(<String, String>{
      path: '''
void f(bool a, bool b, bool c, bool d, bool e) {
  if (a && b && c && d && e && (() => a && b && c && d && e)()) {}
}
''',
    });

    checkBooleanComplexity(context);

    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 2);
  });

  test('reports guard conditions and ignores simple if-elements', () {
    const String path = 'packages/a/lib/src/a.dart';
    final QualityContext context = QualityContext(<String, String>{
      path: '''
void f(bool a, bool b, bool c, bool d, bool e) {
  if (a && b && c && d && e) return;
  final values = [if (a && b) 1];
}
''',
    });

    checkBooleanComplexity(context);

    expect(context.findings, hasLength(1));
    expect(context.findings.single.line, 2);
  });

  test('reports do-while and collection for-element conditions', () {
    const String path = 'packages/a/lib/src/a.dart';
    final QualityContext context = QualityContext(<String, String>{
      path: '''
void f(bool a, bool b, bool c, bool d, bool e) {
  do {} while (a && b && c && d && e);
  final values = [for (; a && b && c && d && e;) 1];
}
''',
    });

    checkBooleanComplexity(context);

    expect(context.findings, hasLength(2));
    expect(
      context.findings.map((QualityFinding finding) => finding.line),
      <int>[2, 3],
    );
  });

  test('does not report four or fewer operators and respects targets', () {
    const String target = 'packages/a/lib/src/a.dart';
    const String other = 'packages/a/lib/src/b.dart';
    final QualityContext context = QualityContext(
      <String, String>{
        target: 'void f(bool a, bool b, bool c, bool d) { if (a && b && c && d) {} }',
        other: 'void g(bool a, bool b, bool c, bool d, bool e) { if (a && b && c && d && e) {} }',
      },
      targets: <String>{target},
    );

    checkBooleanComplexity(context);

    expect(context.findings, isEmpty);
  });
}
