import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const String msg =
      'smriti/clock: raw DateTime.now()/DateTime.timestamp(); use an injected '
      'Clock (docs/guides/dependency_injection.md#Adding a dependency)';

  List<String> clockViolations(Map<String, String> sources) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      const ClockRule(),
    ]).run(sources))
      '$v',
  ];

  test(
    'flags DateTime.now( in a package lib file with its path and line (A11)',
    () {
      expect(
        clockViolations(<String, String>{
          'packages/foo/lib/a.dart':
              'void f() {\n  final t = DateTime.now();\n}\n',
        }),
        <String>['packages/foo/lib/a.dart:2 $msg'],
      );
    },
  );

  test('flags a DateTime.now tear-off and DateTime.timestamp( in an app lib file (A11)', () {
    expect(
      clockViolations(<String, String>{
        'apps/smriti/lib/b.dart':
            'final f = DateTime.now;\nfinal t = DateTime.timestamp();\n',
      }),
      <String>[
        'apps/smriti/lib/b.dart:1 $msg',
        'apps/smriti/lib/b.dart:2 $msg',
      ],
    );
  });

  test('ignores a line that starts with // (A11)', () {
    expect(
      clockViolations(<String, String>{
        'packages/foo/lib/c.dart':
            '  // DateTime.now() is banned\n// DateTime.timestamp()\n',
      }),
      isEmpty,
    );
  });

  test('applies to apps/*/lib and packages/*/lib only, not test, integration_test or tool (A11)', () {
    const ClockRule r = ClockRule();
    expect(r.id, 'smriti/clock');
    expect(r.appliesTo('apps/smriti/lib/main.dart'), isTrue);
    expect(r.appliesTo('packages/foo/lib/src/deep.dart'), isTrue);
    expect(r.appliesTo('packages/foo/test/a_test.dart'), isFalse);
    expect(r.appliesTo('apps/smriti/integration_test/flow.dart'), isFalse);
    expect(r.appliesTo('tool/ws_runner/lib/x.dart'), isFalse);
  });

  test('returns nothing when no file reads the clock (A11)', () {
    expect(
      clockViolations(<String, String>{
        'packages/foo/lib/a.dart':
            'final c = clock.now();\nclass DateTimeX {}\n',
      }),
      isEmpty,
    );
  });
}
