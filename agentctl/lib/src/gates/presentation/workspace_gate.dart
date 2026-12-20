import 'dart:io' show Platform;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/base_failures.dart';
import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:agentctl/src/gates/domain/entities/line_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/gates/presentation/docs_check.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:ws_runner/ws_runner.dart';

const int coverageThreshold = 90;

List<String> testPackages(Workspace ws) => <String>[
  for (final String dir in ws.members())
    if (HostLayout.codeRoots.any(dir.startsWith) && ws.exists('$dir/test')) dir,
]..sort();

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
  final Map<String, bool> checks = <String, bool>{};
  final Map<String, Object?> details = <String, Object?>{};

  Future<void> run(String check, Future<ProcResult> proc) async {
    final ProcResult r = await proc;
    checks[check] = r.ok;
    if (!r.ok) {
      details[check] = tail(r.output);
    }
  }

  final List<String> packages = testPackages(ws);
  if (packages.isEmpty) {
    throw GateError('no packages with a test/ directory');
  }
  final Map<String, Set<int>> changed = await changedLines(ws, git, base);
  final Set<String> touched = touchedPackages(changed);
  final List<Change> changes = await git.changesSince(base).orThrow();

  final Map<String, CacheEntry> entries =
      cache?.load() ?? <String, CacheEntry>{};
  final Map<String, String> fileHashes = <String, String>{};
  final Map<String, String> lcovs = <String, String>{};
  final Map<String, TestRun> failing = <String, TestRun>{};
  final List<String> cached = <String>[];
  final Map<String, String?> hashes = <String, String?>{};
  int ran = 0;
  final List<String> toRun = <String>[];
  for (final String dir in packages) {
    final bool coverage = touched.contains(dir);
    final String? hash = cache == null
        ? null
        : await inputHash(ws, git, dir, fileHashes: fileHashes);
    final CacheEntry? entry = entries[dir];
    if (!noCache &&
        entry != null &&
        entry.hash == hash &&
        (!coverage || entry.coverage)) {
      final String? lcov = coverage ? cache!.readLcov(entry) : '';
      if (lcov != null) {
        cached.add(dir);
        if (coverage) {
          lcovs[dir] = lcov;
        }
        continue;
      }
    }
    final String lcovPath = ws.abs('$dir/coverage/lcov.info');
    if (coverage && ws.files.exists(lcovPath)) {
      ws.files.delete(lcovPath).orThrow();
    }
    toRun.add(dir);
    hashes[dir] = hash;
  }
  ran = toRun.length;
  final int coreCount = cores ?? Platform.numberOfProcessors;
  final int jobCount = defaultJobs(coreCount);
  final Map<String, TestRun> runs = <String, TestRun>{};
  final Stream<JobOutcome> outcomes = Scheduler(jobs: jobCount).run(<Job>[
    for (final String dir in toRun)
      Job(
        id: dir,
        run: () async {
          final TestRun tests = await runPackageTests(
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
  for (final String dir in <String>[...toRun]..sort()) {
    final bool coverage = touched.contains(dir);
    final TestRun? tests = runs[dir];
    if (tests == null) {
      continue;
    }
    final String lcovPath = ws.abs('$dir/coverage/lcov.info');
    final String lcov = coverage && ws.files.exists(lcovPath)
        ? ws.files.read(lcovPath).orThrow()
        : '';
    if (coverage) {
      lcovs[dir] = lcov;
    }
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
  if (changes.any((Change c) => c.path.startsWith('$agentctlDir/'))) {
    final String? hash = cache == null
        ? null
        : await inputHash(ws, git, agentctlDir, fileHashes: fileHashes);
    final CacheEntry? entry = entries[agentctlDir];
    final String? stored = entry == null || !entry.coverage
        ? null
        : cache?.readLcov(entry);
    if (!noCache && entry != null && entry.hash == hash && stored != null) {
      cached.add(agentctlDir);
      agentctlLcov = stored;
    } else {
      ran++;
      final String lcovPath = ws.abs('$agentctlDir/coverage/lcov.info');
      if (ws.files.exists(lcovPath)) {
        ws.files.delete(lcovPath).orThrow();
      }
      final TestRun tests = await _agentctlSuite(ws);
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

  final Map<String, List<String>> atBaseFailures = <String, List<String>>{};
  if (failing.isNotEmpty && atBase != null) {
    final Map<String, List<String>> files = <String, List<String>>{
      for (final MapEntry<String, TestRun>(key: String dir, value: TestRun run)
          in failing.entries)
        if (run.compiled && run.failing.isNotEmpty)
          dir: <String>{
            for (final TestOutcome t in run.failing)
              packageRelative(t.file, dir),
          }.toList(),
    };
    if (files.isNotEmpty) {
      final Map<String, List<TestOutcome>> predating = predatingFailures(
        failing,
        await atBase(files),
      );
      for (final MapEntry<String, List<TestOutcome>>(
            key: String dir,
            value: List<TestOutcome> gone,
          )
          in predating.entries) {
        atBaseFailures[dir] = <String>[
          for (final TestOutcome t in gone) t.name,
        ];
        final List<TestOutcome> left = <TestOutcome>[
          for (final TestOutcome t in failing[dir]!.failing)
            if (!gone.contains(t)) t,
        ];
        if (left.isEmpty) {
          failing.remove(dir);
          if (dir == agentctlDir) {
            agentctlLcov = _readLcov(ws, dir);
          }
        } else {
          failing[dir] = TestRun(
            failing[dir]!.exitCode,
            left,
            const <String>[],
            failing[dir]!.rawTail,
          );
        }
      }
    }
  }

  checks['test'] = failing.isEmpty;
  if (failing.isNotEmpty) {
    details['test'] = _failureReport(failing);
  }
  final Recipe lint =
      HostProfile.current.commands.lint ?? const Recipe(<String>['true']);
  await run(
    'lint',
    ws.runWithEnv(
      lint.executable,
      lint.arguments,
      env: <String, String>{'LINT_BASE': ''},
    ),
  );
  await run(
    'format',
    ws.run('dart', <String>[
      'format',
      '--output=none',
      '--set-exit-if-changed',
      '.',
    ]),
  );

  final GateResult docs = await docsCheck(ws, git);
  checks['docs'] = docs.ok;
  if (!docs.ok) {
    details['docs'] = docs.details['issues'];
  }

  final DiffCoverage cov = coverageFromLcov(
    ws,
    changed,
    lcovs,
    failures: <String, String>{
      for (final String dir in touched)
        if (failing[dir] != null) dir: tail(failing[dir]!.rawTail, 30),
    },
  );
  checks['coverage'] = cov.meets(coverageThreshold);
  final List<String> uncovered = <String>[
    for (final MapEntry<String, List<int>> e in cov.uncovered.entries)
      '${e.key}: ${lineRanges(e.value)}',
  ];
  if (!checks['coverage']!) {
    details['coverage'] = <String, List<String>>{
      'failures': cov.failures,
      'uncovered': uncovered,
    };
  }

  final LineCoverage? agentctlCov = agentctlLcov == null
      ? null
      : lineCoverageOf(agentctlLcov, agentctlDir);
  String? agentctlText;
  String agentctlSuffix = '';
  if (agentctlCov != null) {
    final String? floor = coverageFloor?.toStringAsFixed(1);
    final String percent = agentctlCov.percent.toStringAsFixed(1);
    if (coverageFloor != null) {
      checks['agentctl_coverage'] = agentctlCov.meets(coverageFloor);
    }
    agentctlText =
        '$percent% (${agentctlCov.hit}/${agentctlCov.executable} lines)'
        '${floor == null ? '' : ', floor $floor%'}';
    agentctlSuffix =
        ', agentctl coverage $percent%${floor == null ? '' : ' (floor $floor%)'}';
  }

  final List<String> failed = <String>[
    for (final MapEntry<String, bool> e in checks.entries)
      if (!e.value) e.key,
  ];
  return GateResult(
    name,
    ok: failed.isEmpty,
    summary: failed.isEmpty
        ? '$name green: test, lint, format, docs, diff coverage ${cov.percent}%$agentctlSuffix'
        : 'failed: ${failed.join(', ')}',
    data: <String, Object?>{
      'checks': checks,
      'base': base,
      'diff_coverage': '${cov.percent}% (${cov.hit}/${cov.executable} lines)',
      'packages_run': ran,
      'agentctl_coverage': ?agentctlText,
      'cached': cached,
      if (!checks['coverage']!) 'uncovered': uncovered.take(20).toList(),
      if (atBaseFailures.isNotEmpty) 'failing_at_base': atBaseFailures,
      if (failing.isNotEmpty)
        'failing_packages': <String, List<String>>{
          for (final MapEntry<String, TestRun> e in failing.entries)
            e.key: <String>[
              for (final TestOutcome t in e.value.failing.take(10)) t.name,
            ],
        },
    },
    details: details,
  );
}

Future<TestRun> _agentctlSuite(Workspace ws) async {
  final ProcResult analysis = await ws.run('dart', <String>[
    'analyze',
    '--fatal-infos',
  ], cwd: agentctlDir);
  if (!analysis.ok) {
    return TestRun(analysis.exitCode, const <TestOutcome>[], <String>[
      'dart analyze --fatal-infos failed',
    ], 'dart analyze --fatal-infos failed:\n${tail(analysis.output)}');
  }
  return runPackageTests(ws, agentctlDir, coverage: true);
}

String _failureReport(Map<String, TestRun> failing) {
  final StringBuffer out = StringBuffer();
  for (final MapEntry<String, TestRun>(key: String dir, value: TestRun run)
      in failing.entries) {
    out.writeln(
      '$dir: ${run.compiled ? '${run.failing.length} failing' : 'does not compile'}',
    );
    if (run.failing.isEmpty || !run.compiled) {
      out.writeln(tail(run.rawTail, 30));
      continue;
    }
    for (final TestOutcome t in run.failing) {
      out.writeln('  ${t.name}');
      if (t.errors.isNotEmpty) {
        out.writeln('    ${t.errors.first.split('\n').first}');
      }
    }
  }
  return tail(out.toString(), 120);
}

String? _readLcov(Workspace ws, String dir) {
  final String path = ws.abs('$dir/coverage/lcov.info');
  return ws.files.exists(path) ? ws.files.read(path).orThrow() : null;
}
