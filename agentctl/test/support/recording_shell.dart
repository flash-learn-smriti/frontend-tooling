import 'dart:io';

import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:mocktail/mocktail.dart';

/// A [Shell] that runs nothing: it records `(executable, args)` and answers
/// with the first [on] result whose matcher accepts the call, else success.
class RecordingShell extends Fake implements Shell {
  RecordingShell({this.passThrough});

  /// Calls it accepts run for real and are not recorded (git in a fixture).
  final bool Function(String exe, List<String> args)? passThrough;

  final calls = <(String, List<String>)>[];

  /// The env each call in [calls] added, in the same order.
  final envs = <Map<String, String>>[];

  /// The working directory each call in [calls] asked for, in the same order.
  final cwds = <String?>[];

  /// The timeout each call in [calls] asked for, in the same order.
  final timeouts = <Duration?>[];

  /// The settle each call in [calls] asked for, in the same order.
  final settles = <Settle?>[];

  /// What each call in [calls] was sent as a file (`gh … @INPUT`), read before
  /// the caller deletes it; null for a call without one.
  final inputs = <String?>[];
  final _replies =
      <
        (bool Function(String, List<String>), ProcResult Function(List<String>))
      >[];

  void on(bool Function(String exe, List<String> args) matcher, ProcResult r) =>
      _replies.add((matcher, (_) => r));

  /// [on] with a reply made from the call's args when it comes.
  void onCall(
    bool Function(String exe, List<String> args) matcher,
    ProcResult Function(List<String> args) reply,
  ) => _replies.add((matcher, reply));

  /// [on], but each result answers one matching call, in order; the last
  /// repeats once the rest are used.
  void onEach(
    bool Function(String exe, List<String> args) matcher,
    List<ProcResult> results,
  ) {
    var i = 0;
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
    Map<String, String> env = const {},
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
    for (final (matches, reply) in _replies) {
      if (matches(executable, args)) return reply(args);
    }
    return const ProcResult(0, '', '');
  }

  String? _inputOf(List<String> args) {
    for (final a in args) {
      final file = File(a);
      if (file.parent.path.contains('agentctl_gh_') && file.existsSync()) {
        return file.readAsStringSync();
      }
    }
    return null;
  }
}
