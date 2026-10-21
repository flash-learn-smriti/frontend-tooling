import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/status.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

/// `status <topic>`.
@Injectable(as: AgentctlCommand)
class StatusCommand extends AgentctlCommand {
  @override
  String get name => 'status';

  @override
  String get description =>
      'what the run is doing: agent, gate, sleeping (until when) or DEAD';

  @override
  Future<int> run() async {
    final file = StatePaths.forTopic(arg(0, 'topic')).status;
    final record =
        StatusFile.read(file) ??
        (throw GateError('no run has written a status yet: $file'));
    final report = renderStatus(
      record,
      now: GetIt.instance<Clock>().now().toUtc(),
      alive: GetIt.instance<ProcessControl>().isAlive,
    );
    out.writeln(report.text);
    return report.dead ? 1 : 0;
  }
}
