import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/presentation/migrate_notes.dart';
import 'package:agentctl/src/plan/presentation/plan_check.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class MigrateNotesCommand extends GateCommand {
  MigrateNotesCommand({
    required super.workspaceOf,
    required this.gitHubOf,
    required this.gitOf,
    required this.configFiles,
  }) {
    argParser.addFlag('force', negatable: false);
  }

  final Provide<GitHubRepositoryInterface> gitHubOf;
  final Provide<GitRepositoryInterface> gitOf;
  final ConfigFiles configFiles;

  @override
  String get name => 'migrate-notes';

  @override
  String get description =>
      'convert a finished spec into behaviour and decision notes; '
      '--force: skip the merged-PR check';

  @override
  Future<GateResult> gate() {
    final String topic = arg(0, 'topic');
    return migrateNotes(
      workspace,
      topic,
      gh: gitHubOf(),
      force: argResults!.flag('force'),
      planIssues: () async {
        final GateResult result = await planCheck(
          workspace,
          gitOf(),
          topic,
          configFiles: configFiles,
        );
        return (result.data['issues']! as List<dynamic>).cast<String>();
      },
    );
  }
}
