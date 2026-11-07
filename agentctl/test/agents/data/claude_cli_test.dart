import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/agents/data/claude_cli.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_process_control.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_cli_'));
  tearDown(() => dir.deleteSync(recursive: true));

  String script(String body) {
    final file = File(p.join(dir.path, 'claude'))
      ..writeAsStringSync('#!/usr/bin/env bash\n$body\n');
    Process.runSync('chmod', ['0755', file.path]);
    return file.path;
  }

  ClaudeCli cli(String executable, {String? worktree}) => ClaudeCli(
    worktree: worktree ?? dir.path,
    baseEnv: {'PATH': Platform.environment['PATH']!},
    transcriptPath: (s) => p.join(dir.path, '$s.jsonl'),
    clock: const SystemClock(),
    control: const IoProcessControl(SystemClock()),
    files: const IoFileStore(),
    executable: executable,
  );

  const spec = AgentSpec(
    role: 'implementer',
    model: 'm',
    effort: 'low',
    maxTurns: 1,
    sessionId: 's1',
    prompt: 'p',
    systemPrompt: 's',
    settingsFile: 'x',
  );

  test('a process that cannot start (its worktree directory is missing) is '
      'Left(Failure.process(executable, 127, its error)) (A6)', () async {
    final claude = script('exit 0');
    final result = await cli(
      claude,
      worktree: p.join(dir.path, 'missing'),
    ).run(spec);
    final failure = result.getLeft().toNullable();
    expect(failure, isA<ProcessFailure>());
    final process = failure! as ProcessFailure;
    expect(process.command, claude);
    expect(process.exitCode, 127);
    expect(process.stderr, isNotEmpty);
  });

  test("a run that exits returns a Right with the stream's outcome", () async {
    final line = jsonEncode({
      'type': 'result',
      'subtype': 'success',
      'session_id': 's1',
      'is_error': false,
      'result': 'ok',
      'num_turns': 1,
    });
    final result = await cli(script("echo '$line'")).run(spec);
    final outcome = result.getRight().toNullable();
    expect(outcome, isNotNull);
    expect(outcome!.subtype, 'success');
    expect(outcome.isError, isFalse);
  });

  test(
    'a run that dies without a result returns a Right with subtype crash',
    () async {
      final result = await cli(script('exit 3')).run(spec);
      final outcome = result.getRight().toNullable();
      expect(outcome, isNotNull);
      expect(outcome!.subtype, 'crash');
      expect(outcome.isError, isTrue);
    },
  );
}
