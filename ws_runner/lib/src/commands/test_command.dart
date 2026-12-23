import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/coverage/merge_lcov.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/budget.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';
import 'package:ws_runner/src/testing/test_bundles.dart';
import 'package:ws_runner/src/timings/shards.dart';
import 'package:ws_runner/src/timings/timing_store.dart';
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
}

Future<int> runTests(
  TestOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  List<WorkspaceMember> members = testMembers(loadWorkspace(options.root));
  final int? index = options.shardIndex;
  final int? total = options.totalShards;
  if (index != null && total != null) {
    final String? committedPath =
        (options.host ?? HostConfig.load(options.root)).timings;
    final Map<String, Duration> committed = committedPath == null
        ? const <String, Duration>{}
        : TimingStore(p.join(options.root, committedPath)).read();
    final Set<String> mine = shards(
      <String>[for (final WorkspaceMember m in members) m.name],
      committed,
      total,
    )[index].toSet();
    members = <WorkspaceMember>[
      for (final WorkspaceMember m in members)
        if (mine.contains(m.name)) m,
    ];
  }
  if (members.isEmpty) {
    out.writeln('no packages with a test/ directory found');
    return 1;
  }

  final TimingStore localStore = TimingStore(
    p.join(options.root, '.dart_tool', 'ws_runner', 'timings.json'),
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
        run: () async {
          if (options.coverage) {
            _lcovFile(options.root, m.dir).deleteIfExists();
          }
          final String dir = p.join(options.root, m.dir);
          BundlePlan? plan;
          if (options.bundle) {
            deleteBundles(dir);
            plan = planBundles(dir, parts: concurrency, flutter: m.isFlutter);
            if (plan.isEmpty) {
              plan = null;
            } else {
              plans[m.name] = plan;
              writeBundles(plan);
            }
          }
          final ProcessOutput r;
          try {
            r = await runner.run(m.isFlutter ? 'flutter' : 'dart', <String>[
              'test',
              if (m.isFlutter) '--no-pub',
              '--concurrency=$concurrency',
              if (options.coverage)
                if (m.isFlutter) '--coverage' else '--coverage-path=$_lcovRel',
              ...?plan?.targets,
            ], workingDirectory: dir);
          } finally {
            if (plan != null) {
              deleteBundles(dir);
            }
          }
          return JobResult(ok: r.exitCode == 0, output: r.output);
        },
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
    final String head = '  ${m.name.padRight(18)} ';
    final bool ok = o.status == JobStatus.passed;
    if (!ok) {
      failed.add(m.name);
    }
    if (options.verbose) {
      out
        ..writeln(head)
        ..write(log.endsWith('\n') || log.isEmpty ? log : '$log\n');
    } else if (ok) {
      final String? count = RegExp(r'\+(\d+)')
          .allMatches(log)
          .lastOrNull
          ?.group(1);
      out.writeln('${head}PASS${count == null ? '' : ' ($count tests)'}');
    } else {
      out.writeln('${head}FAIL');
    }
  }

  if (options.coverage) {
    _writeMergedCoverage(options.root, members);
  }

  localStore.merge(finished);
  if (options.recordTimingsTo != null) {
    TimingStore(options.recordTimingsTo!).merge(finished);
  }

  const String bar =
      '================================================================';
  if (failed.isEmpty) {
    out
      ..writeln()
      ..writeln(bar)
      ..writeln('ALL TESTS PASSED  ($total0/$total0 packages)')
      ..writeln(bar);
    return 0;
  }

  failed.sort();
  for (final String name in failed) {
    out
      ..writeln()
      ..writeln('---------------- output: $name ----------------')
      ..write(logs[name]!.endsWith('\n') ? logs[name] : '${logs[name]}\n');
  }
  out
    ..writeln()
    ..writeln(bar)
    ..writeln('TESTS FAILED  (${failed.length}/$total0 packages)')
    ..writeln(bar);
  final RegExp prefix = RegExp(r'^\d{2}:\d{2} *\+\d+ *(-\d+)?: *');
  for (final String name in failed) {
    final WorkspaceMember m = byName[name]!;
    out.writeln('$name  (${m.dir})');
    final List<String> names = <String>{
      for (final String line in logs[name]!.split('\n'))
        if (line.endsWith(' [E]'))
          line
              .replaceFirst(prefix, '')
              .replaceAll('${options.root}/', '')
              .replaceFirst(RegExp(r' \[E\]$'), '')
              .replaceFirstMapped(
                _bundledName,
                (Match b) => '${m.dir}/${b[1]}: ',
              ),
    }.toList()..sort();
    if (names.isEmpty) {
      out.writeln(
        '    (no test names — the package failed to build; see its output above)',
      );
    } else {
      for (final String n in names) {
        out.writeln('    $n');
      }
    }
    _writeRerun(out, m, names, plans[name]);
  }
  if (logs.values.any(
    (String l) =>
        l.contains('No pubspec.lock') || l.contains('flutter pub get'),
  )) {
    out
      ..writeln()
      ..writeln(
        "note: tests run with --no-pub; run 'just deps' if dependencies are stale",
      );
  }
  return 1;
}

String _clean(String raw) =>
    raw.replaceAll('\r', '\n').replaceAll(RegExp('\x1B\\[[0-9;]*[a-zA-Z]'), '');

final RegExp _bundledName = RegExp(
  r'^\S*\.ws_bundle_\d+\.dart: (test/\S*_test\.dart) ',
);
final RegExp _testPath = RegExp(r'(?:^|[\s/"])(test/\S*?_test\.dart)');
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
    if (n.startsWith('loading ') && n.contains('.ws_bundle_')) {
      final String bundle = RegExp(r'\.ws_bundle_\d+\.dart')
          .firstMatch(n)!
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

const String _lcovRel = 'coverage/lcov.info';

File _lcovFile(String root, String dir) => File(p.join(root, dir, _lcovRel));

extension on File {
  void deleteIfExists() {
    if (existsSync()) {
      deleteSync();
    }
  }
}

void _writeMergedCoverage(String root, List<WorkspaceMember> members) {
  final Map<String, String> byDir = <String, String>{};
  for (final WorkspaceMember m in members) {
    final File file = _lcovFile(root, m.dir);
    if (file.existsSync()) {
      byDir[m.dir] = file.readAsStringSync();
    }
  }
  File(p.join(root, _lcovRel))
    ..createSync(recursive: true)
    ..writeAsStringSync(mergeLcov(root, byDir));
}
