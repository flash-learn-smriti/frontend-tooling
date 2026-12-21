import 'package:test/test.dart';
import 'package:ws_runner/src/agents/map_block.dart';

const String _kPkg = 'packages/a';

Map<String, String> _files(Map<String, String> libs) => <String, String>{
  'packages/a/pubspec.yaml': 'name: a\n',
  for (final MapEntry<String, String> e in libs.entries)
    'packages/a/lib/src/${e.key}': e.value,
};

void main() {
  group('mapLines', () {
    test('lists each file under its directory with TODO descriptions', () {
      final Map<String, String> files = _files(<String, String>{
        'b.dart': 'class B {}\n',
        'theme/a.dart': 'class A {}\n',
      });

      expect(
        mapLines(_kPkg, files, <String>[]),
        equals(<String>[
          '- `src/`',
          '  - `b.dart` — TODO describe',
          '- `src/theme/`',
          '  - `a.dart` — TODO describe',
        ]),
      );
    });

    test('keeps an existing description per directory and file', () {
      final Map<String, String> files = _files(<String, String>{
        'a.dart': 'class A {}\n',
        'theme/a.dart': 'class ThemeA {}\n',
      });
      final List<String> previous = <String>[
        '- `src/`',
        '  - `a.dart` — Root description',
        '- `src/theme/`',
        '  - `a.dart` — Theme description',
      ];

      expect(
        mapLines(_kPkg, files, previous),
        equals(<String>[
          '- `src/`',
          '  - `a.dart` — Root description',
          '- `src/theme/`',
          '  - `a.dart` — Theme description',
        ]),
      );
    });

    test('drops the line of a file that no longer exists', () {
      final Map<String, String> files = _files(<String, String>{
        'a.dart': 'class A {}\n',
      });
      final List<String> previous = <String>[
        '- `src/`',
        '  - `a.dart` — Kept',
        '  - `gone.dart` — Removed',
      ];

      expect(
        mapLines(_kPkg, files, previous),
        equals(<String>['- `src/`', '  - `a.dart` — Kept']),
      );
    });

    test('excludes generated files and files outside lib/src', () {
      final Map<String, String> files = <String, String>{
        'packages/a/pubspec.yaml': 'name: a\n',
        'packages/a/lib/src/z.dart': 'class Z {}\n',
        'packages/a/lib/src/x.g.dart': 'class X {}\n',
        'packages/a/lib/src/y.freezed.dart': 'class Y {}\n',
        'packages/a/lib/a.dart': "export 'src/z.dart';\n",
        'packages/a/test/q_test.dart': 'void main() {}\n',
      };

      expect(
        mapLines(_kPkg, files, <String>[]),
        equals(<String>['- `src/`', '  - `z.dart` — TODO describe']),
      );
    });

    test('running on its own output yields the same lines', () {
      final Map<String, String> files = _files(<String, String>{
        'b.dart': 'class B {}\n',
        'theme/a.dart': 'class A {}\n',
      });
      final List<String> first = mapLines(_kPkg, files, <String>[]);

      expect(mapLines(_kPkg, files, first), equals(first));
    });
  });
}
