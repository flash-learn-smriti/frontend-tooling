import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `new-spec`.
@Injectable(as: AgentctlCommand)
class NewSpecCommand extends GateCommand {
  @override
  String get name => 'new-spec';

  @override
  String get description => 'scaffold docs/specs/<name>/requirements.md';

  @override
  Future<GateResult> gate() {
    final rest = argResults!.rest;
    return newSpec(
      workspace,
      GetIt.instance<GitRepositoryInterface>(),
      arg(0, 'name'),
      rest.length > 1 ? rest[1] : null,
      GetIt.instance<Clock>().now(),
    );
  }
}
