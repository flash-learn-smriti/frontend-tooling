/// Compact stand-ins for `flutter test` and codegen that writer agents run
/// instead of the raw commands: their output is re-sent on every later turn,
/// so it carries only what failed (W54).
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../flutter_tests.dart';
import '../result.dart';
import '../shell.dart' show tail;
import '../workspace.dart';

/// Lines of one failing test's error that `t` keeps.
const errorLines = 8;

/// Failing tests `t` lists.
const maxFailing = 10;

/// `agentctl t <test files>`: runs workspace-relative test [files], each from
/// its package, and lists only the failures with the head of their errors.
Future<GateResult> testFiles(Workspace ws, List<String> files) async {
  if (files.isEmpty) throw GateError('t: name the test files to run');
  final byPackage = <String, List<String>>{};
  for (final file in files) {
    final dir = Workspace.owningPackage(file);
    if (dir == null || !file.endsWith('_test.dart')) {
      throw GateError('t: $file is not a package test file (*_test.dart)');
    }
    byPackage.putIfAbsent(dir, () => []).add(p.posix.relative(file, from: dir));
  }
  var passed = 0;
  final failing = <String>[];
  final loadErrors = <String>[];
  for (final MapEntry(key: dir, value: rel) in byPackage.entries) {
    final run = await runFlutterTests(ws, dir, rel);
    passed += run.tests.where((t) => t.passed).length;
    for (final e in run.loadErrors) {
      loadErrors.add('$dir: ${_head(e)}');
    }
    for (final t in run.failing) {
      final file = '$dir/${t.file.substring(t.file.indexOf('test/'))}';
      final error = t.errors.isEmpty ? '' : '\n${_head(t.errors.first)}';
      failing.add('$file: ${t.name}$error');
    }
  }
  final ok = failing.isEmpty && loadErrors.isEmpty;
  return GateResult(
    't',
    ok: ok,
    summary: [
      '$passed passed',
      if (failing.isNotEmpty) '${failing.length} failed',
      if (loadErrors.isNotEmpty) '${loadErrors.length} did not compile',
    ].join(', '),
    data: {
      'passed': passed,
      if (failing.isNotEmpty) 'failing': failing.take(maxFailing).toList(),
      if (loadErrors.isNotEmpty) 'load_errors': loadErrors,
    },
  );
}

String _head(String error) {
  final lines = error.trim().split('\n');
  return [
    ...lines.take(errorLines),
    if (lines.length > errorLines) '… ${lines.length - errorLines} more lines',
  ].join('\n');
}

/// `agentctl gen <package>`: `build_runner` and `flutter gen-l10n` in one
/// package — never the workspace-wide `just codegen`, which rewrites other
/// packages' generated files — reporting only error lines.
Future<GateResult> generate(Workspace ws, String package) async {
  final dir =
      ws.packageDir(package) ?? (throw GateError('gen: no package $package'));
  final ran = <String>[];
  final errors = <String>[];
  if (ws
      .read('$dir/pubspec.yaml')
      .contains(RegExp(r'^\s+build_runner:', multiLine: true))) {
    final env = Platform.environment['ENV'] ?? 'dev';
    final r = await ws.run('dart', [
      'run',
      'build_runner',
      'build',
      '--delete-conflicting-outputs',
      '--define=envied_generator:envied=path=env/.env.$env',
    ], cwd: dir);
    ran.add('build_runner');
    if (!r.ok) errors.addAll(_errorLines(r.output));
  }
  if (ws.exists('$dir/l10n.yaml')) {
    final r = await ws.run('flutter', ['gen-l10n'], cwd: dir);
    ran.add('gen-l10n');
    if (!r.ok) errors.addAll(_errorLines(r.output));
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

final _error = RegExp(r'SEVERE|\berror\b|Error:', caseSensitive: false);

List<String> _errorLines(String output) {
  final lines = [
    for (final l in output.split('\n'))
      if (_error.hasMatch(l)) l.trim(),
  ];
  return lines.isEmpty ? [tail(output, 10)] : lines;
}
