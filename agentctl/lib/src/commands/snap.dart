import 'package:path/path.dart' as p;

import '../core/failure_bridge.dart';
import '../flutter_tests.dart';
import '../result.dart';
import '../step_context.dart';
import '../workspace.dart';

final _fileName = RegExp(r'''fileName:\s*['"]([^'"]+)['"]''');

/// Environments alchemist renders a golden in, as `goldenFilePath` in
/// `test_support` names their directories.
const goldenEnvironments = ['linux', 'ci'];

/// A committed golden PNG — not a diff image alchemist leaves in `failures/`
/// (git-ignored) next to a failing golden.
bool isGoldenImage(String path) =>
    path.endsWith('.png') &&
    path.contains('/test/goldens/') &&
    !path.contains('/failures/');

/// The PNGs the golden test at [testFile] owns: every `fileName:` it passes
/// to `goldenTest`, in each environment, next to the test file.
Set<String> goldenImagesOf(Workspace ws, String testFile) {
  if (!ws.exists(testFile)) return const {};
  final dir = p.posix.dirname(testFile);
  return {
    for (final m in _fileName.allMatches(ws.read(testFile)))
      for (final env in goldenEnvironments) '$dir/$env/${m[1]}.png',
  };
}

/// Snap: renders the PNGs of the step's declared goldens, proves the render
/// is stable by comparing against them once more, and proves no other golden
/// in the step's packages changed. No model is involved; a failure halts.
Future<GateResult> snap(StepContext ctx) async {
  final step = ctx.step;
  if (step.goldens.isEmpty) {
    return GateResult('snap', ok: true, summary: 'no goldens declared');
  }
  final problems = <String>[];
  final details = <String, Object?>{};
  final declared = <String, List<String>>{};
  for (final file in step.goldens) {
    final dir = ctx.packageDirs.firstWhere(
      (d) => file.startsWith('$d/'),
      orElse: () => throw GateError('$file is outside ${step.packages}'),
    );
    declared.putIfAbsent(dir, () => []).add(p.posix.relative(file, from: dir));
  }

  Future<TestRun> goldens(
    String dir,
    List<String> files, {
    bool update = false,
  }) => runFlutterTests(ctx.ws, dir, [
    if (update) '--update-goldens',
    '--tags',
    'golden',
    ...files,
  ]);

  final unstable = <String>[];
  final undeclared = <String>[];
  for (final MapEntry(key: dir, value: files) in declared.entries) {
    final render = await goldens(dir, files, update: true);
    if (!render.allPassed) {
      problems.add('$dir: goldens failed to render');
      details['$dir.render'] = render.compiled
          ? [for (final t in render.failing.take(20)) t.toJson()]
          : render.loadErrors;
      continue;
    }
    final again = await goldens(dir, files);
    unstable.addAll([for (final t in again.failing) '$dir: ${t.name}']);
  }
  if (unstable.isNotEmpty) {
    problems.add('${unstable.length} golden(s) differ from their own render');
  }

  for (final dir in ctx.packageDirs) {
    if (!ctx.ws.exists('$dir/test/goldens')) continue;
    final all = await goldens(dir, ['test/goldens']);
    undeclared.addAll([
      for (final t in all.failing)
        if (!(declared[dir] ?? const []).any(t.file.endsWith))
          '${t.file.split('/test/').last}: ${t.name}',
    ]);
  }
  if (undeclared.isNotEmpty) {
    problems.add(
      '${undeclared.length} golden(s) this step does not declare changed — '
      'declare them in goldens: if the change is intended',
    );
  }

  final images = {for (final f in step.goldens) ...goldenImagesOf(ctx.ws, f)};
  final missing = [
    for (final i in images)
      if (!ctx.ws.exists(i)) i,
  ];
  if (problems.isEmpty && missing.isNotEmpty) {
    problems.add('${missing.length} golden image(s) were not written');
  }
  final changed = [
    for (final c in await ctx.gitRepository.uncommitted().orThrow())
      if (isGoldenImage(c.path)) c.toString(),
  ];

  return GateResult(
    'snap',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'snap: ${changed.length} golden image(s) rendered, stable'
        : problems.join('; '),
    data: {
      'changed': changed,
      'unstable': unstable,
      'undeclared': undeclared.take(20).toList(),
      'missing_images': missing,
    },
    details: details,
  );
}
