import 'dart:io' show Platform;

import 'package:ws_runner/ws_runner.dart'
    show Job, JobResult, Scheduler, defaultJobs, perPackageConcurrency;

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/base_failures.dart';
import '../domain/diff_coverage.dart';
import '../domain/entities/line_coverage.dart';
import '../domain/flutter_tests.dart';
import '../domain/gate_cache.dart';
import '../domain/human_only_failures.dart';
import 'docs_check.dart';

const coverageThreshold = 90;

/// The workspace packages the chain gate tests: `packages/*` and `apps/*`
/// members with a `test/` directory, sorted (what `just test` iterates).
/// `tool/agentctl` is a member too; [workspaceGate] tests it apart, only when
/// the chain changed it.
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
  GitRepositoryInterface git,
  String name,
  String base, {
  GateCache? cache,
  bool noCache = false,
  double? coverageFloor,
  Future<Map<String, TestRun>> Function(Map<String, List<String>>)? atBase,
  int? cores,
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
  final changed = await changedLines(ws, git, base);
  final touched = touchedPackages(changed);
  final changes = await git.changesSince(base).orThrow();

  final entries = cache?.load() ?? <String, CacheEntry>{};
  final fileHashes = <String, String>{};
  final lcovs = <String, String>{};
  final failing = <String, TestRun>{};
  final cached = <String>[];
  final hashes = <String, String?>{};
  var ran = 0;
  final toRun = <String>[];
  for (final dir in packages) {
    final coverage = touched.contains(dir);
    final hash = cache == null
        ? null
        : await inputHash(ws, git, dir, fileHashes: fileHashes);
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
    final lcovPath = ws.abs('$dir/coverage/lcov.info');
    if (coverage && ws.files.exists(lcovPath)) {
      ws.files.delete(lcovPath).orThrow();
    }
    toRun.add(dir);
    hashes[dir] = hash;
  }
  ran = toRun.length;
  final coreCount = cores ?? Platform.numberOfProcessors;
  final jobCount = defaultJobs(coreCount);
  final runs = <String, TestRun>{};
  final outcomes = Scheduler(jobs: jobCount).run([
    for (final dir in toRun)
      Job(
        id: dir,
        run: () async {
          final tests = await runPackageTests(
            ws,
            dir,
            coverage: touched.contains(dir),
            concurrency: perPackageConcurrency(coreCount, jobCount),
          );
          runs[dir] = tests;
          return JobResult(ok: tests.allPassed, output: '');
        },
      ),
  ]);
  await outcomes.drain<void>();
  for (final dir in [...toRun]..sort()) {
    final coverage = touched.contains(dir);
    final tests = runs[dir];
    if (tests == null) continue;
    final lcovPath = ws.abs('$dir/coverage/lcov.info');
    final lcov = coverage && ws.files.exists(lcovPath)
        ? ws.files.read(lcovPath).orThrow()
        : '';
    if (coverage) lcovs[dir] = lcov;
    if (tests.allPassed) {
      if (cache != null) {
        entries[dir] = CacheEntry(
          hashes[dir]!,
          coverage: coverage,
          lcov: coverage ? cache.storeLcov(dir, lcov) : null,
        );
      }
    } else {
      failing[dir] = tests;
      entries.remove(dir);
    }
  }
  String? agentctlLcov;
  if (changes.any((c) => c.path.startsWith('$agentctlDir/'))) {
    final hash = cache == null
        ? null
        : await inputHash(ws, git, agentctlDir, fileHashes: fileHashes);
    final entry = entries[agentctlDir];
    final stored = entry == null || !entry.coverage
        ? null
        : cache?.readLcov(entry);
    if (!noCache && entry != null && entry.hash == hash && stored != null) {
      cached.add(agentctlDir);
      agentctlLcov = stored;
    } else {
      ran++;
      final lcovPath = ws.abs('$agentctlDir/coverage/lcov.info');
      if (ws.files.exists(lcovPath)) ws.files.delete(lcovPath).orThrow();
      final tests = await _agentctlSuite(ws);
      if (tests.allPassed) {
        if (ws.files.exists(lcovPath)) {
          agentctlLcov = ws.files.read(lcovPath).orThrow();
        }
        if (cache != null) {
          entries[agentctlDir] = CacheEntry(
            hash!,
            coverage: true,
            lcov: agentctlLcov == null
                ? null
                : cache.storeLcov(agentctlDir, agentctlLcov),
          );
        }
      } else {
        failing[agentctlDir] = tests;
        entries.remove(agentctlDir);
      }
    }
  }
  cache?.save(entries);

  final atBaseFailures = <String, List<String>>{};
  if (failing.isNotEmpty && atBase != null) {
    final files = {
      for (final MapEntry(key: dir, value: run) in failing.entries)
        if (run.compiled && run.failing.isNotEmpty)
          dir: {for (final t in run.failing) packageRelative(t.file, dir)}
              .toList(),
    };
    if (files.isNotEmpty) {
      final predating = predatingFailures(failing, await atBase(files));
      for (final MapEntry(key: dir, value: gone) in predating.entries) {
        atBaseFailures[dir] = [for (final t in gone) t.name];
        final left = [
          for (final t in failing[dir]!.failing)
            if (!gone.contains(t)) t,
        ];
        if (left.isEmpty) {
          failing.remove(dir);
          if (dir == agentctlDir) agentctlLcov = _readLcov(ws, dir);
        } else {
          failing[dir] = TestRun(
            failing[dir]!.exitCode,
            left,
            const [],
            failing[dir]!.rawTail,
          );
        }
      }
    }
  }

  checks['test'] = failing.isEmpty;
  if (failing.isNotEmpty) details['test'] = _failureReport(failing);
  await run('lint', ws.run('just', ['lint']));
  await run(
    'format',
    ws.run('dart', ['format', '--output=none', '--set-exit-if-changed', '.']),
  );

  final docs = await docsCheck(ws, git);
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

  final agentctlCov = agentctlLcov == null
      ? null
      : lineCoverageOf(agentctlLcov, agentctlDir);
  String? agentctlText;
  var agentctlSuffix = '';
  if (agentctlCov != null) {
    final floor = coverageFloor?.toStringAsFixed(1);
    final percent = agentctlCov.percent.toStringAsFixed(1);
    if (coverageFloor != null) {
      checks['agentctl_coverage'] = agentctlCov.meets(coverageFloor);
    }
    agentctlText =
        '$percent% (${agentctlCov.hit}/${agentctlCov.executable} lines)'
        '${floor == null ? '' : ', floor $floor%'}';
    agentctlSuffix =
        ', agentctl coverage $percent%${floor == null ? '' : ' (floor $floor%)'}';
  }

  final failed = [
    for (final e in checks.entries)
      if (!e.value) e.key,
  ];
  return GateResult(
    name,
    ok: failed.isEmpty,
    summary: failed.isEmpty
        ? '$name green: test, lint, format, docs, diff coverage ${cov.percent}%$agentctlSuffix'
        : 'failed: ${failed.join(', ')}',
    data: {
      'checks': checks,
      'base': base,
      'diff_coverage': '${cov.percent}% (${cov.hit}/${cov.executable} lines)',
      'packages_run': ran,
      'agentctl_coverage': ?agentctlText,
      'cached': cached,
      if (!checks['coverage']!) 'uncovered': uncovered.take(20).toList(),
      if (atBaseFailures.isNotEmpty) 'failing_at_base': atBaseFailures,
      if (failing.isNotEmpty)
        'failing_packages': {
          for (final e in failing.entries)
            e.key: [for (final t in e.value.failing.take(10)) t.name],
        },
    },
    details: details,
  );
}

/// `tool/agentctl`'s own check: `dart analyze --fatal-infos`, then its whole
/// suite (slow, so only once per chain, always with coverage). An analyzer failure
/// skips the suite and comes back as a run that did not build.
Future<TestRun> _agentctlSuite(Workspace ws) async {
  final analysis = await ws.run('dart', [
    'analyze',
    '--fatal-infos',
  ], cwd: agentctlDir);
  if (!analysis.ok) {
    return TestRun(analysis.exitCode, const [], [
      'dart analyze --fatal-infos failed',
    ], 'dart analyze --fatal-infos failed:\n${tail(analysis.output, 60)}');
  }
  return runPackageTests(ws, agentctlDir, coverage: true);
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

String? _readLcov(Workspace ws, String dir) {
  final path = ws.abs('$dir/coverage/lcov.info');
  return ws.files.exists(path) ? ws.files.read(path).orThrow() : null;
}
