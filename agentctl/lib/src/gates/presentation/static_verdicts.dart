import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/gates/domain/files_scope.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/scope_verdicts.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

final class StaticVerdicts {
  const StaticVerdicts({
    required this.problems,
    required this.outsideFiles,
    required this.forbidden,
    required this.postconditions,
    required this.stubDrift,
    required this.outsideTests,
  });

  final List<String> problems;
  final List<String> outsideFiles;
  final List<String> forbidden;
  final List<String> postconditions;
  final List<String> stubDrift;
  final List<String> outsideTests;

  Map<String, Object?> get data => <String, Object?>{
    'outside_files': outsideFiles,
    'forbidden': forbidden,
    'postconditions': postconditions,
    'stub_drift': stubDrift,
    'outside_tests': outsideTests,
  };
}

Future<StaticVerdicts> staticVerdicts(
  StepContext ctx, {
  required ConfigFiles configFiles,
  String? configPath,
  bool selfHosting = false,
  List<Change>? changes,
}) async {
  final Step step = ctx.step;
  final List<String> problems = <String>[];
  final String base = await ctx.base();
  final List<Change> all = changes ?? await ctx.agentChanges();

  final List<String> outsideFiles = await _outsideFiles(ctx, base, step, all);
  if (outsideFiles.isNotEmpty) {
    problems.add('lib/ files outside files: ${outsideFiles.join(', ')}');
  }

  final List<String> forbidden = <String>[];
  final List<String> inLib = await _addedIn(ctx, base, 'lib');
  final List<String> inTests = await _addedInTests(ctx, base, step);
  _collectPatternHits(step.forbid, inLib, forbidden);
  _collectPatternHits(step.forbidTests, <String>[
    ...inLib,
    ...inTests,
  ], forbidden);
  final List<ForbidRule> globalRules = _globalForbidRules(
    ctx,
    configFiles: configFiles,
    configPath: configPath,
    selfHosting: selfHosting,
    problems: problems,
  );
  _collectGlobalHits(globalRules, inLib, forbidden);
  if (forbidden.isNotEmpty) {
    problems.add('${forbidden.length} forbid pattern(s) matched');
  }

  final List<String> postconditions = postconditionVerdict(ctx);
  if (postconditions.isNotEmpty) {
    problems.add('postconditions: ${postconditions.join('; ')}');
  }
  final List<String> stubDrift = await stubDriftVerdict(ctx);
  if (stubDrift.isNotEmpty) {
    problems.add('stub declarations changed: ${stubDrift.join('; ')}');
  }
  final List<String> outsideTests = await outsideTestsVerdict(ctx, all);
  if (outsideTests.isNotEmpty) {
    problems.add(
      'test files changed outside tests: ${outsideTests.join(', ')}',
    );
  }

  return StaticVerdicts(
    problems: problems,
    outsideFiles: outsideFiles,
    forbidden: forbidden,
    postconditions: postconditions,
    stubDrift: stubDrift,
    outsideTests: outsideTests,
  );
}

Future<GateResult> precheck(
  StepContext ctx, {
  required ConfigFiles configFiles,
  String? configPath,
  bool selfHosting = false,
}) async {
  final StaticVerdicts v = await staticVerdicts(
    ctx,
    configFiles: configFiles,
    configPath: configPath,
    selfHosting: selfHosting,
  );
  return GateResult(
    'precheck',
    ok: v.problems.isEmpty,
    summary: v.problems.isEmpty
        ? 'precheck: in scope, no forbidden patterns, postconditions hold, '
              'stubs and tests unchanged'
        : v.problems.join('; '),
    data: v.data,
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

Future<List<String>> _outsideFiles(
  StepContext ctx,
  String base,
  Step step,
  List<Change> all,
) async {
  if (step.files.isEmpty) {
    return const <String>[];
  }
  return <String>[
    for (final Change c in all)
      if (await _outsideScope(ctx, base, step, c)) c.toString(),
  ];
}

Future<bool> _outsideScope(
  StepContext ctx,
  String base,
  Step step,
  Change c,
) async {
  if (!_handWritten(ctx, c.path) || coveredByFiles(step.files, c.path)) {
    return false;
  }
  if (step.tdd == 'refactor' && await _importsOnly(ctx, base, c)) {
    return false;
  }
  return !await _partLibraryImportsOnly(ctx, base, c, step.files);
}

Future<List<String>> _addedInTests(
  StepContext ctx,
  String base,
  Step step,
) async {
  if (step.forbidTests.isEmpty) {
    return const <String>[];
  }
  return <String>[
    ...await _addedIn(ctx, base, 'test'),
    ...await _addedIn(ctx, base, 'integration_test'),
  ];
}

String? _firstMatch(RegExp re, List<String> lines) {
  for (final String line in lines) {
    if (re.hasMatch(line)) {
      return line;
    }
  }
  return null;
}

void _collectPatternHits(
  List<String> patterns,
  List<String> lines,
  List<String> forbidden,
) {
  for (final String pattern in patterns) {
    final String? line = _firstMatch(RegExp(pattern), lines);
    if (line != null) {
      forbidden.add('/$pattern/ matches: ${line.trim()}');
    }
  }
}

List<ForbidRule> _globalForbidRules(
  StepContext ctx, {
  required ConfigFiles configFiles,
  required String? configPath,
  required bool selfHosting,
  required List<String> problems,
}) {
  final bool noConfig = configPath == null || !ctx.ws.files.exists(configPath);
  if (selfHosting && noConfig) {
    problems.add(
      'forbid_global unreadable: the trusted config.yaml '
      '(${configPath ?? 'no --config'}) is missing',
    );
    return const <ForbidRule>[];
  }
  return configFiles
      .at(
        configPath ??
            ctx.ws.abs(HostProfile.current.agentctlPath('config.yaml')),
      )
      .forbidGlobal()
      .orThrow();
}

void _collectGlobalHits(
  List<ForbidRule> rules,
  List<String> inLib,
  List<String> forbidden,
) {
  for (final ForbidRule rule in rules) {
    final String? line = _firstMatch(rule.regExp, inLib);
    if (line != null) {
      forbidden.add('/${rule.pattern}/ matches: ${line.trim()} — ${rule.why}');
    }
  }
}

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
