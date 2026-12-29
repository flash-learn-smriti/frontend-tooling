import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

List<LintViolation> _run(Map<String, String> sources) => LintEngine(<LintRule>[
  UnusedDependencyRule(toolOnly: fixtureLint.toolOnlyDependencies),
]).run(sources);

List<String> _at(Map<String, String> sources) => <String>[
  for (final LintViolation v in _run(sources)) '${v.path}:${v.line}',
];

String _pubspec({
  List<String> deps = const <String>[],
  List<String> dev = const <String>[],
}) {
  final StringBuffer b = StringBuffer('name: foo\nversion: 1.0.0\n')
    ..writeln('dependencies:');
  for (final String d in deps) {
    b.writeln('  $d');
  }
  b.writeln('dev_dependencies:');
  for (final String d in dev) {
    b.writeln('  $d');
  }
  return b.toString();
}

void main() {
  setUpAll(kFixtureHost.applyLayout);
  group('dependencies', () {
    test('passes when imported under lib', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'packages/foo/lib/a.dart': "import 'package:bar/bar.dart';\n",
        }),
        isEmpty,
      );
    });

    test('passes when only exported under lib', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'packages/foo/lib/a.dart': "export 'package:bar/bar.dart';\n",
        }),
        isEmpty,
      );
    });

    test('passes when imported under bin', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'packages/foo/bin/main.dart': "import 'package:bar/bar.dart';\n",
        }),
        isEmpty,
      );
    });

    test('flags an unused dependency on its pubspec line with the message', () {
      final List<LintViolation> v = _run(<String, String>{
        'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
        'packages/foo/lib/a.dart': 'void main() {}\n',
      });
      expect(v, hasLength(1));
      expect(v.single.path, 'packages/foo/pubspec.yaml');
      expect(v.single.line, 4);
      expect(
        v.single.message,
        'dependency "bar" is never imported under lib/; remove it',
      );
      expect(v.single.rule, 'smriti/unused-dependency');
    });

    test('an import only under test does not satisfy a dependency', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'packages/foo/lib/a.dart': 'void main() {}\n',
          'packages/foo/test/a_test.dart': "import 'package:bar/bar.dart';\n",
        }),
        hasLength(1),
      );
    });

    test('a prefix-sharing package name does not satisfy another', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'packages/foo/lib/a.dart': "import 'package:bar_baz/x.dart';\n",
        }),
        <String>['packages/foo/pubspec.yaml:4'],
      );
    });

    test('imports in another package do not count', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'packages/foo/lib/a.dart': 'void main() {}\n',
          'packages/other/lib/a.dart': "import 'package:bar/bar.dart';\n",
        }),
        <String>['packages/foo/pubspec.yaml:4'],
      );
    });

    test('handles map-valued dependencies', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\ndependencies:\n  bar:\n    path: ../bar\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3'],
      );
    });

    test('reports each unused dependency on its own line', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(
            deps: <String>['a: ^1.0.0', 'b: ^1.0.0', 'c: ^1.0.0'],
          ),
          'packages/foo/lib/a.dart': "import 'package:b/b.dart';\n",
        }),
        <String>['packages/foo/pubspec.yaml:4', 'packages/foo/pubspec.yaml:6'],
      );
    });
  });

  group('dev_dependencies', () {
    test('passes when imported under test', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(dev: <String>['bar: ^1.0.0']),
          'packages/foo/test/a_test.dart': "import 'package:bar/bar.dart';\n",
        }),
        isEmpty,
      );
    });

    for (final String dir in <String>[
      'integration_test',
      'test_driver',
      'tool',
      'lib',
      'bin',
    ]) {
      test('passes when imported under $dir', () {
        expect(
          _run(<String, String>{
            'packages/foo/pubspec.yaml': _pubspec(dev: <String>['bar: ^1.0.0']),
            'packages/foo/$dir/a.dart': "import 'package:bar/bar.dart';\n",
          }),
          isEmpty,
        );
      });
    }

    test('flags an unused dev dependency with the test/tool message', () {
      final List<LintViolation> v = _run(<String, String>{
        'packages/foo/pubspec.yaml': _pubspec(dev: <String>['bar: ^1.0.0']),
        'packages/foo/test/a_test.dart': 'void main() {}\n',
      });
      expect(v, hasLength(1));
      expect(v.single.path, 'packages/foo/pubspec.yaml');
      expect(v.single.line, 5);
      expect(
        v.single.message,
        'dependency "bar" is never imported under test/ or tool/; remove it',
      );
    });
  });

  group('exemptions', () {
    test('sdk flutter-family dependencies are exempt', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': '''
name: foo
dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter
  flutter_web_plugins:
    sdk: flutter
dev_dependencies:
  flutter_test:
    sdk: flutter
  integration_test:
    sdk: flutter
''',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        isEmpty,
      );
    });

    test('tool-only packages are exempt', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': _pubspec(
            deps: <String>[
              'intl: ^0.19.0',
              'cupertino_icons: ^1.0.0',
              'sqlite3_flutter_libs: ^0.5.0',
              'freezed: ^2.0.0',
            ],
            dev: <String>[
              'build_runner: ^2.0.0',
              'build_test: ^2.0.0',
              'injectable_generator: ^2.0.0',
              'json_serializable: ^6.0.0',
              'drift_dev: ^2.0.0',
              'flutter_lints: ^4.0.0',
              'lints: ^4.0.0',
              'very_good_lints: ^1.0.0',
              'custom_generator: ^1.0.0',
              'go_router_builder: ^3.0.0',
              'protoc_plugin: ^22.0.0',
              'flutter_launcher_icons: ^0.13.0',
              'flutter_native_splash: ^2.0.0',
              'msix: ^3.0.0',
            ],
          ),
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        isEmpty,
      );
    });

    test('a non-sdk flutter_test is not special-cased away when unused', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\ndev_dependencies:\n  integration_test: ^1.0.0\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3'],
      );
    });

    test('a yaml lint-allow comment above the key exempts it', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': '''
name: foo
dependencies:
  # lint-allow: smriti/unused-dependency — loaded by reflection
  bar: ^1.0.0
''',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        isEmpty,
      );
    });

    test('a lint-allow for another rule does not exempt it', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml': '''
name: foo
dependencies:
  # lint-allow: smriti/comments — reason
  bar: ^1.0.0
''',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        contains('packages/foo/pubspec.yaml:4'),
      );
    });
  });

  group('scope', () {
    test('the root pubspec.yaml is ignored', () {
      expect(
        _run(<String, String>{
          'pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
        }),
        isEmpty,
      );
    });

    test('apps and tool members are checked', () {
      expect(
        _at(<String, String>{
          'apps/smriti/pubspec.yaml': _pubspec(deps: <String>['bar: ^1.0.0']),
          'tool/ws_runner/pubspec.yaml': _pubspec(
            deps: <String>['baz: ^1.0.0'],
          ),
        }),
        <String>['apps/smriti/pubspec.yaml:4', 'tool/ws_runner/pubspec.yaml:4'],
      );
    });

    test('a pubspec without dependency sections passes', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': 'name: foo\nversion: 1.0.0\n',
        }),
        isEmpty,
      );
    });
  });

  group('import matching edge cases', () {
    List<String> at(Map<String, String> s) => _at(s);
    const String flagged = 'packages/foo/pubspec.yaml:4';
    final String pub = _pubspec(deps: <String>['foo: ^1.0.0']);

    test('an import only under a nested member path does not count', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/example/lib/a.dart': "import 'package:foo/foo.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test('an import in a nested directory under lib counts', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/src/deep/a.dart':
              "import 'package:foo/foo.dart';\n",
        }),
        isEmpty,
      );
    });

    test('a sibling package directory sharing a prefix does not count', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo2/lib/a.dart': "import 'package:foo/foo.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test('a nested member pubspec is checked against its own dir', () {
      expect(
        at(<String, String>{
          'packages/foo/example/pubspec.yaml': _pubspec(
            deps: <String>['bar: ^1.0.0'],
          ),
          'packages/foo/lib/a.dart': "import 'package:bar/bar.dart';\n",
        }),
        <String>['packages/foo/example/pubspec.yaml:4'],
      );
    });

    test('package:foo_bar/ does not count as foo', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': "import 'package:foo_bar/x.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test('package:foo without a trailing slash does not count', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': "import 'package:foo';\n",
        }),
        <String>[flagged],
      );
    });

    test('a nested package path segment is not the package name', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': "import 'package:bar/foo/x.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test('mypackage:foo/ counts as importing foo (substring semantics)', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': "var s = 'mypackage:foo/x';\n",
        }),
        isEmpty,
      );
    });

    test('an import inside a comment counts', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': "// import 'package:foo/foo.dart';\n",
        }),
        isEmpty,
      );
    });

    test('overlapping occurrences on one line all count', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': 'package:package:foo/x\n',
        }),
        isEmpty,
      );
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.dart': 'package:a/package:foo/x\n',
        }),
        isEmpty,
      );
    });

    test('a non-dart file mentioning the import does not count', () {
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': pub,
          'packages/foo/lib/a.txt': "import 'package:foo/foo.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test('a very long package name is matched like a short one', () {
      final String long = List<String>.filled(240, 'a').join();
      final String spec = _pubspec(deps: <String>['$long: ^1.0.0']);
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': spec,
          'packages/foo/lib/a.dart': "import 'package:$long/x.dart';\n",
        }),
        isEmpty,
      );
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': spec,
          'packages/foo/lib/a.dart': "import 'package:${long}b/x.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test(
      'used only in test: reported as a dependency, not as a dev dependency',
      () {
        final String spec = _pubspec(
          deps: <String>['bar: ^1.0.0'],
          dev: <String>['baz: ^1.0.0'],
        );
        expect(
          at(<String, String>{
            'packages/foo/pubspec.yaml': spec,
            'packages/foo/lib/a.dart': 'void main() {}\n',
            'packages/foo/test/a_test.dart': "import 'package:bar/bar.dart';\nimport 'package:baz/baz.dart';\n",
          }),
          <String>[flagged],
        );
      },
    );

    test('tool and test_driver count for dev dependencies only', () {
      final String spec = _pubspec(
        deps: <String>['bar: ^1.0.0'],
        dev: <String>['baz: ^1.0.0'],
      );
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': spec,
          'packages/foo/tool/a.dart': "import 'package:bar/bar.dart';\n",
          'packages/foo/test_driver/a.dart': "import 'package:baz/baz.dart';\n",
        }),
        <String>[flagged],
      );
    });

    test('violations keep section order then pubspec line order', () {
      final String spec = _pubspec(
        deps: <String>['a: ^1.0.0', 'b: ^1.0.0'],
        dev: <String>['c: ^1.0.0'],
      );
      expect(
        at(<String, String>{
          'packages/foo/pubspec.yaml': spec,
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>[
          'packages/foo/pubspec.yaml:4',
          'packages/foo/pubspec.yaml:5',
          'packages/foo/pubspec.yaml:7',
        ],
      );
    });

    test('a non-pubspec target produces nothing', () {
      expect(
        _run(<String, String>{
          'packages/foo/lib/a.dart': 'void main() {}\n',
          'packages/foo/pubspec_other.yaml': pub,
        }),
        isEmpty,
      );
    });

    test('a pubspec target reads the workspace for imports', () {
      int reads = 0;
      final List<LintViolation> v =
          LintEngine(<LintRule>[
            UnusedDependencyRule(toolOnly: fixtureLint.toolOnlyDependencies),
          ]).run(
            <String, String>{'packages/foo/pubspec.yaml': pub},
            workspace: () {
              reads++;
              return <String, String>{
                'packages/foo/lib/a.dart': "import 'package:foo/foo.dart';\n",
              };
            },
          );
      expect(v, isEmpty);
      expect(reads, 1);
    });

    test(
      'a pubspec target with the import missing from the workspace is flagged',
      () {
        final List<LintViolation> v =
            LintEngine(<LintRule>[
              UnusedDependencyRule(toolOnly: fixtureLint.toolOnlyDependencies),
            ]).run(
              <String, String>{'packages/foo/pubspec.yaml': pub},
              workspace: () => <String, String>{
                'packages/foo/lib/a.dart': 'void main() {}\n',
              },
            );
        expect(v.map((LintViolation e) => e.line), <int>[4]);
      },
    );
  });

  group('gating hooks (need LintRule.reportsOn)', () {
    final UnusedDependencyRule rule = UnusedDependencyRule(
      toolOnly: fixtureLint.toolOnlyDependencies,
    );
    final String pub = _pubspec(deps: <String>['foo: ^1.0.0']);

    test('a dart target does not read the workspace', () {
      int reads = 0;
      final List<LintViolation> v =
          LintEngine(<LintRule>[
            UnusedDependencyRule(toolOnly: fixtureLint.toolOnlyDependencies),
          ]).run(
            <String, String>{'packages/foo/lib/a.dart': 'void main() {}\n'},
            workspace: () {
              reads++;
              return <String, String>{'packages/foo/pubspec.yaml': pub};
            },
          );
      expect(v, isEmpty);
      expect(reads, 0);
    });

    test('reportsOn is true for a member pubspec.yaml', () {
      expect(rule.reportsOn('packages/foo/pubspec.yaml'), isTrue);
      expect(rule.reportsOn('apps/smriti/pubspec.yaml'), isTrue);
    });

    test('reportsOn is false for the root pubspec.yaml', () {
      expect(rule.reportsOn('pubspec.yaml'), isFalse);
    });

    test('reportsOn is false for non-pubspec files', () {
      expect(rule.reportsOn('packages/foo/lib/a.dart'), isFalse);
      expect(rule.reportsOn('packages/foo/pubspec.yml'), isFalse);
      expect(rule.reportsOn('packages/foo/pubspec.yaml.bak'), isFalse);
    });
  });

  group('section headers', () {
    test('a header with a trailing comment is scanned', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\ndependencies:  # note\n  bar: ^1.0.0\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3'],
      );
    });

    test('a CRLF pubspec is scanned', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\r\ndependencies:\r\n  bar: ^1.0.0\r\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3'],
      );
    });

    test('a blank CRLF line does not end the section', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\r\ndependencies:\r\n  bar: ^1.0.0\r\n\r\n'
              '  baz: ^1.0.0\r\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3', 'packages/foo/pubspec.yaml:5'],
      );
    });
  });

  group('section scanning', () {
    test('an empty dependencies section passes', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': 'name: foo\ndependencies:\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        isEmpty,
      );
    });

    test('a dependencies value that is not a map passes', () {
      expect(
        _run(<String, String>{
          'packages/foo/pubspec.yaml': 'name: foo\ndependencies: bar\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        isEmpty,
      );
    });

    test('a top-level key after the section ends the scan', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\ndependencies:\n  bar: ^1.0.0\n'
              'environment:\n  sdk: ^3.0.0\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3'],
      );
    });

    test('a comment at column zero does not end the section', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\ndependencies:\n# note\n  bar: ^1.0.0\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:4'],
      );
    });

    test('a blank line does not end the section', () {
      expect(
        _at(<String, String>{
          'packages/foo/pubspec.yaml':
              'name: foo\ndependencies:\n  bar: ^1.0.0\n\n  baz: ^1.0.0\n',
          'packages/foo/lib/a.dart': 'void main() {}\n',
        }),
        <String>['packages/foo/pubspec.yaml:3', 'packages/foo/pubspec.yaml:5'],
      );
    });
  });
}
