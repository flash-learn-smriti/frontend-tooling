import 'dart:io';

import 'package:agentctl/src/commands/deps.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/result.dart';
import 'package:injectable/injectable.dart';

/// `deps`.
@Injectable(as: AgentctlCommand)
class DepsCommand extends GateCommand {
  @override
  String get name => 'deps';

  @override
  String get description =>
      'validate changed pubspecs, then flutter pub get (the post-edit hook; '
      'no sandbox)';

  @override
  Future<GateResult> gate() => deps(
    workspace,
    selfHosting: Platform.environment['AGENT_SELF_HOSTING'] == '1',
  );
}
