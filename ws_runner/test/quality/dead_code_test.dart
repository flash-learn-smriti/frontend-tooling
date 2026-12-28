import 'package:test/test.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dead_code.dart';

void main() {
  group('dead code reachability', () {
    test(
      'reports unused declaration groups, including mutually unused cycles',
      () {
        final QualityContext context = QualityContext(<String, String>{
          'pkg/lib/src/a.dart': '''
class Live { void used() {} }
void main() { Live().used(); }
void unusedOne() { unusedTwo(); }
void unusedTwo() { unusedOne(); }
class UnusedClass { void member() {} }
''',
        });

        checkDeadCode(context);

        final Iterable<String> messages = context.findings.map(
          (QualityFinding finding) => finding.message,
        );
        for (final String name in <String>[
          'unusedOne',
          'unusedTwo',
          'UnusedClass',
          'member',
        ]) {
          expect(messages, contains(contains(name)));
        }
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          isNot(contains(contains('declaration used'))),
        );
      },
    );

    test(
      'keeps public barrel API and traverses reachable cross-file references',
      () {
        final QualityContext context = QualityContext(<String, String>{
          'pkg/lib/pkg.dart': "export 'src/api.dart';\n",
          'pkg/lib/src/api.dart':
              "import 'helper.dart';\nvoid publicApi() { helper(); }\n",
          'pkg/lib/src/helper.dart': 'void helper() {}\nvoid orphan() {}\n',
        });

        checkDeadCode(context);

        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          contains(contains('orphan')),
        );
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          isNot(contains(contains('publicApi'))),
        );
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          isNot(contains(contains('helper'))),
        );
      },
    );

    test(
      'honors selected targets and does not report untargeted declarations',
      () {
        final QualityContext context = QualityContext(
          <String, String>{
            'pkg/lib/main.dart': 'void main() { print(1); }\n',
            'pkg/lib/a.dart': 'void selectedUnused() {}\n',
            'pkg/lib/b.dart': 'void otherUnused() {}\n',
          },
          targets: <String>{'pkg/lib/a.dart'},
        );

        checkDeadCode(context);

        expect(
          context.findings.map((QualityFinding finding) => finding.path),
          everyElement('pkg/lib/a.dart'),
        );
        expect(
          context.findings.map((QualityFinding finding) => finding.message),
          contains(contains('selectedUnused')),
        );
      },
    );

    test('exempts entrypoints, framework callbacks, registrations, generated and overrides', () {
      final QualityContext context = QualityContext(<String, String>{
        'pkg/lib/main.dart': '''
import 'package:flutter/widgets.dart';
@pragma('vm:entry-point') void entryPoint() {}
class Base { void overridden() {} }
class Child extends Base {
  @override void overridden() {}
}
class Root extends StatelessWidget {
  @override Widget build(BuildContext context) => const SizedBox();
}
void main() { Child().overridden(); }
''',
      }, evidence: <String, Object?>{});

      checkDeadCode(context);

      expect(context.findings, isEmpty);
    });

    test('does not flood a rootless package beside an active package', () {
      final QualityContext context = QualityContext(<String, String>{
        'rootless/lib/src/a.dart': '''
class Unreachable { void member() {} }
void first() {}
void second() {}
''',
        'active/lib/main.dart': '''
import 'package:flutter/widgets.dart';
void main() { active(); }
void active() {}
void unused() {}
''',
      });

      checkDeadCode(context);

      expect(
        context.findings.map((QualityFinding finding) => finding.path),
        everyElement('active/lib/main.dart'),
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.message),
        contains(contains('unused')),
      );
      expect(
        context.findings.map((QualityFinding finding) => finding.path),
        isNot(contains(startsWith('rootless/'))),
      );
    });
  });
}
