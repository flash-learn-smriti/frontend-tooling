import 'dart:io';

import 'package:path/path.dart' as p;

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
  final Map<String, Duration> timings = localStore.read();
  final int jobs = options.jobs ?? defaultJobs(options.cores);
  final int concurrency =
      options.concurrency ?? perPackageConcurrency(options.cores, jobs);
  final int total0 = members.length;
  final Map<String, WorkspaceMember> byName = <String, WorkspaceMember>{
    for (final WorkspaceMember m in members) m.name: m,
  };

  out
    ..writeln('Running tests in $total0 packages')
    ..writeln();

  final Map<String, String> logs = <String, String>{};
  final List<String> failed = <String>[];
  final Map<String, Duration> finished = <String, Duration>{};
  final Map<String, BundlePlan> plans = <String, BundlePlan>{};

  final List<Job> list = <Job>[
    for (final WorkspaceMember m in members)
      Job(
        id: m.name,
        cost: timings[m.name],
        run: () => _runPackage(options, runner, m, concurrency, plans),
      ),
  ];

  await for (final JobOutcome o in Scheduler(
    jobs: jobs,
    admit: options.admit,
  ).run(list)) {
    final WorkspaceMember m = byName[o.id]!;
    final String log = _clean(o.output);
    logs[m.name] = log;
    finished[m.name] = o.elapsed;
    final bool ok = o.status == JobStatus.passed;
    if (!ok) {
      failed.add(m.name);
    }
    _writeOutcome(out, m.name, log, ok: ok, verbose: options.verbose);
  }

  if (options.coverage) {
    _writeMergedCoverage(options.root, members, options.files);
  }

  localStore.merge(finished);
  if (options.recordTimingsTo != null) {
    TimingStore(options.recordTimingsTo!, files: options.files).merge(finished);
  }

  if (failed.isEmpty) {
    out
      ..writeln()
      ..writeln(_bar)
      ..writeln('ALL TESTS PASSED  ($total0/$total0 packages)')
      ..writeln(_bar);
    return 0;
  }

  failed.sort();
  _writeFailedLogs(out, failed, logs);
  out
    ..writeln()
    ..writeln(_bar)
    ..writeln('TESTS FAILED  (${failed.length}/$total0 packages)')
    ..writeln(_bar);
  _writeFailureReport(
    out,
    options.root,
    <WorkspaceMember>[for (final String name in failed) byName[name]!],
    logs,
    plans,
  );
  _writeStaleDepsNote(out, logs.values);
  return 1;
}

void _writeFailedLogs(
  StringSink out,
  List<String> failed,
  Map<String, String> logs,
) {
  for (final String name in failed) {
    out
      ..writeln()
      ..writeln('---------------- output: $name ----------------')
      ..write(logs[name]!.endsWith('\n') ? logs[name] : '${logs[name]}\n');
  }
}

void _writeFailureReport(
  StringSink out,
  String root,
  List<WorkspaceMember> failed,
  Map<String, String> logs,
  Map<String, BundlePlan> plans,
) {
  for (final WorkspaceMember m in failed) {
    _writePackageFailure(out, root, m, logs[m.name]!, plans[m.name]);
  }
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
  final String? committedPath =
      (options.host ?? HostConfig.load(options.root, files: options.files))
          .timings;
  final Map<String, Duration> committed = committedPath == null
      ? const <String, Duration>{}
      : TimingStore(
          p.join(options.root, committedPath),
          files: options.files,
        ).read();
  final Set<String> mine = shards(
    <String>[for (final WorkspaceMember m in members) m.name],
    committed,
    total,
  )[index].toSet();
  return <WorkspaceMember>[
    for (final WorkspaceMember m in members)
      if (mine.contains(m.name)) m,
  ];
}

