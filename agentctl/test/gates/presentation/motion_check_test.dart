import 'dart:io';

import 'package:agentctl/src/gates/presentation/motion_check.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late Workspace ws;

  List<String> flagged(Map<String, String> files) {
    for (final MapEntry<String, String> e in files.entries) {
      File('${dir.path}/${e.key}')
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(e.value);
    }
    return motionCheck(ws);
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('motion_check_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
  });

  tearDown(() => dir.deleteSync(recursive: true));

  const String ungated = 'Widget build(c) => AnimatedOpacity(opacity: 1);\n';

  test('flags a lib file that uses an animation API with no gate (A14)', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/x.dart': ungated,
        'packages/a/lib/y.dart': 'f(c) => showDialog(context: c);\n',
        'packages/a/lib/z.dart': 'w() => CircularProgressIndicator();\n',
        'packages/a/lib/t.dart': 'w() => TweenAnimationBuilder();\n',
        'apps/smriti/lib/r.dart': 'void f() => c.repeat();\n',
      }),
      equals(<String>[
        'apps/smriti/lib/r.dart',
        'packages/a/lib/t.dart',
        'packages/a/lib/x.dart',
        'packages/a/lib/y.dart',
        'packages/a/lib/z.dart',
      ]),
    );
  });

  test('passes a file that gates with a recognised helper (A14)', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/a.dart': '${ungated}d(c) => context.motion(d);\n',
        'packages/a/lib/b.dart': '${ungated}bool g(c) => c.reduceMotion;\n',
        'packages/a/lib/c.dart': '${ungated}s(c) => c.routeAnimationStyle;\n',
        'packages/a/lib/d.dart':
            '${ungated}b(c) => MediaQuery.disableAnimationsOf(c);\n',
      }),
      isEmpty,
    );
  });

  test('ignores test, generated and dev-only files', () {
    expect(
      flagged(<String, String>{
        'packages/a/test/x_test.dart': ungated,
        'packages/a/lib/x.g.dart': ungated,
        'packages/a/lib/x.freezed.dart': ungated,
        'packages/a/lib/x.config.dart': ungated,
        'apps/smriti/lib/dev/x.dart': ungated,
      }),
      isEmpty,
    );
  });

  test(
    'ignores animation APIs named only in comments, and AnimatedBuilder',
    () {
      expect(
        flagged(<String, String>{
          'packages/a/lib/a.dart': '// AnimatedOpacity(\n/* showDialog( */\n',
          'packages/a/lib/b.dart': 'w() => AnimatedBuilder(animation: a);\n',
        }),
        isEmpty,
      );
    },
  );

  test("checks a part file together with its library's gates", () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/lib.dart':
            "part 'lib_part.dart';\nd(c) => context.motion(d);\n",
        'packages/a/lib/lib_part.dart': "part of 'lib.dart';\n$ungated",
        'packages/a/lib/o.dart': "part 'o_part.dart';\n",
        'packages/a/lib/o_part.dart': "part of 'o.dart';\n$ungated",
      }),
      equals(<String>['packages/a/lib/o.dart']),
    );
  });

  test('a motion-check comment exempts a file', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/x.dart': '// motion-check: timer\n$ungated',
      }),
      isEmpty,
    );
  });

  test('a motion-check comment after code does not exempt a file', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/x.dart': 'int a = 1; // motion-check: timer\n$ungated',
      }),
      equals(<String>['packages/a/lib/x.dart']),
    );
  });

  test('a gate named only in a comment does not count as a gate', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/c.dart': '// context.motion(d)\n$ungated',
      }),
      equals(<String>['packages/a/lib/c.dart']),
    );
  });

  test('an orphan part file is judged on its own, and a gate in it passes', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/orphan.dart': "part of 'missing.dart';\n$ungated",
        'packages/a/lib/gated.dart':
            "part of 'missing.dart';\n${ungated}d(c) => context.motion(d);\n",
      }),
      equals(<String>['packages/a/lib/orphan.dart']),
    );
  });

  test('only .dart files under a lib directory are checked, recursively', () {
    expect(
      flagged(<String, String>{
        'packages/a/lib/notes.md': ungated,
        'packages/a/tool/x.dart': ungated,
        'packages/loose.dart': ungated,
        'packages/a/lib/src/deep/x.dart': ungated,
      }),
      equals(<String>['packages/a/lib/src/deep/x.dart']),
    );
  });
}
