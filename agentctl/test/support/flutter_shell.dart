import 'dart:convert';

import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:mocktail/mocktail.dart';

class FlutterShell extends Fake implements Shell {
  FlutterShell(
    this.names, {
    this.failing = false,
    this.passing = const <String>{},
    this.errors = const <String, String>{},
    this.suitePath = 'test/answer_01_01_test.dart',
    this.analyzer = const <String>[],
    this.fixesAnalyzer = false,
  });

  final List<String> names;
  final bool failing;
  final Set<String> passing;
  final String suitePath;
  final Map<String, String> errors;
  final List<String> analyzer;
  final bool fixesAnalyzer;
  final List<List<String>> flutterCalls = <List<String>>[];
  final List<List<String>> analyzeCalls = <List<String>>[];
  final List<List<String>> dartFixCalls = <List<String>>[];
  final List<List<String>> formatCalls = <List<String>>[];
  final List<String> order = <String>[];
  bool _fixed = false;

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) async {
    if (executable == 'dart' && args.contains('tool/ws_runner/bin/ws.dart')) {
      return const ProcResult(0, '', '');
    }
    if (executable == 'dart' && args.firstOrNull == 'analyze') {
      analyzeCalls.add(args);
      order.add('analyze');
      final List<String> found = _fixed ? const <String>[] : analyzer;
      return ProcResult(found.isEmpty ? 0 : 1, found.join('\n'), '');
    }
    if (executable == 'dart' && args.firstOrNull == 'fix') {
      dartFixCalls.add(args);
      order.add('fix');
      _fixed = _fixed || fixesAnalyzer;
      return const ProcResult(0, '', '');
    }
    if (executable == 'dart' && args.firstOrNull == 'format') {
      formatCalls.add(args);
      order.add('format');
      return const ProcResult(0, '', '');
    }
    if (executable != 'flutter') {
      return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
    }
    flutterCalls.add(args);
    final List<Map<String, Object>> events = <Map<String, Object>>[
      <String, Object>{
        'type': 'suite',
        'suite': <String, Object>{'id': 0, 'path': suitePath},
      },
      for (final (int i, String n) in names.indexed) ...<Map<String, Object>>[
        <String, Object>{
          'type': 'testStart',
          'test': <String, Object>{'id': i + 1, 'name': n, 'suiteID': 0},
        },
        if (errors[n] case final String message?)
          <String, Object>{'type': 'error', 'testID': i + 1, 'error': message},
        <String, Object>{
          'type': 'testDone',
          'testID': i + 1,
          'result': failing && !passing.contains(n) ? 'failure' : 'success',
        },
      ],
    ];
    return ProcResult(0, events.map(jsonEncode).join('\n'), '');
  }
}
