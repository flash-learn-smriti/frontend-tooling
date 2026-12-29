import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  group('QualityContext', () {
    test('defaults targets to every source and retains supplied evidence', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/a.dart': 'class A {}',
          'lib/b.dart': 'class B {}',
        },
        evidence: <String, Object?>{'coverage': 82},
      );

      expect(context.targets, <String>{'lib/a.dart', 'lib/b.dart'});
      expect(context.evidence, <String, Object?>{'coverage': 82});
      expect(
        context.sources.keys,
        containsAll(<String>['lib/a.dart', 'lib/b.dart']),
      );
    });

    test('parses modern Dart syntax and caches units', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': '''
sealed class Shape {}
final class Circle extends Shape {
  Circle(this.radius);
  final double radius;
}
extension type UserId(int value) {}
''',
      });

      final CompilationUnit unit = context.unit('lib/a.dart');
      expect(identical(context.unit('lib/a.dart'), unit), isTrue);
      expect(unit.declarations, hasLength(3));
    });

    test('indexes callable declarations, nested functions, and excludes empty bodies', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': '''
void top() {
  void nested() { print('nested'); }
  () { print('closure'); }();
}
void empty() {}
class C {
  C() { print('constructor'); }
  void method() { print('method'); }
}
''',
      });

      final List<AstNode> callables = context.functions('lib/a.dart').toList();
      expect(callables, hasLength(5));
      expect(callables, everyElement(isA<AstNode>()));
      expect(
        identical(
          context.functions('lib/a.dart'),
          context.functions('lib/a.dart'),
        ),
        isTrue,
      );
    });

    test(
      'resolves relative and package URIs only when their source exists',
      () {
        final QualityContext context = QualityContext(<String, String>{
          'packages/alpha/lib/src/a.dart': '',
          'packages/alpha/lib/src/b.dart': '',
          'packages/alpha/lib/public.dart': '',
          'packages/beta/lib/other.dart': '',
          'lib/root.dart': '',
        });

        expect(
          context.resolve('packages/alpha/lib/src/a.dart', 'b.dart'),
          'packages/alpha/lib/src/b.dart',
        );
        expect(
          context.resolve(
            'packages/alpha/lib/src/a.dart',
            'package:alpha/public.dart',
          ),
          'packages/alpha/lib/public.dart',
        );
        expect(
          context.resolve(
            'packages/alpha/lib/src/a.dart',
            'package:beta/other.dart',
          ),
          'packages/beta/lib/other.dart',
        );
        expect(
          context.resolve('lib/root.dart', 'package:alpha/public.dart'),
          'packages/alpha/lib/public.dart',
        );
        expect(
          context.resolve('packages/alpha/lib/src/a.dart', 'missing.dart'),
          isNull,
        );
        expect(
          context.resolve('packages/alpha/lib/src/a.dart', 'dart:async'),
          isNull,
        );
      },
    );

    test('does not resolve an external package through standalone lib in a workspace', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/same.dart': 'class RootSame {}',
        'packages/alpha/lib/owner.dart': '',
      });

      expect(
        context.resolve(
          'packages/alpha/lib/owner.dart',
          'package:external/same.dart',
        ),
        isNull,
      );
    });

    test('keeps standalone root package resolution', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/same.dart': 'class RootSame {}',
        'lib/owner.dart': '',
      });

      expect(
        context.resolve('lib/owner.dart', 'package:standalone/same.dart'),
        'lib/same.dart',
      );
    });

    test('resolves repeated package imports across a large source map', () {
      final Map<String, String> sources = <String, String>{
        'packages/alpha/lib/owner.dart': '',
        for (int index = 0; index < 200; index++)
          'packages/pkg$index/lib/file.dart': '',
      };
      final QualityContext context = QualityContext(sources);

      for (int index = 0; index < 200; index++) {
        expect(
          context.resolve(
            'packages/alpha/lib/owner.dart',
            'package:pkg$index/file.dart',
          ),
          'packages/pkg$index/lib/file.dart',
        );
      }
    });

    test('groups parts under their library owner', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "library a;\npart 'src/a_part.dart';",
        'lib/src/a_part.dart': "part of '../a.dart';",
        'lib/b.dart': 'class B {}',
      });

      expect(context.libraries, <String, List<String>>{
        'lib/a.dart': <String>['lib/a.dart', 'lib/src/a_part.dart'],
        'lib/b.dart': <String>['lib/b.dart'],
      });
    });

    test('reports only target paths with one-based source line', () {
      final QualityContext context =
          QualityContext(
              <String, String>{
                'lib/a.dart': 'class A {}\nvoid f() {}',
                'lib/b.dart': 'class B {}',
              },
              targets: <String>{'lib/a.dart'},
            )
            ..report('sample-rule', 'lib/a.dart', 11, 'problem')
            ..report('sample-rule', 'lib/b.dart', 0, 'ignored');

      final List<QualityFinding> findings = context.findings;
      expect(findings, <Matcher>[
        isA<QualityFinding>()
            .having(
              (QualityFinding finding) => finding.rule,
              'rule',
              'sample-rule',
            )
            .having(
              (QualityFinding finding) => finding.path,
              'path',
              'lib/a.dart',
            )
            .having((QualityFinding finding) => finding.line, 'line', 2)
            .having(
              (QualityFinding finding) => finding.message,
              'message',
              'problem',
            ),
      ]);
    });

    test('resolves dot segments and sibling directories inside the root', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': '',
        'lib/sub/b.dart': '',
        'other.dart': '',
      });

      expect(context.resolve('lib/a.dart', './sub/b.dart'), 'lib/sub/b.dart');
      expect(context.resolve('lib/sub/b.dart', '../a.dart'), 'lib/a.dart');
      expect(context.resolve('lib/a.dart', '../other.dart'), 'other.dart');
    });

    test('rejects relative URIs that climb above the source root', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': '',
        'top.dart': '',
      });

      expect(context.resolve('lib/a.dart', '../../top.dart'), isNull);
      expect(context.resolve('top.dart', '../top.dart'), isNull);
    });

    test('rejects package URIs without a path below the package name', () {
      final QualityContext context = QualityContext(<String, String>{
        'packages/alpha/lib/public.dart': '',
        'packages/alpha/lib/owner.dart': '',
      });

      expect(
        context.resolve('packages/alpha/lib/owner.dart', 'package:alpha'),
        isNull,
      );
    });

    test('reports unknown paths and syntax errors when parsing', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/broken.dart': 'class {',
      });

      expect(() => context.unit('lib/missing.dart'), throwsArgumentError);
      expect(
        () => context.unit('lib/broken.dart'),
        throwsA(
          isA<FormatException>().having(
            (FormatException error) => error.message,
            'message',
            startsWith('Invalid Dart syntax in lib/broken.dart: '),
          ),
        ),
      );
    });

    test('clamps report offsets to the source and skips missing sources', () {
      final QualityContext context =
          QualityContext(
              <String, String>{'lib/a.dart': 'class A {}\nvoid f() {}'},
              targets: <String>{'lib/a.dart', 'lib/ghost.dart'},
            )
            ..report('sample-rule', 'lib/a.dart', 0, 'first')
            ..report('sample-rule', 'lib/a.dart', 9999, 'late')
            ..report('sample-rule', 'lib/ghost.dart', 0, 'ghost');

      expect(
        context.findings.map((QualityFinding finding) => finding.line).toList(),
        <int>[1, 2],
      );
    });

    test('deduplicates unavailable evidence by rule', () {
      final QualityContext context = QualityContext(<String, String>{})
        ..unavailable('coverage-rule', 'coverage data missing')
        ..unavailable('coverage-rule', 'coverage data incomplete')
        ..unavailable('timing-rule', 'timings missing');

      final Map<String, String> missing = context.missing;
      expect(missing, <String, String>{
        'coverage-rule': 'coverage data missing',
        'timing-rule': 'timings missing',
      });
    });
  });
}
