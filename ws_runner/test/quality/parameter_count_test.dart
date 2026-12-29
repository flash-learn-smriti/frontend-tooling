import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/parameter_count.dart';

void main() {
  group('parameter-count', () {
    test(
      'reports business functions and methods with more than five formals',
      () {
        const String source = '''
void tooMany(int a, int b, int c, int d, int e, {int? f}) {}
class Service {
  void run(int a, int b, int c, int d, int e, [int? f]) {}
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/service.dart': source,
        });

        checkParameterCount(context);

        expect(context.findings, hasLength(2));
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          everyElement(contains('6')),
        );
      },
    );

    test(
      'accepts exactly five parameters including optional named parameters',
      () {
        const String source = '''
void okay(int a, int b, int c, int d, {int? e}) {}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/service.dart': source,
        });

        checkParameterCount(context);

        expect(context.findings, isEmpty);
      },
    );

    test('reports non-UI methods named build', () {
      const String source = '''
class InvoiceService {
  int build(int a, int b, int c, int d, int e, int f) => 0;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/invoice_service.dart': source,
      });

      checkParameterCount(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('build'));
      expect(context.findings.single.message, contains('6'));
    });

    test('exempts Widget build methods but not other build methods', () {
      const String source = '''
class InvoiceService {
  int build(int a, int b, int c, int d, int e, int f) => 0;
}
class View {
  Widget build(int a, int b, int c, int d, int e, int f) => throw 0;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/services.dart': source,
      });

      checkParameterCount(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('InvoiceService.build'));
    });

    test('exempts constructors and UI build methods', () {
      const String source = '''
class View {
  View(int a, int b, int c, int d, int e, int f);
  Widget build(int a, int b, int c, int d, int e, int f) => throw 0;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkParameterCount(context);

      expect(context.findings, isEmpty);
    });

    test('exempts overrides', () {
      const String source = '''
class Impl {
  @override
  void execute(int a, int b, int c, int d, int e, int f) {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/impl.dart': source,
      });

      checkParameterCount(context);

      expect(context.findings, isEmpty);
    });

    test('reports only target files', () {
      const String source =
          'void run(int a, int b, int c, int d, int e, int f) {}';
      final QualityContext context = QualityContext(
        <String, String>{'lib/a.dart': source, 'lib/b.dart': source},
        targets: <String>{'lib/b.dart'},
      );

      checkParameterCount(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/b.dart');
    });
  });
}
