import 'package:agentctl/src/commands/docs_check.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/result.dart';
import 'package:injectable/injectable.dart';

/// `docs-check`.
@Injectable(as: AgentctlCommand)
class DocsCheckCommand extends GateCommand {
  @override
  String get name => 'docs-check';

  @override
  String get description =>
      'vault links, names, placement, frontmatter; no retired paths';

  @override
  Future<GateResult> gate() => docsCheck(workspace);
}
