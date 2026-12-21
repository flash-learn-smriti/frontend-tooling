import 'dart:convert';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/cli/agentctl_runner.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';

import 'recording_shell.dart';

class CommandHarness {
  CommandHarness() {
    GetIt.instance.registerSingleton<HostEnvironment>(
      const MapHostEnvironment(<String, String>{}),
    );
    GetIt.instance.registerSingleton<Workspace>(
      Workspace('/w', RecordingShell(), files: files),
    );
  }

  final MemoryFileStore files = MemoryFileStore();
  final StringBuffer out = StringBuffer();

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
