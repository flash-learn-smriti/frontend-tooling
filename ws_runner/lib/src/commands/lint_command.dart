import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/change_reader.dart';
import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/claude_symlink_check.dart';
import 'package:ws_runner/src/lint/default_change_rules.dart';
import 'package:ws_runner/src/lint/directive_cache.dart';
import 'package:ws_runner/src/lint/lib_sources.dart';
import 'package:ws_runner/src/lint/lint_engine.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

// quality-ignore: parameter-count — runLint and runLintFiles take the lint flags and injected collaborators as named options of one entry point

/// `just lint`: analyze and the host's `lint.checks` as processes, and every custom rule over
/// the workspace's hand-written Dart, one job per rule id so failures print
/// grouped by rule.
Future<int> runLint(
  String root, {
  required ProcessRunner runner,
  required StringSink out,
  HostConfig? host,
  List<LintCheck>? checks,
  List<LintRule> Function()? rules,
  List<ChangeRule> Function()? changeRules,
  String? base,
  String? step,
  bool changesOnly = false,
  Map<String, String>? environment,
  bool fatalWarnings = false,
  HostFiles hostFiles = const IoHostFiles(),
}) async {
  final HostConfig config = _hostOf(root, host, hostFiles);
  final List<ChangeRule> changed = changeRules == null
      ? defaultChangeRules(config: config)
      : changeRules();
  final String? resolvedBase = changed.isEmpty
      ? null
      : await _resolveBase(
          root,
          runner,
          base,
          environment ?? Platform.environment,
        );
  final Job? changesJob = resolvedBase == null
      ? null
      : Job(
          id: 'changes',
          run: () async {
            final ChangeSet change = await readChangeSet(
              root,
              resolvedBase,
              runner: runner,
              stepPath: step,
              hostFiles: hostFiles,
            );
            final List<LintViolation> v = <LintViolation>[
              for (final ChangeRule r in changed) ...r.check(change),
            ];
            return JobResult(ok: v.isEmpty, output: v.join('\n'));
          },
        );
  if (changesOnly) {
    return _report(<Job>[?changesJob], out);
  }
  final LintEngine engine = LintEngine(
    _enabled(
      rules?.call() ??
          defaultLintRules(
            directiveCache: openDirectiveCache(root, files: hostFiles),
            config: config,
            files: hostFiles,
          ),
      config,
    ),
  );
  final LintCheck analyze = _analyzeCheck(root, config, hostFiles);
  final Future<Map<String, List<LintViolation>>> violations = _violationsByRule(
    root,
    engine,
    hostFiles,
  );
  final List<Job> list = <Job>[
    for (final LintCheck c in <LintCheck>[
      analyze,
      ...checks ?? config.lint.checks,
    ])
      _processJob(root, runner, c),
    for (final String id in engine.ids)
      Job(
        id: id,
        run: () async {
          final List<LintViolation> v =
              (await violations)[id] ?? const <LintViolation>[];
          return JobResult(
            ok: !v.any((LintViolation x) => _fails(x, fatalWarnings)),
            output: v.join('\n'),
          );
        },
      ),
    Job(
      id: claudeSymlinkRuleId,
      run: () async {
        final List<LintViolation> v = claudeSymlinkViolations(
          root,
          files: hostFiles,
        );
        return JobResult(ok: v.isEmpty, output: v.join('\n'));
      },
    ),
    ?changesJob,
  ];
  return _report(list, out, printWhenPassed: engine.ids.toSet());
}

LintCheck _analyzeCheck(String root, HostConfig config, HostFiles hostFiles) =>
    LintCheck(
      'analyze',
      config.sdk == HostSdk.flutter ? 'flutter' : 'dart',
      <String>[
        if (config.sdk == HostSdk.flutter) ...<String>[
          'analyze',
          '--no-pub',
        ] else
          'analyze',
        '--fatal-infos',
        '--fatal-warnings',
        for (final WorkspaceMember m in loadWorkspace(root, files: hostFiles))
          m.dir,
      ],
    );

Future<Map<String, List<LintViolation>>> _violationsByRule(
  String root,
  LintEngine engine,
  HostFiles hostFiles,
) async {
  final Map<String, String> sources = readLintSources(root, files: hostFiles);
  await engine.resolve(root, sources);
  final Map<String, List<LintViolation>> byRule =
      <String, List<LintViolation>>{};
  for (final LintViolation v in engine.run(sources)) {
    (byRule[v.rule] ??= <LintViolation>[]).add(v);
  }
  return byRule;
}

Job _processJob(String root, ProcessRunner runner, LintCheck c) => Job(
  id: c.name,
  run: () async {
    final ProcessOutput r = await runner.run(
      c.executable,
      c.arguments,
      workingDirectory: root,
    );
    return JobResult(ok: r.exitCode == 0, output: r.output);
  },
);

Map<String, String> _workspaceSources(String root, HostFiles hostFiles) =>
    hostFiles.file(p.join(root, 'pubspec.yaml')).existsSync()
    ? readLintSources(root, files: hostFiles)
    : const <String, String>{};

HostConfig _hostOf(String root, HostConfig? given, HostFiles hostFiles) {
  return (given ?? HostConfig.load(root, files: hostFiles))..applyLayout();
}

List<LintRule> _enabled(List<LintRule> rules, HostConfig config) => <LintRule>[
  for (final LintRule r in rules)
    if (!config.lint.isDisabled(r.id)) r,
];

bool _fails(LintViolation v, bool fatalWarnings) =>
    v.severity == LintSeverity.error || fatalWarnings;

