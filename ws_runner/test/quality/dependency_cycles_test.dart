import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dependency_cycles.dart';

void main() {
  group('dependency-cycles', () {
    test('reports a relative import cycle across logical libraries', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "import 'b.dart';\n",
        'lib/b.dart': "export 'a.dart';\n",
      });

      checkDependencyCycles(context);

      expect(context.findings, hasLength(2));
      expect(
        context.findings.map((QualityFinding finding) => finding.path),
        containsAll(<String>['lib/a.dart', 'lib/b.dart']),
      );
    });

    test('reports the cycle edge instead of an unrelated earlier import', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/a.dart': "import 'unrelated.dart';\nimport 'b.dart';\n",
          'lib/b.dart': "import 'a.dart';\n",
          'lib/unrelated.dart': '',
        },
        targets: <String>{'lib/a.dart'},
      );

      checkDependencyCycles(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.line, 2);
    });

    test('reports package URI cycles', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/src/a.dart': "import 'package:sample/src/b.dart';\n",
        'lib/src/b.dart': "import 'package:sample/src/a.dart';\n",
      });

      checkDependencyCycles(context);

      expect(context.findings, hasLength(2));
    });

    test('collapses parts into their owning logical library', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "import 'b.dart';\npart 'a_part.dart';\n",
        'lib/a_part.dart': "part of 'a.dart';\n",
        'lib/b.dart': "import 'a.dart';\n",
      });

      checkDependencyCycles(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.path).toSet(),
        <String>{'lib/a.dart', 'lib/b.dart'},
      );
      expect(
        context.findings.any(
          (QualityFinding finding) => finding.path == 'lib/a_part.dart',
        ),
        isFalse,
      );
    });

    test('conditional exports contribute every resolvable branch', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "export 'c.dart' if (dart.library.io) 'b.dart';\n",
        'lib/b.dart': "import 'a.dart';\n",
        'lib/c.dart': '',
      });

      checkDependencyCycles(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.path).toSet(),
        <String>{'lib/a.dart', 'lib/b.dart'},
      );
    });

    test('conditional imports contribute every resolvable branch', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "import 'b.dart' if (dart.library.io) 'c.dart';\n",
        'lib/b.dart': "import 'a.dart';\n",
        'lib/c.dart': "import 'a.dart';\n",
      });

      checkDependencyCycles(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.path).toSet(),
        <String>{'lib/a.dart', 'lib/b.dart', 'lib/c.dart'},
      );
    });

    test('does not report acyclic or self-only dependencies', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "import 'a.dart';\nimport 'b.dart';\n",
        'lib/b.dart': '',
      });

      checkDependencyCycles(context);

      expect(context.findings, isEmpty);
    });

    test('reports only affected target libraries', () {
      final QualityContext context = QualityContext(
        <String, String>{
          'lib/a.dart': "import 'b.dart';\n",
          'lib/b.dart': "import 'a.dart';\n",
          'lib/c.dart': "import 'd.dart';\n",
          'lib/d.dart': "import 'c.dart';\n",
        },
        targets: <String>{'lib/b.dart'},
      );

      checkDependencyCycles(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/b.dart');
    });

    test('reports every member of a three-library cycle at its edge line', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "\nimport 'b.dart';\n",
        'lib/b.dart': "\n\nimport 'c.dart';\n",
        'lib/c.dart': "import 'a.dart';\n",
      });

      checkDependencyCycles(context);

      expect(
        context.findings
            .map((QualityFinding finding) => '${finding.path}:${finding.line}')
            .toSet(),
        <String>{'lib/a.dart:2', 'lib/b.dart:3', 'lib/c.dart:1'},
      );
      expect(
        context.findings.first.message,
        'Library participates in an import/export cycle',
      );
      expect(context.findings.first.rule, 'dependency-cycles');
    });

    test('does not report a library that only imports a cycle', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "import 'b.dart';\n",
        'lib/b.dart': "import 'c.dart';\n",
        'lib/c.dart': "import 'b.dart';\n",
      });

      checkDependencyCycles(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.path).toSet(),
        <String>{'lib/b.dart', 'lib/c.dart'},
      );
    });

    test('does not report diamond-shaped acyclic imports', () {
      final QualityContext context = QualityContext(<String, String>{
        'lib/a.dart': "import 'b.dart';\nimport 'c.dart';\n",
        'lib/b.dart': "import 'd.dart';\n",
        'lib/c.dart': "import 'd.dart';\n",
        'lib/d.dart': '',
      });

      checkDependencyCycles(context);

      expect(context.findings, isEmpty);
    });
  });
}
