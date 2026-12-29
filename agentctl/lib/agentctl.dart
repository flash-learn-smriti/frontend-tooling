/// Deterministic gates for the agent workflow. Every command prints one JSON
/// object and exits 0 (pass), 1 (fail) or 2 (usage / environment error).
library;

import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/budgets.dart' show Budgets;
import 'package:agentctl/src/chain/presentation/chain_run.dart' show ChainRun;
import 'package:agentctl/src/chain/presentation/run/run_config.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/github/data/repositories/board_repository.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/repositories/board_for.dart';
import 'package:agentctl/src/workspace/data/host_profile_loader.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/xvfb_display.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Repo;
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostConfig;

Future<int> run(List<String> argv) async {
  configureDependencies(GetIt.instance);
  final HostEnvironment host = GetIt.instance<HostEnvironment>();
  final AgentctlRunner runner = AgentctlRunner(_registeredCommands());
  if (argv.isEmpty) {
    stdout.writeln(runner.usage);
    return 2;
  }
  final String command = argv.first;
  if (_wantsHelp(argv, command, runner)) {
    return await runner.dispatch(argv);
  }
  final List<String> args = argv
      .skip(1)
      .where((String a) => !a.startsWith('--'))
      .toList();

  void say(String line) => stderr.writeln(line);

  bool scopePushed = false;
  try {
    const IoShell shell = IoShell();
    final FileStore files = GetIt.instance<FileStore>();
    final Clock clock = GetIt.instance<Clock>();
    Workspace ws = Workspace(
      await _workspaceRoot(host, shell, files, clock),
      shell,
      files: files,
    );
    _applyHostLayout(ws.root);
    HostProfile.current = loadHostProfile(
      hostRoot: ws.root,
      agentctlHome: resolveAgentctlHome(host.all),
    );
    final TrustedRoot? root = _topicCommands.contains(command)
        ? await topicRoot(
            ws,
            _topicArg(command, args, runner),
            env: host.all,
            gitFor: (Workspace w) => GitRepository(w, InfraRetry(clock: clock)),
          )
        : null;
    final ConfigRepository config = ConfigRepository(
      p.join(
        root?.dir ?? ws.root,
        HostProfile.current.agentctlPath('config.yaml'),
      ),
      files: ws.files,
    );
    ws = _withDevices(ws, shell, files, _budgetsFrom(config));
    late final InfraRetry retry = InfraRetry(
      clock: clock,
      budget: config.budgets().orThrow().infraRetry,
      log: say,
    );
    pushRunScope(
      GetIt.instance,
      ws: ws,
      retry: lenientRetry(() => retry, clock: clock, log: say),
    );
    scopePushed = true;
    _registerServices(ws, host, () => retry, config, root);
    return await runner.dispatch(argv);
  } on RestartNeeded catch (e) {
    stderr.writeln('${e.reason}; restarting from the trusted root');
    return ChainRun.restartCode;
  } on GateError catch (e) {
    stdout.writeln(
      jsonEncode(<String, Object>{
        'gate': command,
        'ok': false,
        'error': e.message,
      }),
    );
    return 2;
  } finally {
    if (scopePushed) {
      await GetIt.instance.popScope();
    }
  }
}

Iterable<AgentctlCommand> _registeredCommands() =>
    GetIt.instance.isRegistered<AgentctlCommand>()
    ? GetIt.instance.getAll<AgentctlCommand>(fromAllScopes: true)
    : const <AgentctlCommand>[];

bool _wantsHelp(List<String> argv, String command, AgentctlRunner runner) =>
    argv.contains('-h') ||
    argv.contains('--help') ||
    command == 'help' ||
    !runner.commands.containsKey(command);

String _topicArg(String command, List<String> args, AgentctlRunner runner) =>
    args.isEmpty
    ? throw GateError('$command: missing <topic>\n${runner.usage}')
    : args.first;

Future<String> _workspaceRoot(
  HostEnvironment host,
  IoShell shell,
  FileStore files,
  Clock clock,
) async {
  final String? forcedRoot = host[agentctlRootEnvironment];
  if (forcedRoot != null && forcedRoot.isNotEmpty) {
    return p.normalize(p.absolute(forcedRoot));
  }
  return await GitRepository(
    Workspace('.', shell, files: files),
    InfraRetry(clock: clock),
  ).topLevel().orThrow();
}

void _applyHostLayout(String root) {
  try {
    HostConfig.load(root).applyLayout();
  } on FormatException catch (e) {
    throw GateError(e.message);
  }
}

Budgets _budgetsFrom(ConfigRepository config) =>
    config.budgets().fold((_) => const Budgets(), (Budgets b) => b);

Workspace _withDevices(
  Workspace ws,
  IoShell shell,
  FileStore files,
  Budgets budgets,
) => Workspace(
  ws.root,
  shell,
  files: files,
  gitDir: ws.gitDir,
  devices: DeviceRuns(
    display: XvfbDisplay.io,
    fileTimeout: Duration(minutes: budgets.deviceFileMinutes),
  ),
);

void _registerServices(
  Workspace ws,
  HostEnvironment host,
  InfraRetry Function() retry,
  ConfigRepository config,
  TrustedRoot? root,
) {
  GetIt.instance.registerSingleton<ConfigRepositoryInterface>(config);
  if (root != null) {
    GetIt.instance.registerSingleton<TrustedRoot>(root);
  }
  Repo repoFor(Workspace w, {String Function(String rel)? read}) => Repo(
    w,
    git: GitRepository(w, retry()),
    read: read,
    environment: host.all,
  );
  GetIt.instance.registerSingleton<RepoFor>(repoFor);
  GetIt.instance.registerSingleton<BoardFor>(
    (BoardConfig b) => BoardRepository(ws, b, retry: retry()),
  );
}

const Set<String> _topicCommands = <String>{
  'feature-run',
  'restack',
  'gh-sync',
  'publish-plan',
  'rollback',
  'feature-finish',
};
