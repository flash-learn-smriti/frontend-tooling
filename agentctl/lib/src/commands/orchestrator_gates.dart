/// Gates used by the `run-chain` orchestrator on top of red / green / polish:
/// the deterministic step check, the workspace-green chain gate, and
/// the gates of the review-fix loop.
library;

import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../config.dart';
import '../core/failure_bridge.dart';
import '../dart_source.dart';
import '../diff_coverage.dart';
import '../flutter_tests.dart';
import '../gate_cache.dart';
import '../git.dart';
import '../refactor_cases.dart';
import '../result.dart';
import '../shell.dart';
import '../step_context.dart';
import '../workspace.dart';
import '../workspace/data/io_file_store.dart';
import '../workspace/data/repositories/config_repository.dart';
import '../workspace/domain/file_store.dart';
import '../workspace/domain/repositories/git_repository_interface.dart';
import 'docs_check.dart';
import 'polish.dart';
import 'snap.dart';

const coverageThreshold = 90;

/// Files every phase may change besides its packages' own.
bool alwaysAllowed(String path) =>
    path == 'pubspec.lock' || path.startsWith('.agent/');

/// Test snapshot (declarations + assertion counts) of [dirs] at [rev].
Future<Map<String, Object?>> snapshotAt(
  GitRepositoryInterface git,
  String rev,
  List<String> dirs,
) async {
  final out = <String, Object?>{};
  for (final dir in dirs) {
    final names = await git.out([
      'ls-tree',
      '-r',
      '--name-only',
      rev,
      '--',
      '$dir/test',
    ]).orThrow();
    for (final path in names.split('\n')) {
      if (!path.endsWith('.dart') || isGenerated(path)) continue;
      final src = await git.out(['show', '$rev:$path']).orThrow();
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
///
/// [configPath] is the `config.yaml` whose `forbid_global:` applies (the
/// worktree's when null). Under [selfHosting] it must be a readable file: the
/// run's trusted copy, so an agent cannot loosen the rules it is judged by.
Future<GateResult> check(
  StepContext ctx, {
  String? configPath,
  bool selfHosting = false,
}) async {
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
  // lib/ file (any hand-written file in tool/agentctl): the barrel and
  // generated or l10n output aside, and in a refactor an import-only edit.
  final outsideFiles = step.files.isEmpty
      ? const <String>[]
      : [
          for (final c in changes)
            if (_handWritten(ctx, c.path) &&
                !step.files.contains(c.path) &&
                !(step.tdd == 'refactor' && await _importsOnly(ctx, base, c)))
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
  final noConfig = configPath == null || !ctx.ws.files.exists(configPath);
  final List<ForbidRule> globalRules;
  if (selfHosting && noConfig) {
    problems.add(
      'forbid_global unreadable: the trusted config.yaml '
      '(${configPath ?? 'no --config'}) is missing',
    );
    globalRules = const [];
  } else {
    globalRules = ConfigRepository(
      configPath ?? ctx.ws.abs('tool/agentctl/config.yaml'),
      files: ctx.ws.files,
    ).forbidGlobal().orThrow();
  }
  for (final rule in globalRules) {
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
  final sinceBase = await ctx.gitRepository.changesSince(base).orThrow();
  final images = [
    for (final c in sinceBase)
      if (isGoldenImage(c.path) && !allowedImages.contains(c.path))
        c.toString(),
  ];
  if (images.isNotEmpty) {
    problems.add('golden images changed that goldens: does not declare');
  }

  // `tdd: refactor` has no red: its tests may move, so what it must keep is
  // the package's case names and assertions, and what it could break must pass.
  final refactor = step.tdd == 'refactor'
      ? await _refactorVerdict(ctx, base, sinceBase)
      : const _RefactorVerdict();
  if (refactor.lost.isNotEmpty) {
    problems.add('${refactor.lost.length} test case(s) lost');
  }
  if (refactor.weakened.isNotEmpty) problems.add('tests weakened');
  if (refactor.failing.isNotEmpty) {
    problems.add('${refactor.failing.length} selected case(s) failing');
  }

  var drift = <String>[];
  final red = step.tdd == 'none' || step.tdd == 'refactor'
      ? null
      : await ctx.redCommit();
  if (red != null) {
    drift = snapshotRegressions(
      await snapshotAt(ctx.gitRepository, red, ctx.packageDirs),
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
      'lost_cases': refactor.lost,
      'weakened_tests': refactor.weakened,
      'failing_cases': refactor.failing,
    },
  );
}

/// What a `tdd: refactor` step did to its packages' tests.
class _RefactorVerdict {
  const _RefactorVerdict({
    this.lost = const [],
    this.weakened = const [],
    this.failing = const [],
  });

  /// Case names the step's packages had at the base and no longer have.
  final List<String> lost;

  /// Packages whose assertion total dropped.
  final List<String> weakened;

  /// Selected cases that fail, or suites that do not load.
  final List<String> failing;
}

/// Every non-generated `.dart` file of [dir]/[sub] at [rev], keyed by its
/// package-relative path.
Future<Map<String, String>> _sourcesAt(
  GitRepositoryInterface git,
  String rev,
  String dir,
  String sub,
) async {
  final names = await git.out([
    'ls-tree',
    '-r',
    '--name-only',
    rev,
    '--',
    '$dir/$sub',
  ]).orThrow();
  return {
    for (final path in names.split('\n'))
      if (path.endsWith('.dart') && !isGenerated(path))
        p.posix.relative(path, from: dir): await git.out([
          'show',
          '$rev:$path',
        ]).orThrow(),
  };
}

/// The same files of the working tree.
Map<String, String> _sourcesNow(Workspace ws, String dir, String sub) {
  final root = ws.abs('$dir/$sub');
  if (!ws.files.exists(root)) return const {};
  return {
    for (final f in ws.files.list(root, recursive: true).orThrow())
      if (f.type == EntryType.file &&
          f.path.endsWith('.dart') &&
          !isGenerated(f.path))
        p.relative(f.path, from: ws.abs(dir)).replaceAll(r'\', '/'): ws.files
            .read(f.path)
            .orThrow(),
  };
}

String _packageName(Workspace ws, String dir) {
  final pubspec = '$dir/pubspec.yaml';
  if (ws.exists(pubspec)) {
    final yaml = loadYaml(ws.read(pubspec));
    if (yaml is YamlMap && yaml['name'] is String) {
      return yaml['name'] as String;
    }
  }
  return p.basename(dir);
}

/// Judges a `tdd: refactor` step against its [base]: a case name that is gone,
/// a lower assertion total, and the test files the step could have broken.
Future<_RefactorVerdict> _refactorVerdict(
  StepContext ctx,
  String base,
  List<Change> changes,
) async {
  final lost = <String>[];
  final weakened = <String>[];
  final failing = <String>[];
  for (final dir in ctx.packageDirs) {
    final before = await _sourcesAt(ctx.gitRepository, base, dir, 'test');
    final tests = _sourcesNow(ctx.ws, dir, 'test');
    lost.addAll(lostCases(caseNames(before), caseNames(tests)));
    final was = assertionTotal(before);
    final now = assertionTotal(tests);
    if (now < was) weakened.add('$dir: $was assertions before, $now now');

    String rel(String path) => p.posix.relative(path, from: dir);
    final changedLib = {
      for (final c in changes)
        if (c.path.startsWith('$dir/lib/') && c.path.endsWith('.dart'))
          rel(c.path),
    };
    final changedTests = {
      for (final c in changes)
        if (c.path.startsWith('$dir/test/')) rel(c.path),
    };
    final files = testsToRun(
      testSources: tests,
      libSources: _sourcesNow(ctx.ws, dir, 'lib'),
      changedLib: changedLib,
      changedTests: changedTests,
      packageName: _packageName(ctx.ws, dir),
    );
    if (files.isEmpty) continue;
    final run = await runFlutterTests(ctx.ws, dir, files);
    failing.addAll(run.loadErrors);
    failing.addAll([for (final t in run.failing) '${t.file}: ${t.name}']);
  }
  return _RefactorVerdict(lost: lost, weakened: weakened, failing: failing);
}

/// The self-hosted tool package, whose `lib/` set is every non-test file.
const _agentctlDir = 'tool/agentctl';

/// A file of [dir] that [check] holds to `files:` and `forbid:`: not a test,
/// generated, the pubspec or build output.
bool _agentctlSource(String dir, String path) {
  if (!path.startsWith('$dir/') || isGenerated(path)) return false;
  final rel = path.substring(dir.length + 1);
  return !rel.startsWith('test/') &&
      !rel.startsWith('.dart_tool/') &&
      !rel.startsWith('build/') &&
      rel != 'pubspec.yaml' &&
      rel != 'pubspec_overrides.yaml';
}

/// Lines the working tree adds under the step packages' `lib/` or `test/`;
/// for `tool/agentctl`, `lib/` is every non-test file under it.
Future<List<String>> _addedIn(StepContext ctx, String base, String dir) => ctx
    .gitRepository
    .addedLines(
      base,
      where: (path) => ctx.packageDirs.any(
        (d) => d == _agentctlDir && dir == 'lib'
            ? _agentctlSource(d, path)
            : path.startsWith('$d/$dir/'),
      ),
    )
    .orThrow();

/// [c] changed nothing but `import`/`export` directives since [base].
Future<bool> _importsOnly(StepContext ctx, String base, Change c) async {
  if (c.status != 'M' || !c.isDart || !ctx.ws.exists(c.path)) return false;
  final before = await ctx.gitRepository.out(['show', '$base:${c.path}']);
  return before.fold(
    (_) => false,
    (src) => withoutDirectives(src) == withoutDirectives(ctx.ws.read(c.path)),
  );
}

/// A hand-written file of the step's packages: a `lib/` file that isn't
/// generated, l10n output or the package's barrel (`lib/<name>.dart`); in
/// `tool/agentctl`, any non-test file but generated ones and the pubspec.
bool _handWritten(StepContext ctx, String path) {
  for (final dir in ctx.packageDirs) {
    if (dir == _agentctlDir) {
      if (!path.startsWith('$dir/')) continue;
      return _agentctlSource(dir, path);
    }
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
    final lcovPath = ws.abs('$dir/coverage/lcov.info');
    if (coverage && ws.files.exists(lcovPath)) {
      ws.files.delete(lcovPath).orThrow();
    }
    ran++;
    final tests = await runPackageTests(ws, dir, coverage: coverage);
    final lcov = coverage && ws.files.exists(lcovPath)
        ? ws.files.read(lcovPath).orThrow()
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
  if (changes.any((c) => c.path.startsWith('$_agentctlDir/'))) {
    final hash = cache == null
        ? null
        : await inputHash(ws, _agentctlDir, fileHashes: fileHashes);
    final entry = entries[_agentctlDir];
    if (!noCache && entry != null && entry.hash == hash) {
      cached.add(_agentctlDir);
    } else {
      ran++;
      final tests = await _agentctlSuite(ws);
      if (tests.allPassed) {
        if (cache != null) entries[_agentctlDir] = CacheEntry(hash!);
      } else {
        failing[_agentctlDir] = tests;
        entries.remove(_agentctlDir);
      }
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

/// `tool/agentctl`'s own check: `dart analyze --fatal-infos`, then its whole
/// suite (about nine minutes, so only once per chain). An analyzer failure
/// skips the suite and comes back as a run that did not build.
Future<TestRun> _agentctlSuite(Workspace ws) async {
  final analysis = await ws.run('dart', [
    'analyze',
    '--fatal-infos',
  ], cwd: _agentctlDir);
  if (!analysis.ok) {
    return TestRun(analysis.exitCode, const [], [
      'dart analyze --fatal-infos failed',
    ], 'dart analyze --fatal-infos failed:\n${tail(analysis.output, 60)}');
  }
  return runPackageTests(ws, _agentctlDir);
}

/// The packages of a chain gate's `failing_packages` ([failing], as the gate
/// reports it) that no agent may fix. `tool/agentctl` is human-only unless the
/// run is [selfHosting], when it is the one place an agent may write there.
List<String> humanOnlyFailures(Object? failing, {required bool selfHosting}) =>
    [
      if (!selfHosting && failing is Map && failing.containsKey(_agentctlDir))
        _agentctlDir,
    ];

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
Set<String> readAllowRemoved(
  String path, {
  FileStore files = const IoFileStore(),
}) {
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
    _now(ws, dirs),
    allowAdditions: true,
    allowRemoved: allowRemoved,
  );
  var missingTest = false;
  if (requireNewTest != null) {
    missingTest = !_gainedTest(
      await snapshotAt(git, since, [requireNewTest]),
      _now(ws, [requireNewTest]),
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
