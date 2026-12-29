import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

@Injectable(as: AgentctlCommand)
class StatusCommand extends AgentctlCommand {
  StatusCommand({
    required this.host,
    required this.files,
    required this.clock,
    required this.control,
  });

  final HostEnvironment host;
  final FileStore files;
  final Clock clock;
  final ProcessControl control;

  @override
  String get name => 'status';

  @override
  String get description =>
      'what the run is doing: agent, gate, sleeping (until when) or DEAD';

  @override
  Future<int> run() async {
    final String file = StatePaths.forTopic(
      arg(0, 'topic'),
      host: host,
      files: files,
    ).status;
    final Map<String, Object?> record =
        StatusFile.read(file, files: files, clock: clock) ??
        (throw GateError(
          'no run has written a status yet: ${p.normalize(file)}',
        ));
    final StatusReport report = renderStatus(
      record,
      now: clock.now().toUtc(),
      alive: control.isAlive,
    );
    out.writeln(report.text);
    return report.dead ? 1 : 0;
  }
}
