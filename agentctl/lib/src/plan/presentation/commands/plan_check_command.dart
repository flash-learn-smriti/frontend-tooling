import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/presentation/plan_check.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class PlanCheckCommand extends GateCommand {
  PlanCheckCommand({
    required super.workspaceOf,
    required this.gitOf,
    required this.configFiles,
  });

  final Provide<GitRepositoryInterface> gitOf;
  final ConfigFiles configFiles;

  @override
  String get name => 'plan-check';

  @override
  String get description => "validate plan.md + every step's frontmatter";

  @override
  Future<GateResult> gate() async =>
      planCheck(workspace, gitOf(), arg(0, 'topic'), configFiles: configFiles);
}
