import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

void main() {
  setUpAll(kFixtureHost.applyLayout);
  const String flutterPubspec =
      'name: core\ndependencies:\n  flutter:\n    sdk: flutter\n';
  List<String> run(Map<String, String> s) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      PureEntryRule(config: fixtureLint.pureEntry),
    ]).run(s))
      '${v.path}:${v.line} ${v.message}',
  ];

  test('flags the import where a pure entry crosses into Flutter', () {
    expect(
      run(<String, String>{
        'packages/core/pubspec.yaml': flutterPubspec,
        'packages/core/lib/pure.dart': "export 'src/a.dart';\n",
        'packages/core/lib/src/a.dart': "import 'package:core/core.dart';\n",
        'packages/core/lib/core.dart':
            "import 'package:flutter/widgets.dart';\n",
      }),
      <String>[
        'packages/core/lib/src/a.dart:1 pure Dart reaches Flutter: package:core/core.dart → package:flutter/widgets.dart; import a pure library instead',
      ],
    );
  });

  test('flags a tool package importing a Flutter-only member', () {
    expect(
      run(<String, String>{
        'packages/fuzz/pubspec.yaml': flutterPubspec,
        'packages/fuzz/lib/fuzz.dart': '',
        'tool/t/test/a_test.dart': "import 'package:fuzz/fuzz.dart';\n",
      }),
      <Matcher>[contains('(Flutter-only `fuzz`)')],
    );
  });

  test('passes pure chains and leaves Flutter code alone', () {
    expect(
      run(<String, String>{
        'packages/core/pubspec.yaml': flutterPubspec,
        'packages/core/lib/pure.dart': "import 'src/a.dart';\n",
        'packages/core/lib/src/a.dart': "import 'dart:async';\n",
        'packages/core/lib/core.dart':
            "import 'package:flutter/widgets.dart';\n",
        'tool/t/lib/t.dart': "import 'package:path/path.dart';\n",
      }),
      isEmpty,
    );
  });

  test('reports a multi-line import at the line of its directive', () {
    expect(
      run(<String, String>{
        'packages/core/pubspec.yaml': flutterPubspec,
        'tool/t/lib/t.dart': "// header\n\nimport\n  'package:flutter/widgets.dart'\n  show Widget;\n",
      }),
      <String>[
        'tool/t/lib/t.dart:3 pure Dart reaches Flutter: package:flutter/widgets.dart; import a pure library instead',
      ],
    );
  });

  test('follows part directives and exports', () {
    expect(
      run(<String, String>{
        'packages/core/pubspec.yaml': flutterPubspec,
        'packages/core/lib/pure.dart': "export 'src/a.dart';\n",
        'packages/core/lib/src/a.dart':
            "part 'b.dart';\nimport 'package:flutter/material.dart';\n",
      }),
      <String>[
        'packages/core/lib/pure.dart:1 pure Dart reaches Flutter: src/a.dart → package:flutter/material.dart; import a pure library instead',
      ],
    );
  });

  test('skips a directive whose uri is interpolated', () {
    expect(
      run(<String, String>{
        'tool/t/lib/t.dart': "import 'a\${1}.dart';\nimport 'dart:ui';\n",
      }),
      <String>[
        'tool/t/lib/t.dart:2 pure Dart reaches Flutter: dart:ui; import a pure library instead',
      ],
    );
  });

  test('does not follow the configurations of a conditional import', () {
    expect(
      run(<String, String>{
        'tool/t/lib/t.dart': "import 'a.dart'\n    if (dart.library.ui) 'package:flutter/widgets.dart';\n",
        'tool/t/lib/a.dart': '',
      }),
      isEmpty,
    );
  });

  test('terminates on an import cycle and reports each entry once', () {
    expect(
      run(<String, String>{
        'tool/t/lib/a.dart': "import 'b.dart';\n",
        'tool/t/lib/b.dart':
            "import 'a.dart';\nimport 'package:flutter/widgets.dart';\n",
      }),
      <String>[
        'tool/t/lib/a.dart:1 pure Dart reaches Flutter: b.dart → package:flutter/widgets.dart; import a pure library instead',
        'tool/t/lib/b.dart:2 pure Dart reaches Flutter: package:flutter/widgets.dart; import a pure library instead',
      ],
    );
  });

  test('ignores an import of a file missing from the sources', () {
    expect(
      run(<String, String>{'tool/t/lib/t.dart': "import 'gone.dart';\n"}),
      isEmpty,
    );
  });

  test('PureEntryRule() never touches the disk even with WS_BUILD_HASH set', () {
    final Directory work = Directory.systemTemp.createTempSync('pure_env');
    addTearDown(() => work.deleteSync(recursive: true));
    final String script = '${work.path}/probe.dart';
    File(script).writeAsStringSync(r"""
import 'package:ws_runner/ws_runner.dart';

void main() {
  HostLayout.apply(memberRoots: <String>['tool/']);
  final v = LintEngine(<LintRule>[PureEntryRule(config: PureEntryConfig(entryPoints: <String>[], pureRoots: <String>['tool/']))]).run(<String, String>{
    'packages/core/pubspec.yaml': 'name: core',
    'tool/t/lib/t.dart': "import 'dart:ui';\n",
  });
  print('violations:' + v.length.toString());
  print('violations:\${v.length}');
}
""");
    final ProcessResult r = Process.runSync(
      Platform.resolvedExecutable,
      <String>[
        '--packages=${Directory.current.parent.parent.path}/.dart_tool/package_config.json',
        script,
      ],
      workingDirectory: work.path,
      environment: <String, String>{'WS_BUILD_HASH': 'abc123'},
    );
    expect(r.stdout, contains('violations:1'), reason: '${r.stderr}');
    expect(Directory('${work.path}/.dart_tool').existsSync(), isFalse);
  });
}
