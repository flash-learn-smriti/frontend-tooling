import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `progress <topic> [<chain> <status>]`.
@Injectable(as: AgentctlCommand)
class ProgressCommand extends GateCommand {
  @override
  String get name => 'progress';

  @override
  String get description => 'refresh requirements.md Progress block';

  @override
  Future<GateResult> gate() {
    final rest = argResults!.rest;
    return progress(
      workspace,
      GetIt.instance<GitRepositoryInterface>(),
      arg(0, 'topic'),
      GetIt.instance<Clock>().now(),
      chain: rest.length > 1 ? _chain(rest[1]) : null,
      status: rest.length > 2 ? rest[2] : null,
    );
  }

  int _chain(String s) =>
      int.tryParse(s) ?? (throw GateError('"$s" is not a chain number'));
}
