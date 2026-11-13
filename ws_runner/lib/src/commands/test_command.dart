import 'dart:io';

import 'package:path/path.dart' as p;

import '../coverage/merge_lcov.dart';
import '../process/process_runner.dart';
import '../scheduler/budget.dart';
import '../scheduler/job.dart';
import '../scheduler/scheduler.dart';
import '../timings/shards.dart';
import '../timings/timing_store.dart';
import '../workspace/load_workspace.dart';
import '../workspace/workspace_member.dart';

class TestOptions {
  const TestOptions({
    required this.root,
    required this.cores,
    this.jobs,
    this.shardIndex,
    this.totalShards,
    this.coverage = false,
    this.verbose = false,
    this.recordTimingsTo,
  });

  final String root;
  final int cores;
  final int? jobs;
  final int? shardIndex;
  final int? totalShards;
  final bool coverage;
  final bool verbose;
  final String? recordTimingsTo;
}

Future<int> runTests(
  TestOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  var members = testMembers(loadWorkspace(options.root));
  final index = options.shardIndex, total = options.totalShards;
  if (index != null && total != null) {
    final committed = TimingStore(
      p.join(options.root, 'tool', 'ws_runner', 'timings.json'),
    ).read();
    final mine = shards(
      [for (final m in members) m.name],
      committed,
      total,
    )[index].toSet();
    members = [
      for (final m in members)
        if (mine.contains(m.name)) m,
    ];
  }
  if (members.isEmpty) {
    out.writeln('no packages with a test/ directory found');
    return 1;
  }

  final localStore = TimingStore(
    p.join(options.root, '.dart_tool', 'ws_runner', 'timings.json'),
  );
  final timings = localStore.read();
  final jobs = options.jobs ?? defaultJobs(options.cores);
  final concurrency = perPackageConcurrency(options.cores, jobs);
  final total0 = members.length;
  final byName = {for (final m in members) m.name: m};

  out
    ..writeln('Running tests in $total0 packages')
    ..writeln();

  final logs = <String, String>{};
  final failed = <String>[];
  final finished = <String, Duration>{};

  final list = [
    for (final m in members)
      Job(
        id: m.name,
        cost: timings[m.name],
        run: () async {
          if (options.coverage) _lcovFile(options.root, m.dir).deleteIfExists();
          final r = await runner.run(m.isFlutter ? 'flutter' : 'dart', [
            'test',
            if (m.isFlutter) '--no-pub',
            '--concurrency=$concurrency',
            if (options.coverage)
              m.isFlutter ? '--coverage' : '--coverage-path=$_lcovRel',
          ], workingDirectory: p.join(options.root, m.dir));
          return JobResult(ok: r.exitCode == 0, output: r.output);
        },
      ),
  ];

  await for (final o in Scheduler(jobs: jobs).run(list)) {
    final m = byName[o.id]!;
    final log = _clean(o.output);
    logs[m.name] = log;
    finished[m.name] = o.elapsed;
    final head = '  ${m.name.padRight(18)} ';
    final ok = o.status == JobStatus.passed;
    if (!ok) failed.add(m.name);
    if (options.verbose) {
      out
        ..writeln(head)
        ..write(log.endsWith('\n') || log.isEmpty ? log : '$log\n');
    } else if (ok) {
      final count = RegExp(r'\+(\d+)').allMatches(log).lastOrNull?.group(1);
      out.writeln('${head}PASS${count == null ? '' : ' ($count tests)'}');
    } else {
      out.writeln('${head}FAIL');
    }
  }

  if (options.coverage) _writeMergedCoverage(options.root, members);

  localStore.merge(finished);
  if (options.recordTimingsTo != null) {
    TimingStore(options.recordTimingsTo!).merge(finished);
  }

  const bar =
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
  for (final name in failed) {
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
  final prefix = RegExp(r'^\d{2}:\d{2} *\+\d+ *(-\d+)?: *');
  for (final name in failed) {
    final m = byName[name]!;
    out.writeln('$name  (${m.dir})');
    final names = {
      for (final line in logs[name]!.split('\n'))
        if (line.endsWith(' [E]'))
          line
              .replaceFirst(prefix, '')
              .replaceAll('${options.root}/', '')
              .replaceFirst(RegExp(r' \[E\]$'), ''),
    }.toList()..sort();
    if (names.isEmpty) {
      out.writeln(
        '    (no test names — the package failed to build; see its output above)',
      );
    } else {
      for (final n in names) {
        out.writeln('    $n');
      }
    }
    out.writeln(
      '    re-run: cd ${m.dir} && ${m.isFlutter ? 'flutter' : 'dart'} test',
    );
  }
  if (logs.values.any(
    (l) => l.contains('No pubspec.lock') || l.contains('flutter pub get'),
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

const _lcovRel = 'coverage/lcov.info';

File _lcovFile(String root, String dir) => File(p.join(root, dir, _lcovRel));

extension on File {
  void deleteIfExists() {
    if (existsSync()) deleteSync();
  }
}

void _writeMergedCoverage(String root, List<WorkspaceMember> members) {
  final byDir = <String, String>{};
  for (final m in members) {
    final file = _lcovFile(root, m.dir);
    if (file.existsSync()) byDir[m.dir] = file.readAsStringSync();
  }
  File(p.join(root, _lcovRel))
    ..createSync(recursive: true)
    ..writeAsStringSync(mergeLcov(root, byDir));
}
