import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/presentation/migrate_notes.dart';
import 'package:agentctl/src/plan/presentation/plan_check.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class MigrateNotesCommand extends GateCommand {
  MigrateNotesCommand() {
    argParser.addFlag('force', negatable: false);
  }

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
      gh: GetIt.instance<GitHubRepositoryInterface>(),
      force: argResults!.flag('force'),
      planIssues: () async {
        final GateResult result = await planCheck(
          workspace,
          GetIt.instance<GitRepositoryInterface>(),
          topic,
          configFiles: GetIt.instance<ConfigFiles>(),
        );
        return (result.data['issues']! as List<dynamic>).cast<String>();
      },
    );
  }
}
