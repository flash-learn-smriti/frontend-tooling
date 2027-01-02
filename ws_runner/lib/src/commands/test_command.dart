import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/commands/test_failure_report.dart';
import 'package:ws_runner/src/coverage/merge_lcov.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/budget.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';
import 'package:ws_runner/src/testing/test_bundles.dart';
import 'package:ws_runner/src/timings/shards.dart';
import 'package:ws_runner/src/timings/timing_store.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

class TestOptions {
  const TestOptions({
    required this.root,
    required this.cores,
    this.jobs,
    this.concurrency,
    this.admit,
    this.shardIndex,
    this.totalShards,
    this.coverage = false,
    this.verbose = false,
    this.bundle = true,
    this.recordTimingsTo,
    this.host,
    this.files = const IoHostFiles(),
  });

  final String root;
  final int cores;
  final int? jobs;

  /// Each package's `--concurrency`; `cores ~/ jobs` when `null`.
  final int? concurrency;

  /// Asked before a package starts while another runs (`Scheduler.admit`).
  final Future<bool> Function()? admit;
  final int? shardIndex;
  final int? totalShards;
  final bool coverage;
  final bool verbose;

  /// Compile each package's tests as a few generated bundles, not file by file.
  final bool bundle;
  final String? recordTimingsTo;

  /// The host config; read from [root] when `null`.
  final HostConfig? host;

  /// The file system the run reads and writes through.
  final HostFiles files;
}

class _PackageRuns {
  _PackageRuns({
    required this.options,
    required this.runner,
    required this.concurrency,
    required this.timings,
  });

  final TestOptions options;
  final ProcessRunner runner;
  final int concurrency;
  final Map<String, Duration> timings;
  final Map<String, BundlePlan> plans = <String, BundlePlan>{};
}

class _Outcomes {
  final Map<String, String> logs = <String, String>{};
  final List<String> failed = <String>[];
  final Map<String, Duration> finished = <String, Duration>{};
}

Future<int> runTests(
  TestOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  final List<WorkspaceMember> members = _shardMembers(
    options,
    testMembers(loadWorkspace(options.root, files: options.files)),
  );
  if (members.isEmpty) {
    out.writeln('no packages with a test/ directory found');
    return 1;
  }

  final TimingStore localStore = TimingStore(
    p.join(options.root, '.dart_tool', 'ws_runner', 'timings.json'),
    files: options.files,
  );
  final int jobs = options.jobs ?? defaultJobs(options.cores);
  final _PackageRuns runs = _PackageRuns(
    options: options,
    runner: runner,
    concurrency:
        options.concurrency ?? perPackageConcurrency(options.cores, jobs),
    timings: localStore.read(),
  );
  final int total0 = members.length;
  final Map<String, WorkspaceMember> byName = _indexByName(members);

  out
    ..writeln('Running tests in $total0 packages')
    ..writeln();

  final _Outcomes outcomes = await _collect(
    out,
    Scheduler(jobs: jobs, admit: options.admit).run(_jobs(runs, members)),
    byName,
    verbose: options.verbose,
  );

  if (options.coverage) {
    _writeMergedCoverage(options.root, members, options.files);
  }

  localStore.merge(outcomes.finished);
  if (options.recordTimingsTo != null) {
    TimingStore(
      options.recordTimingsTo!,
      files: options.files,
    ).merge(outcomes.finished);
  }

  if (outcomes.failed.isEmpty) {
    out
      ..writeln()
      ..writeln(_bar)
      ..writeln('ALL TESTS PASSED  ($total0/$total0 packages)')
      ..writeln(_bar);
    return 0;
  }

  final List<String> failed = outcomes.failed..sort();
  writeFailedLogs(out, failed, outcomes.logs);
  out
    ..writeln()
    ..writeln(_bar)
    ..writeln('TESTS FAILED  (${failed.length}/$total0 packages)')
    ..writeln(_bar);
  writeFailureReport(
    out,
    options.root,
    _members(failed, byName),
    outcomes.logs,
    runs.plans,
  );
  writeStaleDepsNote(out, outcomes.logs.values);
  return 1;
}

Map<String, WorkspaceMember> _indexByName(List<WorkspaceMember> members) =>
    <String, WorkspaceMember>{
      for (final WorkspaceMember m in members) m.name: m,
    };

List<WorkspaceMember> _members(
  List<String> names,
  Map<String, WorkspaceMember> byName,
) => <WorkspaceMember>[for (final String name in names) byName[name]!];

List<Job> _jobs(_PackageRuns runs, List<WorkspaceMember> members) => <Job>[
  for (final WorkspaceMember m in members)
    Job(
      id: m.name,
      cost: runs.timings[m.name],
      run: () => _runPackage(runs, m),
    ),
];

