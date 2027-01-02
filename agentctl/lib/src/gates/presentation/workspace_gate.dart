import 'dart:io' show Platform;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/base_failures.dart';
import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:agentctl/src/gates/domain/entities/line_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/gates/presentation/static_checks.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate_support.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:ws_runner/ws_runner.dart';

// quality-ignore: parameter-count — the gate options are independent switches, each caller sets only the ones it needs
// quality-ignore: dependency-fan-out — the class is the orchestrator that wires the cache, scheduler, git, workspace and coverage collaborators for one run
// quality-ignore: weighted-methods — caching, recording, agentctl gating, base-failure dropping and coverage all mutate the same failing, entries and cached maps of one run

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
  bool skipStatic = false,
}) async {
  final List<String> packages = testPackages(ws);
  if (packages.isEmpty && !testsAgentctl(ws)) {
    throw GateError('no packages with a test/ directory');
  }
  final Map<String, Set<int>> changed = await changedLines(ws, git, base);
  final Set<String> touched = touchedPackages(changed);
  final List<Change> changes = await git.changesSince(base).orThrow();

  final _WorkspaceGate gate = _WorkspaceGate(
    ws: ws,
    git: git,
    base: base,
    cache: cache,
    noCache: noCache,
    changed: changed,
    touched: touched,
    entries: cache?.load() ?? <String, CacheEntry>{},
    coreCount: cores ?? Platform.numberOfProcessors,
    coverageFloor: coverageFloor,
  );
  await gate.scanPackages(packages);
  await gate.runPackages();
  gate.recordPackages();
  await gate.gateAgentctl(changes);
  cache?.save(gate.entries);

  if (gate.failing.isNotEmpty && atBase != null) {
    await gate.dropPredatingFailures(atBase);
  }
  gate.recordTestCheck();
  if (!skipStatic) {
    await gate.recordStaticChecks();
  }
  final DiffCoverage cov = gate.recordCoverageCheck();
  gate.recordAgentctlCoverage();
  return gate.result(name, cov, skipStatic: skipStatic);
}

final class _WorkspaceGate {
  _WorkspaceGate({
    required this.ws,
    required this.git,
    required this.base,
    required this.cache,
    required this.noCache,
    required this.changed,
    required this.touched,
    required this.entries,
    required this.coreCount,
    required this.coverageFloor,
  }) : jobCount = defaultJobs(coreCount);

  final Workspace ws;
  final GitRepositoryInterface git;
  final String base;
  final GateCache? cache;
  final bool noCache;
  final Map<String, Set<int>> changed;
  final Set<String> touched;
  final Map<String, CacheEntry> entries;
  final int coreCount;
  final int jobCount;
  final double? coverageFloor;

  final Map<String, bool> checks = <String, bool>{};
  final Map<String, Object?> details = <String, Object?>{};
  final Map<String, String> fileHashes = <String, String>{};
  final Map<String, String> lcovs = <String, String>{};
  final Map<String, TestRun> failing = <String, TestRun>{};
  final Map<String, TestRun> runs = <String, TestRun>{};
  final Map<String, String?> hashes = <String, String?>{};
  final Map<String, List<String>> atBaseFailures = <String, List<String>>{};
  final List<String> cached = <String>[];
  final List<String> toRun = <String>[];
  List<String> uncovered = <String>[];
  int ran = 0;
  String? agentctlLcov;
  String? agentctlText;
  String agentctlSuffix = '';

  Future<void> scanPackages(List<String> packages) async {
    for (final String dir in packages) {
      final bool coverage = touched.contains(dir);
      final String? hash = cache == null
          ? null
          : await inputHash(ws, git, dir, fileHashes: fileHashes);
      if (await _useCached(dir, coverage, hash)) {
        continue;
      }
      if (coverage) {
        _deleteLcov(dir);
      }
      toRun.add(dir);
      hashes[dir] = hash;
    }
    ran = toRun.length;
  }

