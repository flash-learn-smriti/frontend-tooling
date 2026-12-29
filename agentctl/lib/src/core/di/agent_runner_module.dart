import 'package:agentctl/src/agents/data/claude_cli.dart';
import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';

AgentRunnerFor agentRunnerFactory(Clock clock, FileStore files) =>
    ({
      required String worktree,
      required Map<String, String> baseEnv,
      required String Function(String) transcriptPath,
      void Function(String)? log,
    }) => ClaudeCli(
      worktree: worktree,
      baseEnv: baseEnv,
      transcriptPath: transcriptPath,
      clock: clock,
      control: const IoProcessControl(SystemClock()),
      files: files,
      log: log,
    );
