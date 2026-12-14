import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:path/path.dart' as p;

Future<GateResult> snap(StepContext ctx) async {
  final Step step = ctx.step;
  if (step.goldens.isEmpty) {
    return GateResult('snap', ok: true, summary: 'no goldens declared');
  }
  final List<String> problems = <String>[];
  final Map<String, Object?> details = <String, Object?>{};
  final Map<String, List<String>> declared = <String, List<String>>{};
  for (final String file in step.goldens) {
    final String dir = ctx.packageDirs.firstWhere(
      (String d) => file.startsWith('$d/'),
      orElse: () => throw GateError('$file is outside ${step.packages}'),
    );
    declared
        .putIfAbsent(dir, () => <String>[])
        .add(p.posix.relative(file, from: dir));
  }

  Future<TestRun> goldens(
    String dir,
    List<String> files, {
    bool update = false,
  }) => runFlutterTests(ctx.ws, dir, <String>[
    if (update) '--update-goldens',
    '--tags',
    'golden',
    ...files,
  ]);

  final List<String> unstable = <String>[];
  final List<String> undeclared = <String>[];
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in declared.entries) {
    TestRun render = await goldens(dir, files, update: true);
    if (!render.allPassed) {
      render = await goldens(dir, files, update: true);
    }
    if (!render.allPassed) {
      problems.add('$dir: goldens failed to render');
      details['$dir.render'] = render.compiled
          ? <Map<String, Object?>>[
              for (final TestOutcome t in render.failing.take(20)) t.toJson(),
            ]
          : render.loadErrors;
      continue;
    }
    final TestRun again = await goldens(dir, files);
    unstable.addAll(<String>[
      for (final TestOutcome t in again.failing) '$dir: ${t.name}',
    ]);
  }
  if (unstable.isNotEmpty) {
    problems.add('${unstable.length} golden(s) differ from their own render');
  }

  for (final String dir in ctx.packageDirs) {
    if (!ctx.ws.exists('$dir/test/goldens')) {
      continue;
    }
    final TestRun all = await goldens(dir, <String>['test/goldens']);
    undeclared.addAll(<String>[
      for (final TestOutcome t in all.failing)
        if (!(declared[dir] ?? const <String>[]).any(t.file.endsWith))
          '${t.file.split('/test/').last}: ${t.name}',
    ]);
  }
  if (undeclared.isNotEmpty) {
    problems.add(
      '${undeclared.length} golden(s) this step does not declare changed — '
      'declare them in goldens: if the change is intended',
    );
  }

  final Set<String> images = <String>{
    for (final String f in step.goldens) ...goldenImagesOf(ctx.ws, f),
  };
  final List<String> missing = <String>[
    for (final String i in images)
      if (!ctx.ws.exists(i)) i,
  ];
  if (problems.isEmpty && missing.isNotEmpty) {
    problems.add('${missing.length} golden image(s) were not written');
  }
  final List<String> changed = <String>[
    for (final Change c in await ctx.gitRepository.uncommitted().orThrow())
      if (isGoldenImage(c.path)) c.toString(),
  ];

  return GateResult(
    'snap',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'snap: ${changed.length} golden image(s) rendered, stable'
        : problems.join('; '),
    data: <String, Object?>{
      'changed': changed,
      'unstable': unstable,
      'undeclared': undeclared.take(20).toList(),
      'missing_images': missing,
    },
    details: details,
  );
}