Future<_Outcomes> _collect(
  StringSink out,
  Stream<JobOutcome> outcomes,
  Map<String, WorkspaceMember> byName, {
  required bool verbose,
}) async {
  final _Outcomes result = _Outcomes();
  await for (final JobOutcome o in outcomes) {
    final WorkspaceMember m = byName[o.id]!;
    final String log = _clean(o.output);
    result.logs[m.name] = log;
    result.finished[m.name] = o.elapsed;
    final bool ok = o.status == JobStatus.passed;
    if (!ok) {
      result.failed.add(m.name);
    }
    _writeOutcome(out, m.name, log, ok: ok, verbose: verbose);
  }
  return result;
}

const String _bar =
    '================================================================';

List<WorkspaceMember> _shardMembers(
  TestOptions options,
  List<WorkspaceMember> members,
) {
  final int? index = options.shardIndex;
  final int? total = options.totalShards;
  if (index == null || total == null) {
    return members;
  }
  final Set<String> mine = shards(
    <String>[for (final WorkspaceMember m in members) m.name],
    _committedTimings(options),
    total,
  )[index].toSet();
  return <WorkspaceMember>[
    for (final WorkspaceMember m in members)
      if (mine.contains(m.name)) m,
  ];
}

Map<String, Duration> _committedTimings(TestOptions options) {
  final String? committedPath =
      (options.host ?? HostConfig.load(options.root, files: options.files))
          .timings;
  return committedPath == null
      ? const <String, Duration>{}
      : TimingStore(
          p.join(options.root, committedPath),
          files: options.files,
        ).read();
}

Future<JobResult> _runPackage(_PackageRuns runs, WorkspaceMember m) async {
  final TestOptions options = runs.options;
  if (options.coverage) {
    _lcovFile(options.root, m.dir, options.files).deleteIfExists();
  }
  final String dir = p.join(options.root, m.dir);
  final BundlePlan? plan = options.bundle
      ? _prepareBundles(dir, m, runs.concurrency, runs.plans, options.files)
      : null;
  final ProcessOutput r;
  try {
    r = await runs.runner.run(
      m.isFlutter ? 'flutter' : 'dart',
      _testArgs(m, runs.concurrency, coverage: options.coverage, plan: plan),
      workingDirectory: dir,
    );
  } finally {
    if (plan != null) {
      deleteBundles(dir, files: options.files);
    }
  }
  return JobResult(ok: r.exitCode == 0, output: r.output);
}

BundlePlan? _prepareBundles(
  String dir,
  WorkspaceMember m,
  int concurrency,
  Map<String, BundlePlan> plans,
  HostFiles files,
) {
  deleteBundles(dir, files: files);
  final BundlePlan plan = planBundles(
    dir,
    parts: concurrency,
    flutter: m.isFlutter,
    files: files,
  );
  if (plan.isEmpty) {
    return null;
  }
  plans[m.name] = plan;
  writeBundles(plan, files: files);
  return plan;
}

List<String> _testArgs(
  WorkspaceMember m,
  int concurrency, {
  required bool coverage,
  required BundlePlan? plan,
}) => <String>[
  'test',
  if (m.isFlutter) '--no-pub',
  '--concurrency=$concurrency',
  if (coverage) ...<String>[_coverageArg(m), '--branch-coverage'],
  ...?plan?.targets,
];

String _coverageArg(WorkspaceMember m) =>
    m.isFlutter ? '--coverage' : '--coverage-path=$_lcovRel';

void _writeOutcome(
  StringSink out,
  String name,
  String log, {
  required bool ok,
  required bool verbose,
}) {
  final String head = '  ${name.padRight(18)} ';
  if (verbose) {
    out
      ..writeln(head)
      ..write(log.endsWith('\n') || log.isEmpty ? log : '$log\n');
  } else if (ok) {
    out.writeln('${head}PASS${_passCount(log)}');
  } else {
    out.writeln('${head}FAIL');
  }
}

String _passCount(String log) {
  final String? count = RegExp(r'\+(\d+)').allMatches(log).lastOrNull?.group(1);
  return count == null ? '' : ' ($count tests)';
}

String _clean(String raw) =>
    raw.replaceAll('\r', '\n').replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), '');

const String _lcovRel = 'coverage/lcov.info';

File _lcovFile(String root, String dir, HostFiles files) =>
    files.file(p.join(root, dir, _lcovRel));

extension on File {
  void deleteIfExists() {
    if (existsSync()) {
      deleteSync();
    }
  }
}

void _writeMergedCoverage(
  String root,
  List<WorkspaceMember> members,
  HostFiles files,
) {
  final Map<String, String> byDir = <String, String>{};
  for (final WorkspaceMember m in members) {
    final File file = _lcovFile(root, m.dir, files);
    if (file.existsSync()) {
      byDir[m.dir] = file.readAsStringSync();
    }
  }
  files.file(p.join(root, _lcovRel))
    ..createSync(recursive: true)
    ..writeAsStringSync(mergeLcov(root, byDir));
}