  Future<bool> _useCached(String dir, bool coverage, String? hash) async {
    final CacheEntry? entry = entries[dir];
    if (noCache || entry == null || !_reusable(entry, hash, coverage)) {
      return false;
    }
    final String? lcov = coverage ? cache!.readLcov(entry) : '';
    if (lcov == null) {
      return false;
    }
    cached.add(dir);
    if (coverage) {
      lcovs[dir] = lcov;
    }
    return true;
  }

  bool _reusable(CacheEntry entry, String? hash, bool coverage) =>
      entry.hash == hash && (!coverage || entry.coverage);

  void _deleteLcov(String dir) {
    final String lcovPath = ws.abs('$dir/coverage/lcov.info');
    if (ws.files.exists(lcovPath)) {
      ws.files.delete(lcovPath).orThrow();
    }
  }

  Future<void> runPackages() async {
    final Stream<JobOutcome> outcomes = Scheduler(jobs: jobCount).run(<Job>[
      for (final String dir in toRun) Job(id: dir, run: () => _runPackage(dir)),
    ]);
    await outcomes.drain<void>();
  }

  Future<JobResult> _runPackage(String dir) async {
    final TestRun tests = await runPackageTests(
      ws,
      dir,
      coverage: touched.contains(dir),
      concurrency: perPackageConcurrency(coreCount, jobCount),
    );
    runs[dir] = tests;
    return JobResult(ok: tests.allPassed, output: '');
  }

  void recordPackages() {
    for (final String dir in <String>[...toRun]..sort()) {
      final TestRun? tests = runs[dir];
      if (tests == null) {
        continue;
      }
      _recordPackage(dir, tests);
    }
  }

  void _recordPackage(String dir, TestRun tests) {
    final bool coverage = touched.contains(dir);
    final String lcovPath = ws.abs('$dir/coverage/lcov.info');
    final String lcov = coverage && ws.files.exists(lcovPath)
        ? ws.files.read(lcovPath).orThrow()
        : '';
    if (coverage) {
      lcovs[dir] = lcov;
    }
    if (!tests.allPassed) {
      failing[dir] = tests;
      entries.remove(dir);
      return;
    }
    if (cache != null) {
      entries[dir] = CacheEntry(
        hashes[dir]!,
        coverage: coverage,
        lcov: coverage ? cache!.storeLcov(dir, lcov) : null,
      );
    }
  }

  Future<void> gateAgentctl(List<Change> changes) async {
    if (!changes.any((Change c) => c.path.startsWith('$agentctlDir/'))) {
      return;
    }
    final String? hash = cache == null
        ? null
        : await inputHash(ws, git, agentctlDir, fileHashes: fileHashes);
    if (_reuseAgentctl(hash)) {
      return;
    }
    ran++;
    _deleteLcov(agentctlDir);
    await _runAgentctl(hash);
  }

  bool _reuseAgentctl(String? hash) {
    final CacheEntry? entry = entries[agentctlDir];
    final String? stored = entry == null || !entry.coverage
        ? null
        : cache?.readLcov(entry);
    if (noCache || entry == null || entry.hash != hash || stored == null) {
      return false;
    }
    cached.add(agentctlDir);
    agentctlLcov = stored;
    return true;
  }

  Future<void> _runAgentctl(String? hash) async {
    final TestRun tests = await agentctlSuite(ws);
    if (!tests.allPassed) {
      failing[agentctlDir] = tests;
      entries.remove(agentctlDir);
      return;
    }
    final String lcovPath = ws.abs('$agentctlDir/coverage/lcov.info');
    final String? lcov = ws.files.exists(lcovPath)
        ? ws.files.read(lcovPath).orThrow()
        : null;
    agentctlLcov = lcov;
    if (cache != null) {
      entries[agentctlDir] = CacheEntry(
        hash!,
        coverage: true,
        lcov: lcov == null ? null : cache!.storeLcov(agentctlDir, lcov),
      );
    }
  }

