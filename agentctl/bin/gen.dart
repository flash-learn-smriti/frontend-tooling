import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/gates/domain/gen.dart';
import 'package:path/path.dart' as p;

/// `dart run tool/agentctl/bin/gen.dart <package>`, from the repo root: what
/// `agentctl gen` does, compiling only the gen command (see `gen.dart`).
Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('usage: dart run tool/agentctl/bin/gen.dart <package>');
    exitCode = 2;
    return;
  }
  try {
    final r = await generateOnDisk(Directory.current.path, args.single);
    stdout.writeln(
      jsonEncode({
        'gate': 'gen',
        'ok': r.ok,
        'summary': r.summary,
        if (r.errors.isNotEmpty) 'errors': r.errors,
      }),
    );
    exitCode = r.ok ? 0 : 1;
  } on GenUsageError catch (e) {
    stdout.writeln(
      jsonEncode({'gate': 'gen', 'ok': false, 'error': e.message}),
    );
    exitCode = 2;
  }
}

/// [generatePackage] on the real disk under [root].
Future<GenOutcome> generateOnDisk(String root, String package) =>
    generatePackage(
      package,
      exists: (path) => File(p.join(root, path)).existsSync(),
      read: (path) => File(p.join(root, path)).readAsStringSync(),
      run: (exe, args, cwd) async {
        final r = await Process.run(
          exe,
          args,
          workingDirectory: p.join(root, cwd),
        );
        return (exitCode: r.exitCode, output: '${r.stdout}${r.stderr}');
      },
      env: Platform.environment['ENV'] ?? 'dev',
    );
