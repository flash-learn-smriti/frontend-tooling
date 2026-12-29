import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/gates/presentation/refactor_verdict.dart';
import 'package:agentctl/src/gates/presentation/static_verdicts.dart';
import 'package:agentctl/src/gates/presentation/test_snapshots.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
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
  final String base = await ctx.base();

  final List<String> missing = await _missingCases(ctx);
  final List<Change> changes = await ctx.agentChanges();
  final List<String> outside = _outsideChanges(ctx, changes);
  final List<String> pubspecEdits = _pubspecEdits(changes);
  final Set<String> allowedImages = _allowedGoldenImages(ctx);
  final List<Change> sinceBase = await ctx.gitRepository
      .changesSince(base)
      .orThrow();
  final List<String> images = _undeclaredImages(sinceBase, allowedImages);
  final RefactorVerdict refactor = await _refactorVerdictFor(
    ctx,
    base,
    sinceBase,
  );
  final List<String> drift = await _testDrift(ctx);
  final StaticVerdicts statics = await staticVerdicts(
    ctx,
    configFiles: configFiles,
    configPath: configPath,
    selfHosting: selfHosting,
    changes: changes,
  );
  final ProcResult changeLint = await _changeLint(ctx, base);
  final ProcResult? docsLint = await _packageDocsLint(ctx);

  final List<String> problems = <String>[
    if (missing.isNotEmpty) '${missing.length} planned case(s) missing',
    if (outside.isNotEmpty) 'changes outside ${step.packages.join(', ')}',
    if (pubspecEdits.isNotEmpty)
      'pubspec files changed by agents: ${_pubspecNames(pubspecEdits)}',
    if (images.isNotEmpty)
      'golden images changed that goldens: does not declare',
    ..._refactorProblems(refactor),
    if (drift.isNotEmpty) 'tests changed since the red commit',
    ...statics.problems,
    if (!changeLint.ok) 'change lint failed',
    if (_failed(docsLint)) 'package docs lint failed',
  ];

  return GateResult(
    'check',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'check: cases present, in scope, no forbidden patterns, '
              'goldens declared, tests intact'
        : problems.join('; '),
    details: _details(changeLint, docsLint),
    data: <String, Object?>{
      'missing_cases': missing,
      'outside_packages': outside,
      'pubspec_edits': pubspecEdits,
      'undeclared_images': images,
      'test_drift': drift,
      'lost_cases': refactor.lost,
      'weakened_tests': refactor.weakened,
      'failing_cases': refactor.failing,
      ...statics.data,
    },
  );
}

bool _failed(ProcResult? result) => result != null && !result.ok;

Map<String, Object?> _details(ProcResult changeLint, ProcResult? docsLint) =>
    <String, Object?>{
      if (!changeLint.ok) 'change_lint': tail(changeLint.output),
      if (_failed(docsLint)) 'package_docs_lint': tail(docsLint!.output),
    };

List<String> _outsideChanges(StepContext ctx, List<Change> changes) => <String>[
  for (final Change c in changes)
    if (!ctx.inStepPackages(c.path) && !alwaysAllowed(c.path)) c.toString(),
];

List<String> _pubspecEdits(List<Change> changes) => <String>[
  for (final Change c in changes)
    if (const <String>{
      'pubspec.yaml',
      'pubspec_overrides.yaml',
    }.contains(p.basename(c.path)))
      c.toString(),
];

String _pubspecNames(List<String> pubspecEdits) =>
    <String>[for (final String c in pubspecEdits) c.substring(2)].join(', ');

Set<String> _allowedGoldenImages(StepContext ctx) => <String>{
  for (final String g in ctx.step.goldens) ...goldenImagesOf(ctx.ws, g),
};

List<String> _undeclaredImages(
  List<Change> sinceBase,
  Set<String> allowedImages,
) => <String>[
  for (final Change c in sinceBase)
    if (isGoldenImage(c.path) && !allowedImages.contains(c.path)) c.toString(),
];

Future<RefactorVerdict> _refactorVerdictFor(
  StepContext ctx,
  String base,
  List<Change> sinceBase,
) async => ctx.step.tdd == 'refactor'
    ? await refactorVerdict(ctx, base, sinceBase)
    : const RefactorVerdict();

List<String> _refactorProblems(RefactorVerdict refactor) => <String>[
  if (refactor.lost.isNotEmpty) '${refactor.lost.length} test case(s) lost',
  if (refactor.weakened.isNotEmpty) 'tests weakened',
  if (refactor.failing.isNotEmpty)
    '${refactor.failing.length} selected case(s) failing',
];

Future<List<String>> _testDrift(StepContext ctx) async {
  final Step step = ctx.step;
  final String? red =
      step.tdd == 'none' ||
          step.tdd == 'refactor' ||
          await ctx.redCommit() == null
      ? null
      : await ctx.testsFrozenAt();
  if (red == null) {
    return <String>[];
  }
  return snapshotRegressions(
    await snapshotAt(ctx.gitRepository, red, ctx.packageDirs),
    snapshotNow(ctx.ws, ctx.packageDirs),
  );
}

Future<ProcResult> _changeLint(StepContext ctx, String base) => ctx.ws.run(
  'dart',
  HostProfile.current.wsArgs(<String>[
    'lint',
    '--changes-only',
    '--base',
    base,
    '--step',
    ctx.step.path,
  ]),
);

Future<ProcResult?> _packageDocsLint(StepContext ctx) async {
  final List<String> packageDocs = _packageDocs(ctx);
  if (packageDocs.isEmpty) {
    return null;
  }
  return ctx.ws.run(
    'dart',
    HostProfile.current.wsArgs(<String>[
      'lint',
      for (final String doc in packageDocs) ...<String>['--file', doc],
    ]),
  );
}

List<String> _packageDocs(StepContext ctx) => <String>[
  for (final String dir in ctx.packageDirs)
    for (final String doc in <String>['AGENTS.md', 'README.md'])
      if (ctx.ws.exists('$dir/$doc')) '$dir/$doc',
];

/// ponytail: The static scan of planned cases misses interpolated or
/// group-prefixed names, so such files are run and the runner's report decides
/// whether the case exists.
Future<List<String>> _missingCases(StepContext ctx) async {
  final List<String> missing = <String>[];
  final Map<String, List<(String, String)>> unscanned =
      <String, List<(String, String)>>{};
  for (final TestSpec t in ctx.step.tests) {
    _scanTestSpec(ctx, t, missing, unscanned);
  }
  missing.addAll(await _unscannedMissing(ctx, unscanned));
  return missing;
}

void _scanTestSpec(
  StepContext ctx,
  TestSpec t,
  List<String> missing,
  Map<String, List<(String, String)>> unscanned,
) {
  if (!ctx.ws.exists(t.file)) {
    missing.add('${t.file} (file missing)');
    return;
  }
  final Set<String> declared = _declaredCaseNames(ctx.ws.read(t.file));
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

Set<String> _declaredCaseNames(String text) => <String>{
  for (final String d in testDeclarations(text))
    d.substring(d.indexOf(': ') + 2),
};

Future<List<String>> _unscannedMissing(
  StepContext ctx,
  Map<String, List<(String, String)>> unscanned,
) async {
  final List<String> missing = <String>[];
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
