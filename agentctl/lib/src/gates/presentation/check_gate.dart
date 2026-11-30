import 'package:path/path.dart' as p;

import '../../core/dart_source.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/entities/git_entities.dart';
import '../../workspace/domain/repositories/config_files.dart';
import '../domain/entities/forbid_rule.dart';
import '../domain/files_scope.dart';
import '../domain/flutter_tests.dart';
import '../domain/golden_images.dart';
import '../domain/human_only_failures.dart';
import '../domain/step_context.dart';
import 'polish_gate.dart';
import 'refactor_verdict.dart';
import 'test_snapshots.dart';

/// Files every phase may change besides its packages' own.
bool alwaysAllowed(String path) =>
    path == 'pubspec.lock' || path.startsWith('.agent/');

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
  required ConfigFiles configFiles,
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

  final pubspecEdits = [
    for (final c in changes)
      if (const {
        'pubspec.yaml',
        'pubspec_overrides.yaml',
      }.contains(p.basename(c.path)))
        c.toString(),
  ];
  if (pubspecEdits.isNotEmpty) {
    problems.add(
      'pubspec files changed by agents: '
      '${[for (final c in pubspecEdits) c.substring(2)].join(', ')}',
    );
  }

  // A step that lists its files (format 2) changes no other hand-written
  // lib/ file (any hand-written file in tool/agentctl): the barrel and
  // generated or l10n output aside, and in a refactor an import-only edit.
  final outsideFiles = step.files.isEmpty
      ? const <String>[]
      : [
          for (final c in changes)
            if (_handWritten(ctx, c.path) &&
                !coveredByFiles(step.files, c.path) &&
                !(step.tdd == 'refactor' && await _importsOnly(ctx, base, c)) &&
                !await _partLibraryImportsOnly(ctx, base, c, step.files))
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
      : [
          ...await _addedIn(ctx, base, 'test'),
          ...await _addedIn(ctx, base, 'integration_test'),
        ];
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
    globalRules = configFiles
        .at(configPath ?? ctx.ws.abs('tool/agentctl/config.yaml'))
        .forbidGlobal()
        .orThrow();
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
      ? await refactorVerdict(ctx, base, sinceBase)
      : const RefactorVerdict();
  if (refactor.lost.isNotEmpty) {
    problems.add('${refactor.lost.length} test case(s) lost');
  }
  if (refactor.weakened.isNotEmpty) problems.add('tests weakened');
  if (refactor.failing.isNotEmpty) {
    problems.add('${refactor.failing.length} selected case(s) failing');
  }

  var drift = <String>[];
  final red =
      step.tdd == 'none' ||
          step.tdd == 'refactor' ||
          await ctx.redCommit() == null
      ? null
      : await ctx.testsFrozenAt();
  if (red != null) {
    drift = snapshotRegressions(
      await snapshotAt(ctx.gitRepository, red, ctx.packageDirs),
      snapshotNow(ctx.ws, ctx.packageDirs),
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
      'pubspec_edits': pubspecEdits,
      'forbidden': forbidden,
      'undeclared_images': images,
      'test_drift': drift,
      'lost_cases': refactor.lost,
      'weakened_tests': refactor.weakened,
      'failing_cases': refactor.failing,
    },
  );
}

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
        (d) => d == agentctlDir && dir == 'lib'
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

/// [c] is the library of a listed part and changed nothing but directives
/// since [base], the `part` lines of listed files included.
Future<bool> _partLibraryImportsOnly(
  StepContext ctx,
  String base,
  Change c,
  List<String> files,
) async {
  if (c.status != 'M' || !c.isDart || !ctx.ws.exists(c.path)) return false;
  final now = ctx.ws.read(c.path);
  if (!partsOf(c.path, now).any(files.contains)) return false;
  final before = await ctx.gitRepository.out(['show', '$base:${c.path}']);
  return before.fold(
    (_) => false,
    (src) =>
        withoutDirectives(withoutListedParts(c.path, src, files)) ==
        withoutDirectives(withoutListedParts(c.path, now, files)),
  );
}

/// A hand-written file of the step's packages: a `lib/` file that isn't
/// generated, l10n output or the package's barrel (`lib/<name>.dart`); in
/// `tool/agentctl`, any non-test file but generated ones and the pubspec.
bool _handWritten(StepContext ctx, String path) {
  for (final dir in ctx.packageDirs) {
    if (dir == agentctlDir) {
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
