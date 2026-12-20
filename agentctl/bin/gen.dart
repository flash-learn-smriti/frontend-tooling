import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/gates/domain/gen.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    stderr.writeln('usage: dart run <agentctl>/bin/gen.dart <package>');
    exitCode = 2;
    return;
  }
  try {
    final GenOutcome r = await generateOnDisk(
      Directory.current.path,
      args.single,
    );
    stdout.writeln(
      jsonEncode(<String, Object>{
        'gate': 'gen',
        'ok': r.ok,
        'summary': r.summary,
        if (r.errors.isNotEmpty) 'errors': r.errors,
      }),
    );
    exitCode = r.ok ? 0 : 1;
  } on GenUsageError catch (e) {
    stdout.writeln(
      jsonEncode(<String, Object>{
        'gate': 'gen',
        'ok': false,
        'error': e.message,
      }),
    );
    exitCode = 2;
  }
}

Future<GenOutcome> generateOnDisk(String root, String package) =>
    generatePackage(
      package,
      exists: (String path) => File(p.join(root, path)).existsSync(),
      read: (String path) => File(p.join(root, path)).readAsStringSync(),
      run: (String exe, List<String> args, String cwd) async {
        final ProcessResult r = await Process.run(
          exe,
          args,
          workingDirectory: p.join(root, cwd),
        );
        return (exitCode: r.exitCode, output: '${r.stdout}${r.stderr}');
      },
      env: Platform.environment['AGENT_HOST_SDK'] == 'dart'
          ? null
          : Platform.environment['ENV'] ?? 'dev',
      packageRoots: <String>[
        for (final String r
            in (Platform.environment['AGENT_PACKAGE_ROOTS'] ??
                    'packages/ apps/')
                .split(' '))
          if (r.isNotEmpty) r,
      ],
    );
