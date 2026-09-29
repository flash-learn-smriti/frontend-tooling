import 'package:path/path.dart' as p;

import 'git.dart';
import 'result.dart';
import 'spec.dart';
import 'workspace.dart';

/// A step with everything the gates derive from it.
class StepContext {
  StepContext._(this.ws, this.git, this.plan, this.step, this.packageDirs);

  static Future<StepContext> load(
    Workspace ws,
    String topic,
    String stepId,
  ) async {
    final plan = Plan.load(ws, topic);
    final step = plan.step(stepId);
    final dirs = <String>[];
    for (final name in step.packages) {
      final dir = ws.packageDir(name);
      if (dir == null) throw GateError('${step.path}: unknown package $name');
      dirs.add(dir);
    }
    return StepContext._(ws, Git(ws), plan, step, dirs);
  }

  final Workspace ws;
  final Git git;
  final Plan plan;
  final Step step;
  final List<String> packageDirs;

  String get topic => plan.topic;
  String get reportName => step.id;

  /// The newest red or red-fix commit: tests are frozen from here on. Found by
  /// `Agent-*` trailers, or by the `[topic CC-SS red]` tag of the old workflow.
  Future<String?> redCommit() async =>
      await git.findTrailerCommit({
        'Topic': RegExp.escape(topic),
        'Step': RegExp.escape(step.id),
        'Phase': 'red|red-fix',
      }) ??
      await git.findCommit(plan.redTag(step.id));

  /// The step's first commit's parent when the orchestrator already committed
  /// part of it, else null.
  Future<String?> trailerBase() async {
    final commits = await git.trailerCommits({
      'Topic': RegExp.escape(topic),
      'Step': RegExp.escape(step.id),
    });
    return commits.isEmpty ? null : git.out(['rev-parse', '${commits.last}^']);
  }

  /// The commit this step started from: the red commit's parent, or HEAD when
  /// the step has no red commit yet.
  Future<String> base() async {
    final first = await trailerBase();
    if (first != null) return first;
    final red = await redCommit();
    return red == null ? git.head() : git.out(['rev-parse', '$red^']);
  }

  /// The step's listed test files, grouped by package directory and made
  /// package-relative.
  Map<String, List<String>> testsByPackage() {
    final out = <String, List<String>>{};
    for (final t in step.tests) {
      final dir = packageDirs.firstWhere(
        (d) => t.file.startsWith('$d/'),
        orElse: () => throw GateError('${t.file} is outside ${step.packages}'),
      );
      out.putIfAbsent(dir, () => []).add(p.posix.relative(t.file, from: dir));
    }
    return out;
  }

  bool inStepPackages(String path) =>
      packageDirs.any((d) => path.startsWith('$d/'));

  Future<List<Change>> changesSinceBase() async =>
      git.changesSince(await base());
}
