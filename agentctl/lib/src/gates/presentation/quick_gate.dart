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
  final List<String> problems = <String>[];
  final List<Diagnostic> diagnostics = await analyze(ws, dirs);
  if (diagnostics.isNotEmpty) {
    problems.add('${diagnostics.length} analyzer diagnostic(s)');
    details['diagnostics'] = <String>[
      for (final Diagnostic d in diagnostics.take(40)) '$d',
    ];
  }
  for (final String dir in dirs) {
    if (!ws.exists('$dir/test')) {
      continue;
    }
    final String? problem = await _dirTestProblem(ws, dir, changes, details);
    if (problem != null) {
      problems.add(problem);
    }
  }
  return problems;
}

Future<String?> _dirTestProblem(
  Workspace ws,
  String dir,
  List<Change> changes,
  Map<String, Object?> details,
) async {
  // ponytail: a package without the Flutter SDK runs only the test files
  // changed since `since`; its whole suite belongs to the chain gate.
  final bool flutter = usesFlutter(ws, dir);
  final List<String> files = flutter
      ? const <String>[]
      : _changedTests(ws, dir, changes);
  if (!flutter && files.isEmpty) {
    return null;
  }
  final TestRun run = await runFlutterTests(ws, dir, files);
  if (run.allPassed) {
    return null;
  }
  details['$dir.failing'] = <String>[
    for (final TestOutcome t in run.failing.take(20)) t.name,
  ];
  details['$dir.output'] = run.rawTail;
  return run.compiled
      ? '$dir: ${run.failing.length} test(s) fail'
      : '$dir: tests do not compile';
}

List<String> _changedTests(Workspace ws, String dir, List<Change> changes) =>
    <String>[
      for (final Change c in changes)
        if (c.status != 'D' &&
            c.path.startsWith('$dir/test/') &&
            c.path.endsWith('_test.dart') &&
            ws.exists(c.path))
          p.posix.relative(c.path, from: dir),
    ]..sort();

Iterable<(String, String)> _declarations(Map<String, Object?> snapshot) =>
    <(String, String)>[
      for (final MapEntry<String, Object?>(:String key, :Object? value)
          in snapshot.entries)
        for (final String d
            in ((value! as Map<String, Object?>)['tests']! as List<Object?>)
                .cast<String>())
          (key, d),
    ];

bool _gainedTest(Map<String, Object?> before, Map<String, Object?> now) {
  final Set<String> known = <String>{
    for (final (_, String d) in _declarations(before)) _name(d),
  };
  return _declarations(now)
      .any(((String, String) e) => !known.contains(_name(e.$2)));
}

Set<String> readAllowRemoved(String path, {required FileStore files}) {
  if (!files.exists(path)) {
    throw GateError('--allow-removed: $path does not exist');
  }
  try {
    final Object? json = jsonDecode(files.read(path).orThrow());
    if (json is List && json.every((Object? e) => e is String)) {
      return json.cast<String>().toSet();
    }
  } on FormatException catch (_) {}
  throw GateError('--allow-removed: $path is not a JSON list of strings');
}

Future<GateResult> quick(
  Workspace ws,
  GitRepositoryInterface git,
  String since, {
  String? requireNewTest,
  Set<String> allowRemoved = const <String>{},
}) async {
  final List<Change> changes = await git.changesSince(since).orThrow();
  final List<String> dirs = <String>{
    for (final Change c in changes) ?Workspace.owningPackage(c.path),
  }.toList()..sort();
  final Map<String, Object?> details = <String, Object?>{};
  final List<String> drift = snapshotRegressions(
    await snapshotAt(git, since, dirs),
    snapshotNow(ws, dirs),
    allowAdditions: true,
    allowRemoved: allowRemoved,
  );
  bool missingTest = false;
  if (requireNewTest != null) {
    missingTest = !_gainedTest(
      await snapshotAt(git, since, <String>[requireNewTest]),
      snapshotNow(ws, <String>[requireNewTest]),
    );
  }
  final List<String> problems = <String>[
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
    data: <String, Object?>{'packages': dirs, 'test_drift': drift, ...details},
  );
}