  Future<void> dropPredatingFailures(
    Future<Map<String, TestRun>> Function(Map<String, List<String>>) atBase,
  ) async {
    final Map<String, List<String>> files = failingFilesByPackage(failing);
    if (files.isEmpty) {
      return;
    }
    final Map<String, List<TestOutcome>> predating = predatingFailures(
      failing,
      await atBase(files),
    );
    for (final MapEntry<String, List<TestOutcome>>(
          key: String dir,
          value: List<TestOutcome> gone,
        )
        in predating.entries) {
      _forgetPredating(dir, gone);
    }
  }

  void _forgetPredating(String dir, List<TestOutcome> gone) {
    atBaseFailures[dir] = _outcomeNames(gone);
    final TestRun run = failing[dir]!;
    final List<TestOutcome> left = _stillFailing(run.failing, gone);
    if (left.isEmpty) {
      failing.remove(dir);
      if (dir == agentctlDir) {
        agentctlLcov = readLcov(ws, dir);
      }
      return;
    }
    failing[dir] = TestRun(run.exitCode, left, const <String>[], run.rawTail);
  }

  void recordTestCheck() {
    checks['test'] = failing.isEmpty;
    if (failing.isNotEmpty) {
      details['test'] = failureReport(failing);
    }
  }

  Future<void> recordStaticChecks() async {
    final StaticChecks staticChecks = await runStaticChecks(ws, git, base);
    checks.addAll(staticChecks.checks);
    details.addAll(staticChecks.details);
  }

  DiffCoverage recordCoverageCheck() {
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
    uncovered = <String>[
      for (final MapEntry<String, List<int>> e in cov.uncovered.entries)
        '${e.key}: ${lineRanges(e.value)}',
    ];
    if (!checks['coverage']!) {
      details['coverage'] = <String, List<String>>{
        'failures': cov.failures,
        'uncovered': uncovered,
      };
    }
    return cov;
  }

  void recordAgentctlCoverage() {
    final String? lcov = agentctlLcov;
    final LineCoverage? agentctlCov = lcov == null
        ? null
        : lineCoverageOf(lcov, agentctlDir);
    if (agentctlCov == null) {
      return;
    }
    final double? floorValue = coverageFloor;
    final String? floor = floorValue?.toStringAsFixed(1);
    final String percent = agentctlCov.percent.toStringAsFixed(1);
    if (floorValue != null) {
      checks['agentctl_coverage'] = agentctlCov.meets(floorValue);
    }
    agentctlText =
        '$percent% (${agentctlCov.hit}/${agentctlCov.executable} lines)'
        '${floor == null ? '' : ', floor $floor%'}';
    agentctlSuffix =
        ', agentctl coverage $percent%${floor == null ? '' : ' (floor $floor%)'}';
  }

  GateResult result(String name, DiffCoverage cov, {required bool skipStatic}) {
    final List<String> failed = <String>[
      for (final MapEntry<String, bool> e in checks.entries)
        if (!e.value) e.key,
    ];
    final String lintPart = skipStatic ? '' : 'lint, format, docs, ';
    return GateResult(
      name,
      ok: failed.isEmpty,
      summary: failed.isEmpty
          ? '$name green: test, $lintPart'
                'diff coverage ${cov.percent}%$agentctlSuffix'
          : 'failed: ${failed.join(', ')}',
      data: _data(cov),
      details: details,
    );
  }

  Map<String, Object?> _data(DiffCoverage cov) => <String, Object?>{
    'checks': checks,
    'base': base,
    'diff_coverage': '${cov.percent}% (${cov.hit}/${cov.executable} lines)',
    'packages_run': ran,
    'agentctl_coverage': ?agentctlText,
    'cached': cached,
    if (!checks['coverage']!) 'uncovered': uncovered.take(20).toList(),
    if (atBaseFailures.isNotEmpty) 'failing_at_base': atBaseFailures,
    if (failing.isNotEmpty) 'failing_packages': failingPackageNames(failing),
  };
}

List<String> _outcomeNames(List<TestOutcome> outcomes) => <String>[
  for (final TestOutcome t in outcomes) t.name,
];

List<TestOutcome> _stillFailing(
  List<TestOutcome> failing,
  List<TestOutcome> gone,
) => <TestOutcome>[
  for (final TestOutcome t in failing)
    if (!gone.contains(t)) t,
];
