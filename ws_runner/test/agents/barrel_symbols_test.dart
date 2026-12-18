import 'package:test/test.dart';
import 'package:ws_runner/src/agents/barrel_symbols.dart';

const String _kPkg = 'packages/a';

const String _kDeclarations = '''
class B {}
class A {}
class _P {}
enum E { one }
mixin M {}
typedef T = void Function();
extension Ext on int {}
void f() {}
const int c = 1;
''';

Map<String, String> _files({
  String lib = '',
  Map<String, String> extra = const <String, String>{},
}) => <String, String>{
  'packages/a/pubspec.yaml': 'name: a\n',
  'packages/a/lib/a.dart': lib,
  ...extra,
};

List<String> _barrel(Map<String, String> files) => barrelLines(_kPkg, files);

void main() {
  group('barrelLines', () {
    test('lists every public top-level declaration of an exported file', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart';\n",
        extra: <String, String>{'packages/a/lib/src/x.dart': _kDeclarations},
      );

      expect(
        _barrel(files),
        equals(<String>[
          '- `lib/a.dart`: `A`, `B`, `E`, `Ext`, `M`, `T`, `c`, `f`',
        ]),
      );
    });

    test('show keeps only the named symbols', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart' show A;\n",
        extra: <String, String>{'packages/a/lib/src/x.dart': _kDeclarations},
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `A`']));
    });

    test('hide drops the named symbols', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart' hide A, c, f, E, M, T, Ext;\n",
        extra: <String, String>{'packages/a/lib/src/x.dart': _kDeclarations},
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `B`']));
    });

    test('follows transitive exports', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart';\n",
        extra: <String, String>{
          'packages/a/lib/src/x.dart': "export 'y.dart';\nclass X {}\n",
          'packages/a/lib/src/y.dart': 'class Y {}\n',
        },
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `X`, `Y`']));
    });

    test('terminates on an export cycle', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart';\n",
        extra: <String, String>{
          'packages/a/lib/src/x.dart': "export 'y.dart';\nclass X {}\n",
          'packages/a/lib/src/y.dart': "export 'x.dart';\nclass Y {}\n",
        },
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `X`, `Y`']));
    });

    test('includes declarations from part files', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart';\n",
        extra: <String, String>{
          'packages/a/lib/src/x.dart': "part 'x_part.dart';\nclass X {}\n",
          'packages/a/lib/src/x_part.dart':
              "part of 'x.dart';\nclass Part {}\nclass _Hidden {}\n",
        },
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `Part`, `X`']));
    });

    test('leaves generated part files out of the symbols', () {
      final Map<String, String> files = _files(
        lib: "export 'src/x.dart';\n",
        extra: <String, String>{
          'packages/a/lib/src/x.dart': "part 'x.freezed.dart';\nclass X {}\n",
          'packages/a/lib/src/x.freezed.dart':
              "part of 'x.dart';\nclass \$XCopyWith {}\nclass XPatterns {}\n",
        },
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `X`']));
    });

    test('resolves an export of the own package like a relative export', () {
      final Map<String, String> files = _files(
        lib: "export 'package:a/src/x.dart';\n",
        extra: <String, String>{'packages/a/lib/src/x.dart': 'class B {}\n'},
      );

      expect(_barrel(files), equals(<String>['- `lib/a.dart`: `B`']));
    });

    test('lists a foreign package export under re-exports', () {
      final Map<String, String> files = _files(
        lib: "export 'package:kiri_check/kiri_check.dart';\nclass A {}\n",
      );

      expect(
        _barrel(files),
        equals(<String>[
          '- `lib/a.dart`: `A`; re-exports package:kiri_check/kiri_check.dart',
        ]),
      );
    });

    test('appends the show list of a foreign re-export', () {
      final Map<String, String> files = _files(
        lib:
            "export 'package:kiri_check/kiri_check.dart' show Kiri, kiri;\n"
            'class A {}\n',
      );

      expect(
        _barrel(files),
        equals(<String>[
          '- `lib/a.dart`: `A`; re-exports package:kiri_check/kiri_check.dart show Kiri, kiri',
        ]),
      );
    });

    test(
      'lists an own-package export missing from the map under re-exports',
      () {
        final Map<String, String> files = _files(
          lib: "export 'package:a/src/missing.dart';\nclass A {}\n",
        );

        expect(
          _barrel(files),
          equals(<String>[
            '- `lib/a.dart`: `A`; re-exports package:a/src/missing.dart',
          ]),
        );
      },
    );

    test('lists a generated own-package export under re-exports only', () {
      final Map<String, String> files = _files(
        lib: "export 'package:a/src/gen.g.dart';\nclass A {}\n",
        extra: <String, String>{
          'packages/a/lib/src/gen.g.dart': 'class G {}\n',
        },
      );

      expect(
        _barrel(files),
        equals(<String>[
          '- `lib/a.dart`: `A`; re-exports package:a/src/gen.g.dart',
        ]),
      );
    });

    test('contributes class names of a present l10n file', () {
      final Map<String, String> files = _files(
        lib: "export 'l10n/x_localizations.dart';\n",
        extra: <String, String>{
          'packages/a/lib/l10n/x_localizations.dart':
              'abstract class XLocalizations {}\n'
              'class XLocalizationsEn extends XLocalizations {}\n',
        },
      );

      expect(
        _barrel(files),
        equals(<String>[
          '- `lib/a.dart`: `XLocalizations`, `XLocalizationsEn`',
        ]),
      );
    });

    test('emits one sorted line per public library', () {
      final Map<String, String> files = _files(
        lib: 'class A {}\n',
        extra: <String, String>{'packages/a/lib/pure.dart': 'class P {}\n'},
      );

      expect(
        _barrel(files),
        equals(<String>['- `lib/a.dart`: `A`', '- `lib/pure.dart`: `P`']),
      );
    });
  });

  group('depsLine', () {
    test('lists only dependencies that are workspace members, sorted', () {
      final Map<String, String> files = <String, String>{
        'packages/a/pubspec.yaml':
            'name: a\n'
            'dependencies:\n'
            '  c:\n'
            '    path: ../c\n'
            '  flutter:\n'
            '    sdk: flutter\n'
            '  b:\n'
            '    path: ../b\n',
        'packages/b/pubspec.yaml': 'name: b\n',
        'packages/c/pubspec.yaml': 'name: c\n',
      };

      expect(depsLine(_kPkg, files), equals('Deps: `b`, `c`.'));
    });

    test('ignores dev_dependencies even when they are workspace members', () {
      final Map<String, String> files = <String, String>{
        'packages/a/pubspec.yaml':
            'name: a\n'
            'dependencies:\n'
            '  b:\n'
            '    path: ../b\n'
            'dev_dependencies:\n'
            '  d:\n'
            '    path: ../d\n',
        'packages/b/pubspec.yaml': 'name: b\n',
        'packages/d/pubspec.yaml': 'name: d\n',
      };

      expect(depsLine(_kPkg, files), equals('Deps: `b`.'));
    });

    test('is none when no dependency is a workspace member', () {
      final Map<String, String> files = <String, String>{
        'packages/a/pubspec.yaml':
            'name: a\n'
            'dependencies:\n'
            '  flutter:\n'
            '    sdk: flutter\n',
      };

      expect(depsLine(_kPkg, files), equals('Deps: none.'));
    });
  });
}
