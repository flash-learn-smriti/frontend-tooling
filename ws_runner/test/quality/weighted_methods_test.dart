import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/weighted_methods.dart';

void main() {
  group('weighted-methods', () {
    test('reports a class whose executable method complexity exceeds 50', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': 'class Service { $methods }',
      });

      checkWeightedMethods(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/service.dart');
      expect(context.findings.single.message, contains('Service'));
      expect(context.findings.single.message, contains('55'));
    });

    test('accepts weighted complexity exactly 50', () {
      final String methods = List<String>.generate(
        10,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': 'class Service { $methods }',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test(
      'aggregates private extension methods and methods declared in parts',
      () {
        final String methods = List<String>.generate(
          10,
          (int index) =>
              'void helper$index(bool a, bool b, bool c, bool d) { '
              'if (a) {} if (b) {} if (c) {} if (d) {} }',
        ).join('\n');
        final QualityContext context = QualityContext(<String, String>{
          'lib/service.dart': "part 'service_part.dart';\nclass Service { void run(bool a) { if (a) {} } }",
          'lib/service_part.dart':
              '''
part of 'service.dart';
extension _ServiceHelpers on Service { $methods }
''',
        });

        checkWeightedMethods(context);

        expect(context.findings, hasLength(1));
        expect(context.findings.single.path, 'lib/service.dart');
        expect(context.findings.single.message, contains('Service'));
        expect(context.findings.single.message, contains('52'));
      },
    );

    test('does not count prefixed extension methods against a local class', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void helper$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join(' ');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart':
            '''
import 'helpers.dart' as p;
class Service { void run(bool a) { if (a) {} } }
extension _Helpers on p.Service { $methods }
''',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('does not count constructors, fields, or nested local functions', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': '''
class Service {
  Service(bool a, bool b, bool c, bool d) : value = a && b && c && d;
  final bool value;
  void run() {
    void local(bool a, bool b, bool c, bool d) {
      if (a) {} if (b) {} if (c) {} if (d) {}
    }
  }
}
''',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('excludes UI and model classes', () {
      final String methods = List<String>.generate(
        12,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/ui.dart':
            'class ServiceView { Widget build() => throw 0; $methods }',
        'lib/models.dart': '@freezed class ServiceModel { $methods }',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('does not count private extensions on excluded classes', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/models.dart':
            '''
@freezed
class ServiceModel {}
extension _ServiceModelHelpers on ServiceModel { $methods }
''',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('ignores a private extension when its class is not declared locally', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': "part 'service_part.dart';\nclass Service {}",
        'lib/service_part.dart':
            "part of 'service.dart'; extension _MissingHelpers on Missing { $methods }",
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test(
      'does not report an eligible class from an unrelated targeted part',
      () {
        final String methods = List<String>.generate(
          11,
          (int index) =>
              'void method$index(bool a, bool b, bool c, bool d) { '
              'if (a) {} if (b) {} if (c) {} if (d) {} }',
        ).join('\n');
        final QualityContext context = QualityContext(
          <String, String>{
            'lib/service.dart':
                "part 'service_part.dart'; part 'other_part.dart';",
            'lib/service_part.dart':
                "part of 'service.dart'; class Service { $methods }",
            'lib/other_part.dart': "part of 'service.dart'; class Other {}",
          },
          targets: <String>{'lib/other_part.dart'},
        );

        checkWeightedMethods(context);

        expect(context.findings, isEmpty);
      },
    );

    test('reports only the targeted part when its owner is not targeted', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/service.dart': "part 'service_part.dart';\nclass Service {}",
          'lib/service_part.dart':
              "part of 'service.dart'; extension _Service on Service { $methods }",
        },
        targets: <String>{'lib/service_part.dart'},
      );

      checkWeightedMethods(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/service_part.dart');
    });

    test('counts unnamed extensions as library-private', () {
      final String methods = List<String>.generate(
        13,
        (int i) => 'void m$i(bool a) { if (a) {} if (a) {} if (a) {} }',
      ).join();
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'class A {} extension on A { $methods }',
      });
      checkWeightedMethods(context);
      expect(context.findings.single.message, contains('complexity 52'));
    });

    test('reports weighted complexity 51 just above the limit', () {
      final String methods = List<String>.generate(
        10,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': 'class Service { $methods void plain() {} }',
      });

      checkWeightedMethods(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'Service has weighted method complexity 51 (> 50)',
      );
    });

    test('does not count abstract methods', () {
      final String methods = List<String>.generate(
        60,
        (int index) => 'void method$index(bool a, bool b, bool c, bool d);',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': 'abstract class Service {\n$methods\n}',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('excludes classes named Widget, Page or Screen', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/widget.dart': 'class ServiceWidget { $methods }',
        'lib/page.dart': 'class ServicePage { $methods }',
        'lib/screen.dart': 'class ServiceScreen { $methods }',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('does not exclude a class whose name only contains View', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/preview.dart': 'class Preview { $methods }',
      });

      checkWeightedMethods(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'Preview has weighted method complexity 55 (> 50)',
      );
    });

    test('reports classes in declaration order with first-method lines', () {
      final String alphaMethods = List<String>.generate(
        11,
        (int index) =>
            'void a$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final String betaMethods = List<String>.generate(
        11,
        (int index) =>
            'void b$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/two.dart':
            'class Alpha {\n$alphaMethods\n}\n'
            'class Beta {\n$betaMethods\n}\n',
      });

      checkWeightedMethods(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        <String>[
          'Alpha has weighted method complexity 55 (> 50)',
          'Beta has weighted method complexity 55 (> 50)',
        ],
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.line),
        <int>[2, 15],
      );
    });

    test('ignores public named extensions on a local class', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void helper$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart':
            'class Service { void run(bool a) { if (a) {} } }\n'
            'extension Helpers on Service { $methods }',
      });

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });

    test('reports nothing when no file is targeted', () {
      final String methods = List<String>.generate(
        11,
        (int index) =>
            'void method$index(bool a, bool b, bool c, bool d) { '
            'if (a) {} if (b) {} if (c) {} if (d) {} }',
      ).join('\n');
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': 'class Service { $methods }',
      }, targets: <String>{});

      checkWeightedMethods(context);

      expect(context.findings, isEmpty);
    });
  });
}
