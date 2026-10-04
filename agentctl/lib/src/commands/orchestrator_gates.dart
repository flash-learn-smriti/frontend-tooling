/// Gates used by the `run-chain` orchestrator on top of red / green / polish:
/// the deterministic step check, the workspace-green goal and chain gates, and
/// the gates of the review-fix loop.
library;

import 'package:path/path.dart' as p;

import '../dart_source.dart';
import '../diff_coverage.dart';
import '../flutter_tests.dart';
import '../git.dart';
import '../result.dart';
import '../shell.dart';
import '../step_context.dart';
import '../workspace.dart';
import 'docs_check.dart';
import 'polish.dart';
import 'snap.dart';

const coverageThreshold = 90;

/// Files every phase may change besides its packages' own.
bool alwaysAllowed(String path) =>
    path == 'pubspec.lock' || path.startsWith('.agent/');

/// Test snapshot (declarations + assertion counts) of [dirs] at [rev].
Future<Map<String, Object?>> snapshotAt(
  Workspace ws,
  String rev,
  List<String> dirs,
) async {
  final git = Git(ws);
  final out = <String, Object?>{};
  for (final dir in dirs) {
    final names = await git.out([
      'ls-tree',
      '-r',
      '--name-only',
      rev,
      '--',
      '$dir/test',
    ]);
    for (final path in names.split('\n')) {
      if (!path.endsWith('.dart') || isGenerated(path)) continue;
      final src = await git.out(['show', '$rev:$path']);
      out[path] = {
        'tests': testDeclarations(src),
        'assertions': assertionCount(src),
      };
    }
  }
  return out;
}

Map<String, Object?> _now(Workspace ws, List<String> dirs) =>
    testSnapshot(ws, dirs).map((k, v) => MapEntry(k, v));

/// The last gate of a step, with no model involved: every planned case exists
/// by name, the step stayed inside its packages, no `forbid:` pattern appears
/// in an added line, only its declared goldens' images changed, and the tests
/// mean what they meant at the red commit.
Future<GateResult> check(StepContext ctx) async {
  final step = ctx.step;
  final problems = <String>[];
  final base = await ctx.base();

  final missing = await _missingCases(ctx);
  if (missing.isNotEmpty) {
    problems.add('${missing.length} planned case(s) missing');
  }

  final outside = [
    for (final c in await ctx.git.changesSince(base))
      if (!ctx.inStepPackages(c.path) && !alwaysAllowed(c.path)) c.toString(),
  ];
  if (outside.isNotEmpty) {
    problems.add('changes outside ${step.packages.join(', ')}');
  }

  final forbidden = <String>[];
  final added = await ctx.git.addedLines(base);
  for (final pattern in step.forbid) {
    final re = RegExp(pattern);
    for (final line in added) {
      if (re.hasMatch(line)) {
        forbidden.add('/$pattern/ matches: ${line.trim()}');
        break;
      }
    }
  }
  if (forbidden.isNotEmpty) {
    problems.add('${forbidden.length} forbid pattern(s) matched');
  }

  final allowedImages = {
    for (final g in step.goldens) ...goldenImagesOf(ctx.ws, g),
  };
  final images = [
    for (final c in await ctx.git.changesSince(base))
      if (isGoldenImage(c.path) && !allowedImages.contains(c.path))
        c.toString(),
  ];
  if (images.isNotEmpty) {
    problems.add('golden images changed that goldens: does not declare');
  }

  var drift = <String>[];
  final red = step.tdd == 'none' ? null : await ctx.redCommit();
  if (red != null) {
    drift = snapshotRegressions(
      await snapshotAt(ctx.ws, red, ctx.packageDirs),
      _now(ctx.ws, ctx.packageDirs),
    );
    if (drift.isNotEmpty) problems.add('tests changed since the red commit');
  }

  return GateResult(
    'check',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'check: cases present, in scope, no forbidden patterns, '
              'goldens declared, tests intact'
        : problems.join('; '),
    data: {
      'missing_cases': missing,
      'outside_packages': outside,
      'forbidden': forbidden,
      'undeclared_images': images,
      'test_drift': drift,
    },
  );
}

/// Planned cases [check] can't find. The static scan names most; a file with
/// a case it misses (an interpolated or group-prefixed name) is run, and the
/// case counts when the runner reports it — the red gate's own reading.
Future<List<String>> _missingCases(StepContext ctx) async {
  final missing = <String>[];
  final unscanned = <String, List<(String, String)>>{};
  for (final t in ctx.step.tests) {
    if (!ctx.ws.exists(t.file)) {
      missing.add('${t.file} (file missing)');
      continue;
    }
    final declared = {
      for (final d in testDeclarations(ctx.ws.read(t.file)))
        d.substring(d.indexOf(': ') + 2),
    };
    for (final c in t.cases) {
      if (declared.contains(c)) continue;
      final dir = ctx.packageDirs.firstWhere(
        (d) => t.file.startsWith('$d/'),
        orElse: () => '',
      );
      if (dir.isEmpty) {
        missing.add('${t.file}: "$c"');
      } else {
        unscanned.putIfAbsent(dir, () => []).add((t.file, c));
      }
    }
  }
  for (final MapEntry(key: dir, value: cases) in unscanned.entries) {
    final files = {for (final (f, _) in cases) p.posix.relative(f, from: dir)};
    final run = await runFlutterTests(ctx.ws, dir, files.toList());
    for (final (file, c) in cases) {
      if (!run.compiled || run.hits(file, dir, c).isEmpty) {
        missing.add('$file: "$c"');
      }
    }
  }
  return missing;
}

