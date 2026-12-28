import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/inheritance_depth.dart';

void main() {
  group('inheritance-depth', () {
    test('reports application class beyond three extends edges', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/models.dart': '''
class A {}
class B extends A {}
class C extends B {}
class D extends C {}
class E extends D {}
''',
      });

      checkInheritanceDepth(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('E'));
      expect(context.findings.single.message, contains('4'));
    });

    test('accepts the three-edge boundary and ignores framework ancestry', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/types.dart': '''
class A {}
class B extends A {}
class C extends B {}
class D extends C {}
class View extends StatelessWidget {}
''',
      });

      checkInheritanceDepth(context);

      expect(context.findings, isEmpty);
    });

    test('resolves imported parents across packages', () {
      final QualityContext context = QualityContext(<String, String>{
        'packages/base/lib/base.dart': '''class A {}
class B extends A {}
class C extends B {}
''',
        'packages/app/lib/app.dart': '''
import 'package:base/base.dart';
class D extends C {}
class E extends D {}
''',
      });

      checkInheritanceDepth(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'packages/app/lib/app.dart');
      expect(context.findings.single.message, contains('E'));
    });

    test('follows parts and reports in target part when owner is not targeted', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/model.dart': "library model; part 'model_part.dart'; class A {} class B extends A {} class C extends B {}",
          'lib/model_part.dart':
              "part of 'model.dart'; class D extends C {} class E extends D {}",
        },
        targets: <String>{'lib/model_part.dart'},
      );

      checkInheritanceDepth(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/model_part.dart');
    });

    test('does not recurse forever on cyclic class declarations', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/cycle.dart': '''
class A extends B {}
class B extends A {}
class C extends B {}
class D extends C {}
class E extends D {}
''',
      });

      checkInheritanceDepth(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('E'));
    });

    test('ignores mixins and implements edges', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/types.dart': '''
class A {}
class B extends A {}
class C extends B {}
class D extends C {}
class M {}
class E extends D with M implements M {}
''',
      });

      checkInheritanceDepth(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('E'));
    });
  });
}
