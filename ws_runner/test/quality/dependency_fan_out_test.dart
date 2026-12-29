import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dependency_fan_out.dart';

void main() {
  group('dependency fan-out', () {
    test(
      'reports a non-UI service with seven distinct injected collaborators',
      () {
        const String path = 'lib/src/service.dart';
        final QualityContext context = QualityContext(<String, String>{
          path: '''
class Service {
  Service(this.a, this.b, this.c, this.d, this.e, this.f, this.g);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
}
''',
        });
        checkDependencyFanOut(context);
        expect(context.findings, hasLength(1));
        expect(context.findings.single.path, path);
        expect(context.findings.single.message, contains('Service'));
        expect(context.findings.single.message, contains('7'));
        expect(context.findings.single.message, contains('6'));
      },
    );

    test('does not count values, models, framework fields, or repeated collaborator types', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/service.dart': '''
class Service {
  Service(this.a, this.b, this.same, this.value, this.model, this.widget);
  final Alpha a;
  final Beta b;
  final Alpha same;
  final String value;
  final User model;
  final Widget widget;
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, isEmpty);
    });

    test('counts typed method parameters as dependencies and ignores value parameters', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/use_case.dart': '''
class UseCase {
  Result call(Alpha a, Beta b, Gamma c, Delta d, Epsilon e, Zeta f, Eta g, String label) => Result();
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('UseCase'));
    });

    test('counts behavioral dependencies across a part library once', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/repo.dart': "library;\npart 'repo_impl.dart';\n",
        'lib/src/repo_impl.dart': '''
part of '../repo.dart';
class Repo {
  Repo(this.a, this.b, this.c, this.d, this.e, this.f, this.g);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/src/repo_impl.dart');
    });

    test(
      'does not count nullable and non-nullable forms as distinct types',
      () {
        final QualityContext context = QualityContext(<String, String>{
          'lib/src/service.dart': '''
class Service {
  Service(this.a, this.sameNullable);
  final Alpha a;
  final Alpha? sameNullable;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
}
''',
        });
        checkDependencyFanOut(context);
        expect(context.findings, isEmpty);
      },
    );

    test('counts generic collaborator variants as one dependency type', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/service.dart': '''
class Service {
  Service(this.alpha, this.beta, this.gamma, this.delta, this.epsilon, this.zeta, this.eta);
  final Collaborator<Alpha> alpha;
  final Collaborator<Beta> beta;
  final Gamma gamma;
  final Delta delta;
  final Epsilon epsilon;
  final Zeta zeta;
  final Eta eta;
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, isEmpty);
    });

    test('does not report six distinct collaborators', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/controller.dart': '''
class Controller {
  Controller(this.a, this.b, this.c, this.d, this.e, this.f);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, isEmpty);
    });

    test('does not report UI widgets or generated DTO and Freezed classes', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/models.dart': r'''
class Dashboard extends StatelessWidget {
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
  @override
  Widget build(BuildContext context) => Container();
}

class UserDto {
  const UserDto(this.a, this.b, this.c, this.d, this.e, this.f, this.g);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
}

@freezed
class User with _$User {
  const factory User(Alpha a, Beta b, Gamma c, Delta d, Epsilon e, Zeta f, Eta g) = _User;
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, isEmpty);
    });

    test('List<String>, MyModel, and MyDto are value types rather than seven collaborators', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/service.dart': '''
class Service {
  Service(this.names, this.model, this.dto);
  final List<String> names;
  final MyModel model;
  final MyDto dto;
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, isEmpty);
    });

    test('matches any private extension name by exact named type', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/extensions.dart': '''
class Cat {}
class Catalog {}
extension _CatalogTools on Catalog {
  Result call(Alpha a, Beta b, Gamma c, Delta d, Epsilon e, Zeta f, Eta g) => Result();
}
''',
      });
      checkDependencyFanOut(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('Catalog has'));
      expect(
        context.findings.where(
          (QualityFinding finding) => finding.message.contains('Cat has'),
        ),
        isEmpty,
      );
    });

    test(
      'does not throw or report an unselected class when another target exists',
      () {
        final QualityContext context = QualityContext(
          <String, String>{
            'lib/empty.dart': '',
            'lib/src/service.dart': '''
class Service {
  Service(this.a, this.b, this.c, this.d, this.e, this.f, this.g);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
}
''',
          },
          targets: <String>{'lib/empty.dart'},
        );
        expect(() => checkDependencyFanOut(context), returnsNormally);
        expect(context.findings, isEmpty);
      },
    );

    test(
      'does not report an unselected class from a selected empty extension',
      () {
        const String classPath = 'lib/src/service.dart';
        const String extensionPath = 'lib/src/service_extension.dart';
        final QualityContext context = QualityContext(
          <String, String>{
            classPath: '''
library;
part 'service_extension.dart';
class Service {
  Service(this.a, this.b, this.c, this.d, this.e, this.f, this.g);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
}
''',
            extensionPath: '''
part of '../service.dart';
extension _Empty on Service {}
''',
          },
          targets: <String>{extensionPath},
        );
        checkDependencyFanOut(context);
        expect(context.findings, isEmpty);
      },
    );

    test(
      'does not associate a prefixed external extension with a local class',
      () {
        const String path = 'lib/src/catalog.dart';
        final QualityContext context = QualityContext(<String, String>{
          path: '''
import 'package:external/external.dart' as external;
class Catalog {}
extension _Tools on external.Catalog {
  Result call(Alpha a, Beta b, Gamma c, Delta d, Epsilon e, Zeta f, Eta g) => Result();
}
''',
        });
        checkDependencyFanOut(context);
        expect(context.findings, isEmpty);
      },
    );

    test(
      'reports on the class when class and contributing extension are targeted',
      () {
        const String classPath = 'lib/src/service.dart';
        const String extensionPath = 'lib/src/service_extension.dart';
        final QualityContext context = QualityContext(
          <String, String>{
            classPath: '''
library;
part 'service_extension.dart';
class Service {
  Service(this.a, this.b, this.c, this.d, this.e, this.f, this.g);
  final Alpha a;
  final Beta b;
  final Gamma c;
  final Delta d;
  final Epsilon e;
  final Zeta f;
  final Eta g;
}
''',
            extensionPath: '''
part of '../service.dart';
extension _ServiceBehavior on Service {
  Result call(Theta a) => Result();
}
''',
          },
          targets: <String>{classPath, extensionPath},
        );
        checkDependencyFanOut(context);
        expect(context.findings, hasLength(1));
        expect(context.findings.single.path, classPath);
      },
    );

    test('reports on a targeted contributing extension when its class is not targeted', () {
      const String classPath = 'lib/src/service.dart';
      const String extensionPath = 'lib/src/service_extension.dart';
      final QualityContext context = QualityContext(
        <String, String>{
          classPath:
              "library;\npart 'service_extension.dart';\nclass Service {}\n",
          extensionPath: '''
part of '../service.dart';
extension _ServiceBehavior on Service {
  Result call(Alpha a, Beta b, Gamma c, Delta d, Epsilon e, Zeta f, Eta g) => Result();
}
''',
        },
        targets: <String>{extensionPath},
      );
      checkDependencyFanOut(context);
      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, extensionPath);
    });

    test('counts unnamed extensions as library-private', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'class S {} extension on S { void m(A a, B b, C c, D d, E e, F f, G g) {} }',
      });
      checkDependencyFanOut(context);
      expect(context.findings.single.message, contains('S has 7'));
    });
  });
}
