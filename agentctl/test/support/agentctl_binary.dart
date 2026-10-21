import 'dart:io';

import 'package:path/path.dart' as p;

/// A compiled `bin/agentctl.dart` plus a temp dir to run it in.
///
/// Call [compile] from `setUpAll` and [dispose] from `tearDownAll`. The
/// callers assert the exit codes of [compile] and [resetCheckout].
class AgentctlBinary {
  late final Directory tmp;
  late final String _exe;

  /// The working directory of every [run], a freshly initialised repository.
  late final Directory checkout;

  Future<ProcessResult> compile(String prefix) async {
    tmp = Directory.systemTemp.createTempSync(prefix);
    _exe = p.join(tmp.path, 'agentctl');
    checkout = Directory(p.join(tmp.path, 'checkout'));
    await resetCheckout();
    return Process.run(Platform.resolvedExecutable, [
      'compile',
      'exe',
      p.join(Directory.current.path, 'bin', 'agentctl.dart'),
      '-o',
      _exe,
    ]);
  }

  /// Recreates [checkout] as an empty repository.
  Future<ProcessResult> resetCheckout() async {
    if (checkout.existsSync()) checkout.deleteSync(recursive: true);
    checkout.createSync();
    return Process.run('git', ['init', '-q'], workingDirectory: checkout.path);
  }

  Future<ProcessResult> run(List<String> args) => Process.run(
    _exe,
    args,
    workingDirectory: checkout.path,
    environment: {'XDG_STATE_HOME': p.join(tmp.path, 'state')},
  );

  void dispose() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  }
}
