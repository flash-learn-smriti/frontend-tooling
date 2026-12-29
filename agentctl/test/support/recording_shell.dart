import 'dart:io';

import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:mocktail/mocktail.dart';

class RecordingShell extends Fake implements Shell {
  RecordingShell({this.passThrough});

  final bool Function(String exe, List<String> args)? passThrough;

  final List<(String, List<dynamic>)> calls = <(String, List<String>)>[];

  final List<Map<String, String>> envs = <Map<String, String>>[];

  final List<String?> cwds = <String?>[];

  final List<Duration?> timeouts = <Duration?>[];

  final List<Settle?> settles = <Settle?>[];

  final List<String?> inputs = <String?>[];
  final List<
    (bool Function(String, List<String>), ProcResult Function(List<String>))
  >
  _replies =
      <
        (bool Function(String, List<String>), ProcResult Function(List<String>))
      >[];

  void on(bool Function(String exe, List<String> args) matcher, ProcResult r) =>
      _replies.add((matcher, (_) => r));

  void onCall(
    bool Function(String exe, List<String> args) matcher,
    ProcResult Function(List<String> args) reply,
  ) => _replies.add((matcher, reply));

  void onEach(
    bool Function(String exe, List<String> args) matcher,
    List<ProcResult> results,
  ) {
    int i = 0;
    _replies.add((matcher, (_) => results[i < results.length - 1 ? i++ : i]));
  }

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
    if (passThrough?.call(executable, args) ?? false) {
      return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
    }
    calls.add((executable, args));
    envs.add(env);
    cwds.add(cwd);
    timeouts.add(timeout);
    settles.add(settle);
    inputs.add(_inputOf(args));
    for (final (
          bool Function(String, List<String>) matches,
          ProcResult Function(List<String>) reply,
        )
        in _replies.reversed) {
      if (matches(executable, args)) {
        return reply(args);
      }
    }
    return const ProcResult(0, '', '');
  }

  String? _inputOf(List<String> args) {
    for (final String a in args) {
      final File file = File(a);
      if (file.parent.path.contains('agentctl_gh_') && file.existsSync()) {
        return file.readAsStringSync();
      }
    }
    return null;
  }
}
