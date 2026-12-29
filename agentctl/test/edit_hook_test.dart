@TestOn('!windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

Future<({int code, String out, String err})> runHook(
  String script,
  Map<String, Object?> toolInput, {
  required Map<String, String> env,
}) async {
  final Process proc = await Process.start(
    'zsh',
    <String>['hooks/$script'],
    environment: env,
    includeParentEnvironment: false,
  );
  proc.stdin.write(
    jsonEncode(<String, Map<String, Object?>>{'tool_input': toolInput}),
  );
  await proc.stdin.close();
  final Future<String> out = proc.stdout.transform(utf8.decoder).join();
  final Future<String> err = proc.stderr.transform(utf8.decoder).join();
  return (code: await proc.exitCode, out: await out, err: await err);
}

// lint-allow: smriti/test-mirror — pre_edit.sh hook script, no Dart counterpart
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
  }) => <String, String>{
    'PATH': Platform.environment['PATH'] ?? '/usr/bin:/bin',
    '__NIXOS_SET_ENVIRONMENT_DONE': '1',
    'AGENT_WT': wt,
    'AGENT_AGENTCTL_DIR': 'tool/agentctl',
    'AGENT_WS_RUNNER': 'tool/ws_runner',
    'AGENT_ROLE': role,
    'AGENT_PHASE': phase,
    if (selfHosting) 'AGENT_SELF_HOSTING': '1',
    'AGENT_TDD': ?tdd,
    'AGENT_PACKAGES': ?packages,
  };

  Future<({int code, String out, String err})> edit(
    String rel, {
    required Map<String, String> env,
  }) => runHook('pre_edit.sh', <String, Object?>{
    'file_path': p.join(wt, rel),
  }, env: env);

  group('pre_edit.sh', () {
    test('allows tool/agentctl/lib/x.dart under AGENT_SELF_HOSTING '
        'with AGENT_PACKAGES=tool/agentctl', () async {
      final ({int code, String err, String out}) r = await edit(
        'tool/agentctl/lib/x.dart',
        env: env(selfHosting: true, packages: 'tool/agentctl'),
      );
      expect(r.code, 0, reason: r.err);
    });

    test('denies tool/agentctl/analysis_options.yaml, tool/setup/x.sh and '
        'justfile under AGENT_SELF_HOSTING', () async {
      for (final String rel in <String>[
        'tool/agentctl/analysis_options.yaml',
        'tool/setup/x.sh',
        'justfile',
      ]) {
        final ({int code, String err, String out}) r = await edit(
          rel,
          env: env(selfHosting: true, role: 'fixer', packages: 'tool/agentctl'),
        );
        expect(r.code, 2, reason: rel);
      }
    });

    test('denies tool/agentctl/.dart_tool and docs/specs under '
        'AGENT_SELF_HOSTING', () async {
      for (final String rel in <String>[
        'tool/agentctl/.dart_tool/package_config.json',
        'docs/specs/t/plan.md',
      ]) {
        final ({int code, String err, String out}) r = await edit(
          rel,
          env: env(selfHosting: true, role: 'fixer'),
        );
        expect(r.code, 2, reason: rel);
      }
    });

    test(
      'denies tool/agentctl/lib/x.dart without AGENT_SELF_HOSTING',
      () async {
        final ({int code, String err, String out}) r = await edit(
          'tool/agentctl/lib/x.dart',
          env: env(role: 'fixer', packages: 'tool/agentctl'),
        );
        expect(r.code, 2);
        expect(r.err, contains('out of scope'));
      },
    );

    test('keeps the package restriction for tool/agentctl', () async {
      final ({int code, String err, String out}) r = await edit(
        'tool/agentctl/lib/x.dart',
        env: env(selfHosting: true, packages: 'packages/demo'),
      );
      expect(r.code, 2);
      expect(r.err, contains('outside this step'));
    });

    test('denies every writer role a package pubspec.yaml, saying '
        "versions are the plan's (A7)", () async {
      for (final (String role, String phase) in <(String, String)>[
        ('test-writer', 'red'),
        ('implementer', 'green'),
        ('lint-fixer', 'polish'),
        ('fixer', 'green'),
      ]) {
        final ({int code, String err, String out}) r = await edit(
          'packages/demo/pubspec.yaml',
          env: env(role: role, phase: phase, packages: 'packages/demo'),
        );
        expect(r.code, 2, reason: role);
        expect(r.err, contains("dependencies and versions are the plan's"));
      }
    });

    test('denies pubspec_overrides.yaml and pubspec.lock (A7)', () async {
      for (final String rel in <String>[
        'packages/demo/pubspec_overrides.yaml',
        'packages/demo/pubspec.lock',
      ]) {
        final ({int code, String err, String out}) r = await edit(
          rel,
          env: env(packages: 'packages/demo'),
        );
        expect(r.code, 2, reason: rel);
        expect(r.err, contains("dependencies and versions are the plan's"));
      }
    });

    test(
      'denies tool/agentctl/pubspec.yaml under AGENT_SELF_HOSTING (A7)',
      () async {
        final ({int code, String err, String out}) r = await edit(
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
        final ({int code, String err, String out}) r = await edit(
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
        for (final String rel in <String>[
          'packages/demo/test/answer_test.dart',
          'tool/agentctl/test/x_test.dart',
        ]) {
          final ({int code, String err, String out}) r = await edit(
            rel,
            env: env(selfHosting: true, tdd: 'refactor'),
          );
          expect(r.code, 0, reason: '$rel ${r.err}');
        }
      },
    );

    test('denies the implementer a test file otherwise', () async {
      for (final String? tdd in <String?>[null, 'strict', 'characterize']) {
        final ({int code, String err, String out}) r = await edit(
          'packages/demo/test/answer_test.dart',
          env: env(tdd: tdd),
        );
        expect(r.code, 2, reason: '$tdd');
        expect(r.err, contains('TEST_DISPUTE'));
      }
    });

    const String helper = 'apps/smriti/integration_test/harness/harness.dart';

    test(
      'the test-writer in red may write an integration_test helper (A11)',
      () async {
        final ({int code, String err, String out}) r = await edit(
          helper,
          env: env(role: 'test-writer', phase: 'red', packages: 'apps/smriti'),
        );
        expect(r.code, 0, reason: r.err);
      },
    );

    test(
      'the implementer may not edit an integration_test helper (A11)',
      () async {
        final ({int code, String err, String out}) r = await edit(
          helper,
          env: env(tdd: 'strict', packages: 'apps/smriti'),
        );
        expect(r.code, 2);
        expect(r.err, contains('TEST_DISPUTE'));
      },
    );

    test('the test-writer in red-fix may edit an integration_test helper, '
        'as a test/ helper (A11)', () async {
      final ({int code, String err, String out}) r = await edit(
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
      final ({int code, String err, String out}) r = await edit(
        helper,
        env: env(tdd: 'refactor', packages: 'apps/smriti'),
      );
      expect(r.code, 0, reason: r.err);
    });

    test('refactor opens no other path to the implementer', () async {
      final ({int code, String err, String out}) r = await edit(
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
      final String path = p.join(wt, name);
      File(path).writeAsStringSync('#!/usr/bin/env zsh\n$body\n');
      Process.runSync('chmod', <String>['+x', path]);
      return path;
    }

    Map<String, String> hookEnv({required bool selfHosting}) =>
        <String, String>{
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
      final String path = p.join(wt, rel);
      File(path)
        ..createSync(recursive: true)
        ..writeAsStringSync('void main() {}\n');
      return runHook('post_edit.sh', <String, Object?>{
        'file_path': path,
      }, env: hookEnv(selfHosting: selfHosting));
    }

    test('a package pubspec save runs nothing and says nothing (A8)', () async {
      final ({int code, String err, String out}) r = await post(
        'packages/demo/pubspec.yaml',
        selfHosting: false,
      );
      expect(r.code, 0, reason: r.err);
      expect(File(argsFile).existsSync(), isFalse);
      expect(r.out, isEmpty);
    });

    test('tool/agentctl/pubspec.yaml under AGENT_SELF_HOSTING runs nothing '
        '(A8)', () async {
      final ({int code, String err, String out}) r = await post(
        'tool/agentctl/pubspec.yaml',
        selfHosting: true,
      );
      expect(r.code, 0, reason: r.err);
      expect(File(argsFile).existsSync(), isFalse);
      expect(r.out, isEmpty);
    });

    test('a package .dart edit is still analyzed (A8)', () async {
      stub('run.sh', 'printf "%s\\n" "\$@" >> $argsFile');
      final ({int code, String err, String out}) r = await post(
        'packages/demo/lib/x.dart',
        selfHosting: false,
      );
      expect(r.code, 0, reason: r.err);
      expect(
        File(argsFile).readAsLinesSync(),
        contains('packages/demo/lib/x.dart'),
      );
    });

    test('analyzes with the persistent cache in the state dir, '
        'bound only by the hook', () async {
      stub(
        'run.sh',
        'echo "bind=\$AGENT_ANALYSIS_CACHE" >> $argsFile\n'
            'printf "%s\\n" "\$@" >> $argsFile',
      );
      final ({int code, String err, String out}) r = await post(
        'packages/demo/lib/x.dart',
        selfHosting: false,
      );
      expect(r.code, 0, reason: r.err);
      final String cache = p.join(wt, 'state', 'analysis-cache');
      final List<String> args = File(argsFile).readAsLinesSync();
      expect(args, contains('bind=$cache'));
      expect(args, contains(cache));
    });

    test('analyzes a tool/agentctl lib file in its package under '
        'AGENT_SELF_HOSTING only', () async {
      stub('run.sh', 'printf "%s\\n" "\$@" >> $argsFile');
      final ({int code, String err, String out}) off = await post(
        'tool/agentctl/lib/x.dart',
        selfHosting: false,
      );
      expect(off.code, 0, reason: off.err);
      expect(File(argsFile).existsSync(), isFalse);

      final ({int code, String err, String out}) on = await post(
        'tool/agentctl/lib/x.dart',
        selfHosting: true,
      );
      expect(on.code, 0, reason: on.err);
      final List<String> args = File(argsFile).readAsLinesSync();
      final int at = args.indexOf('tool/agentctl/lib/x.dart');
      expect(args.sublist(at, at + 2), <String>[
        'tool/agentctl/lib/x.dart',
        'tool/agentctl',
      ]);
    });

    test(
      'hands back only analyzer errors and warnings, not infos or hints',
      () async {
        final String fakeBin = p.join(wt, 'fakebin');
        Directory(fakeBin).createSync(recursive: true);
        stub(
          'fakebin/dart',
          r'printf "%s\n" '
              '"INFO|LINT|unused_import|packages/demo/lib/x.dart|1|8|6|Unused import" '
              '"HINT|LINT|prefer_x|packages/demo/lib/x.dart|2|1|3|Hinted" '
              '"WARNING|LINT|unused_element|packages/demo/lib/x.dart|3|1|4|Warned" '
              '"ERROR|COMPILE|undefined_name|packages/demo/lib/x.dart|4|1|3|Undefined"',
        );
        stub(
          'run.sh',
          'if [[ "\$1" == zsh ]]; then\n'
              '  PATH="$fakeBin:\$PATH" "\$@"\n'
              'fi',
        );
        final ({int code, String err, String out}) r = await post(
          'packages/demo/lib/x.dart',
          selfHosting: false,
        );
        expect(r.code, 0, reason: r.err);
        final Map<String, Object?> out =
            jsonDecode(r.out) as Map<String, Object?>;
        final String ctx =
            (out['hookSpecificOutput']!
                    as Map<String, Object?>)['additionalContext']!
                as String;
        expect(ctx, contains('line 3: Warned'));
        expect(ctx, contains('line 4: Undefined'));
        expect(ctx, isNot(contains('unused import')));
        expect(ctx, isNot(contains('Hinted')));
      },
    );

    test('runs the custom rules on the edited file in the sandbox and hands '
        'their violations back', () async {
      stub(
        'run.sh',
        'if [[ "\$1" == env && "\$3" == tool/ws_runner/ws.sh ]]; then\n'
            '  printf "%s\\n" "\$@" >> $argsFile\n'
            '  echo "1 custom lint violation(s); fix each as its guide says:"\n'
            '  echo "- packages/demo/lib/x.dart:1 smriti/clock: raw clock"\n'
            'fi',
      );
      final ({int code, String err, String out}) r = await post(
        'packages/demo/lib/x.dart',
        selfHosting: false,
      );
      expect(r.code, 0, reason: r.err);
      expect(File(argsFile).readAsLinesSync(), <String>[
        'env',
        'WS_AOT_BUILD=sync',
        'tool/ws_runner/ws.sh',
        'lint',
        '--file',
        'packages/demo/lib/x.dart',
        '--root',
        wt,
      ]);
      final Map<String, Object?> out =
          jsonDecode(r.out) as Map<String, Object?>;
      final Object? ctx =
          (out['hookSpecificOutput']!
              as Map<String, Object?>)['additionalContext'];
      expect(
        ctx,
        '1 custom lint violation(s); fix each as its guide says:\n'
        '- packages/demo/lib/x.dart:1 smriti/clock: raw clock',
      );
    });
  });
}
