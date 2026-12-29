import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/base_tests.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

@Injectable(as: AgentctlCommand)
class ChainGateCommand extends GateCommand {
  ChainGateCommand({
    required super.workspaceOf,
    required this.gitOf,
    required this.host,
    required this.baseTests,
  }) {
    argParser
      ..addOption('base')
      ..addFlag('no-cache', negatable: false)
      ..addFlag('skip-static', negatable: false);
  }

  final Provide<GitRepositoryInterface> gitOf;
  final HostEnvironment host;
  final BaseTests baseTests;

  @override
  String get name => 'chain-gate';

  @override
  String get description => 'the whole chain: analyze, test and check';

  @override
  Future<GateResult> gate() async {
    final Workspace ws = workspace;
    final String? cacheDir = host['AGENT_CACHE_DIR'];
    final String base =
        argResults!.option('base') ??
        (throw GateError('$name: missing --base=<value>\n$usage'));
    final bool hasCache = cacheDir != null && cacheDir.isNotEmpty;
    return workspaceGate(
      ws,
      gitOf(),
      'chain-gate',
      base,
      atBase: hasCache
          ? (Map<String, List<String>> files) => baseTests.runAtBase(
              ws,
              base,
              p.join(cacheDir, 'base-${arg(1, 'chain')}'),
              files,
            )
          : null,
      cache: hasCache
          ? GateCache(cacheDir, arg(1, 'chain'), files: ws.files)
          : null,
      noCache: argResults!.flag('no-cache'),
      skipStatic: argResults!.flag('skip-static'),
      coverageFloor: coverageFloorOf(ws, arg(0, 'topic')),
    );
  }

  @override
  String reportName(GateResult result) => 'chain-gate-${arg(1, 'chain')}';
}
