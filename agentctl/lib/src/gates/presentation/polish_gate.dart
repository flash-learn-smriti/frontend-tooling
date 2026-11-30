import 'dart:convert';

import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../../core/dart_source.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/test_paths.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/flutter_tests.dart';
import '../domain/step_context.dart';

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
    for (final sub in testDirs) {
      final test = ws.abs('$dir/$sub');
      if (ws.files.type(test) != EntryType.directory) continue;
      for (final f in ws.files.list(test, recursive: true).orThrow()) {
        if (f.type != EntryType.file) continue;
        if (!f.path.endsWith('.dart') || isGenerated(f.path)) continue;
        final src = ws.files.read(f.path).orThrow();
        out[p.relative(f.path, from: ws.root).replaceAll(r'\', '/')] = {
          'tests': testDeclarations(src),
          'assertions': assertionCount(src),
        };
      }
    }
  }
  return out;
}

/// Whether an [allowRemoved] entry names the test file [path]: the whole path
/// or its tail (`test/a_test.dart`).
bool _allowsFile(Set<String> allowRemoved, String path) => allowRemoved.any(
  (e) => e.endsWith('.dart') && (path == e || path.endsWith('/$e')),
);

/// Whether an [allowRemoved] entry names a test declaration (`test: name`):
/// the declaration as written or its name alone.
bool _allowsTest(Set<String> allowRemoved, String declaration) {
  final name = declaration.substring(declaration.indexOf(': ') + 2);
  return allowRemoved.contains(declaration) || allowRemoved.contains(name);
}

