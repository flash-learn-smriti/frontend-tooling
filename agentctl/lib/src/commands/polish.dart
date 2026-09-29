import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../dart_source.dart';
import '../flutter_tests.dart';
import '../result.dart';
import '../shell.dart';
import '../step_context.dart';
import '../workspace.dart';

/// One analyzer diagnostic from `dart analyze --format=machine`.
class Diagnostic {
  Diagnostic(this.severity, this.code, this.path, this.line, this.message);

  static Diagnostic? parse(String line, String root) {
    final parts = line.split('|');
    if (parts.length < 8 || !{'INFO', 'WARNING', 'ERROR'}.contains(parts[0])) {
      return null;
    }
    final path = p.isWithin(root, parts[3])
        ? p.relative(parts[3], from: root).replaceAll(r'\', '/')
        : parts[3];
    return Diagnostic(
      parts[0].toLowerCase(),
      parts[2].toLowerCase(),
      path,
      int.tryParse(parts[4]) ?? 0,
      parts.sublist(7).join('|'),
    );
  }

  final String severity;
  final String code;
  final String path;
  final int line;
  final String message;

  @override
  String toString() => '$severity $code $path:$line $message';
}

/// Per-file reading of the step packages' tests, used to prove a lint fix
/// didn't change what the tests assert.
Map<String, Map<String, Object>> testSnapshot(Workspace ws, List<String> dirs) {
  final out = <String, Map<String, Object>>{};
  for (final dir in dirs) {
    final test = Directory(ws.abs('$dir/test'));
    if (!test.existsSync()) continue;
    for (final f in test.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || isGenerated(f.path)) continue;
      final src = f.readAsStringSync();
      out[p.relative(f.path, from: ws.root).replaceAll(r'\', '/')] = {
        'tests': testDeclarations(src),
        'assertions': assertionCount(src),
      };
    }
  }
  return out;
}

/// Differences that mean a test's meaning changed between two snapshots.
List<String> snapshotRegressions(
  Map<String, Object?> before,
  Map<String, Object?> after, {
  bool allowAdditions = false,
}) {
  final out = <String>[];
  for (final MapEntry(key: path, value: old) in before.entries) {
    final now = after[path];
    if (now == null) {
      out.add('$path was deleted');
      continue;
    }
    final a = old! as Map<String, Object?>;
    final b = now as Map<String, Object?>;
    final ta = (a['tests']! as List).cast<String>();
    final tb = (b['tests']! as List).cast<String>();
    final removed = ta.where((t) => !tb.contains(t)).toList();
    final added = tb.where((t) => !ta.contains(t)).toList();
    if (removed.isNotEmpty) {
      out.add('$path: removed/renamed ${removed.join(', ')}');
    }
    if (added.isNotEmpty && !allowAdditions) {
      out.add('$path: added ${added.join(', ')}');
    }
    final na = a['assertions']! as int;
    final nb = b['assertions']! as int;
    if (nb < na) out.add('$path: assertions dropped $na → $nb');
  }
  for (final path in after.keys) {
    if (!before.containsKey(path) && !allowAdditions) {
      out.add('$path is a new test file');
    }
  }
  return out;
}

Future<List<Diagnostic>> analyze(Workspace ws, List<String> dirs) async {
  final out = <Diagnostic>[];
  for (final dir in dirs) {
    final r = await ws.run('dart', [
      'analyze',
      '--format=machine',
      '.',
    ], cwd: dir);
    for (final line in const LineSplitter().convert(r.output)) {
      final d = Diagnostic.parse(line, ws.root);
      if (d != null) out.add(d);
    }
  }
  return out;
}

Future<List<String>> importBoundaryViolations(
  Workspace ws,
  List<String> dirs,
) async {
  final r = await ws.run('bash', ['tool/check_import_boundaries.sh', ...dirs]);
  if (r.ok) return const [];
  return [
    for (final line in const LineSplitter().convert(r.output))
      if (line.trim().isNotEmpty) line.trim(),
  ];
}

String _snapshotFile(StepContext ctx) => p.posix.join(
  '.agent',
  'runs',
  ctx.topic,
  '${ctx.step.id}-polish-snapshot.json',
);

/// Snapshot tests, then format + `dart fix` + analyze + boundaries.
Future<GateResult> polish(StepContext ctx) async {
  final dirs = ctx.packageDirs;
  ctx.ws.write(
    _snapshotFile(ctx),
    const JsonEncoder.withIndent('  ').convert(testSnapshot(ctx.ws, dirs)),
  );
  await ctx.ws.run('dart', ['format', ...dirs]);
  for (final dir in dirs) {
    await ctx.ws.run('dart', ['fix', '--apply'], cwd: dir);
  }
  await ctx.ws.run('dart', ['format', ...dirs]);
  return _lintVerdict(ctx, 'polish', const []);
}

/// After a lint fix: format and analysis clean, tests mean the same thing, no
/// new ignores, and every test in the step's packages passes (only the planned
/// ones when the step may leave the workspace red).
Future<GateResult> polishVerify(StepContext ctx) async {
  final dirs = ctx.packageDirs;
  final snap = _snapshotFile(ctx);
  if (!ctx.ws.exists(snap)) throw GateError('no snapshot — run polish first');
  final before = jsonDecode(ctx.ws.read(snap)) as Map<String, Object?>;
  final after = jsonDecode(
    jsonEncode(testSnapshot(ctx.ws, dirs)),
  ) as Map<String, Object?>;
  final problems = snapshotRegressions(before, after);

  final ignores = [
    for (final line in await ctx.git.addedLines(await ctx.base(), dirs: dirs))
      if (isIgnoreComment(line)) line.trim(),
  ];
  if (ignores.isNotEmpty) {
    problems.add('new ignore comments: ${ignores.join(' | ')}');
  }

  final format = await ctx.ws.run('dart', [
    'format',
    '--output=none',
    '--set-exit-if-changed',
    ...dirs,
  ]);
  if (!format.ok) problems.add('unformatted: ${tail(format.stdout, 10)}');

  final failing = <String>[];
  final details = <String, Object?>{};
  // A step allowed to leave the workspace red only has to keep its own tests green.
  final suites = ctx.step.workspaceRedOk
      ? ctx.testsByPackage()
      : {for (final d in dirs) d: const <String>[]};
  for (final MapEntry(key: dir, value: files) in suites.entries) {
    final run = await runFlutterTests(ctx.ws, dir, files);
    if (!run.allPassed) {
      failing.addAll(
        run.compiled
            ? run.failing.map((t) => '$dir: ${t.name}')
            : ['$dir: does not compile'],
      );
      details['$dir.output'] = run.rawTail;
    }
  }
  if (failing.isNotEmpty) {
    problems.add('${failing.length} test(s) fail in the step packages');
  }

  final result = await _lintVerdict(ctx, 'polish-verify', problems);
  result.data['failing_tests'] = failing.take(20).toList();
  result.details.addAll(details);
  return result;
}

Future<GateResult> _lintVerdict(
  StepContext ctx,
  String gate,
  List<String> prior,
) async {
  final diagnostics = await analyze(ctx.ws, ctx.packageDirs);
  final boundaries = await importBoundaryViolations(ctx.ws, ctx.packageDirs);
  final problems = [
    ...prior,
    if (diagnostics.isNotEmpty) '${diagnostics.length} analyzer diagnostic(s)',
    if (boundaries.isNotEmpty)
      '${boundaries.length} import-boundary violation(s)',
  ];
  return GateResult(
    gate,
    ok: problems.isEmpty,
    summary: problems.isEmpty ? 'clean' : problems.join('; '),
    data: {
      'diagnostics': [for (final d in diagnostics.take(40)) '$d'],
      'boundary_violations': boundaries,
      if (prior.isNotEmpty) 'regressions': prior,
    },
  );
}
