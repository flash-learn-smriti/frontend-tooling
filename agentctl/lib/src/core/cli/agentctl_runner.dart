import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:args/command_runner.dart';

/// Dispatches every agentctl command.
class AgentctlRunner extends CommandRunner<int> {
  final StringSink _out;

  /// Adds [commands], each writing to [out] (stdout when null).
  AgentctlRunner(Iterable<AgentctlCommand> commands, {StringSink? out})
    : _out = out ?? stdout,
      super(
        'agentctl',
        'The deterministic gates and orchestrator of the agent workflow.',
      ) {
    for (final c in commands) {
      if (out != null) c.out = out;
      addCommand(c);
    }
  }

  /// The exit code: the command's; 0 for help; 2 with one JSON error line on
  /// out for an unknown command, a UsageException or a GateError.
  Future<int> dispatch(List<String> argv) async {
    final first = argv.isEmpty ? '' : argv.first;
    final known = commands.containsKey(first);
    try {
      return await run(argv) ?? 0;
    } on GateError catch (e) {
      return _fail(known ? first : '', e.message);
    } on UsageException catch (e) {
      final message = known
          ? '$first: ${e.message}\n${e.usage}'
          : 'unknown command "$first"\n${e.usage}';
      return _fail(first, message);
    }
  }

  int _fail(String gate, String error) {
    _out.writeln(jsonEncode({'gate': gate, 'ok': false, 'error': error}));
    return 2;
  }
}