/// Workspace green since [base]: `just test`, `just lint`, format check, the
/// docs vault check and
/// ≥ 90 % coverage of the changed non-generated `lib/` lines.
Future<GateResult> workspaceGate(Workspace ws, String name, String base) async {
  final checks = <String, bool>{};
  final details = <String, Object?>{};

  Future<void> run(String check, Future<ProcResult> proc) async {
    final r = await proc;
    checks[check] = r.ok;
    if (!r.ok) details[check] = tail(r.output, check == 'test' ? 120 : 60);
  }

  await run('test', ws.runWithEnv('just', ['test'], env: gateTestEnv));
  await run('lint', ws.run('just', ['lint']));
  await run(
    'format',
    ws.run('dart', ['format', '--output=none', '--set-exit-if-changed', '.']),
  );

  final docs = await docsCheck(ws);
  checks['docs'] = docs.ok;
  if (!docs.ok) details['docs'] = docs.details['issues'];

  final cov = await diffCoverage(ws, base);
  checks['coverage'] = cov.meets(coverageThreshold);
  final uncovered = [
    for (final e in cov.uncovered.entries) '${e.key}: ${lineRanges(e.value)}',
  ];
  if (!checks['coverage']!) {
    details['coverage'] = {'failures': cov.failures, 'uncovered': uncovered};
  }

  final failed = [
    for (final e in checks.entries)
      if (!e.value) e.key,
  ];
  return GateResult(
    name,
    ok: failed.isEmpty,
    summary: failed.isEmpty
        ? '$name green: test, lint, format, docs, diff coverage ${cov.percent}%'
        : 'failed: ${failed.join(', ')}',
    data: {
      'checks': checks,
      'base': base,
      'diff_coverage': '${cov.percent}% (${cov.hit}/${cov.executable} lines)',
      if (!checks['coverage']!) 'uncovered': uncovered.take(20).toList(),
    },
    details: details,
  );
}

String _dirOf(Workspace ws, String package) =>
    ws.packageDir(package) ?? (throw GateError('unknown package $package'));

String _name(String declaration) =>
    declaration.substring(declaration.indexOf(': ') + 2);

/// A review finding is pinned: [package]'s tests compile, at least one fails,
/// and every failing test was added since [base].
Future<GateResult> pin(Workspace ws, String package, String base) async {
  final dir = _dirOf(ws, package);
  final before = await snapshotAt(ws, base, [dir]);
  final known = {
    for (final v in before.values)
      for (final d
          in ((v! as Map<String, Object?>)['tests']! as List).cast<String>())
        _name(d),
  };
  final added = <String>{
    for (final v in _now(ws, [dir]).values)
      for (final d
          in ((v! as Map<String, Object?>)['tests']! as List).cast<String>())
        if (!known.contains(_name(d))) _name(d),
  };
  final run = await runFlutterTests(ws, dir);
  final problems = <String>[];
  if (!run.compiled) problems.add('$dir: tests do not compile');
  final failing = run.failing.map((t) => t.name).toList();
  if (run.compiled && failing.isEmpty) {
    problems.add('no test fails — the finding is not pinned');
  }
  final old = [
    for (final f in failing)
      if (!added.any((a) => f == a || f.endsWith(' $a'))) f,
  ];
  if (old.isNotEmpty) problems.add('tests that already existed fail');
  if (added.isEmpty) problems.add('no test was added');
  return GateResult(
    'pin',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? '${failing.length} new failing test(s) pin the finding'
        : problems.join('; '),
    data: {
      'added': added.toList(),
      'failing': failing.take(20).toList(),
      'pre_existing_failing': old.take(20).toList(),
    },
    details: {if (!run.compiled) 'load_errors': run.loadErrors},
  );
}

Future<List<String>> _analyzeAndTest(
  Workspace ws,
  List<String> dirs,
  Map<String, Object?> details,
) async {
  final problems = <String>[];
  final diagnostics = await analyze(ws, dirs);
  if (diagnostics.isNotEmpty) {
    problems.add('${diagnostics.length} analyzer diagnostic(s)');
    details['diagnostics'] = [for (final d in diagnostics.take(40)) '$d'];
  }
  for (final dir in dirs) {
    if (!ws.exists('$dir/test')) continue;
    final run = await runFlutterTests(ws, dir);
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

/// A finding is fixed without touching its pin: [package]'s tests all pass,
/// analysis is clean, and no test file changed since [since].
Future<GateResult> pkgGreen(Workspace ws, String package, String since) async {
  final dir = _dirOf(ws, package);
  final details = <String, Object?>{};
  final drift = snapshotRegressions(
    await snapshotAt(ws, since, [dir]),
    _now(ws, [dir]),
  );
  final problems = [
    if (drift.isNotEmpty) 'tests changed since the pin',
    ...await _analyzeAndTest(ws, [dir], details),
  ];
  return GateResult(
    'pkg-green',
    ok: problems.isEmpty,
    summary: problems.isEmpty ? '$dir green' : problems.join('; '),
    data: {'test_drift': drift, ...details},
  );
}

/// The fixer's quick check: every package changed since [since] analyzes
/// clean and passes its tests, and no test was removed or weakened.
Future<GateResult> quick(Workspace ws, String since) async {
  final dirs = {
    for (final c in await Git(ws).changesSince(since))
      ?Workspace.owningPackage(c.path),
  }.where((d) => d != 'tool/agentctl').toList()..sort();
  final details = <String, Object?>{};
  final drift = snapshotRegressions(
    await snapshotAt(ws, since, dirs),
    _now(ws, dirs),
    allowAdditions: true,
  );
  final problems = [
    if (drift.isNotEmpty) 'tests removed or weakened',
    ...await _analyzeAndTest(ws, dirs, details),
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
