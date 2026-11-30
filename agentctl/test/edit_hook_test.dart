import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Runs a hook script the way Claude Code does: the tool call as JSON on stdin.
Future<({int code, String out, String err})> runHook(
  String script,
  Map<String, Object?> toolInput, {
  required Map<String, String> env,
}) async {
  final proc = await Process.start(
    'bash',
    ['hooks/$script'],
    environment: env,
    includeParentEnvironment: false,
  );
  proc.stdin.write(jsonEncode({'tool_input': toolInput}));
  await proc.stdin.close();
  final out = proc.stdout.transform(utf8.decoder).join();
  final err = proc.stderr.transform(utf8.decoder).join();
  return (code: await proc.exitCode, out: await out, err: await err);
}

void main() {
  late Directory tmp;
  late String wt;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('agentctl_edit_hook_');
    wt = tmp.resolveSymbolicLinksSync();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Map<String, String> env({
    String role = 'implementer',
    String phase = 'green',
    bool selfHosting = false,
    String? tdd,
    String? packages,
  }) => {
    'PATH': Platform.environment['PATH'] ?? '/usr/bin:/bin',
    'AGENT_WT': wt,
    'AGENT_ROLE': role,
    'AGENT_PHASE': phase,
    if (selfHosting) 'AGENT_SELF_HOSTING': '1',
    'AGENT_TDD': ?tdd,
    'AGENT_PACKAGES': ?packages,
  };

  Future<({int code, String out, String err})> edit(
    String rel, {
    required Map<String, String> env,
  }) => runHook('pre_edit.sh', {'file_path': p.join(wt, rel)}, env: env);

  group('pre_edit.sh', () {
    test('allows tool/agentctl/lib/x.dart under AGENT_SELF_HOSTING '
        'with AGENT_PACKAGES=tool/agentctl', () async {
      final r = await edit(
        'tool/agentctl/lib/x.dart',
        env: env(selfHosting: true, packages: 'tool/agentctl'),
      );
      expect(r.code, 0, reason: r.err);
    });

    test('denies tool/agentctl/analysis_options.yaml, tool/setup/x.sh and '
        'justfile under AGENT_SELF_HOSTING', () async {
      for (final rel in [
        'tool/agentctl/analysis_options.yaml',
        'tool/setup/x.sh',
        'justfile',
      ]) {
        final r = await edit(
          rel,
          env: env(selfHosting: true, role: 'fixer', packages: 'tool/agentctl'),
        );
        expect(r.code, 2, reason: rel);
      }
    });

    test('denies tool/agentctl/.dart_tool and docs/specs under '
        'AGENT_SELF_HOSTING', () async {
      for (final rel in [
        'tool/agentctl/.dart_tool/package_config.json',
        'docs/specs/t/plan.md',
      ]) {
        final r = await edit(rel, env: env(selfHosting: true, role: 'fixer'));
        expect(r.code, 2, reason: rel);
      }
    });

    test(
      'denies tool/agentctl/lib/x.dart without AGENT_SELF_HOSTING',
      () async {
        final r = await edit(
          'tool/agentctl/lib/x.dart',
          env: env(role: 'fixer', packages: 'tool/agentctl'),
        );
        expect(r.code, 2);
        expect(r.err, contains('out of scope'));
      },
    );

    test('keeps the package restriction for tool/agentctl', () async {
      final r = await edit(
        'tool/agentctl/lib/x.dart',
        env: env(selfHosting: true, packages: 'packages/demo'),
      );
      expect(r.code, 2);
      expect(r.err, contains('outside this step'));
    });

    test('denies every writer role a package pubspec.yaml, saying '
        "dependencies and versions are the plan's (A7)", () async {
      for (final (role, phase) in [
        ('test-writer', 'red'),
        ('implementer', 'green'),
        ('lint-fixer', 'polish'),
        ('fixer', 'green'),
      ]) {
        final r = await edit(
          'packages/demo/pubspec.yaml',
          env: env(role: role, phase: phase, packages: 'packages/demo'),
        );
        expect(r.code, 2, reason: role);
        expect(r.err, contains("dependencies and versions are the plan's"));
      }
    });

    test('denies pubspec_overrides.yaml and pubspec.lock (A7)', () async {
      for (final rel in [
        'packages/demo/pubspec_overrides.yaml',
        'packages/demo/pubspec.lock',
      ]) {
        final r = await edit(rel, env: env(packages: 'packages/demo'));
        expect(r.code, 2, reason: rel);
        expect(r.err, contains("dependencies and versions are the plan's"));
      }
    });

    test(
      'denies tool/agentctl/pubspec.yaml under AGENT_SELF_HOSTING (A7)',
      () async {
        final r = await edit(
          'tool/agentctl/pubspec.yaml',
          env: env(
            role: 'test-writer',
            phase: 'red',
            selfHosting: true,
            packages: 'tool/agentctl',
          ),
        );
        expect(r.code, 2);
        expect(r.err, contains("dependencies and versions are the plan's"));
      },
    );

    test(
      'still lets the test-writer write dart_test.yaml at red (A7)',
      () async {
        final r = await edit(
          'packages/demo/dart_test.yaml',
          env: env(
            role: 'test-writer',
            phase: 'red',
            packages: 'packages/demo',
          ),
        );
        expect(r.code, 0, reason: r.err);
      },
    );

    test(
      'lets the implementer edit a test file when AGENT_TDD is refactor',
      () async {
        for (final rel in [
          'packages/demo/test/answer_test.dart',
          'tool/agentctl/test/x_test.dart',
        ]) {
          final r = await edit(
            rel,
            env: env(selfHosting: true, tdd: 'refactor'),
          );
          expect(r.code, 0, reason: '$rel ${r.err}');
        }
      },
    );

    test('denies the implementer a test file otherwise', () async {
      for (final tdd in [null, 'strict', 'characterize']) {
        final r = await edit(
          'packages/demo/test/answer_test.dart',
          env: env(tdd: tdd),
        );
        expect(r.code, 2, reason: '$tdd');
        expect(r.err, contains('TEST_DISPUTE'));
      }
    });

    const helper = 'apps/smriti/integration_test/harness/harness.dart';

    test(
      'the test-writer in red may write an integration_test helper (A11)',
      () async {
        final r = await edit(
          helper,
          env: env(role: 'test-writer', phase: 'red', packages: 'apps/smriti'),
        );
        expect(r.code, 0, reason: r.err);
      },
    );

    test(
      'the implementer may not edit an integration_test helper (A11)',
      () async {
        final r = await edit(
          helper,
          env: env(tdd: 'strict', packages: 'apps/smriti'),
        );
        expect(r.code, 2);
        expect(r.err, contains('TEST_DISPUTE'));
      },
    );

    test('the test-writer in red-fix may edit an integration_test helper, '
        'as a test/ helper (A11)', () async {
      final r = await edit(
        helper,
        env: env(
          role: 'test-writer',
          phase: 'red-fix',
          packages: 'apps/smriti',
        ),
      );
      expect(r.code, 0, reason: r.err);
    });

    test('the implementer of a refactor step may edit an integration_test '
        'helper (A11)', () async {
      final r = await edit(
        helper,
        env: env(tdd: 'refactor', packages: 'apps/smriti'),
      );
      expect(r.code, 0, reason: r.err);
    });

    test('refactor opens no other path to the implementer', () async {
      final r = await edit(
        'tool/setup/x.sh',
        env: env(selfHosting: true, tdd: 'refactor'),
      );
      expect(r.code, 2);
    });
  });

  group('post_edit.sh', () {
    late String argsFile;
    late String sdk;

    setUp(() {
      sdk = p.join(wt, 'sdk');
      Directory(p.join(sdk, 'bin')).createSync(recursive: true);
      argsFile = p.join(wt, 'args');
    });

    String stub(String name, String body) {
      final path = p.join(wt, name);
      File(path).writeAsStringSync('#!/usr/bin/env bash\n$body\n');
      Process.runSync('chmod', ['+x', path]);
      return path;
    }

    Map<String, String> hookEnv({required bool selfHosting}) => {
      ...env(selfHosting: selfHosting),
      'AGENT_SDK': sdk,
      'AGENT_BIN': stub(
        'agentctl',
        'echo "\$@" >> $argsFile\necho \'{"ok":true}\'',
      ),
      'AGENT_TOOLING': wt,
      'AGENT_STATE_DIR': p.join(wt, 'state'),
    };

    Future<({int code, String out, String err})> post(
      String rel, {
      required bool selfHosting,
    }) {
      final path = p.join(wt, rel);
      File(path)
        ..createSync(recursive: true)
        ..writeAsStringSync('void main() {}\n');
      return runHook('post_edit.sh', {
        'file_path': path,
      }, env: hookEnv(selfHosting: selfHosting));
    }

    test('a package pubspec save runs nothing and says nothing (A8)', () async {
      final r = await post('packages/demo/pubspec.yaml', selfHosting: false);
      expect(r.code, 0, reason: r.err);
      expect(File(argsFile).existsSync(), isFalse);
      expect(r.out, isEmpty);
    });

    test('tool/agentctl/pubspec.yaml under AGENT_SELF_HOSTING runs nothing '
        '(A8)', () async {
      final r = await post('tool/agentctl/pubspec.yaml', selfHosting: true);
      expect(r.code, 0, reason: r.err);
      expect(File(argsFile).existsSync(), isFalse);
      expect(r.out, isEmpty);
    });

    test('a package .dart edit is still analyzed (A8)', () async {
      stub('run.sh', 'printf "%s\\n" "\$@" >> $argsFile');
      final r = await post('packages/demo/lib/x.dart', selfHosting: false);
      expect(r.code, 0, reason: r.err);
      expect(
        File(argsFile).readAsLinesSync(),
        contains('packages/demo/lib/x.dart'),
      );
    });

    test('analyzes with the persistent analysis cache in the state dir, '
        'which only the hook asks run.sh to bind', () async {
      stub(
        'run.sh',
        'echo "bind=\$AGENT_ANALYSIS_CACHE" >> $argsFile\n'
            'printf "%s\\n" "\$@" >> $argsFile',
      );
      final r = await post('packages/demo/lib/x.dart', selfHosting: false);
      expect(r.code, 0, reason: r.err);
      final cache = p.join(wt, 'state', 'analysis-cache');
      final args = File(argsFile).readAsLinesSync();
      expect(args, contains('bind=$cache'));
      expect(args.last, cache);
    });

    test('analyzes a tool/agentctl lib file in its package under '
        'AGENT_SELF_HOSTING only', () async {
      stub('run.sh', 'printf "%s\\n" "\$@" >> $argsFile');
      final off = await post('tool/agentctl/lib/x.dart', selfHosting: false);
      expect(off.code, 0, reason: off.err);
      expect(File(argsFile).existsSync(), isFalse);

      final on = await post('tool/agentctl/lib/x.dart', selfHosting: true);
      expect(on.code, 0, reason: on.err);
      final args = File(argsFile).readAsLinesSync();
      expect(args.sublist(args.length - 3, args.length - 1), [
        'tool/agentctl/lib/x.dart',
        'tool/agentctl',
      ]);
    });
  });
}
