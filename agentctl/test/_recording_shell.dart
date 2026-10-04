import 'package:agentctl/src/shell.dart';

/// A [Shell] that runs nothing: it records `(executable, args)` and answers
/// with the first [on] result whose matcher accepts the call, else success.
class RecordingShell implements Shell {
  final calls = <(String, List<String>)>[];

  /// The env each call in [calls] added, in the same order.
  final envs = <Map<String, String>>[];
  final _replies = <(bool Function(String, List<String>), ProcResult)>[];

  void on(bool Function(String exe, List<String> args) matcher, ProcResult r) =>
      _replies.add((matcher, r));

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const {},
  }) async {
    calls.add((executable, args));
    envs.add(env);
    for (final (matches, reply) in _replies) {
      if (matches(executable, args)) return reply;
    }
    return const ProcResult(0, '', '');
  }
}
