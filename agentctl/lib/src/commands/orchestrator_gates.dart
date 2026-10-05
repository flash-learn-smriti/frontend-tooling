/// Gates used by the `run-chain` orchestrator on top of red / green / polish:
/// the deterministic step check, the workspace-green chain gate, and
/// the gates of the review-fix loop.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../dart_source.dart';
import '../config.dart';
import '../diff_coverage.dart';
import '../flutter_tests.dart';
import '../gate_cache.dart';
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
/// by name, the step stayed inside its packages, no `forbid:` or `forbid_global:` pattern appears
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

  // What the step's agents did: a human's fix commit to tool/ or docs/, and
  // the sandbox's placeholder files, are not the step's change.
  final changes = await ctx.agentChanges();
  final outside = [
    for (final c in changes)
      if (!ctx.inStepPackages(c.path) && !alwaysAllowed(c.path)) c.toString(),
  ];
  if (outside.isNotEmpty) {
    problems.add('changes outside ${step.packages.join(', ')}');
  }

  // A step that lists its files (format 2) changes no other hand-written
  // lib/ file: the barrel and generated or l10n output aside.
  final outsideFiles = step.files.isEmpty
      ? const <String>[]
      : [
          for (final c in changes)
            if (_handWrittenLib(ctx, c.path) && !step.files.contains(c.path))
              c.toString(),
        ];
  if (outsideFiles.isNotEmpty) {
    problems.add('lib/ files outside files: ${outsideFiles.join(', ')}');
  }

  // `forbid:` holds for the step's lib/ code; `forbid_tests:` for its tests too.
  final forbidden = <String>[];
  final inLib = await _addedIn(ctx, base, 'lib');
  final inTests = step.forbidTests.isEmpty
      ? const <String>[]
      : await _addedIn(ctx, base, 'test');
  for (final (patterns, lines) in [
    (step.forbid, inLib),
    (step.forbidTests, [...inLib, ...inTests]),
  ]) {
    for (final pattern in patterns) {
      final re = RegExp(pattern);
      for (final line in lines) {
        if (re.hasMatch(line)) {
          forbidden.add('/$pattern/ matches: ${line.trim()}');
          break;
        }
      }
    }
  }
  // `forbid_global:` of config.yaml holds for the lib/ code of every step.
  for (final rule in ForbidRule.load(ctx.ws)) {
    final re = rule.regExp;
    for (final line in inLib) {
      if (re.hasMatch(line)) {
        forbidden.add(
          '/${rule.pattern}/ matches: ${line.trim()} — ${rule.why}',
        );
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
      'outside_files': outsideFiles,
      'forbidden': forbidden,
      'undeclared_images': images,
      'test_drift': drift,
    },
  );
}

/// Lines the working tree adds under the step packages' `lib/` or `test/`.
Future<List<String>> _addedIn(StepContext ctx, String base, String dir) =>
    ctx.git.addedLines(
      base,
      where: (path) => ctx.packageDirs.any((d) => path.startsWith('$d/$dir/')),
    );

