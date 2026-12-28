import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/widget_complexity.dart';

void main() {
  group('widget-complexity', () {
    test('accepts construction and nesting at the limits', () {
      const String source = '''
class Screen {
  Widget build() => Container(child: Padding(child: Text('x')));
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkWidgetComplexity(context);

      expect(context.findings, isEmpty);
    });

    test('accepts exactly eight nested widget constructions', () {
      const String source = '''
class Screen {
  Widget build() => new W1(child: new W2(child: new W3(child: new W4(child:
      new W5(child: new W6(child: new W7(child: new W8())))))));
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkWidgetComplexity(context);

      expect(context.findings, isEmpty);
    });

    test(
      'reports a build method with more than eight nested widget constructions',
      () {
        const String source = '''
class Screen {
  Widget build() => new W1(child: new W2(child: new W3(child: new W4(child: new W5(child:
      new W6(child: new W7(child: new W8(child: new W9()))))))));
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/view.dart': source,
        });

        checkWidgetComplexity(context);

        expect(context.findings, hasLength(1));
        expect(context.findings.single.message, contains('build'));
      },
    );

    test('reports a builder callback with more than forty constructions', () {
      const String source = '''
Widget make() => new Builder(builder: (context) {
  return new Column(children: <Widget>[
    new Text('01'), new Text('02'), new Text('03'), new Text('04'), new Text('05'),
    new Text('06'), new Text('07'), new Text('08'), new Text('09'), new Text('10'),
    new Text('11'), new Text('12'), new Text('13'), new Text('14'), new Text('15'),
    new Text('16'), new Text('17'), new Text('18'), new Text('19'), new Text('20'),
    new Text('21'), new Text('22'), new Text('23'), new Text('24'), new Text('25'),
    new Text('26'), new Text('27'), new Text('28'), new Text('29'), new Text('30'),
    new Text('31'), new Text('32'), new Text('33'), new Text('34'), new Text('35'),
    new Text('36'), new Text('37'), new Text('38'), new Text('39'), new Text('40'),
    new Text('41'),
  ]);
});
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkWidgetComplexity(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        contains('42 widget constructions'),
      );
    });

    test('counts const, new, implicit, and named constructor forms', () {
      const String source = '''
class Screen {
  Widget build() => const Wrap(child: new Padding(child: Card.elevated()));
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkWidgetComplexity(context);

      expect(context.findings, isEmpty);
    });

    test('does not double count nested closures', () {
      const String source = '''
class Screen {
  Widget build() => Builder(builder: (context) => Container(
    child: Builder(builder: (context) => Text('x')),
  ));
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkWidgetComplexity(context);

      expect(context.findings, isEmpty);
    });

    test('reports cognitive complexity above ten in a build method', () {
      const String source = '''
class Screen {
  Widget build(int value) {
    if (value > 0) { if (value > 1) { if (value > 2) { if (value > 3) {
      if (value > 4) { if (value > 5) { if (value > 6) { if (value > 7) {
        if (value > 8) { if (value > 9) { if (value > 10) { return Text('x'); } }
      } } } } } } } } }
    return Text('x');
  }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkWidgetComplexity(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        contains('cognitive complexity 66'),
      );
    });

    test('reports only target files', () {
      const String source = '''
class Screen {
  Widget build() => new W1(child: new W2(child: new W3(child: new W4(child: new W5(child:
      new W6(child: new W7(child: new W8(child: new W9()))))))));
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/a.dart': source, 'lib/b.dart': source},
        targets: <String>{'lib/b.dart'},
      );

      checkWidgetComplexity(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/b.dart');
    });
  });
}