Future<String?> _resolveBase(
  String root,
  ProcessRunner runner,
  String? base,
  Map<String, String> environment,
) async {
  if (base != null) {
    return base;
  }
  final String? fromEnv = environment['LINT_BASE'];
  if (fromEnv != null) {
    return fromEnv.isEmpty ? null : fromEnv;
  }
  final ProcessOutput r = await runner.run('git', <String>[
    'rev-parse',
    '--verify',
    '--quiet',
    'origin/dev',
  ], workingDirectory: root);
  return r.exitCode == 0 ? 'origin/dev' : null;
}

class _JobRun {
  final Map<String, String> logs = <String, String>{};
  final List<String> failed = <String>[];
}

Future<int> _report(
  List<Job> list,
  StringSink out, {
  Set<String> printWhenPassed = const <String>{},
}) async {
  final _JobRun run = await _runJobs(list);
  for (final String line in _reportLines(run, printWhenPassed)) {
    out.writeln(line);
  }
  return run.failed.isEmpty ? 0 : 1;
}

Future<_JobRun> _runJobs(List<Job> list) async {
  final _JobRun run = _JobRun();
  await for (final JobOutcome o in Scheduler(
    jobs: list.isEmpty ? 1 : list.length,
  ).run(list)) {
    run.logs[o.id] = o.output;
    if (o.status != JobStatus.passed) {
      run.failed.add(o.id);
    }
  }
  return run;
}

List<String> _reportLines(_JobRun run, Set<String> printWhenPassed) {
  final List<String> warnings = <String>[
    for (final String n
        in printWhenPassed
            .where((String id) => !run.failed.contains(id))
            .toList()
          ..sort())
      if ((run.logs[n] ?? '').isNotEmpty) ...<String>[
        '---------------- warnings: $n ----------------',
        '${run.logs[n]}',
      ],
  ];
  if (run.failed.isEmpty) {
    return <String>[...warnings, 'LINT PASSED'];
  }
  final List<String> failed = run.failed.toList()..sort();
  return <String>[
    ...warnings,
    for (final String n in failed) ...<String>[
      '---------------- output: $n ----------------',
      '${run.logs[n]}',
    ],
    '',
    'LINT FAILED: ${failed.join(', ')}',
  ];
}

/// `ws lint --file <path>…`: the custom rules over just [files] (absolute or
/// relative to the current directory; a directory stands for its
/// [isLintSource] files), for hooks and the polish gate. Prints nothing and
/// returns 0 when clean; generated Dart, other files and files outside [root]
/// are skipped. Returns 64 for a missing file.
Future<int> runLintFiles(
  String root,
  List<String> files, {
  required StringSink out,
  required StringSink err,
  HostConfig? host,
  List<LintRule> Function()? rules,
  bool fatalWarnings = false,
  HostFiles hostFiles = const IoHostFiles(),
}) async {
  final HostConfig config = _hostOf(root, host, hostFiles);
  final Map<String, String>? targets = _lintFileTargets(
    root,
    files,
    err,
    hostFiles,
  );
  if (targets == null) {
    return 64;
  }
  if (targets.isEmpty) {
    return 0;
  }
  final List<LintRule> ruleList = _enabled(
    rules?.call() ??
        defaultLintRules(
          directiveCache: openDirectiveCache(root, files: hostFiles),
          config: config,
          files: hostFiles,
        ),
    config,
  );
  final LintEngine engine = LintEngine(ruleList);
  Map<String, String>? workspace;
  if (_needsWorkspace(root, ruleList, targets, hostFiles)) {
    workspace = await readLintSourcesParallel(root, files: hostFiles);
  }
  Map<String, String> workspaceSources() =>
      workspace ??= _workspaceSources(root, hostFiles);
  await engine.resolve(root, targets, workspace: workspaceSources);
  final List<LintViolation> v = engine.run(
    targets,
    workspace: workspaceSources,
  );
  if (v.isEmpty) {
    return 0;
  }
  out.writeln(
    '${v.length} custom lint violation(s); fix each as its guide says:',
  );
  for (final LintViolation x in v) {
    out.writeln('- $x');
  }
  return v.any((LintViolation x) => _fails(x, fatalWarnings)) ? 1 : 0;
}

Map<String, String>? _lintFileTargets(
  String root,
  List<String> files,
  StringSink err,
  HostFiles hostFiles,
) {
  final Map<String, String> targets = <String, String>{};
  for (final String f in files) {
    if (FileSystemEntity.isDirectorySync(f)) {
      targets.addAll(readDartSources(root, f, files: hostFiles));
      continue;
    }
    final File file = hostFiles.file(f);
    if (!file.existsSync()) {
      err.writeln('no such file: $f');
      return null;
    }
    final String? rel = rootRelative(root, f, files: hostFiles);
    if (rel == null || !isLintSource(rel)) {
      continue;
    }
    targets[rel] = file.readAsStringSync();
  }
  return targets;
}

bool _needsWorkspace(
  String root,
  List<LintRule> rules,
  Map<String, String> targets,
  HostFiles hostFiles,
) =>
    hostFiles.file(p.join(root, 'pubspec.yaml')).existsSync() &&
    rules.any(
      (LintRule r) =>
          r.crossFile &&
          targets.entries.any(
            (MapEntry<String, String> e) =>
                r.appliesTo(e.key) &&
                r.reportsOn(e.key) &&
                r.mayReport(e.key, e.value),
          ),
    );
