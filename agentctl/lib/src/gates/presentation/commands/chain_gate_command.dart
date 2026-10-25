import 'dart:io';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/gate_cache.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/spec.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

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
    final cacheDir = Platform.environment['AGENT_CACHE_DIR'];
    return workspaceGate(
      ws,
      GetIt.instance<GitRepositoryInterface>(),
      'chain-gate',
      argResults!.option('base') ??
          (throw GateError('$name: missing --base=<value>\n$usage')),
      cache: cacheDir == null || cacheDir.isEmpty
          ? null
          : GateCache(cacheDir, arg(1, 'chain'), files: ws.files),
      noCache: argResults!.flag('no-cache'),
      coverageFloor: coverageFloorOf(ws, arg(0, 'topic')),
    );
  }

  @override
  String reportName(GateResult result) => 'chain-gate-${arg(1, 'chain')}';
}
