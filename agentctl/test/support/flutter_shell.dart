import 'dart:convert';

import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:mocktail/mocktail.dart';

/// Real git, and a `flutter test` that reports [names] as one suite's tests,
/// all passing or, with [failing], all failing — except the names in
/// [passing], which pass. [errors] gives a failing name its error message.
class FlutterShell extends Fake implements Shell {
  FlutterShell(
    this.names, {
    this.failing = false,
    this.passing = const {},
    this.errors = const {},
    this.suitePath = 'test/answer_01_01_test.dart',
  });

  final List<String> names;
  final bool failing;
  final Set<String> passing;
  final String suitePath;
  final Map<String, String> errors;
  final flutterCalls = <List<String>>[];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const {},
    Duration? timeout,
    Settle? settle,
  }) async {
    if (executable != 'flutter') {
      return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
    }
    flutterCalls.add(args);
    final events = [
      {
        'type': 'suite',
        'suite': {'id': 0, 'path': suitePath},
      },
      for (final (i, n) in names.indexed) ...[
        {
          'type': 'testStart',
          'test': {'id': i + 1, 'name': n, 'suiteID': 0},
        },
        if (errors[n] case final message?)
          {'type': 'error', 'testID': i + 1, 'error': message},
        {
          'type': 'testDone',
          'testID': i + 1,
          'result': failing && !passing.contains(n) ? 'failure' : 'success',
        },
      ],
    ];
    return ProcResult(0, events.map(jsonEncode).join('\n'), '');
  }
}
