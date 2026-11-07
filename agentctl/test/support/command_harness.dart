import 'dart:convert';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';

import 'recording_shell.dart';

/// Dispatches one command in-process against a `/w` workspace registered in
/// the global GetIt; call `GetIt.instance.reset` in `tearDown`.
class CommandHarness {
  CommandHarness() {
    GetIt.instance.registerSingleton<HostEnvironment>(
      const MapHostEnvironment({}),
    );
    GetIt.instance.registerSingleton<Workspace>(
      Workspace('/w', RecordingShell(), files: files),
    );
  }

  final MemoryFileStore files = MemoryFileStore();
  final StringBuffer out = StringBuffer();

  /// The exit code of [command] given [args].
  Future<int> dispatch(AgentctlCommand command, List<String> args) =>
      AgentctlRunner([command], out: out).dispatch([command.name, ...args]);

  /// The first line of the printed JSON error.
  String get firstErrorLine {
    final line = jsonDecode(out.toString().trim()) as Map<String, Object?>;
    return (line['error']! as String).split('\n').first;
  }
}
