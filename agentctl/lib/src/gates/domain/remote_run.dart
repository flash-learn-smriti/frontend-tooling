import 'package:agentctl/src/workspace/domain/shell.dart';

/// The outcome of one command on a remote host. `result` is null when the
/// host could not be reached; `notes` lists restore steps that failed.
class RemoteRun {
  const RemoteRun({
    required this.reachable,
    this.result,
    this.notes = const <String>[],
  });

  final bool reachable;
  final ProcResult? result;
  final List<String> notes;
}
