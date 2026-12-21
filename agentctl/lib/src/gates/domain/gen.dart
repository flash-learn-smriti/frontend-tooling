/// ponytail: `gen <package>` imports no other agentctl file, since a freezed
/// part added to an imported class leaves agentctl uncompilable until codegen
/// has run.
library;

import 'dart:convert';

import 'package:path/path.dart' as p;

typedef GenRun = Future<({int exitCode, String output})> Function(
  String exe,
  List<String> args,
  String cwd,
);

typedef GenOutcome = ({bool ok, String summary, List<String> errors});

class GenUsageError implements Exception {
  GenUsageError(this.message);

  final String message;

  @override
  String toString() => message;
}

Future<GenOutcome> generatePackage(
  String package, {
  required bool Function(String path) exists,
  required String Function(String path) read,
  required GenRun run,
  String? env = 'dev',
  List<String> packageRoots = const <String>['packages/', 'apps/'],
}) async {
  final String dir =
      <String>[
        package,
        for (final String root in packageRoots) '$root$package',
      ].firstWhere(
        (String d) => exists(p.posix.join(d, 'pubspec.yaml')),
        orElse: () => throw GenUsageError('gen: no package $package'),
      );
  final List<String> ran = <String>[];
  final List<String> errors = <String>[];
  if (read('$dir/pubspec.yaml')
      .contains(RegExp(r'^\s+build_runner:', multiLine: true))) {
    final ({int exitCode, String output}) r = await run('dart', <String>[
      'run',
      'build_runner',
      'build',
      '--delete-conflicting-outputs',
      if (env != null) '--define=envied_generator:envied=path=env/.env.$env',
    ], dir);
    ran.add('build_runner');
    if (r.exitCode != 0) {
      errors.addAll(_errorLines(r.output));
    }
  }
  if (exists('$dir/l10n.yaml')) {
    final ({int exitCode, String output}) r = await run('flutter', <String>[
      'gen-l10n',
    ], dir);
    ran.add('gen-l10n');
    if (r.exitCode != 0) {
      errors.addAll(_errorLines(r.output));
    }
  }
  return (
    ok: errors.isEmpty,
    summary: ran.isEmpty
        ? '$dir has nothing to generate'
        : '${ran.join(' + ')} in $dir: ${errors.isEmpty ? 'ok' : 'failed'}',
    errors: errors.take(30).toList(),
  );
}

final RegExp _error = RegExp(r'SEVERE|\berror\b|Error:', caseSensitive: false);

List<String> _errorLines(String output) {
  final List<String> lines = <String>[
    for (final String l in output.split('\n'))
      if (_error.hasMatch(l)) l.trim(),
  ];
  return lines.isEmpty ? <String>[_tail(output, 10)] : lines;
}

/// ponytail: Copies `tail` from `workspace/domain/shell.dart` rather than
/// importing it, because this file must import no other agentctl file.
String _tail(String text, int lines) {
  final List<String> all = const LineSplitter().convert(
    text
        .replaceAll('\r', '\n')
        .replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), ''),
  );
  return all.skip(all.length > lines ? all.length - lines : 0).join('\n');
}
