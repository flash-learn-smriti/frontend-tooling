import 'package:agentctl/src/chain/presentation/step_deps.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `step-deps <topic> <CC-SS>`.
@Injectable(as: AgentctlCommand)
class StepDepsCommand extends GateCommand {
  @override
  String get name => 'step-deps';

  @override
  String get description =>
      "apply a human step's deps: and version:, committed like the deps phase";

  @override
  Future<GateResult> gate() => stepDeps(
    workspace,
    arg(0, 'topic'),
    arg(1, 'step'),
    repoFor: GetIt.instance<RepoFor>(),
    host: GetIt.instance<HostEnvironment>(),
    clock: GetIt.instance<Clock>(),
  );
}
