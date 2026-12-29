import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

const String _kTemplate = '''# Package

Prose before.

<!-- generated:barrel -->
<!-- /generated -->

Prose between.

<!-- generated:deps -->
<!-- /generated -->

<!-- generated:map -->
<!-- /generated -->

Prose after.
''';

const String _kDesignAgents = '''# Design

Prose.

<!-- generated:barrel -->
<!-- /generated -->

<!-- generated:deps -->
<!-- /generated -->

<!-- generated:map -->
<!-- /generated -->

<!-- generated:widgets -->
<!-- /generated -->

Tail.
''';

const String _kGuide = '''# Design system

Prose.

<!-- generated:widgets -->
| `old/` | `Old` |
<!-- /generated -->

Tail.
''';

void main() {
  late Directory tmp;
  late String root;

  void write(String relative, String content) {
    File(p.join(root, relative))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  String read(String relative) =>
      File(p.join(root, relative)).readAsStringSync();

  void pkg(String name, String className, {String agents = _kTemplate}) {
    write('packages/$name/pubspec.yaml', 'name: $name\n');
    write('packages/$name/lib/$name.dart', 'class $className {}\n');
    write('packages/$name/AGENTS.md', agents);
  }

  void workspace(List<String> members) {
    write(
      'pubspec.yaml',
      'name: root\nworkspace:\n'
          '${members.map((String m) => '  - $m\n').join()}',
    );
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_agents_sync_');
    root = tmp.path;
    pkg('a', 'A');
    pkg('b', 'B');
    workspace(<String>['packages/a', 'packages/b']);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<(int, String)> sync({
    bool check = false,
    List<String> files = const <String>[],
  }) async {
    final StringBuffer out = StringBuffer();
    final int code = await runAgentsSync(
      root,
      out: out,
      check: check,
      files: files,
      host: kFixtureHost,
    );
    return (code, '$out');
  }

  test(
    'fills empty generated blocks and keeps the prose byte-identical',
    () async {
      final (int code, _) = await sync();
      expect(code, 0);
      final String text = read('packages/a/AGENTS.md');
      expect(
        text,
        startsWith(
          '# Package\n\nProse before.\n\n'
          '<!-- generated:barrel -->\n'
          '- `lib/a.dart`: `A`\n'
          '<!-- /generated -->\n\n'
          'Prose between.\n\n'
          '<!-- generated:deps -->\n'
          'Deps: none.\n'
          '<!-- /generated -->\n\n',
        ),
      );
      expect(
        text,
        endsWith(
          '<!-- generated:map -->\n'
          '<!-- /generated -->\n\n'
          'Prose after.\n',
        ),
      );
    },
  );

  test('a second run changes nothing and --check passes', () async {
    await sync();
    final String first = read('packages/a/AGENTS.md');
    final (int code, _) = await sync();
    expect(code, 0);
    expect(read('packages/a/AGENTS.md'), first);
    final (int checkCode, _) = await sync(check: true);
    expect(checkCode, 0);
  });

  test(
    'check reports a stale package without writing, the next run fills it',
    () async {
      await sync();
      write('packages/a/lib/src/new.dart', 'class New {}\n');
      write('packages/a/lib/a.dart', "export 'src/new.dart';\n\nclass A {}\n");
      final String before = read('packages/a/AGENTS.md');

      final (int checkCode, String checkOut) = await sync(check: true);
      expect(checkCode, 1);
      expect(checkOut, contains('packages/a/AGENTS.md'));
      expect(read('packages/a/AGENTS.md'), before);

      final (int code, _) = await sync();
      expect(code, 0);
      final String text = read('packages/a/AGENTS.md');
      expect(text, contains('- `lib/a.dart`: `A`, `New`'));
      expect(text, contains('- `src/`\n  - `new.dart` — TODO describe'));
    },
  );

  test(
    'an AGENTS.md without a generated:deps block fails in both modes',
    () async {
      final String missing = _kTemplate.replaceAll(
        '<!-- generated:deps -->\n<!-- /generated -->\n\n',
        '',
      );
      write('packages/a/AGENTS.md', missing);

      for (final bool check in <bool>[false, true]) {
        final (int code, String out) = await sync(check: check);
        expect(code, 1);
        expect(out, contains('packages/a/AGENTS.md'));
        expect(out, contains('generated:deps'));
      }
      expect(read('packages/a/AGENTS.md'), missing);
    },
  );

  test(
    'a generated marker without its end marker fails in both modes',
    () async {
      final String unclosed = _kTemplate.replaceFirst(
        '<!-- /generated -->\n',
        '',
      );
      write('packages/a/AGENTS.md', unclosed);

      for (final bool check in <bool>[false, true]) {
        final (int code, _) = await sync(check: check);
        expect(code, 1);
      }
      expect(read('packages/a/AGENTS.md'), unclosed);
    },
  );

  void designPackage({String agents = _kDesignAgents}) {
    workspace(<String>['packages/a', 'packages/b', 'packages/design']);
    pkg('design', 'Design', agents: agents);
    write(
      'packages/design/lib/src/widgets/dynamic/app_backdrop.dart',
      'class AppBackdrop extends StatelessWidget {}\n',
    );
    write(
      'packages/design/lib/src/widgets/dynamic/app_reduce_motion.dart',
      'class AppReduceMotion extends StatelessWidget {}\n',
    );
  }

  test('rewrites the widgets block in packages/design/AGENTS.md when packages/design is in scope', () async {
    designPackage();

    final (int code, _) = await sync();
    expect(code, 0);
    final String text = read('packages/design/AGENTS.md');
    expect(text, contains('| `dynamic/` | `AppBackdrop`, `AppReduceMotion` |'));
    expect(
      text,
      startsWith('# Design\n\nProse.\n\n<!-- generated:barrel -->\n'),
    );
    expect(
      text,
      endsWith(
        '<!-- generated:widgets -->\n'
        '| Directory | Widgets |\n'
        '| --- | --- |\n'
        '| `dynamic/` | `AppBackdrop`, `AppReduceMotion` |\n'
        '<!-- /generated -->\n\nTail.\n',
      ),
    );
  });

  test('never writes the docs design_system guide, even when it holds a widgets block', () async {
    designPackage();
    write('docs/guides/design_system.md', _kGuide);

    final (int code, String out) = await sync();
    expect(code, 0);
    expect(out, isNot(contains('docs/')));
    expect(read('docs/guides/design_system.md'), _kGuide);

    final (int checkCode, _) = await sync(check: true);
    expect(checkCode, 0);
    expect(read('docs/guides/design_system.md'), _kGuide);
  });

  test('does not create the docs design_system guide', () async {
    designPackage();

    final (int code, _) = await sync();
    expect(code, 0);
    expect(
      File(p.join(root, 'docs/guides/design_system.md')).existsSync(),
      isFalse,
    );
  });

  test('check reports a stale design widgets block without writing, the next run fills it', () async {
    designPackage();
    await sync();
    write(
      'packages/design/lib/src/widgets/dynamic/app_toast.dart',
      'class AppToast extends StatelessWidget {}\n',
    );
    final String before = read('packages/design/AGENTS.md');

    final (int checkCode, String checkOut) = await sync(check: true);
    expect(checkCode, 1);
    expect(checkOut, contains('packages/design/AGENTS.md'));
    expect(read('packages/design/AGENTS.md'), before);

    final (int code, _) = await sync();
    expect(code, 0);
    expect(read('packages/design/AGENTS.md'), contains('`AppToast`'));
    final (int afterCode, _) = await sync(check: true);
    expect(afterCode, 0);
  });

  test(
    'a design AGENTS.md without a generated:widgets block fails in both modes',
    () async {
      final String missing = _kDesignAgents.replaceAll(
        '<!-- generated:widgets -->\n<!-- /generated -->\n\n',
        '',
      );
      designPackage(agents: missing);

      for (final bool check in <bool>[false, true]) {
        final (int code, String out) = await sync(check: check);
        expect(code, 1);
        expect(out, contains('packages/design/AGENTS.md'));
        expect(out, contains('generated:widgets'));
      }
      expect(read('packages/design/AGENTS.md'), missing);
    },
  );

  test('files limits the run to the named package', () async {
    final String untouched = read('packages/a/AGENTS.md');
    final (int code, String out) = await sync(files: <String>['packages/b']);
    expect(code, 0);
    expect(read('packages/a/AGENTS.md'), untouched);
    expect(out, isNot(contains('packages/a')));
    expect(read('packages/b/AGENTS.md'), contains('- `lib/b.dart`: `B`'));
  });

  test(
    'reads and writes the package files through the injected hostFiles',
    () async {
      final _RecordingHostFiles recorder = _RecordingHostFiles();
      final StringBuffer out = StringBuffer();

      final int code = await runAgentsSync(
        root,
        out: out,
        hostFiles: recorder,
        host: kFixtureHost,
      );

      expect(code, 0);
      expect(
        recorder.paths,
        containsAll(<String>[
          p.join(root, 'packages/a/pubspec.yaml'),
          p.join(root, 'packages/a/AGENTS.md'),
          p.join(root, 'packages/a/lib'),
        ]),
      );
    },
  );

  test('loads tooling.yaml and the workspace through the injected hostFiles when no host is given', () async {
    final _RecordingHostFiles recorder = _RecordingHostFiles();

    final int code = await runAgentsSync(
      root,
      out: StringBuffer(),
      hostFiles: recorder,
    );

    expect(code, 1);
    expect(
      recorder.paths,
      containsAll(<String>[
        p.join(root, 'tooling.yaml'),
        p.join(root, 'pubspec.yaml'),
      ]),
    );
  });
}
