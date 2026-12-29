import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/agents/data/claude_cli.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/fake_executable.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_cli_'));
  tearDown(() => dir.deleteSync(recursive: true));

  String script({required String sh, required String cmd}) =>
      fakeExecutable(dir.path, 'claude', sh: sh, cmd: cmd);

  ClaudeCli cli(String executable, {String? worktree}) => ClaudeCli(
    worktree: worktree ?? dir.path,
    baseEnv: <String, String>{
      'PATH': Platform.environment['PATH']!,
      if (Platform.isWindows) 'SystemRoot': Platform.environment['SystemRoot']!,
    },
    transcriptPath: (String s) => p.join(dir.path, '$s.jsonl'),
    clock: const SystemClock(),
    control: const IoProcessControl(SystemClock()),
    files: const IoFileStore(),
    executable: executable,
  );

  const AgentSpec spec = AgentSpec(
    role: 'implementer',
    model: 'm',
    effort: 'low',
    maxTurns: 1,
    sessionId: 's1',
    prompt: 'p',
    systemPrompt: 's',
    settingsFile: 'x',
  );

  test('a process that cannot start (missing worktree) is Left(process failure 127) (A6)', () async {
    final String claude = script(sh: 'exit 0', cmd: 'exit /b 0');
    final Either<Failure, AgentOutcome> result = await cli(
      claude,
      worktree: p.join(dir.path, 'missing'),
    ).run(spec);
    final Failure? failure = result.getLeft().toNullable();
    expect(
      failure,
      isA<ProcessFailure>()
          .having((ProcessFailure f) => f.command, 'command', claude)
          .having((ProcessFailure f) => f.exitCode, 'exitCode', 127),
    );
    final ProcessFailure process = failure! as ProcessFailure;
    expect(process.command, claude);
    expect(process.exitCode, 127);
    expect(process.stderr, isNotEmpty);
  });

  test("a run that exits returns a Right with the stream's outcome", () async {
    final String line = jsonEncode(<String, Object>{
      'type': 'result',
      'subtype': 'success',
      'session_id': 's1',
      'is_error': false,
      'result': 'ok',
      'num_turns': 1,
    });
    final Either<Failure, AgentOutcome> result = await cli(
      script(sh: "echo '$line'", cmd: 'echo $line'),
    ).run(spec);
    final AgentOutcome? outcome = result.getRight().toNullable();
    expect(outcome, isNotNull);
    expect(outcome!.subtype, 'success');
    expect(outcome.isError, isFalse);
  });

  test(
    'a run that dies without a result returns a Right with subtype crash',
    () async {
      final Either<Failure, AgentOutcome> result = await cli(
        script(sh: 'exit 3', cmd: 'exit /b 3'),
      ).run(spec);
      final AgentOutcome? outcome = result.getRight().toNullable();
      expect(outcome, isNotNull);
      expect(outcome!.subtype, 'crash');
      expect(outcome.isError, isTrue);
    },
  );
}
