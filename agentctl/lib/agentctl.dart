/// Deterministic gates for the agent workflow. Every command prints one JSON
/// object and exits 0 (pass), 1 (fail) or 2 (usage / environment error).
library;

import 'dart:convert';
import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;

import 'src/agents/data/claude_cli.dart' show ClaudeCli;
import 'src/agents/domain/agent_runner.dart' show AgentRunnerFor;
import 'src/chain/domain/entities/budgets.dart' show Budgets;
import 'src/chain/presentation/chain_run.dart' show ChainRun;
import 'src/chain/presentation/run/run_config.dart';
import 'src/core/cli/agentctl_command.dart';
import 'src/core/cli/agentctl_runner.dart';
import 'src/core/di/injection.dart';
import 'src/core/di/run_scope.dart';
import 'src/core/failure_bridge.dart';
import 'src/core/result.dart';
import 'src/feature/domain/local_env.dart' show RepoFor;
import 'src/github/data/repositories/board_repository.dart';
import 'src/github/domain/repositories/board_for.dart';
import 'src/workspace/data/io_process_control.dart';
import 'src/workspace/data/io_shell.dart';
import 'src/workspace/data/repositories/config_repository.dart';
import 'src/workspace/data/repositories/git_repository.dart';
import 'src/workspace/data/system_clock.dart';
import 'src/workspace/data/xvfb_display.dart';
import 'src/workspace/domain/clock.dart';
import 'src/workspace/domain/file_store.dart';
import 'src/workspace/domain/host_environment.dart';
import 'src/workspace/domain/repo.dart' show Repo;
import 'src/workspace/domain/repositories/config_repository_interface.dart';
import 'src/workspace/domain/retry.dart';
import 'src/workspace/domain/trusted_root.dart';
import 'src/workspace/domain/virtual_display.dart';
import 'src/workspace/domain/workspace.dart';

Future<int> run(List<String> argv) async {
  configureDependencies(GetIt.instance);
  final host = GetIt.instance<HostEnvironment>();
  final runner = AgentctlRunner(
    GetIt.instance.isRegistered<AgentctlCommand>()
        ? GetIt.instance.getAll<AgentctlCommand>(fromAllScopes: true)
        : const [],
  );
  if (argv.isEmpty) {
    stdout.writeln(runner.usage);
    return 2;
  }
  final command = argv.first;
  if (argv.contains('-h') ||
      argv.contains('--help') ||
      command == 'help' ||
      !runner.commands.containsKey(command)) {
    return await runner.dispatch(argv);
  }
  final args = argv.skip(1).where((a) => !a.startsWith('--')).toList();

  void say(String line) => stderr.writeln(line);

  var scopePushed = false;
  try {
    const shell = IoShell();
    final files = GetIt.instance<FileStore>();
    final clock = GetIt.instance<Clock>();
    var ws = Workspace(
      await GitRepository(
        Workspace('.', shell, files: files),
        InfraRetry(clock: clock),
      ).topLevel().orThrow(),
      shell,
      files: files,
    );
    // Under self hosting these read config.yaml and the templates from the
    // trusted root.
    final root = _topicCommands.contains(command)
        ? await topicRoot(
            ws,
            args.isEmpty
                ? throw GateError('$command: missing <topic>\n${runner.usage}')
                : args.first,
            env: host.all,
            gitFor: (w) => GitRepository(w, InfraRetry(clock: clock)),
          )
        : null;
    final config = ConfigRepository(
      p.join(root?.dir ?? ws.root, 'tool/agentctl/config.yaml'),
      files: ws.files,
    );
    final budgets = config.budgets().fold((_) => const Budgets(), (b) => b);
    ws = Workspace(
      ws.root,
      shell,
      files: files,
      gitDir: ws.gitDir,
      devices: DeviceRuns(
        display: XvfbDisplay.io,
        fileTimeout: Duration(minutes: budgets.deviceFileMinutes),
      ),
    );
    // Lazy: a bad `budgets:` only matters to a command that talks to GitHub.
    late final retry = InfraRetry(
      clock: clock,
      budget: config.budgets().orThrow().infraRetry,
      log: say,
    );
    // Git gets the container's lenient retry; the GitHub repository keeps
    // the strict one.
    pushRunScope(
      GetIt.instance,
      ws: ws,
      retry: lenientRetry(() => retry, clock: clock, log: say),
    );
    scopePushed = true;
    GetIt.instance.registerSingleton<ConfigRepositoryInterface>(config);
    if (root != null) GetIt.instance.registerSingleton<TrustedRoot>(root);
    Repo repoFor(Workspace w, {String Function(String rel)? read}) => Repo(
      w,
      git: GitRepository(w, retry),
      read: read,
      environment: host.all,
    );
    GetIt.instance.registerSingleton<RepoFor>(repoFor);
    GetIt.instance.registerSingleton<BoardFor>(
      (b) => BoardRepository(ws, b, retry: retry),
    );
    GetIt.instance.registerSingleton<AgentRunnerFor>(
      ({required worktree, required baseEnv, required transcriptPath, log}) =>
          ClaudeCli(
            worktree: worktree,
            baseEnv: baseEnv,
            transcriptPath: transcriptPath,
            clock: clock,
            control: const IoProcessControl(SystemClock()),
            files: ws.files,
            log: log,
          ),
    );
    return await runner.dispatch(argv);
  } on RestartNeeded catch (e) {
    stderr.writeln('${e.reason}; restarting from the trusted root');
    return ChainRun.restartCode;
  } on GateError catch (e) {
    stdout.writeln(
      jsonEncode({'gate': command, 'ok': false, 'error': e.message}),
    );
    return 2;
  } finally {
    if (scopePushed) await GetIt.instance.popScope();
  }
}

/// Commands about one topic that talk to GitHub; `just` runs them through
/// `tool/agentctl_trusted.sh`.
const _topicCommands = {
  'feature-run',
  'restack',
  'gh-sync',
  'publish-plan',
  'rollback',
  'feature-finish',
};
