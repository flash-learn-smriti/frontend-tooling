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

class _L10nRun {
  final Map<String, String> logs = <String, String>{};
  final List<String> failed = <String>[];
}

Future<int> runL10n(
  TaskOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  final List<WorkspaceMember> members = _l10nMembers(
    loadWorkspace(options.root),
  );
  final List<Job> list = _l10nJobs(members, options.root, runner);
  final int jobs = options.jobs ?? defaultJobs(options.cores);
  final _L10nRun run = await _collect(out, Scheduler(jobs: jobs).run(list));
  if (run.failed.isEmpty) {
    out.writeln('L10N DONE');
    return 0;
  }
  for (final String line in _failureLines(run, list.length)) {
    out.writeln(line);
  }
  return 1;
}

List<WorkspaceMember> _l10nMembers(List<WorkspaceMember> all) =>
    all.where((WorkspaceMember m) => m.hasL10n).toList();

List<Job> _l10nJobs(
  List<WorkspaceMember> members,
  String root,
  ProcessRunner runner,
) => <Job>[
  for (final WorkspaceMember m in members)
    Job(
      id: m.name,
      run: () async {
        final ProcessOutput r = await runner.run('flutter', <String>[
          'gen-l10n',
        ], workingDirectory: p.join(root, m.dir));
        return JobResult(ok: r.exitCode == 0, output: r.output);
      },
    ),
];

Future<_L10nRun> _collect(StringSink out, Stream<JobOutcome> outcomes) async {
  final _L10nRun run = _L10nRun();
  await for (final JobOutcome o in outcomes) {
    run.logs[o.id] = o.output;
    final bool ok = o.status == JobStatus.passed;
    if (!ok) {
      run.failed.add(o.id);
    }
    out.writeln('  ${o.id.padRight(18)} ${ok ? 'ok' : 'FAIL'}');
  }
  return run;
}

List<String> _failureLines(_L10nRun run, int total) {
  final List<String> failed = run.failed.toList()..sort();
  return <String>[
    for (final String n in failed) ...<String>[
      '',
      '---------------- output: $n ----------------',
      '${run.logs[n]}',
    ],
    '',
    'L10N FAILED  (${failed.length}/$total packages)',
  ];
}