Future<JobResult> _runPackage(
  TestOptions options,
  ProcessRunner runner,
  WorkspaceMember m,
  int concurrency,
  Map<String, BundlePlan> plans,
) async {
  if (options.coverage) {
    _lcovFile(options.root, m.dir, options.files).deleteIfExists();
  }
  final String dir = p.join(options.root, m.dir);
  final BundlePlan? plan = options.bundle
      ? _prepareBundles(dir, m, concurrency, plans, options.files)
      : null;
  final ProcessOutput r;
  try {
    r = await runner.run(
      m.isFlutter ? 'flutter' : 'dart',
      _testArgs(m, concurrency, coverage: options.coverage, plan: plan),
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
  if (coverage) _coverageArg(m),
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

void _writePackageFailure(
  StringSink out,
  String root,
  WorkspaceMember m,
  String log,
  BundlePlan? plan,
) {
  out.writeln('${m.name}  (${m.dir})');
  final List<String> names = _failedTestNames(log, root, m);
  if (names.isEmpty) {
    out.writeln(
      '    (no test names — the package failed to build; see its output above)',
    );
  } else {
    for (final String n in names) {
      out.writeln('    $n');
    }
  }
  _writeRerun(out, m, names, plan);
}

List<String> _failedTestNames(String log, String root, WorkspaceMember m) =>
    <String>{
      for (final String line in log.split('\n'))
        if (line.endsWith(' [E]')) _testName(line, root, m),
    }.toList()..sort();

String _testName(String line, String root, WorkspaceMember m) => line
    .replaceFirst(_timePrefix, '')
    .replaceAll('$root/', '')
    .replaceFirst(RegExp(r' \[E\]$'), '')
    .replaceFirstMapped(_bundledName, (Match b) => '${m.dir}/${b[1]}: ');

void _writeStaleDepsNote(StringSink out, Iterable<String> logs) {
  if (!logs.any(_needsDeps)) {
    return;
  }
  out
    ..writeln()
    ..writeln(
      "note: tests run with --no-pub; run 'just deps' if dependencies are stale",
    );
}

bool _needsDeps(String log) =>
    log.contains('No pubspec.lock') || log.contains('flutter pub get');

String _clean(String raw) =>
    raw.replaceAll('\r', '\n').replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), '');

final RegExp _bundledName = RegExp(
  r'^\S*\.ws_bundle_\d+\.dart: (test/\S*_test\.dart) ',
);
final RegExp _testPath = RegExp(r'(?:^|[\s/"])(test/\S*?_test\.dart)');
final RegExp _timePrefix = RegExp(r'^\d{2}:\d{2} *\+\d+ *(-\d+)?: *');
const int _maxHints = 10;

void _writeRerun(
  StringSink out,
  WorkspaceMember m,
  List<String> names,
  BundlePlan? plan,
) {
  final String tool = m.isFlutter ? 'flutter' : 'dart';
  final Set<String> files = <String>{};
  bool unattributed = false;
  for (final String n in names) {
    if (_isBundleLoadFailure(n)) {
      _writeBundleFailure(out, n, plan);
      continue;
    }
    final String? file = _testPath.firstMatch(n)?.group(1);
    if (file == null) {
      unattributed = true;
    } else {
      files.add(file);
    }
  }
  final List<String> sorted = files.toList()..sort();
  for (final String f in sorted.take(_maxHints)) {
    out.writeln('    re-run: cd ${m.dir} && $tool test $f');
  }
  if (sorted.length > _maxHints) {
    out.writeln('    …and ${sorted.length - _maxHints} more');
  }
  if (sorted.isEmpty || unattributed) {
    out.writeln('    re-run: cd ${m.dir} && $tool test');
  }
}

bool _isBundleLoadFailure(String name) =>
    name.startsWith('loading ') && name.contains('.ws_bundle_');

void _writeBundleFailure(StringSink out, String name, BundlePlan? plan) {
  final String bundle = RegExp(r'\.ws_bundle_\d+\.dart')
      .firstMatch(name)!
      .group(0)!;
  final TestBundle? b = plan?.bundles
      .where((TestBundle b) => p.posix.basename(b.path) == bundle)
      .firstOrNull;
  out.writeln(
    '    bundle $bundle failed to compile; a member file is the culprit'
    '${b == null ? '' : ':'}',
  );
  for (final String f in b?.files ?? const <String>[]) {
    out.writeln('      $f');
  }
}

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
