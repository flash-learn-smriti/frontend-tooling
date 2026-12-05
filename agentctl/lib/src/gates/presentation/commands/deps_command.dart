import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: AgentctlCommand)
class DepsCommand extends GateCommand {
  @override
  String get name => 'deps';

  @override
  String get description =>
      'validate changed pubspecs, then flutter pub get (the post-edit hook; '
      'no sandbox)';

  @override
  Future<GateResult> gate() {
    final HostEnvironment host = GetIt.instance<HostEnvironment>();
    return deps(
      workspace,
      host: host,
      clock: GetIt.instance<Clock>(),
      selfHosting: host['AGENT_SELF_HOSTING'] == '1',
      git: GetIt.instance<GitRepositoryInterface>(),
    );
  }
}