/// A `lib/` file of the step's packages that isn't generated, l10n output or
/// the package's barrel (`lib/<name>.dart`).
bool _handWrittenLib(StepContext ctx, String path) {
  for (final dir in ctx.packageDirs) {
    if (!path.startsWith('$dir/lib/') || !path.endsWith('.dart')) continue;
    return !isGenerated(path) && path != '$dir/lib/${p.basename(dir)}.dart';
  }
  return false;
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

/// The workspace packages the chain gate tests: `packages/*` and `apps/*`
/// members with a `test/` directory, sorted (what `just test` iterates).
/// `tool/agentctl` is a member too, tested by `just agentctl-test`.
List<String> testPackages(Workspace ws) => [
  for (final dir in ws.members())
    if ((dir.startsWith('packages/') || dir.startsWith('apps/')) &&
        ws.exists('$dir/test'))
      dir,
]..sort();

/// Workspace green since [base]: every package's tests (once, with coverage
/// in the same run for the packages the chain touched), `just lint`, format
/// check, the docs vault check and ≥ 90 % coverage of the changed
/// non-generated `lib/` lines.
///
/// With a [cache], a package whose inputs are what they were when it last
/// passed is not run again; [noCache] runs everything anyway, and still
/// records the passes.
Future<GateResult> workspaceGate(
  Workspace ws,
  String name,
  String base, {
  GateCache? cache,
  bool noCache = false,
}) async {
  final checks = <String, bool>{};
  final details = <String, Object?>{};

  Future<void> run(String check, Future<ProcResult> proc) async {
    final r = await proc;
    checks[check] = r.ok;
    if (!r.ok) details[check] = tail(r.output, 60);
  }

  final packages = testPackages(ws);
  if (packages.isEmpty) throw GateError('no packages with a test/ directory');
  final changed = await changedLines(ws, base);
  final touched = touchedPackages(changed);

  final entries = cache?.load() ?? <String, CacheEntry>{};
  final fileHashes = <String, String>{};
  final lcovs = <String, String>{};
  final failing = <String, TestRun>{};
  final cached = <String>[];
  var ran = 0;
  for (final dir in packages) {
    final coverage = touched.contains(dir);
    final hash = cache == null
        ? null
        : await inputHash(ws, dir, fileHashes: fileHashes);
    final entry = entries[dir];
    if (!noCache &&
        entry != null &&
        entry.hash == hash &&
        (!coverage || entry.coverage)) {
      final lcov = coverage ? cache!.readLcov(entry) : '';
      if (lcov != null) {
        cached.add(dir);
        if (coverage) lcovs[dir] = lcov;
        continue;
      }
    }
    final lcovFile = File(ws.abs('$dir/coverage/lcov.info'));
    if (coverage && lcovFile.existsSync()) lcovFile.deleteSync();
    ran++;
    final tests = await runPackageTests(ws, dir, coverage: coverage);
    final lcov = coverage && lcovFile.existsSync()
        ? lcovFile.readAsStringSync()
        : '';
    if (coverage) lcovs[dir] = lcov;
    if (tests.allPassed) {
      if (cache != null) {
        entries[dir] = CacheEntry(
          hash!,
          coverage: coverage,
          lcov: coverage ? cache.storeLcov(dir, lcov) : null,
        );
      }
    } else {
      failing[dir] = tests;
      entries.remove(dir);
    }
  }
  cache?.save(entries);

  checks['test'] = failing.isEmpty;
  if (failing.isNotEmpty) details['test'] = _failureReport(failing);
  await run('lint', ws.run('just', ['lint']));
  await run(
    'format',
    ws.run('dart', ['format', '--output=none', '--set-exit-if-changed', '.']),
  );

  final docs = await docsCheck(ws);
  checks['docs'] = docs.ok;
  if (!docs.ok) details['docs'] = docs.details['issues'];

  final cov = coverageFromLcov(
    ws,
    changed,
    lcovs,
    failures: {
      for (final dir in touched)
        if (failing[dir] != null) dir: tail(failing[dir]!.rawTail, 30),
    },
  );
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
      'packages_run': ran,
      'cached': cached,
      if (!checks['coverage']!) 'uncovered': uncovered.take(20).toList(),
      if (failing.isNotEmpty)
        'failing_packages': {
          for (final e in failing.entries)
            e.key: [for (final t in e.value.failing.take(10)) t.name],
        },
    },
    details: details,
  );
}

/// Each failing package with its failing tests and what they said; a package
/// that did not build has no tests to name, so its output tail stands in.
String _failureReport(Map<String, TestRun> failing) {
  final out = StringBuffer();
  for (final MapEntry(key: dir, value: run) in failing.entries) {
    out.writeln(
      '$dir: ${run.compiled ? '${run.failing.length} failing' : 'does not compile'}',
    );
    if (run.failing.isEmpty || !run.compiled) {
      out.writeln(tail(run.rawTail, 30));
      continue;
    }
    for (final t in run.failing) {
      out.writeln('  ${t.name}');
      if (t.errors.isNotEmpty) {
        out.writeln('    ${t.errors.first.split('\n').first}');
      }
    }
  }
  return tail(out.toString(), 120);
}

String _name(String declaration) =>
    declaration.substring(declaration.indexOf(': ') + 2);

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
Set<String> readAllowRemoved(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    throw GateError('--allow-removed: $path does not exist');
  }
  try {
    final json = jsonDecode(file.readAsStringSync());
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
  String since, {
  String? requireNewTest,
  Set<String> allowRemoved = const {},
}) async {
  final dirs = {
    for (final c in await Git(ws).changesSince(since))
      ?Workspace.owningPackage(c.path),
  }.where((d) => d != 'tool/agentctl').toList()..sort();
  final details = <String, Object?>{};
  final drift = snapshotRegressions(
    await snapshotAt(ws, since, dirs),
    _now(ws, dirs),
    allowAdditions: true,
    allowRemoved: allowRemoved,
  );
  var missingTest = false;
  if (requireNewTest != null) {
    missingTest = !_gainedTest(
      await snapshotAt(ws, since, [requireNewTest]),
      _now(ws, [requireNewTest]),
    );
  }
  final problems = [
    if (drift.isNotEmpty) 'tests removed or weakened',
    if (missingTest) 'no test was added for the fix',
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
