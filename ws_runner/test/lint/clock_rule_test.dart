import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  const msg = 'raw DateTime.now()/DateTime.timestamp(); use an injected Clock';

  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('clock_rule_test');
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  void write(String rel, [String content = '']) {
    final file = File('${root.path}/$rel')..createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  test(
    'flags DateTime.now( in a package lib file with its path and line (A11)',
    () {
      expect(
        clockViolations({
          'packages/foo/lib/a.dart':
              'void f() {\n  final t = DateTime.now();\n}\n',
        }),
        ['packages/foo/lib/a.dart:2: $msg'],
      );
    },
  );

  test('flags a DateTime.now tear-off and DateTime.timestamp( in an app lib file (A11)', () {
    expect(
      clockViolations({
        'apps/smriti/lib/b.dart':
            'final f = DateTime.now;\nfinal t = DateTime.timestamp();\n',
      }),
      ['apps/smriti/lib/b.dart:1: $msg', 'apps/smriti/lib/b.dart:2: $msg'],
    );
  });

  test('ignores a line that starts with // (A11)', () {
    expect(
      clockViolations({
        'packages/foo/lib/c.dart':
            '  // DateTime.now() is banned\n// DateTime.timestamp()\n',
      }),
      isEmpty,
    );
  });

  test('readClockSources skips generated files and lib/l10n (A11)', () {
    write('packages/foo/lib/a.dart', 'a');
    write('packages/foo/lib/a.g.dart', 'x');
    write('packages/foo/lib/a.freezed.dart', 'x');
    write('packages/foo/lib/a.config.dart', 'x');
    write('packages/foo/lib/a.module.dart', 'x');
    write('packages/foo/lib/l10n/app_en.dart', 'x');
    write('packages/foo/lib/src/deep.dart', 'd');

    expect(readClockSources(root.path), {
      'packages/foo/lib/a.dart': 'a',
      'packages/foo/lib/src/deep.dart': 'd',
    });
  });

  test('readClockSources reads apps/*/lib and packages/*/lib only, skipping test and integration_test (A11)', () {
    write('apps/smriti/lib/main.dart', 'm');
    write('packages/foo/lib/a.dart', 'a');
    write('packages/foo/test/a_test.dart', 't');
    write('apps/smriti/integration_test/flow.dart', 'i');
    write('tool/ws_runner/lib/x.dart', 'x');

    expect(readClockSources(root.path), {
      'apps/smriti/lib/main.dart': 'm',
      'packages/foo/lib/a.dart': 'a',
    });
  });

  test('returns nothing when no file reads the clock (A11)', () {
    expect(
      clockViolations({
        'packages/foo/lib/a.dart':
            'final c = clock.now();\nclass DateTimeX {}\n',
      }),
      isEmpty,
    );
  });
}
