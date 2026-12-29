import 'package:test/test.dart';
import 'package:ws_runner/src/quality/cohesion.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  group('cohesion', () {
    test('reports two disconnected groups among five instance methods', () {
      const String source = '''
class Service {
  int first = 0;
  int second = 0;
  int third = 0;
  int fourth = 0;
  int fifth = 0;
  void setFirst() { first++; }
  void getFirst() { first++; }
  void setSecond() { second++; }
  void getSecond() { second++; }
  void setThird() { second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/service.dart');
      expect(context.findings.single.message, contains('Service'));
      expect(context.findings.single.message, contains('2'));
    });

    test('does not report a connected class at the minimum method count', () {
      const String source = '''
class Service {
  int value = 0;
  void one() { value++; }
  void two() { value++; }
  void three() { two(); }
  void four() { three(); }
  void five() { one(); }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('ignores classes below five instance methods and static methods', () {
      const String source = '''
class Service {
  void one() {}
  void two() {}
  void three() {}
  void four() {}
  static void extra() {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('links calls and fields across private extensions in parts', () {
      const String owner = '''
library service;
part 'service_part.dart';
class Service {
  int value = 0;
  void one() { value++; }
  void two() { one(); }
  void three() { _extra(); }
  void four() { value++; }
  void five() { value++; }
}
''';
      const String part = '''
part of 'service.dart';
extension _ServiceExtra on Service {
  void _extra() { value++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': owner,
        'lib/service_part.dart': part,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('ignores stateless classes without instance fields', () {
      const String source = '''
class Stateless {
  void one() {}
  void two() {}
  void three() {}
  void four() {}
  void five() {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/stateless.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('ignores StatefulWidget subclasses with disconnected fields', () {
      const String source = '''
class ExampleStatefulWidget extends StatefulWidget {
  int first = 0;
  int second = 0;
  int third = 0;
  int fourth = 0;
  int fifth = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/widgets.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('does not count methods from extensions on another service type', () {
      const String source = '''
class Service {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
}
class Other {}
extension _OtherService on Other {
  void five() {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test(
      'counts only matching private extensions on unprefixed named types',
      () {
        const String source = '''
class ExampleWidget extends StatelessWidget {
  void one() {}
  void two() {}
  void three() {}
  void four() {}
  void five() {}
}
class ExampleState extends State<ExampleWidget> {
  void one() {}
  void two() {}
  void three() {}
  void four() {}
  void five() {}
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/widgets.dart': source,
        });

        checkCohesion(context);

        expect(context.findings, isEmpty);
      },
    );

    test('detects disconnected method groups across a library part', () {
      const String owner = '''
library service;
part 'service_part.dart';
class Service {
  int first = 0;
  int second = 0;
  int third = 0;
  int fourth = 0;
  int fifth = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
}
''';
      const String part = '''
part of 'service.dart';
extension on Service {
  void five() { first++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': owner,
        'lib/service_part.dart': part,
      });

      checkCohesion(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/service.dart');
      expect(context.findings.single.message, contains('Service'));
      expect(context.findings.single.message, contains('2'));
    });

    test('does not count extensions on prefixed named types', () {
      const String source = '''
import 'other.dart' as other;
class Service {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
}
extension _ServiceMethods on other.Service {
  void five() { first++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('does not count public extensions as class methods', () {
      const String source = '''
class Service {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
}
extension ServiceMethods on Service {
  void five() { first++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('does not report a class when only an unrelated part is targeted', () {
      const String owner = '''
library service;
part 'service_part.dart';
class Service {
  int first = 0;
  int second = 0;
  int third = 0;
  int fourth = 0;
  int fifth = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
''';
      const String part = '''
part of 'service.dart';
class Other {}
''';
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/service.dart': owner,
          'lib/service_part.dart': part,
        },
        targets: <String>{'lib/service_part.dart'},
      );

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test(
      'associates private extensions with only their own class across parts',
      () {
        const String owner = '''
library services;
part 'service_extensions.dart';
part 'other_extensions.dart';
class Service {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
}
class Other {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
}
''';
        const String servicePart = '''
part of 'service.dart';
extension _ServiceExtra on Service {
  void five() { first++; }
}
''';
        const String otherPart = '''
part of 'service.dart';
extension _OtherExtra on Other {
  void five() { second++; }
}
''';
        final Map<String, String> sources = <String, String>{
          'lib/service.dart': owner,
          'lib/service_extensions.dart': servicePart,
          'lib/other_extensions.dart': otherPart,
        };

        for (final (String target, String className) in <(String, String)>[
          ('lib/service_extensions.dart', 'Service'),
          ('lib/other_extensions.dart', 'Other'),
        ]) {
          final QualityContext context = QualityContext(
            sources,
            targets: <String>{target},
          );

          checkCohesion(context);

          expect(context.findings, hasLength(1), reason: target);
          expect(context.findings.single.path, target);
          expect(context.findings.single.message, contains(className));
          expect(
            context.findings.single.message,
            isNot(contains(className == 'Service' ? 'Other' : 'Service')),
          );
        }
      },
    );

    test('excludes constructors and Freezed or DTO classes', () {
      const String source = '''
class Data {
  Data();
  void one() {}
  void two() {}
  void three() {}
  void four() {}
}
@freezed
class GeneratedData {
  void one() {}
  void two() {}
  void three() {}
  void four() {}
  void five() {}
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/data.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('excludes classes annotated with the Freezed constructor', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': '@Freezed() class A { int a = 0; int b = 0; void m1() { a++; } void m2() { a++; } void m3() { b++; } void m4() { b++; } void m5() { b++; } }',
      });
      checkCohesion(context);
      expect(context.findings, isEmpty);
    });

    test('reports the exact message and line for two disconnected groups', () {
      const String source = '''
class Service {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.line, 1);
      expect(
        context.findings.single.message,
        'Class Service has 2 disconnected method groups (limit: 1)',
      );
    });

    test('counts three disconnected method groups exactly', () {
      const String source = '''
class Trio {
  int first = 0;
  int second = 0;
  int third = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { third++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/trio.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'Class Trio has 3 disconnected method groups (limit: 1)',
      );
    });

    test('does not count abstract methods toward the method minimum', () {
      const String source = '''
abstract class Service {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five();
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('treats a getter as a method that can connect groups', () {
      const String source = '''
class Service {
  int first = 0;
  int second = 0;
  int third = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { third++; }
  int get both => first + second;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'Class Service has 2 disconnected method groups (limit: 1)',
      );
    });

    test('ignores static fields when deciding whether a class has state', () {
      const String source = '''
class Counter {
  static int first = 0;
  static int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/counter.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('excludes DTO-named classes regardless of name casing', () {
      const String source = '''
class UserDTO {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
class OrderDto {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/dto.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('ignores direct Widget subclasses with disconnected fields', () {
      const String source = '''
class ExampleWidget extends Widget {
  int first = 0;
  int second = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/widget.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, isEmpty);
    });

    test('lets a same-file private extension bridge method groups', () {
      const String source = '''
class Service {
  int first = 0;
  int second = 0;
  int third = 0;
  void one() { first++; }
  void two() { first++; }
  void three() { second++; }
  void four() { second++; }
  void five() { third++; }
}
extension _ServiceBridge on Service {
  void six() { first++; second++; }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkCohesion(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'Class Service has 2 disconnected method groups (limit: 1)',
      );
    });
  });
}
