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

    test('ignores imported classes hidden by import combinators', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/hidden.dart': '''
class E {}
class D extends E {}
class C extends D {}
class B extends C {}
class A extends B {}
''',
          'lib/visible.dart': 'class A {}',
          'lib/app.dart': '''
import 'hidden.dart' hide A;
import 'visible.dart';
class Target extends A {}
''',
        },
        targets: <String>{'lib/app.dart'},
      );

      checkInheritanceDepth(context);

      expect(context.findings, isEmpty);
    });

    test('does not resolve unprefixed parents through prefixed imports', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/prefixed.dart': '''
class E {}
class D extends E {}
class C extends D {}
class B extends C {}
class A extends B {}
''',
          'lib/unprefixed.dart': 'class A {}',
          'lib/app.dart': '''
import 'prefixed.dart' as prefixed;
import 'unprefixed.dart';
class Target extends A {}
''',
        },
        targets: <String>{'lib/app.dart'},
      );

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

    test('does not relocate an untargeted class to an unrelated part', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/model.dart': '''
part 'other.dart';
class A {}
class B extends A {}
class C extends B {}
class D extends C {}
class E extends D {}
''',
          'lib/other.dart': "part of 'model.dart'; class Other {}",
        },
        targets: <String>{'lib/other.dart'},
      );

      checkInheritanceDepth(context);

      expect(context.findings, isEmpty);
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

    test('resolves parents through re-exporting barrels', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'class A {} class B extends A {} class C extends B {} class D extends C {}',
        'lib/inner.dart': "export 'a.dart'; export 'barrel.dart';",
        'lib/barrel.dart': "export 'inner.dart';",
        'lib/e.dart': "import 'barrel.dart'; class E extends D {}",
      });
      checkInheritanceDepth(context);
      expect(
        context.findings.single.message,
        contains('E has inheritance depth 4'),
      );
    });
    test('does not resolve parents hidden by an export', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': 'class A {} class B extends A {} class C extends B {} class D extends C {}',
        'lib/barrel.dart': "export 'a.dart' hide D;",
        'lib/e.dart': "import 'barrel.dart'; class E extends D {}",
      });
      checkInheritanceDepth(context);
      expect(context.findings, isEmpty);
    });

    test('reports each class past the limit with its exact depth', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/chain.dart': '''
class A {}
class B extends A {}
class C extends B {}
class D extends C {}
class E extends D {}
class F extends E {}
''',
      });

      checkInheritanceDepth(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        <String>[
          'E has inheritance depth 4 (limit 3)',
          'F has inheritance depth 5 (limit 3)',
        ],
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.line),
        <int>[5, 6],
      );
    });

    test('counts edges up to an unresolved ancestor', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/gap.dart': '''
class A extends Missing {}
class B extends A {}
class C extends B {}
class D extends C {}
class E extends D {}
''',
      });

      checkInheritanceDepth(context);

      expect(context.findings, hasLength(1));
      expect(
        context.findings.single.message,
        'E has inheritance depth 4 (limit 3)',
      );
    });
  });
}
