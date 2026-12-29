import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/presentation/docs_check.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class DocsCheckCommand extends GateCommand {
  DocsCheckCommand({required super.workspaceOf, required this.gitOf});

  final Provide<GitRepositoryInterface> gitOf;

  @override
  String get name => 'docs-check';

  @override
  String get description =>
      'vault links, names, placement, frontmatter; no retired paths';

  @override
  Future<GateResult> gate() => docsCheck(workspace, gitOf());
}
