import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:path/path.dart' as p;

final class _SnapRun {
  final List<String> problems = <String>[];
  final Map<String, Object?> details = <String, Object?>{};
  final List<String> unstable = <String>[];
  final List<String> undeclared = <String>[];
}

Future<GateResult> snap(StepContext ctx) async {
  final Step step = ctx.step;
  if (step.goldens.isEmpty) {
    return GateResult('snap', ok: true, summary: 'no goldens declared');
  }
  final _SnapRun run = _SnapRun();
  final Map<String, List<String>> declared = _declaredGoldens(ctx);

  await _renderDeclared(ctx, declared, run);
  if (run.unstable.isNotEmpty) {
    run.problems.add(
      '${run.unstable.length} golden(s) differ from their own render',
    );
  }
  await _findUndeclared(ctx, declared, run);
  if (run.undeclared.isNotEmpty) {
    run.problems.add(
      '${run.undeclared.length} golden(s) this step does not declare changed — '
      'declare them in goldens: if the change is intended',
    );
  }

  final List<String> missing = _missingGoldenImages(ctx);
  if (run.problems.isEmpty && missing.isNotEmpty) {
    run.problems.add('${missing.length} golden image(s) were not written');
  }
  final List<String> changed = await _changedGoldenImages(ctx);

  return GateResult(
    'snap',
    ok: run.problems.isEmpty,
    summary: run.problems.isEmpty
        ? 'snap: ${changed.length} golden image(s) rendered, stable'
        : run.problems.join('; '),
    data: <String, Object?>{
      'changed': changed,
      'unstable': run.unstable,
      'undeclared': run.undeclared.take(20).toList(),
      'missing_images': missing,
    },
    details: run.details,
  );
}

Map<String, List<String>> _declaredGoldens(StepContext ctx) {
  final Map<String, List<String>> declared = <String, List<String>>{};
  for (final String file in ctx.step.goldens) {
    final String dir = ctx.packageDirs.firstWhere(
      (String d) => file.startsWith('$d/'),
      orElse: () => throw GateError('$file is outside ${ctx.step.packages}'),
    );
    declared
        .putIfAbsent(dir, () => <String>[])
        .add(p.posix.relative(file, from: dir));
  }
  return declared;
}

Future<TestRun> _goldens(
  StepContext ctx,
  String dir,
  List<String> files, {
  bool update = false,
}) => runFlutterTests(ctx.ws, dir, <String>[
  if (update) '--update-goldens',
  '--tags',
  'golden',
  ...files,
]);

Future<TestRun> _renderUntilPassed(
  StepContext ctx,
  String dir,
  List<String> files,
) async {
  final TestRun first = await _goldens(ctx, dir, files, update: true);
  if (first.allPassed) {
    return first;
  }
  return _goldens(ctx, dir, files, update: true);
}

Future<void> _renderDeclared(
  StepContext ctx,
  Map<String, List<String>> declared,
  _SnapRun run,
) async {
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in declared.entries) {
    final TestRun render = await _renderUntilPassed(ctx, dir, files);
    if (!render.allPassed) {
      _recordRenderFailure(run, dir, render);
      continue;
    }
    final TestRun again = await _goldens(ctx, dir, files);
    run.unstable.addAll(<String>[
      for (final TestOutcome t in again.failing) '$dir: ${t.name}',
    ]);
  }
}

void _recordRenderFailure(_SnapRun run, String dir, TestRun render) {
  run.problems.add('$dir: goldens failed to render');
  run.details['$dir.render'] = render.compiled
      ? <Map<String, Object?>>[
          for (final TestOutcome t in render.failing.take(20)) t.toJson(),
        ]
      : render.loadErrors;
}

Future<void> _findUndeclared(
  StepContext ctx,
  Map<String, List<String>> declared,
  _SnapRun run,
) async {
  for (final String dir in ctx.packageDirs) {
    if (!ctx.ws.exists('$dir/test/goldens')) {
      continue;
    }
    final TestRun all = await _goldens(ctx, dir, <String>['test/goldens']);
    run.undeclared.addAll(
      _undeclaredOutcomes(all, declared[dir] ?? const <String>[]),
    );
  }
}

List<String> _undeclaredOutcomes(TestRun all, List<String> declaredFiles) =>
    <String>[
      for (final TestOutcome t in all.failing)
        if (!declaredFiles.any(t.file.endsWith))
          '${t.file.split('/test/').last}: ${t.name}',
    ];

List<String> _missingGoldenImages(StepContext ctx) {
  final Set<String> images = <String>{
    for (final String f in ctx.step.goldens) ...goldenImagesOf(ctx.ws, f),
  };
  return <String>[
    for (final String i in images)
      if (!ctx.ws.exists(i)) i,
  ];
}

Future<List<String>> _changedGoldenImages(StepContext ctx) async => <String>[
  for (final Change c in await ctx.gitRepository.uncommitted().orThrow())
    if (isGoldenImage(c.path)) c.toString(),
];
