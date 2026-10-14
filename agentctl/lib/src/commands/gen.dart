/// `gen <package>`: `build_runner` and `flutter gen-l10n` in one package —
/// never the workspace-wide `just codegen`, which rewrites other packages'
/// generated files — reporting only error lines.
///
/// `bin/gen.dart` runs this without the rest of agentctl (`gen_entry_test`
/// pins its imports): a self-hosted step that adds a freezed part to a class
/// agentctl imports leaves agentctl uncompilable until codegen has run.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../result.dart';
import '../workspace/domain/shell.dart' show tail;

/// Runs [exe] with [args] in the root-relative directory [cwd].
typedef GenRun = Future<({int exitCode, String output})> Function(
  String exe,
  List<String> args,
  String cwd,
);

/// [exists] and [read] take root-relative paths.
Future<GateResult> generatePackage(
  String package, {
  required bool Function(String path) exists,
  required String Function(String path) read,
  required GenRun run,
  String env = 'dev',
}) async {
  final dir = [package, 'packages/$package', 'apps/$package'].firstWhere(
    (d) => exists(p.posix.join(d, 'pubspec.yaml')),
    orElse: () => throw GateError('gen: no package $package'),
  );
  final ran = <String>[];
  final errors = <String>[];
  if (read('$dir/pubspec.yaml')
      .contains(RegExp(r'^\s+build_runner:', multiLine: true))) {
    final r = await run('dart', [
      'run',
      'build_runner',
      'build',
      '--delete-conflicting-outputs',
      '--define=envied_generator:envied=path=env/.env.$env',
    ], dir);
    ran.add('build_runner');
    if (r.exitCode != 0) errors.addAll(_errorLines(r.output));
  }
  if (exists('$dir/l10n.yaml')) {
    final r = await run('flutter', ['gen-l10n'], dir);
    ran.add('gen-l10n');
    if (r.exitCode != 0) errors.addAll(_errorLines(r.output));
  }
  return GateResult(
    'gen',
    ok: errors.isEmpty,
    summary: ran.isEmpty
        ? '$dir has nothing to generate'
        : '${ran.join(' + ')} in $dir: ${errors.isEmpty ? 'ok' : 'failed'}',
    data: {if (errors.isNotEmpty) 'errors': errors.take(30).toList()},
  );
}

/// [generatePackage] on the real disk under [root].
Future<GateResult> generateOnDisk(String root, String package) =>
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

final _error = RegExp(r'SEVERE|\berror\b|Error:', caseSensitive: false);

List<String> _errorLines(String output) {
  final lines = [
    for (final l in output.split('\n'))
      if (_error.hasMatch(l)) l.trim(),
  ];
  return lines.isEmpty ? [tail(output, 10)] : lines;
}
