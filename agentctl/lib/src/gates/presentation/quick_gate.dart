import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/gates/presentation/test_snapshots.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

String _name(String declaration) =>
    declaration.substring(declaration.indexOf(': ') + 2);

Future<List<String>> _analyzeAndTest(
  Workspace ws,
  List<String> dirs,
  Map<String, Object?> details,
  List<Change> changes,
) async {
  final problems = <String>[];
  final diagnostics = await analyze(ws, dirs);
  if (diagnostics.isNotEmpty) {
    problems.add('${diagnostics.length} analyzer diagnostic(s)');
    details['diagnostics'] = [for (final d in diagnostics.take(40)) '$d'];
  }
  for (final dir in dirs) {
    if (!ws.exists('$dir/test')) continue;
    // ponytail: a package without the Flutter SDK runs only the test files
    // changed since `since`; its whole suite belongs to the chain gate.
    final files = usesFlutter(ws, dir)
        ? const <String>[]
        : _changedTests(ws, dir, changes);
    if (!usesFlutter(ws, dir) && files.isEmpty) continue;
    final run = await runFlutterTests(ws, dir, files);
    if (!run.allPassed) {
      problems.add(
        run.compiled
            ? '$dir: ${run.failing.length} test(s) fail'
            : '$dir: tests do not compile',
      );
      details['$dir.failing'] = [for (final t in run.failing.take(20)) t.name];
      details['$dir.output'] = run.rawTail;
    }
  }
  return problems;
}

/// The test files of [dir] among [changes] that still exist, package-relative.
List<String> _changedTests(Workspace ws, String dir, List<Change> changes) => [
  for (final c in changes)
    if (c.status != 'D' &&
        c.path.startsWith('$dir/test/') &&
        c.path.endsWith('_test.dart') &&
        ws.exists(c.path))
      p.posix.relative(c.path, from: dir),
]..sort();

/// The test declarations of [snapshot] as `(file, declaration)` pairs.
Iterable<(String, String)> _declarations(Map<String, Object?> snapshot) => [
  for (final MapEntry(:key, :value) in snapshot.entries)
    for (final d
        in ((value! as Map<String, Object?>)['tests']! as List).cast<String>())
      (key, d),
];

/// Whether [now] declares a test that [before] does not, by name: a new case
/// in an old file counts, and so does one in a new file.
bool _gainedTest(Map<String, Object?> before, Map<String, Object?> now) {
  final known = {for (final (_, d) in _declarations(before)) _name(d)};
  return _declarations(now).any((e) => !known.contains(_name(e.$2)));
}

/// The test names and test file paths a finding's `remove_tests` allows
/// removing, from the JSON list the orchestrator wrote at [path].
Set<String> readAllowRemoved(String path, {required FileStore files}) {
  if (!files.exists(path)) {
    throw GateError('--allow-removed: $path does not exist');
  }
  try {
    final json = jsonDecode(files.read(path).orThrow());
    if (json is List && json.every((e) => e is String)) {
      return json.cast<String>().toSet();
    }
  } on FormatException {
    // Reported below with the other shapes it is not.
  }
  throw GateError('--allow-removed: $path is not a JSON list of strings');
}

/// The fixer's quick check: every package changed since [since] analyzes
/// clean and passes its tests, and no test was removed or weakened except the
/// ones [allowRemoved] names. With [requireNewTest] (a package dir), that
/// package must also have gained a test since [since].
Future<GateResult> quick(
  Workspace ws,
  GitRepositoryInterface git,
  String since, {
  String? requireNewTest,
  Set<String> allowRemoved = const {},
}) async {
  final changes = await git.changesSince(since).orThrow();
  final dirs = {
    for (final c in changes) ?Workspace.owningPackage(c.path),
  }.toList()..sort();
  final details = <String, Object?>{};
  final drift = snapshotRegressions(
    await snapshotAt(git, since, dirs),
    snapshotNow(ws, dirs),
    allowAdditions: true,
    allowRemoved: allowRemoved,
  );
  var missingTest = false;
  if (requireNewTest != null) {
    missingTest = !_gainedTest(
      await snapshotAt(git, since, [requireNewTest]),
      snapshotNow(ws, [requireNewTest]),
    );
  }
  final problems = [
    if (drift.isNotEmpty) 'tests removed or weakened',
    if (missingTest) 'no test was added for the fix',
    ...await _analyzeAndTest(ws, dirs, details, changes),
  ];
  return GateResult(
    'quick',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'quick: ${dirs.isEmpty ? 'nothing changed' : dirs.join(', ')} green'
        : problems.join('; '),
    data: {'packages': dirs, 'test_drift': drift, ...details},
  );
}
