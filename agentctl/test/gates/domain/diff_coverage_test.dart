import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

void main() {
  group('coverageFromLcov', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    test('counts hit and missed lines, skipping lines with no lcov record', () {
      final DiffCoverage c = coverageFromLcov(
        f.ws,
        <String, Set<int>>{
          'packages/demo/lib/a.dart': <int>{1, 2, 3, 9},
        },
        <String, String>{
          'packages/demo':
              'SF:lib/a.dart\nDA:1,1\nDA:2,0\nDA:3,4\nend_of_record\n',
        },
      );
      expect(c.hit, 2);
      expect(c.executable, 3);
      expect(c.uncovered, <String, List<int>>{
        'packages/demo/lib/a.dart': <int>[2],
      });
      expect(c.failures, isEmpty);
      expect(c.percent, 66);
      expect(c.meets(66), isTrue);
      expect(c.meets(67), isFalse);
    });

    test('an lcov path is matched by its suffix under the package', () {
      final DiffCoverage c = coverageFromLcov(
        f.ws,
        <String, Set<int>>{
          'packages/demo/lib/a.dart': <int>{1},
        },
        <String, String>{
          'packages/demo':
              'SF:/work/tree/packages/demo/lib/a.dart\nDA:1,0\nend_of_record\n',
        },
      );
      expect(c.hit, 0);
      expect(c.executable, 1);
      expect(c.uncovered, <String, List<int>>{
        'packages/demo/lib/a.dart': <int>[1],
      });
    });

    test(
      'a package with failing tests counts nothing and names the failure',
      () {
        final DiffCoverage c = coverageFromLcov(
          f.ws,
          <String, Set<int>>{
            'packages/demo/lib/a.dart': <int>{1},
          },
          <String, String>{},
          failures: <String, String>{'packages/demo': 'boom'},
        );
        expect(c.failures, <String>['packages/demo: tests failed\nboom']);
        expect(c.executable, 0);
        expect(c.hit, 0);
        expect(c.uncovered, isEmpty);
        expect(c.meets(0), isFalse);
      },
    );

    test('failed packages are reported in path order', () {
      final DiffCoverage c = coverageFromLcov(
        f.ws,
        <String, Set<int>>{
          'packages/demo/lib/a.dart': <int>{1},
          'apps/smriti/lib/s.dart': <int>{1},
        },
        <String, String>{},
        failures: <String, String>{'packages/demo': 'd', 'apps/smriti': 's'},
      );
      expect(c.failures, <String>[
        'apps/smriti: tests failed\ns',
        'packages/demo: tests failed\nd',
      ]);
    });

    test('a file with no lcov record is measured from its source', () {
      final DiffCoverage c = coverageFromLcov(f.ws, <String, Set<int>>{
        'packages/demo/lib/demo.dart': <int>{1},
      }, <String, String>{});
      expect(c.executable, 1);
      expect(c.hit, 0);
      expect(c.uncovered, <String, List<int>>{
        'packages/demo/lib/demo.dart': <int>[1],
      });
    });

    test('an unmeasured file counts only its executable lines', () {
      f.write('packages/demo/lib/g.dart', 'int f() {\n  return 1;\n}\n');
      final DiffCoverage c = coverageFromLcov(f.ws, <String, Set<int>>{
        'packages/demo/lib/g.dart': <int>{1, 2, 3, 4, 5},
      }, <String, String>{});
      expect(c.executable, 2);
      expect(c.uncovered, <String, List<int>>{
        'packages/demo/lib/g.dart': <int>[1, 2],
      });
    });

    test(
      'a file without code, or one only a browser loads, is not measured',
      () {
        f
          ..write('packages/demo/lib/h.dart', 'class A {\n  int x = 1;\n}\n')
          ..write(
            'packages/demo/lib/w.dart',
            "import 'dart:js_interop';\nint f() => 1;\n",
          );
        final DiffCoverage c = coverageFromLcov(f.ws, <String, Set<int>>{
          'packages/demo/lib/h.dart': <int>{1, 2},
          'packages/demo/lib/w.dart': <int>{2},
        }, <String, String>{});
        expect(c.executable, 0);
        expect(c.uncovered, isEmpty);
        expect(c.percent, 100);
      },
    );
  });

  test('parseLcov skips a DA line that has no count', () {
    expect(
      parseLcov('SF:lib/a.dart\nDA:1,1\nDA:2\nDA:3,0\nend_of_record\n'),
      <String, Map<int, int>>{
        'lib/a.dart': <int, int>{1: 1, 3: 0},
      },
    );
  });

  test('hasCode tells bodies from declarations', () {
    expect(hasCode('abstract interface class A { void f(); }'), isFalse);
    expect(hasCode("// int f() => 1;\nconst s = 'x => y';"), isFalse);
    expect(hasCode('int f() => 1;'), isTrue);
    expect(hasCode('void f() async {}'), isTrue);
    expect(hasCode('class A { int get x { return 1; } }'), isTrue);
  });

  test('webOnly spots files only a browser can load', () {
    expect(webOnly("import 'dart:js_interop';\nvoid f() {}"), isTrue);
    expect(webOnly('import "package:web/web.dart" as web;'), isTrue);
    expect(webOnly("import 'dart:io';\nvoid f() {}"), isFalse);
    expect(webOnly("// import 'dart:js_interop';\nvoid f() {}"), isFalse);
  });
}
