import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

// quality-ignore: dependency-fan-out — StepContext answers the git and test-file questions of 46 gate files, so it needs workspace, git, change and host types.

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
    final Plan plan = Plan.load(ws, topic);
    final Step step = plan.step(stepId);
    final List<String> dirs = <String>[];
    for (final String name in step.packages) {
      final String? dir = ws.packageDir(name);
      if (dir == null) {
        throw GateError('${step.path}: unknown package $name');
      }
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

  Future<String?> redCommit() =>
      gitRepository.findTrailerCommit(<String, String>{
        'Topic': RegExp.escape(topic),
        'Step': RegExp.escape(step.id),
        'Phase': 'red|red-fix',
      }).orThrow();

  Future<String?> firstRedCommit() async {
    final List<String> commits = await gitRepository.trailerCommits(
      <String, String>{
        'Topic': RegExp.escape(topic),
        'Step': RegExp.escape(step.id),
        'Phase': 'red',
      },
    ).orThrow();
    return commits.isEmpty ? null : commits.last;
  }

  Future<String?> testsFrozenAt() =>
      gitRepository.findTrailerCommit(<String, String>{
        'Topic': RegExp.escape(topic),
        'Step': RegExp.escape(step.id),
        'Phase': 'red|red-fix|human',
      }).orThrow();

  Future<String?> trailerBase() async {
    final List<String> commits = await gitRepository.trailerCommits(
      <String, String>{
        'Topic': RegExp.escape(topic),
        'Step': RegExp.escape(step.id),
      },
    ).orThrow();
    return commits.isEmpty
        ? null
        : gitRepository.out(<String>[
            'rev-parse',
            '${commits.last}^',
          ]).orThrow();
  }

  Future<String> base() async {
    final String? first = await trailerBase();
    if (first != null) {
      return first;
    }
    final String? red = await redCommit();
    return red == null
        ? gitRepository.head().orThrow()
        : gitRepository.out(<String>['rev-parse', '$red^']).orThrow();
  }

  Map<String, List<String>> testsByPackage() {
    final Map<String, List<String>> out = <String, List<String>>{};
    for (final TestSpec t in step.tests) {
      final String dir = packageDirs.firstWhere(
        (String d) => t.file.startsWith('$d/'),
        orElse: () => throw GateError('${t.file} is outside ${step.packages}'),
      );
      out
          .putIfAbsent(dir, () => <String>[])
          .add(p.posix.relative(t.file, from: dir));
    }
    return out;
  }

  Future<List<String>> touchedTests(String dir) async {
    final Set<String> out = <String>{
      ...?testsByPackage()[dir],
      for (final Change c in await changesSinceBase())
        if (c.status != 'D' &&
            c.path.startsWith('$dir/test/') &&
            c.path.endsWith('_test.dart') &&
            ws.exists(c.path))
          p.posix.relative(c.path, from: dir),
    };
    return out.toList()..sort();
  }

  Future<List<String>> testFiles(String dir) async {
    final Set<String> out = <String>{
      ..._dartFilesOnDisk(ws, dir),
      for (final Change c in await changesSinceBase())
        if (_isEditedDartTest(ws, c, dir)) c.path,
    };
    return out.toList()..sort();
  }

  bool inStepPackages(String path) =>
      packageDirs.any((String d) => path.startsWith('$d/'));

  Future<List<Change>> changesSinceBase() async =>
      gitRepository.changesSince(await base()).orThrow();

  Future<List<Change>> agentChanges() async {
    final Map<String, String> key = <String, String>{
      'Topic': RegExp.escape(topic),
      'Step': RegExp.escape(step.id),
    };
    final Set<String> humans = await _humanCommits(key);
    final List<String> shas = await gitRepository.trailerCommits(key).orThrow();
    final Set<String> touched = await _agentCommitPaths(shas, humans);
    final List<Change> tracked = await gitRepository.trackedChanges().orThrow();
    touched.addAll(tracked.map((Change c) => c.path));
    final List<Change> untracked = await _untrackedInPackages();
    touched.addAll(untracked.map((Change c) => c.path));
    final List<Change> net = shas.isEmpty
        ? <Change>[...tracked, ...untracked]
        : await changesSinceBase();
    return <Change>[
      for (final Change c in net)
        if (_isAgentChange(c, touched)) c,
    ];
  }

  Future<Set<String>> _humanCommits(Map<String, String> key) async => <String>{
    for (final String phase in <String>['human', 'deps'])
      ...await gitRepository.trailerCommits(<String, String>{
        ...key,
        'Phase': phase,
      }).orThrow(),
  };

  Future<Set<String>> _agentCommitPaths(
    List<String> shas,
    Set<String> humans,
  ) async {
    final Set<String> touched = <String>{};
    for (final String sha in shas) {
      if (humans.contains(sha)) {
        continue;
      }
      for (final Change c in await gitRepository.changesIn(sha).orThrow()) {
        touched.add(c.path);
      }
    }
    return touched;
  }

  Future<List<Change>> _untrackedInPackages() async => <Change>[
    for (final Change c in await gitRepository.untracked().orThrow())
      if (HostProfile.current.inPackages(c.path, selfHosting: plan.selfHosting))
        c,
  ];

  bool _isAgentChange(Change c, Set<String> touched) =>
      touched.contains(c.path) &&
      !isProtectedPath(c.path, selfHosting: plan.selfHosting) &&
      !isGateIgnored(c.path);
}

List<String> _dartFilesOnDisk(Workspace ws, String dir) {
  final String tests = ws.abs('$dir/test');
  if (ws.files.type(tests) != EntryType.directory) {
    return <String>[];
  }
  return <String>[
    for (final FileEntry e in ws.files.list(tests, recursive: true).orThrow())
      if (e.type == EntryType.file &&
          e.path.endsWith('.dart') &&
          !isGenerated(e.path))
        p.relative(e.path, from: ws.root).replaceAll(r'\', '/'),
  ];
}

bool _isEditedDartTest(Workspace ws, Change c, String dir) {
  if (c.status == 'D' || !c.isTest || !c.isDart) {
    return false;
  }
  return c.path.startsWith('$dir/') &&
      !isGenerated(c.path) &&
      ws.exists(c.path);
}
