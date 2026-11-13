import 'package:path/path.dart' as p;

import '../process/process_runner.dart';
import '../scheduler/budget.dart';
import '../scheduler/job.dart';
import '../scheduler/scheduler.dart';
import '../workspace/load_workspace.dart';

class TaskOptions {
  const TaskOptions({required this.root, required this.cores, this.jobs});

  final String root;
  final int cores;
  final int? jobs;
}

Future<int> runL10n(
  TaskOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  final members = loadWorkspace(options.root).where((m) => m.hasL10n).toList();
  final list = [
    for (final m in members)
      Job(
        id: m.name,
        run: () async {
          final r = await runner.run('flutter', [
            'gen-l10n',
          ], workingDirectory: p.join(options.root, m.dir));
          return JobResult(ok: r.exitCode == 0, output: r.output);
        },
      ),
  ];

  final failed = <String>[];
  final logs = <String, String>{};
  final jobs = options.jobs ?? defaultJobs(options.cores);
  await for (final o in Scheduler(jobs: jobs).run(list)) {
    logs[o.id] = o.output;
    final ok = o.status == JobStatus.passed;
    if (!ok) failed.add(o.id);
    out.writeln('  ${o.id.padRight(18)} ${ok ? 'ok' : 'FAIL'}');
  }
  if (failed.isNotEmpty) {
    failed.sort();
    for (final n in failed) {
      out
        ..writeln()
        ..writeln('---------------- output: $n ----------------')
        ..writeln(logs[n]);
    }
    out
      ..writeln()
      ..writeln('L10N FAILED  (${failed.length}/${list.length} packages)');
    return 1;
  }
  out.writeln('L10N DONE');
  return 0;
}
