import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/commands/gen.dart';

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
