import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class NewSpecCommand extends GateCommand {
  NewSpecCommand({
    required super.workspaceOf,
    required this.gitOf,
    required this.clock,
  });

  final Provide<GitRepositoryInterface> gitOf;
  final Clock clock;

  @override
  String get name => 'new-spec';

  @override
  String get description => 'scaffold docs/specs/<name>/requirements.md';

  @override
  Future<GateResult> gate() {
    final List<String> rest = argResults!.rest;
    return newSpec(
      workspace,
      gitOf(),
      arg(0, 'name'),
      rest.length > 1 ? rest[1] : null,
      clock.now(),
    );
  }
}
