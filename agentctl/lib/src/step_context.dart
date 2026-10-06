import 'package:path/path.dart' as p;

import 'git.dart';
import 'protected_paths.dart';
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

  /// The newest red or red-fix commit, found by its `Agent-*` trailers: tests
  /// are frozen from here on.
  Future<String?> redCommit() => git.findTrailerCommit({
    'Topic': RegExp.escape(topic),
    'Step': RegExp.escape(step.id),
    'Phase': 'red|red-fix',
  });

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

  /// The test files of [dir] a run should cover: those changed since [base]
  /// and still present, plus the step's own `tests:` there. Package-relative,
  /// sorted.
  Future<List<String>> touchedTests(String dir) async {
    final out = <String>{
      ...?testsByPackage()[dir],
      for (final c in await changesSinceBase())
        if (c.status != 'D' &&
            c.path.startsWith('$dir/test/') &&
            c.path.endsWith('_test.dart') &&
            ws.exists(c.path))
          p.posix.relative(c.path, from: dir),
    };
    return out.toList()..sort();
  }

  bool inStepPackages(String path) =>
      packageDirs.any((d) => path.startsWith('$d/'));

  Future<List<Change>> changesSinceBase() async =>
      git.changesSince(await base());

  /// What the step's agents changed, for the scope checks: paths of the
  /// step's commits that no human made (`Agent-Phase: human`), the tracked
  /// changes not yet committed, and untracked files under `packages/` or
  /// `apps/` (and `tool/agentctl/` under self hosting). Protected paths are
  /// out: agents cannot write them, so a change there is a human's. Untracked files elsewhere are the sandbox's
  /// placeholders (`.bashrc`, `.claude/…`) and do not exist on the real disk.
  Future<List<Change>> agentChanges() async {
    final key = {'Topic': RegExp.escape(topic), 'Step': RegExp.escape(step.id)};
    final humans = (await git.trailerCommits({...key, 'Phase': 'human'}))
        .toSet();
    final byPath = <String, Change>{};
    // Oldest first, so a path's status is its latest one.
    for (final sha in (await git.trailerCommits(key)).reversed) {
      if (humans.contains(sha)) continue;
      for (final c in await git.changesIn(sha)) {
        byPath[c.path] = c;
      }
    }
    for (final c in await git.trackedChanges()) {
      byPath[c.path] = c;
    }
    for (final c in await git.untracked()) {
      if (c.path.startsWith('packages/') ||
          c.path.startsWith('apps/') ||
          (plan.selfHosting && c.path.startsWith('tool/agentctl/'))) {
        byPath[c.path] = c;
      }
    }
    return [
      for (final c in byPath.values)
        if (!isProtectedPath(c.path, selfHosting: plan.selfHosting) &&
            !isGateIgnored(c.path))
          c,
    ];
  }
}
