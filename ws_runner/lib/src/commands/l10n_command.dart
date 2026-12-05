import 'package:path/path.dart' as p;
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/budget.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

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
  final List<WorkspaceMember> members = loadWorkspace(options.root)
      .where((WorkspaceMember m) => m.hasL10n)
      .toList();
  final List<Job> list = <Job>[
    for (final WorkspaceMember m in members)
      Job(
        id: m.name,
        run: () async {
          final ProcessOutput r = await runner.run('flutter', <String>[
            'gen-l10n',
          ], workingDirectory: p.join(options.root, m.dir));
          return JobResult(ok: r.exitCode == 0, output: r.output);
        },
      ),
  ];

  final List<String> failed = <String>[];
  final Map<String, String> logs = <String, String>{};
  final int jobs = options.jobs ?? defaultJobs(options.cores);
  await for (final JobOutcome o in Scheduler(jobs: jobs).run(list)) {
    logs[o.id] = o.output;
    final bool ok = o.status == JobStatus.passed;
    if (!ok) {
      failed.add(o.id);
    }
    out.writeln('  ${o.id.padRight(18)} ${ok ? 'ok' : 'FAIL'}');
  }
  if (failed.isNotEmpty) {
    failed.sort();
    for (final String n in failed) {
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
