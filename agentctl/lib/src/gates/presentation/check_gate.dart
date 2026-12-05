import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/gates/domain/files_scope.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/gates/presentation/refactor_verdict.dart';
import 'package:agentctl/src/gates/presentation/test_snapshots.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

bool alwaysAllowed(String path) =>
    path == 'pubspec.lock' || path.startsWith('.agent/');

Future<GateResult> check(
  StepContext ctx, {
  required ConfigFiles configFiles,
  String? configPath,
  bool selfHosting = false,
}) async {
  final Step step = ctx.step;
  final List<String> problems = <String>[];
  final String base = await ctx.base();

  final List<String> missing = await _missingCases(ctx);
  if (missing.isNotEmpty) {
    problems.add('${missing.length} planned case(s) missing');
  }

  final List<Change> changes = await ctx.agentChanges();
  final List<String> outside = <String>[
    for (final Change c in changes)
      if (!ctx.inStepPackages(c.path) && !alwaysAllowed(c.path)) c.toString(),
  ];
  if (outside.isNotEmpty) {
    problems.add('changes outside ${step.packages.join(', ')}');
  }

  final List<String> pubspecEdits = <String>[
    for (final Change c in changes)
      if (const <String>{
        'pubspec.yaml',
        'pubspec_overrides.yaml',
      }.contains(p.basename(c.path)))
        c.toString(),
  ];
  if (pubspecEdits.isNotEmpty) {
    problems.add(
      'pubspec files changed by agents: '
      '${<String>[for (final String c in pubspecEdits) c.substring(2)].join(', ')}',
    );
  }

  final List<String> outsideFiles = step.files.isEmpty
      ? const <String>[]
      : <String>[
          for (final Change c in changes)
            if (_handWritten(ctx, c.path) &&
                !coveredByFiles(step.files, c.path) &&
                !(step.tdd == 'refactor' && await _importsOnly(ctx, base, c)) &&
                !await _partLibraryImportsOnly(ctx, base, c, step.files))
              c.toString(),
        ];
  if (outsideFiles.isNotEmpty) {
    problems.add('lib/ files outside files: ${outsideFiles.join(', ')}');
  }

  final List<String> forbidden = <String>[];
  final List<String> inLib = await _addedIn(ctx, base, 'lib');
  final List<String> inTests = step.forbidTests.isEmpty
      ? const <String>[]
      : <String>[
          ...await _addedIn(ctx, base, 'test'),
          ...await _addedIn(ctx, base, 'integration_test'),
        ];
  for (final (List<String> patterns, List<String> lines)
      in <(List<String>, List<String>)>[
        (step.forbid, inLib),
        (step.forbidTests, <String>[...inLib, ...inTests]),
      ]) {
    for (final String pattern in patterns) {
      final RegExp re = RegExp(pattern);
      for (final String line in lines) {
        if (re.hasMatch(line)) {
          forbidden.add('/$pattern/ matches: ${line.trim()}');
          break;
        }
      }
    }
  }
  final bool noConfig = configPath == null || !ctx.ws.files.exists(configPath);
  final List<ForbidRule> globalRules;
  if (selfHosting && noConfig) {
    problems.add(
      'forbid_global unreadable: the trusted config.yaml '
      '(${configPath ?? 'no --config'}) is missing',
    );
    globalRules = const <ForbidRule>[];
  } else {
    globalRules = configFiles
        .at(configPath ?? ctx.ws.abs('tool/agentctl/config.yaml'))
        .forbidGlobal()
        .orThrow();
  }
  for (final ForbidRule rule in globalRules) {
    final RegExp re = rule.regExp;
    for (final String line in inLib) {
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

  final Set<String> allowedImages = <String>{
    for (final String g in step.goldens) ...goldenImagesOf(ctx.ws, g),
  };
  final List<Change> sinceBase = await ctx.gitRepository
      .changesSince(base)
      .orThrow();
  final List<String> images = <String>[
    for (final Change c in sinceBase)
      if (isGoldenImage(c.path) && !allowedImages.contains(c.path))
        c.toString(),
  ];
  if (images.isNotEmpty) {
    problems.add('golden images changed that goldens: does not declare');
  }

  final RefactorVerdict refactor = step.tdd == 'refactor'
      ? await refactorVerdict(ctx, base, sinceBase)
      : const RefactorVerdict();
  if (refactor.lost.isNotEmpty) {
    problems.add('${refactor.lost.length} test case(s) lost');
  }
  if (refactor.weakened.isNotEmpty) {
    problems.add('tests weakened');
  }
  if (refactor.failing.isNotEmpty) {
    problems.add('${refactor.failing.length} selected case(s) failing');
  }

  List<String> drift = <String>[];
  final String? red =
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
    if (drift.isNotEmpty) {
      problems.add('tests changed since the red commit');
    }
  }

  final ProcResult changeLint = await ctx.ws.run('dart', <String>[
    'run',
    'tool/ws_runner/bin/ws.dart',
    'lint',
    '--changes-only',
    '--base',
    base,
    '--step',
    step.path,
  ]);
  if (!changeLint.ok) {
    problems.add('change lint failed');
  }

  return GateResult(
    'check',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'check: cases present, in scope, no forbidden patterns, '
              'goldens declared, tests intact'
        : problems.join('; '),
    details: <String, Object?>{
      if (!changeLint.ok) 'change_lint': tail(changeLint.output),
    },
    data: <String, Object?>{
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

bool _agentctlSource(String dir, String path) {
  if (!path.startsWith('$dir/') || isGenerated(path)) {
    return false;
  }
  final String rel = path.substring(dir.length + 1);
  return !rel.startsWith('test/') &&
      !rel.startsWith('.dart_tool/') &&
      !rel.startsWith('build/') &&
      rel != 'pubspec.yaml' &&
      rel != 'pubspec_overrides.yaml';
}

Future<List<String>> _addedIn(StepContext ctx, String base, String dir) => ctx
    .gitRepository
    .addedLines(
      base,
      where: (String path) => ctx.packageDirs.any(
        (String d) => d == agentctlDir && dir == 'lib'
            ? _agentctlSource(d, path)
            : path.startsWith('$d/$dir/'),
      ),
    )
    .orThrow();

Future<bool> _importsOnly(StepContext ctx, String base, Change c) async {
  if (c.status != 'M' || !c.isDart || !ctx.ws.exists(c.path)) {
    return false;
  }
  final Either<Failure, String> before = await ctx.gitRepository.out(<String>[
    'show',
    '$base:${c.path}',
  ]);
  return before.fold(
    (_) => false,
    (String src) =>
        withoutDirectives(src) == withoutDirectives(ctx.ws.read(c.path)),
  );
}

Future<bool> _partLibraryImportsOnly(
  StepContext ctx,
  String base,
  Change c,
  List<String> files,
) async {
  if (c.status != 'M' || !c.isDart || !ctx.ws.exists(c.path)) {
    return false;
  }
  final String now = ctx.ws.read(c.path);
  if (!partsOf(c.path, now).any(files.contains)) {
    return false;
  }
  final Either<Failure, String> before = await ctx.gitRepository.out(<String>[
    'show',
    '$base:${c.path}',
  ]);
  return before.fold(
    (_) => false,
    (String src) =>
        withoutDirectives(withoutListedParts(c.path, src, files)) ==
        withoutDirectives(withoutListedParts(c.path, now, files)),
  );
}

bool _handWritten(StepContext ctx, String path) {
  for (final String dir in ctx.packageDirs) {
    if (dir == agentctlDir) {
      if (!path.startsWith('$dir/')) {
        continue;
      }
      return _agentctlSource(dir, path);
    }
    if (!path.startsWith('$dir/lib/') || !path.endsWith('.dart')) {
      continue;
    }
    return !isGenerated(path) && path != '$dir/lib/${p.basename(dir)}.dart';
  }
  return false;
}

/// ponytail: The static scan of planned cases misses interpolated or
/// group-prefixed names, so such files are run and the runner's report decides
/// whether the case exists.
Future<List<String>> _missingCases(StepContext ctx) async {
  final List<String> missing = <String>[];
  final Map<String, List<(String, String)>> unscanned =
      <String, List<(String, String)>>{};
  for (final TestSpec t in ctx.step.tests) {
    if (!ctx.ws.exists(t.file)) {
      missing.add('${t.file} (file missing)');
      continue;
    }
    final Set<String> declared = <String>{
      for (final String d in testDeclarations(ctx.ws.read(t.file)))
        d.substring(d.indexOf(': ') + 2),
    };
    for (final String c in t.cases) {
      if (declared.contains(c)) {
        continue;
      }
      final String dir = ctx.packageDirs.firstWhere(
        (String d) => t.file.startsWith('$d/'),
        orElse: () => '',
      );
      if (dir.isEmpty) {
        missing.add('${t.file}: "$c"');
      } else {
        unscanned.putIfAbsent(dir, () => <(String, String)>[]).add((t.file, c));
      }
    }
  }
  for (final MapEntry<String, List<(String, String)>>(
        key: String dir,
        value: List<(String, String)> cases,
      )
      in unscanned.entries) {
    final Set<String> files = <String>{
      for (final (String f, _) in cases) p.posix.relative(f, from: dir),
    };
    final TestRun run = await runFlutterTests(ctx.ws, dir, files.toList());
    for (final (String file, String c) in cases) {
      if (!run.compiled || run.hits(file, dir, c).isEmpty) {
        missing.add('$file: "$c"');
      }
    }
  }
  return missing;
}
