import 'dart:convert';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

import 'recording_shell.dart';

Provide<T> provided<T>(T value) => Provide<T>(() => value);

Provide<T> notProvided<T>() =>
    Provide<T>(() => throw StateError('$T is not provided in this test'));

class CommandHarness {
  final HostEnvironment host = const MapHostEnvironment(<String, String>{});
  final MemoryFileStore files = MemoryFileStore();
  final StringBuffer out = StringBuffer();

  late final Provide<Workspace> workspaceOf = provided(
    Workspace('/w', RecordingShell(), files: files),
  );

  Future<int> dispatch(AgentctlCommand command, List<String> args) =>
      AgentctlRunner(<AgentctlCommand>[
        command,
      ], out: out).dispatch(<String>[command.name, ...args]);

  String get firstErrorLine {
    final Map<String, Object?> line =
        jsonDecode(out.toString().trim()) as Map<String, Object?>;
    return (line['error']! as String).split('\n').first;
  }
}
