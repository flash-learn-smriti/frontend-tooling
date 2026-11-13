import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/base_tests.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

/// `chain-gate <topic> <NN> --base=sha [--no-cache]`.
@Injectable(as: AgentctlCommand)
class ChainGateCommand extends GateCommand {
  ChainGateCommand() {
    argParser
      ..addOption('base')
      ..addFlag('no-cache', negatable: false);
  }

  @override
  String get name => 'chain-gate';

  @override
  String get description => 'the whole chain: analyze, test and check';

  @override
  Future<GateResult> gate() async {
    final ws = workspace;
    final cacheDir = GetIt.instance<HostEnvironment>()['AGENT_CACHE_DIR'];
    final base =
        argResults!.option('base') ??
        (throw GateError('$name: missing --base=<value>\n$usage'));
    final hasCache = cacheDir != null && cacheDir.isNotEmpty;
    return workspaceGate(
      ws,
      GetIt.instance<GitRepositoryInterface>(),
      'chain-gate',
      base,
      atBase: hasCache
          ? (files) => GetIt.instance<BaseTests>().runAtBase(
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
      coverageFloor: coverageFloorOf(ws, arg(0, 'topic')),
    );
  }

  @override
  String reportName(GateResult result) => 'chain-gate-${arg(1, 'chain')}';
}
