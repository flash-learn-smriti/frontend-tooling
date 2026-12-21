import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/cli/agentctl_command.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:args/command_runner.dart';

class AgentctlRunner extends CommandRunner<int> {
  AgentctlRunner(Iterable<AgentctlCommand> commands, {StringSink? out})
    : _out = out ?? stdout,
      super(
        'agentctl',
        'The deterministic gates and orchestrator of the agent workflow.',
      ) {
    for (final AgentctlCommand c in commands) {
      if (out != null) {
        c.out = out;
      }
      addCommand(c);
    }
  }

  final StringSink _out;

  Future<int> dispatch(List<String> argv) async {
    final String first = argv.isEmpty ? '' : argv.first;
    final bool known = commands.containsKey(first);
    try {
      return await run(argv) ?? 0;
    } on GateError catch (e) {
      return _fail(known ? first : '', e.message);
    } on UsageException catch (e) {
      final String message = known
          ? '$first: ${e.message}\n${e.usage}'
          : 'unknown command "$first"\n${e.usage}';
      return _fail(first, message);
    }
  }

  int _fail(String gate, String error) {
    _out.writeln(
      jsonEncode(<String, Object>{'gate': gate, 'ok': false, 'error': error}),
    );
    return 2;
  }
}
