import 'dart:io';

import 'package:path/path.dart' as p;

class AgentctlBinary {
  late final Directory tmp;
  late final String _exe;

  late final Directory checkout;

  Future<ProcessResult> compile(String prefix) async {
    tmp = Directory.systemTemp.createTempSync(prefix);
    _exe = p.join(tmp.path, 'agentctl');
    checkout = Directory(p.join(tmp.path, 'checkout'));
    await resetCheckout();
    return Process.run(Platform.resolvedExecutable, <String>[
      'compile',
      'exe',
      p.join(Directory.current.path, 'bin', 'agentctl.dart'),
      '-o',
      _exe,
    ]);
  }

  Future<ProcessResult> resetCheckout() async {
    if (checkout.existsSync()) {
      checkout.deleteSync(recursive: true);
    }
    checkout.createSync();
    return Process.run('git', <String>[
      'init',
      '-q',
    ], workingDirectory: checkout.path);
  }

  Future<ProcessResult> run(List<String> args) => Process.run(
    _exe,
    args,
    workingDirectory: checkout.path,
    environment: <String, String>{
      'XDG_STATE_HOME': p.join(tmp.path, 'state'),
      'AGENTCTL_HOME': Directory.current.path,
    },
  );

  void dispose() {
    if (tmp.existsSync()) {
      tmp.deleteSync(recursive: true);
    }
  }
}
