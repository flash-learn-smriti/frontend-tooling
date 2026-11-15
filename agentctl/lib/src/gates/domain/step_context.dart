import 'package:path/path.dart' as p;

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../plan/domain/spec.dart';
import '../../workspace/domain/entities/git_entities.dart';
import '../../workspace/domain/protected_paths.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/workspace.dart';

/// A step with everything the gates derive from it.
class StepContext {
  StepContext._(
    this.ws,
    this.gitRepository,
    this.plan,
    this.step,
    this.packageDirs,
  );

  static Future<StepContext> load(
    Workspace ws,
    String topic,
    String stepId, {
    required GitRepositoryInterface git,
  }) async {
    final plan = Plan.load(ws, topic);
    final step = plan.step(stepId);
    final dirs = <String>[];
    for (final name in step.packages) {
      final dir = ws.packageDir(name);
      if (dir == null) throw GateError('${step.path}: unknown package $name');
      dirs.add(dir);
    }
    return StepContext._(ws, git, plan, step, dirs);
  }

  final Workspace ws;
  final GitRepositoryInterface gitRepository;
  final Plan plan;
  final Step step;
  final List<String> packageDirs;

  String get topic => plan.topic;
  String get reportName => step.id;

  /// The newest red or red-fix commit, found by its `Agent-*` trailers.
  Future<String?> redCommit() => gitRepository.findTrailerCommit({
    'Topic': RegExp.escape(topic),
    'Step': RegExp.escape(step.id),
    'Phase': 'red|red-fix',
  }).orThrow();

  /// Tests are frozen from the newest red, red-fix or human commit: an
  /// operator's fix after a halt may correct tests too.
  Future<String?> testsFrozenAt() => gitRepository.findTrailerCommit({
    'Topic': RegExp.escape(topic),
    'Step': RegExp.escape(step.id),
    'Phase': 'red|red-fix|human',
  }).orThrow();

  /// The step's first commit's parent when the orchestrator already committed
  /// part of it, else null.
  Future<String?> trailerBase() async {
    final commits = await gitRepository.trailerCommits({
      'Topic': RegExp.escape(topic),
      'Step': RegExp.escape(step.id),
    }).orThrow();
    return commits.isEmpty
        ? null
        : gitRepository.out(['rev-parse', '${commits.last}^']).orThrow();
  }

  /// The commit this step started from: the red commit's parent, or HEAD when
  /// the step has no red commit yet.
  Future<String> base() async {
    final first = await trailerBase();
    if (first != null) return first;
    final red = await redCommit();
    return red == null
        ? gitRepository.head().orThrow()
        : gitRepository.out(['rev-parse', '$red^']).orThrow();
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
      gitRepository.changesSince(await base()).orThrow();

  /// What the step's agents changed, for the scope checks: the step's change
  /// against its base, kept to the paths an agent touched. A path is touched
  /// by a step commit that is neither `human` nor `deps`, by a tracked
  /// uncommitted change, or by an untracked file under `packages/` or `apps/`
  /// (and `tool/agentctl/` under self hosting). A touched path restored to
  /// the base is no change. Protected paths are out: agents cannot write
  /// them. Untracked files elsewhere are the sandbox's placeholders
  /// (`.bashrc`, `.claude/…`) and do not exist on the real disk.
  Future<List<Change>> agentChanges() async {
    final key = {'Topic': RegExp.escape(topic), 'Step': RegExp.escape(step.id)};
    final humans = {
      for (final phase in ['human', 'deps'])
        ...await gitRepository.trailerCommits({
          ...key,
          'Phase': phase,
        }).orThrow(),
    };
    final touched = <String>{};
    final shas = await gitRepository.trailerCommits(key).orThrow();
    for (final sha in shas) {
      if (humans.contains(sha)) continue;
      for (final c in await gitRepository.changesIn(sha).orThrow()) {
        touched.add(c.path);
      }
    }
    final tracked = await gitRepository.trackedChanges().orThrow();
    touched.addAll(tracked.map((c) => c.path));
    final untracked = [
      for (final c in await gitRepository.untracked().orThrow())
        if (c.path.startsWith('packages/') ||
            c.path.startsWith('apps/') ||
            (plan.selfHosting && c.path.startsWith('tool/agentctl/')))
          c,
    ];
    touched.addAll(untracked.map((c) => c.path));
    // No step commit: the base is HEAD, so the net change is the working tree.
    final net = shas.isEmpty
        ? [...tracked, ...untracked]
        : await changesSinceBase();
    return [
      for (final c in net)
        if (touched.contains(c.path) &&
            !isProtectedPath(c.path, selfHosting: plan.selfHosting) &&
            !isGateIgnored(c.path))
          c,
    ];
  }
}
