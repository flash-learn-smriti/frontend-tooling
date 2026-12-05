import 'package:agentctl/src/gates/domain/refactor_cases.dart';
import 'package:test/test.dart';

void main() {
  test(
    'caseNames counts test and fuzzProperty names and ignores groups (A25)',
    () {
      final Map<String, int> names = caseNames(<String, String>{
        'test/a_test.dart': '''
group('Bloc', () {
  test('emits', () {});
  testWidgets('emits', (t) async {});
});
fuzzProperty('round trips', integer(), (n) {});
''',
        'test/b_test.dart': "test('emits', () {});",
      });
      expect(names, <String, int>{'emits': 3, 'round trips': 1});
    },
  );

  test('lostCases is empty when a case moved to another file under the same '
      'name (A25)', () {
    final Map<String, int> before = caseNames(<String, String>{
      'test/a_test.dart': "test('x', () {});",
    });
    final Map<String, int> after = caseNames(<String, String>{
      'test/b_test.dart': "group('g', () { test('x', () {}); });",
    });
    expect(lostCases(before, after), isEmpty);
  });

  test('lostCases names a renamed case, ignores an added one, and names x '
      'when two x became one (A25, A26)', () {
    expect(
      lostCases(
        <String, int>{'a': 1, 'x': 2, 'z': 1},
        <String, int>{'b': 1, 'x': 1, 'z': 1, 'new': 1},
      ),
      <String>['a', 'x'],
    );
  });

  test('assertionTotal drops when a test body is emptied (A29)', () {
    final int full = assertionTotal(<String, String>{
      'test/a_test.dart': "test('x', () { expect(1, 1); expect(2, 2); });",
    });
    final int gutted = assertionTotal(<String, String>{
      'test/a_test.dart': "test('x', () {});",
    });
    expect(full, 2);
    expect(gutted, 0);
  });

  test('testsToRun picks modified tests and tests importing a changed or '
      'deleted lib file (A27)', () {
    final List<String> picked = testsToRun(
      testSources: <String, String>{
        'test/a_test.dart': "import 'package:demo/src/a.dart';",
        'test/b_test.dart': "import '../lib/src/gone.dart';",
        'test/c_test.dart': "import 'package:demo/src/other.dart';",
        'test/d_test.dart': "import 'package:other/src/a.dart';",
        'test/e_test.dart': '// import "package:demo/src/a.dart";',
        'test/_fixture.dart': "import 'package:demo/src/a.dart';",
      },
      libSources: <String, String>{
        'lib/src/a.dart': '',
        'lib/src/other.dart': "import 'a.dart';",
      },
      changedLib: <String>{'lib/src/a.dart', 'lib/src/gone.dart'},
      changedTests: <String>{'test/c_test.dart', 'test/missing_test.dart'},
      packageName: 'demo',
    );
    expect(picked, <String>[
      'test/a_test.dart',
      'test/b_test.dart',
      'test/c_test.dart',
    ]);
  });

  test('testsToRun follows lib exports so a barrel importer is picked '
      '(A27)', () {
    final List<String> picked = testsToRun(
      testSources: <String, String>{
        'test/a_test.dart': "import 'package:demo/demo.dart';",
        'test/b_test.dart': "import 'package:demo/src/mid.dart';",
        'test/c_test.dart': "import 'package:demo/src/unrelated.dart';",
      },
      libSources: <String, String>{
        'lib/demo.dart': "export 'src/mid.dart';",
        'lib/src/mid.dart': "export 'leaf.dart' show Leaf;",
        'lib/src/leaf.dart': '',
        'lib/src/unrelated.dart': "import 'leaf.dart';",
      },
      changedLib: <String>{'lib/src/leaf.dart'},
      changedTests: <String>{},
      packageName: 'demo',
    );
    expect(picked, <String>['test/a_test.dart', 'test/b_test.dart']);
  });
}
