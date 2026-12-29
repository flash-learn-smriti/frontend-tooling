import 'package:agentctl/src/chain/presentation/step_deps.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart'
    show RepoForProvider;
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class StepDepsCommand extends GateCommand {
  StepDepsCommand({
    required super.workspaceOf,
    required this.repoForOf,
    required this.host,
    required this.clock,
  });

  final RepoForProvider repoForOf;
  final HostEnvironment host;
  final Clock clock;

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
    repoFor: repoForOf(),
    host: host,
    clock: clock,
  );
}
