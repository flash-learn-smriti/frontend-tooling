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
  List<String> packageRoots = const <String>['packages/', 'apps/'],
}) async {
  final String dir = _packageDir(package, packageRoots, exists);
  final List<_GenStep> steps = _stepsFor(
    dir,
    pubspec: read('$dir/pubspec.yaml'),
    hasL10n: exists('$dir/l10n.yaml'),
  );
  final List<String> errors = await _runSteps(steps, dir, run);
  return (
    ok: errors.isEmpty,
    summary: _summary(dir, steps, errors),
    errors: errors.take(30).toList(),
  );
}

String _packageDir(
  String package,
  List<String> packageRoots,
  bool Function(String path) exists,
) => <String>[package, for (final String root in packageRoots) '$root$package']
    .firstWhere(
      (String d) => exists(p.posix.join(d, 'pubspec.yaml')),
      orElse: () => throw GenUsageError('gen: no package $package'),
    );

Future<List<String>> _runSteps(
  List<_GenStep> steps,
  String dir,
  GenRun run,
) async {
  final List<String> errors = <String>[];
  for (final _GenStep step in steps) {
    final ({int exitCode, String output}) r = await run(
      step.exe,
      step.args,
      dir,
    );
    if (r.exitCode != 0) {
      errors.addAll(_errorLines(r.output));
    }
  }
  return errors;
}

class _GenStep {
  const _GenStep(this.name, this.exe, this.args);

  final String name;
  final String exe;
  final List<String> args;
}

List<_GenStep> _stepsFor(
  String dir, {
  required String pubspec,
  required bool hasL10n,
}) => <_GenStep>[
  if (_buildRunnerRe.hasMatch(pubspec))
    const _GenStep('build_runner', 'dart', <String>[
      'run',
      'build_runner',
      'build',
      '--delete-conflicting-outputs',
    ]),
  if (hasL10n) const _GenStep('gen-l10n', 'flutter', <String>['gen-l10n']),
];

final RegExp _buildRunnerRe = RegExp(r'^\s+build_runner:', multiLine: true);

String _summary(String dir, List<_GenStep> steps, List<String> errors) =>
    steps.isEmpty
    ? '$dir has nothing to generate'
    : '${steps.map((_GenStep s) => s.name).join(' + ')} in $dir: '
          '${errors.isEmpty ? 'ok' : 'failed'}';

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
