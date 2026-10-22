import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Runs a hook script the way Claude Code does: the tool call as JSON on stdin.
Future<({int code, String err})> runHook(
  String script,
  Map<String, Object?> toolInput, {
  required Map<String, String> env,
}) async {
  final proc = await Process.start(
    'bash',
    ['hooks/$script'],
    environment: env,
    includeParentEnvironment: true,
  );
  proc.stdin.write(jsonEncode({'tool_input': toolInput}));
  await proc.stdin.close();
  final err = await proc.stderr.transform(utf8.decoder).join();
  await proc.stdout.drain<void>();
  return (code: await proc.exitCode, err: err);
}

void main() {
  late Directory tmp;
  late String wt;
  late String inlined;
  late String step;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('agentctl_read_hook_');
    wt = tmp.path;
    step = p.join(wt, 'docs/specs/t/chains/01-a/01-01-x.md');
    inlined = p.join(tmp.path, 'brief.inlined');
    File(inlined).writeAsStringSync(
      '$step\n${p.join(wt, 'packages/demo/test/answer_test.dart')}\n',
    );
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Map<String, String> env({String? file, String role = 'implementer'}) => {
    'AGENT_WT': wt,
    'AGENT_ROLE': role,
    'AGENT_INLINED_FILE': ?file,
  };

  group('pre_read.sh', () {
    test('blocks a Read of a listed file and names it', () async {
      final r = await runHook('pre_read.sh', {
        'file_path': step,
      }, env: env(file: inlined));
      expect(r.code, 2);
      expect(r.err, contains(step));
      expect(r.err, contains('already in your brief, in full'));
      expect(r.err, contains('Use it from there.'));
    });

    test('a different spelling of the path is the same file', () async {
      final r = await runHook('pre_read.sh', {
        'file_path': '$wt/docs/specs/t/../t/chains/01-a/01-01-x.md',
      }, env: env(file: inlined));
      expect(r.code, 2);
    });

    test('a relative path is read from the worktree', () async {
      final r = await runHook('pre_read.sh', {
        'file_path': 'docs/specs/t/chains/01-a/01-01-x.md',
      }, env: env(file: inlined));
      expect(r.code, 2);
    });

    test('a Read with an offset or a limit is allowed', () async {
      for (final partial in [
        {'offset': 10},
        {'limit': 20},
        {'offset': 10, 'limit': 20},
      ]) {
        final r = await runHook('pre_read.sh', {
          'file_path': step,
          ...partial,
        }, env: env(file: inlined));
        expect(r.code, 0, reason: '$partial');
      }
    });

    test('a Read of an unlisted file is allowed', () async {
      final r = await runHook('pre_read.sh', {
        'file_path': p.join(wt, 'packages/demo/lib/demo.dart'),
      }, env: env(file: inlined));
      expect(r.code, 0);
    });

    test('with no list everything is allowed', () async {
      for (final e in [env(), env(file: p.join(tmp.path, 'missing.inlined'))]) {
        final r = await runHook('pre_read.sh', {'file_path': step}, env: e);
        expect(r.code, 0);
      }
    });

    test('a call with no path is allowed', () async {
      final r = await runHook('pre_read.sh', {}, env: env(file: inlined));
      expect(r.code, 0);
    });
  });

  group('pre_bash.sh', () {
    Future<({int code, String err})> bash(
      String command, {
      String role = 'implementer',
    }) => runHook('pre_bash.sh', {
      'command': command,
    }, env: env(file: inlined, role: role));

    test('blocks cat of a listed file for a writer role', () async {
      final r = await bash('cat $step');
      expect(r.code, 2);
      expect(r.err, contains(step));
      expect(r.err, contains('already in your brief, in full'));
    });

    test('blocks head, tail and sed -n of a listed file', () async {
      for (final cmd in [
        'head -n 20 $step',
        'head -20 $step',
        'tail -n +5 $step',
        "sed -n '1,40p' $step",
        'cat docs/specs/t/chains/01-a/01-01-x.md',
        'cat "$step" | wc -l',
        'cd $wt && cat $step',
      ]) {
        final r = await bash(cmd);
        expect(r.code, 2, reason: cmd);
      }
    });

    test('allows them on an unlisted file, and cat of two files', () async {
      for (final cmd in [
        'cat packages/demo/lib/demo.dart',
        'cat $step packages/demo/lib/demo.dart',
        'grep -n answer $step',
        'wc -l $step',
      ]) {
        final r = await bash(cmd);
        expect(r.code, 0, reason: cmd);
      }
    });

    test('does not block a read-only role', () async {
      final r = await bash('cat $step', role: 'quality-reviewer');
      expect(r.code, 0);
    });

    test('with no list a writer may cat anything', () async {
      final r = await runHook('pre_bash.sh', {
        'command': 'cat $step',
      }, env: env());
      expect(r.code, 0);
    });

    test("denies flutter and dart pub add and remove, saying dependencies and versions are the plan's (A8)", () async {
      for (final cmd in [
        'flutter pub add collection',
        'dart pub remove equatable',
      ]) {
        final r = await bash(cmd);
        expect(r.code, 2, reason: cmd);
        expect(
          r.err,
          contains("dependencies and versions are the plan's"),
          reason: cmd,
        );
      }
    });

    test(
      'denies pub get, upgrade and downgrade with the same message (A8)',
      () async {
        for (final cmd in [
          'flutter pub get',
          'dart pub upgrade',
          'flutter pub downgrade',
        ]) {
          final r = await bash(cmd);
          expect(r.code, 2, reason: cmd);
          expect(
            r.err,
            contains("dependencies and versions are the plan's"),
            reason: cmd,
          );
        }
      },
    );

    test('denies them for a read-only role too (A8)', () async {
      final r = await bash('dart pub add x', role: 'arbiter');
      expect(r.code, 2);
      expect(r.err, contains("dependencies and versions are the plan's"));
    });
  });
}
