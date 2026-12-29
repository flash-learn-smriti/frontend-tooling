import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class RedCommand extends GateCommand {
  RedCommand({required super.workspaceOf, required this.gitOf}) {
    argParser.addFlag('fix', negatable: false);
  }

  final Provide<GitRepositoryInterface> gitOf;

  @override
  String get name => 'red';

  @override
  String get description => 'tests compile, planned cases exist, ≥1 fails';

  @override
  Future<GateResult> gate() async {
    final StepContext ctx = await StepContext.load(
      workspace,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: gitOf(),
    );
    return red(ctx, fix: argResults!.flag('fix'));
  }

  @override
  String reportName(GateResult result) =>
      '${arg(1, 'step')}-${argResults!.flag('fix') ? 'red-fix' : 'red'}';
}
