/// `gen <package>`: `build_runner` and `flutter gen-l10n` in one package —
/// never the workspace-wide `just codegen`, which rewrites other packages'
/// generated files — reporting only error lines.
///
/// `bin/gen.dart` runs this without the rest of agentctl, so it imports no
/// other agentctl file (`gen_entry_test` pins that): a self-hosted step that
/// adds a freezed part to a class agentctl imports leaves agentctl
/// uncompilable until codegen has run.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Runs [exe] with [args] in the root-relative directory [cwd].
typedef GenRun = Future<({int exitCode, String output})> Function(
  String exe,
  List<String> args,
  String cwd,
);

/// What a gen run did; [errors] holds only the failed tools' error lines.
typedef GenOutcome = ({bool ok, String summary, List<String> errors});

/// No `pubspec.yaml` at [package], `packages/<package>` or `apps/<package>`.
class GenUsageError implements Exception {
  GenUsageError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// [exists] and [read] take root-relative paths.
Future<GenOutcome> generatePackage(
  String package, {
  required bool Function(String path) exists,
  required String Function(String path) read,
  required GenRun run,
  String env = 'dev',
}) async {
  final dir = [package, 'packages/$package', 'apps/$package'].firstWhere(
    (d) => exists(p.posix.join(d, 'pubspec.yaml')),
    orElse: () => throw GenUsageError('gen: no package $package'),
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
  return (
    ok: errors.isEmpty,
    summary: ran.isEmpty
        ? '$dir has nothing to generate'
        : '${ran.join(' + ')} in $dir: ${errors.isEmpty ? 'ok' : 'failed'}',
    errors: errors.take(30).toList(),
  );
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

final _error = RegExp(r'SEVERE|\berror\b|Error:', caseSensitive: false);

List<String> _errorLines(String output) {
  final lines = [
    for (final l in output.split('\n'))
      if (_error.hasMatch(l)) l.trim(),
  ];
  return lines.isEmpty ? [_tail(output, 10)] : lines;
}

/// `tail` of `workspace/domain/shell.dart`, copied: this file imports none.
String _tail(String text, int lines) {
  final all = const LineSplitter().convert(
    text
        .replaceAll('\r', '\n')
        .replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), ''),
  );
  return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
}
