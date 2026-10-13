import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/commands/deps.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '_fixture.dart';
import 'support/recording_shell.dart';

void main() {
  late Fixture f;
  setUp(() async => f = await Fixture.create());
  tearDown(() => f.dispose());

  void demo(String deps) => f.write(
    'packages/demo/pubspec.yaml',
    'name: demo\nversion: 0.1.0\n$deps',
  );

  group('pubspecProblems', () {
    test('a version bump and new version constraints pass', () async {
      f.write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.2.0\ndependencies:\n'
            '  collection: ^1.19.0\n  meta: ">=1.0.0 <2.0.0"\n  args: any\n',
      );
      expect(await pubspecProblems(f.ws), isEmpty);
    });

    test('sdk, workspace and sibling path dependencies pass', () async {
      f.write('packages/core/pubspec.yaml', 'name: core\n');
      demo(
        'dependencies:\n'
        '  flutter: {sdk: flutter}\n'
        '  core: {path: ../core}\n'
        '  test_support: {workspace: true}\n'
        'dev_dependencies:\n'
        '  flutter_test:\n    sdk: flutter\n',
      );
      expect(await pubspecProblems(f.ws), isEmpty);
    });

    for (final (name, entry) in [
      ('git', '  evil:\n    git: https://example.com/x.git\n'),
      (
        'hosted url',
        '  evil:\n    hosted: https://example.com\n    version: ^1.0.0\n',
      ),
      ('path outside the workspace', '  evil: {path: ../../outside}\n'),
    ]) {
      test('a $name dependency is a problem naming it', () async {
        demo('dependencies:\n$entry');
        expect(await pubspecProblems(f.ws), [
          contains('packages/demo/pubspec.yaml: dependencies.evil'),
        ]);
      });
    }

    test('a path is resolved, not compared as a string', () async {
      final outside = Directory.systemTemp.createTempSync('agentctl_out_');
      addTearDown(() => outside.deleteSync(recursive: true));
      File(p.join(outside.path, 'pubspec.yaml')).writeAsStringSync('name: x\n');
      Link(f.ws.abs('packages/x')).createSync(outside.path);
      demo('dependencies:\n  x: {path: ../x}\n');
      expect(await pubspecProblems(f.ws), [contains('dependencies.x')]);
    });

    test('a changed entry is checked; an unchanged one is not', () async {
      demo('dev_dependencies:\n  old:\n    git: https://example.com/old.git\n');
      await f.git(['commit', '-qam', 'a human added it']);
      f.write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.2.0\n'
            'dev_dependencies:\n  old:\n    git: https://example.com/old.git\n',
      );
      expect(await pubspecProblems(f.ws), isEmpty);
      demo('dev_dependencies:\n  old:\n    git: https://example.com/new.git\n');
      expect(await pubspecProblems(f.ws), [contains('dev_dependencies.old')]);
    });

    test('a new dependency_overrides section is a problem', () async {
      demo('dependency_overrides:\n  collection: ^1.18.0\n');
      expect(await pubspecProblems(f.ws), [contains('dependency_overrides')]);
    });

    test('a root pubspec change is a problem', () async {
      f.write('pubspec.yaml', 'name: root\nworkspace: [packages/demo]\n');
      expect(await pubspecProblems(f.ws), [startsWith('pubspec.yaml')]);
    });

    test(
      'a pubspec_overrides.yaml is a problem, even an ignored one',
      () async {
        f.write('.gitignore', 'pubspec_overrides.yaml\n');
        f.write(
          'packages/demo/pubspec_overrides.yaml',
          'dependency_overrides:\n  collection: ^1.18.0\n',
        );
        expect(await pubspecProblems(f.ws), [
          startsWith('packages/demo/pubspec_overrides.yaml'),
        ]);
      },
    );

    test('a new package with a git dependency is a problem', () async {
      f.write(
        'packages/fresh/pubspec.yaml',
        'name: fresh\ndependencies:\n  evil:\n    git: https://example.com/x\n',
      );
      expect(await pubspecProblems(f.ws), [
        contains('packages/fresh/pubspec.yaml: dependencies.evil'),
      ]);
    });

    group('tool/agentctl', () {
      void agentctl(String entry) => f.write(
        'tool/agentctl/pubspec.yaml',
        'name: agentctl\nversion: 0.2.0\ndependencies:\n$entry',
      );

      test(
        'under the flag a path dependency is a problem naming it (A15)',
        () async {
          agentctl('  evil: {path: ../../../outside}\n');
          expect(await pubspecProblems(f.ws, selfHosting: true), [
            contains('tool/agentctl/pubspec.yaml: dependencies.evil'),
          ]);
        },
      );

      test(
        'under the flag a git dependency is a problem naming it (A15)',
        () async {
          agentctl('  evil:\n    git: https://example.com/x.git\n');
          expect(await pubspecProblems(f.ws, selfHosting: true), [
            contains('tool/agentctl/pubspec.yaml: dependencies.evil'),
          ]);
        },
      );

      test(
        '(guard) without the flag it does not read tool/agentctl/pubspec.yaml '
        '(A28)',
        () async {
          agentctl('  evil: {path: ../../../outside}\n');
          expect(await pubspecProblems(f.ws), isEmpty);
        },
      );
    });

    test('an unparsable pubspec is a problem, not "no dependencies"', () async {
      demo('dependencies: [\n');
      expect(await pubspecProblems(f.ws), [
        startsWith('packages/demo/pubspec.yaml'),
      ]);
    });
  });

  group('deps', () {
    late RecordingShell shell;
    late Workspace ws;
    setUp(() {
      shell = RecordingShell(passThrough: (exe, _) => exe == 'git');
      ws = Workspace(f.dir.path, shell);
      f.write('.dart_tool/hooks_runner/shared/sqlite3/download-1/lib.so', '');
    });

    bool pubGet((String, List<String>) c) =>
        c.$1 == 'flutter' && c.$2.join(' ') == 'pub get';

    test('runs no pub get when a pubspec has a problem', () async {
      demo('dependencies:\n  evil:\n    git: https://example.com/x.git\n');
      final r = await deps(ws, sdk: '/sdk');
      expect(r.ok, isFalse);
      expect(r.data['problems'], [contains('dependencies.evil')]);
      expect(shell.calls.where(pubGet), isEmpty);
    });

    test(
      'resolves with the SDK first on PATH when every change is allowed',
      () async {
        demo('dependencies:\n  collection: ^1.19.0\n');
        final r = await deps(ws, sdk: '/sdk');
        expect(r.ok, isTrue);
        expect(r.summary, 'Dependencies resolved.');
        expect(shell.calls.where(pubGet), hasLength(1));
        expect(
          shell.envs[shell.calls.indexWhere(pubGet)]['PATH'],
          startsWith('/sdk/bin:'),
        );
      },
    );

    test('a failed pub get reports the tail of its output', () async {
      shell.on(
        (exe, _) => exe == 'flutter',
        ProcResult(1, [for (var i = 1; i <= 30; i++) 'line $i'].join('\n'), ''),
      );
      final r = await deps(ws, sdk: '/sdk');
      expect(r.ok, isFalse);
      final tail = r.data['tail']! as String;
      expect(tail, startsWith('line 16\n'));
      expect(tail, endsWith('line 30'));
    });
  });

  group('post_edit.sh', () {
    late Directory tmp;
    late String log;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('agentctl_hook_');
      log = p.join(tmp.path, 'calls.log');
      for (final (rel, body) in [
        (
          'bin/agentctl',
          'echo "agentctl \$* PATH=\$PATH" >> "$log"\necho "\$FAKE_OUT"',
        ),
        ('tooling/run.sh', 'echo "run.sh \$*" >> "$log"'),
      ]) {
        final file = File(p.join(tmp.path, rel))
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('#!/usr/bin/env bash\n$body\n');
        Process.runSync('chmod', ['+x', file.path]);
      }
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    Future<String> edit(String rel, {String fakeOut = '{}'}) async {
      final proc = await Process.start(
        'bash',
        ['hooks/post_edit.sh'],
        environment: {
          'AGENT_WT': f.dir.path,
          'AGENT_TOOLING': p.join(tmp.path, 'tooling'),
          'AGENT_BIN': p.join(tmp.path, 'bin', 'agentctl'),
          'AGENT_SDK': '/sdk',
          'FAKE_OUT': fakeOut,
        },
      );
      proc.stdin.write(
        jsonEncode({
          'tool_input': {'file_path': f.ws.abs(rel)},
        }),
      );
      await proc.stdin.close();
      final out = await proc.stdout.transform(utf8.decoder).join();
      expect(await proc.exitCode, 0);
      return out;
    }

    String calls() =>
        File(log).existsSync() ? File(log).readAsStringSync() : '';

    String context(String out) =>
        ((jsonDecode(out) as Map)['hookSpecificOutput']
                as Map)['additionalContext']
            as String;

    test('a pubspec edit runs deps directly, with the SDK on PATH', () async {
      final out = await edit(
        'packages/demo/pubspec.yaml',
        fakeOut: '{"gate":"deps","ok":true,"summary":"Dependencies resolved."}',
      );
      expect(calls(), startsWith('agentctl deps PATH=/sdk/bin:/usr/bin:/bin'));
      expect(calls(), isNot(contains('run.sh')));
      expect(context(out), 'Dependencies resolved.');
    });

    test('a refused dependency is named back to the agent', () async {
      final out = await edit(
        'packages/demo/pubspec.yaml',
        fakeOut: jsonEncode({
          'gate': 'deps',
          'ok': false,
          'summary': 'x',
          'problems': ['packages/demo/pubspec.yaml: dependencies.evil (git)'],
        }),
      );
      expect(
        context(out),
        'Dependency not allowed: packages/demo/pubspec.yaml: dependencies.evil '
        '(git). Only pub.dev version constraints and workspace packages may be '
        'added.',
      );
    });

    test('a failed pub get hands back its tail', () async {
      final out = await edit(
        'packages/demo/pubspec.yaml',
        fakeOut: jsonEncode({
          'gate': 'deps',
          'ok': false,
          'summary': 'flutter pub get failed',
          'tail': 'Because demo depends on nope',
        }),
      );
      expect(context(out), contains('Because demo depends on nope'));
    });

    test('a dart edit does not run deps', () async {
      await edit('packages/demo/lib/demo.dart');
      expect(calls(), isNot(contains('agentctl')));
      expect(calls(), contains('run.sh'));
    });
  });
}
