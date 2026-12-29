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
  });
}