/// Differences that mean a test's meaning changed between two snapshots.
/// [allowRemoved] (test names or file paths a confirmed review finding asks to
/// delete or rename) excuses what it names: a deleted file, a removed or
/// renamed declaration, and the assertions a file lost with them.
List<String> snapshotRegressions(
  Map<String, Object?> before,
  Map<String, Object?> after, {
  bool allowAdditions = false,
  Set<String> allowRemoved = const {},
}) {
  final out = <String>[];
  for (final MapEntry(key: path, value: old) in before.entries) {
    final now = after[path];
    if (now == null) {
      if (!_allowsFile(allowRemoved, path)) out.add('$path was deleted');
      continue;
    }
    final a = old! as Map<String, Object?>;
    final b = now as Map<String, Object?>;
    final ta = (a['tests']! as List).cast<String>();
    final tb = (b['tests']! as List).cast<String>();
    final removed = ta.where((t) => !tb.contains(t)).toList();
    final excused = _allowsFile(allowRemoved, path)
        ? removed
        : removed.where((t) => _allowsTest(allowRemoved, t)).toList();
    final unexcused = removed.where((t) => !excused.contains(t)).toList();
    final added = tb.where((t) => !ta.contains(t)).toList();
    if (unexcused.isNotEmpty) {
      out.add('$path: removed/renamed ${unexcused.join(', ')}');
    }
    if (added.isNotEmpty && !allowAdditions) {
      out.add('$path: added ${added.join(', ')}');
    }
    final na = a['assertions']! as int;
    final nb = b['assertions']! as int;
    if (nb < na && excused.isEmpty && !_allowsFile(allowRemoved, path)) {
      out.add('$path: assertions dropped $na → $nb');
    }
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

/// Snapshot tests, then format + `dart fix` + analyze + boundaries. With
/// [thenVerify], a clean result goes straight on to the [polishVerify] checks,
/// reusing the analysis, and returns their verdict; a result with diagnostics
/// is still the `polish` verdict, for the lint-fixer.
Future<GateResult> polish(StepContext ctx, {bool thenVerify = false}) async {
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
  final lint = await _lint(ctx);
  if (thenVerify && lint.clean) return polishVerify(ctx, lint: lint);
  return _lintVerdict('polish', const [], lint);
}

/// After a lint fix: format and analysis clean, tests mean the same thing, no
/// new ignores, every test in the step's packages passes, and the packages
/// that depend on them still analyze. [lint] is an analysis of the step's
/// packages just made, so it is not made again.
Future<GateResult> polishVerify(StepContext ctx, {LintResult? lint}) async {
  final dirs = ctx.packageDirs;
  final snap = _snapshotFile(ctx);
  if (!ctx.ws.exists(snap)) throw GateError('no snapshot — run polish first');
  final before = jsonDecode(ctx.ws.read(snap)) as Map<String, Object?>;
  final after = jsonDecode(
    jsonEncode(testSnapshot(ctx.ws, dirs)),
  ) as Map<String, Object?>;
  final problems = snapshotRegressions(before, after);

  final ignores = [
    for (final line
        in await ctx.gitRepository
            .addedLines(await ctx.base(), dirs: dirs)
            .orThrow())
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
  for (final dir in dirs) {
    // ponytail: a package without the Flutter SDK runs its named and touched
    // tests only; agentctl's whole suite takes minutes and belongs to the
    // chain gate.
    final files = usesFlutter(ctx.ws, dir)
        ? const <String>[]
        : await ctx.touchedTests(dir);
    if (!usesFlutter(ctx.ws, dir) && files.isEmpty) continue;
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

  // A step that breaks a package depending on its own is caught here, at the
  // step that broke it, not at the chain gate.
  final broken = <String>[];
  for (final d in await analyze(ctx.ws, directDependents(ctx.ws, dirs))) {
    if (d.severity == 'error') broken.add('$d');
  }
  if (broken.isNotEmpty) {
    problems.add('${broken.length} error(s) in dependent packages');
  }

  final result = _lintVerdict(
    'polish-verify',
    problems,
    lint ?? await _lint(ctx),
  );
  return result.copyWith(
    data: {
      ...result.data,
      'failing_tests': failing.take(20).toList(),
      if (broken.isNotEmpty) 'dependent_errors': broken.take(20).toList(),
    },
    details: {...result.details, ...details},
  );
}

/// Workspace packages (`packages/*`, `apps/*`) outside [dirs] whose pubspec
/// depends on one of them, sorted.
List<String> directDependents(Workspace ws, List<String> dirs) {
  String? nameOf(String dir) {
    final yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
    return yaml is YamlMap ? '${yaml['name']}' : null;
  }

  final names = {for (final d in dirs) ?nameOf(d)};
  final out = <String>[];
  for (final root in ['packages', 'apps']) {
    final parent = ws.abs(root);
    if (ws.files.type(parent) != EntryType.directory) continue;
    for (final d in ws.files.list(parent).orThrow()) {
      if (d.type != EntryType.directory) continue;
      final dir = '$root/${p.basename(d.path)}';
      if (dirs.contains(dir) || !ws.exists('$dir/pubspec.yaml')) continue;
      final yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
      if (yaml is! YamlMap) continue;
      final depends = ['dependencies', 'dev_dependencies'].any(
        (k) =>
            yaml[k] is YamlMap && names.any((yaml[k] as YamlMap).containsKey),
      );
      if (depends) out.add(dir);
    }
  }
  return out..sort();
}

/// The analyzer's diagnostics and the import-boundary violations of the
/// step's packages.
class LintResult {
  LintResult(this.diagnostics, this.boundaries);

  final List<Diagnostic> diagnostics;
  final List<String> boundaries;

  bool get clean => diagnostics.isEmpty && boundaries.isEmpty;
}

Future<LintResult> _lint(StepContext ctx) async => LintResult(
  await analyze(ctx.ws, ctx.packageDirs),
  ctx.packageDirs.isEmpty
      ? const []
      : await importBoundaryViolations(ctx.ws, ctx.packageDirs),
);

GateResult _lintVerdict(String gate, List<String> prior, LintResult lint) {
  final problems = [
    ...prior,
    if (lint.diagnostics.isNotEmpty)
      '${lint.diagnostics.length} analyzer diagnostic(s)',
    if (lint.boundaries.isNotEmpty)
      '${lint.boundaries.length} import-boundary violation(s)',
  ];
  return GateResult(
    gate,
    ok: problems.isEmpty,
    summary: problems.isEmpty ? 'clean' : problems.join('; '),
    data: {
      'diagnostics': [for (final d in lint.diagnostics.take(40)) '$d'],
      'boundary_violations': lint.boundaries,
      if (prior.isNotEmpty) 'regressions': prior,
    },
  );
}
