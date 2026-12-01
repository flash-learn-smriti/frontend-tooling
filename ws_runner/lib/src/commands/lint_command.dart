import '../lint/bloc_names_rule.dart';
import '../lint/clock_rule.dart';
import '../process/process_runner.dart';
import '../scheduler/job.dart';
import '../scheduler/scheduler.dart';
import '../workspace/load_workspace.dart';

class LintCheck {
  const LintCheck(this.name, this.executable, this.arguments);

  final String name;
  final String executable;
  final List<String> arguments;
}

/// The checks that don't depend on the workspace; `analyze` is added at run time.
const List<LintCheck> defaultLintChecks = [
  LintCheck('boundaries', './tool/check_import_boundaries.sh', []),
  LintCheck('motion', 'just', ['motion-check']),
];

Future<int> runLint(
  String root, {
  required ProcessRunner runner,
  required StringSink out,
  List<LintCheck> checks = defaultLintChecks,
}) async {
  final analyze = LintCheck('analyze', 'flutter', [
    'analyze',
    '--no-pub',
    '--fatal-infos',
    '--fatal-warnings',
    for (final m in loadWorkspace(root)) m.dir,
  ]);
  final all = [analyze, ...checks];
  final list = [
    for (final c in all)
      Job(
        id: c.name,
        run: () async {
          final r = await runner.run(
            c.executable,
            c.arguments,
            workingDirectory: root,
          );
          return JobResult(ok: r.exitCode == 0, output: r.output);
        },
      ),
    Job(
      id: 'bloc-names',
      run: () async {
        final v = blocNameViolations(readBlocSources(root));
        return JobResult(
          ok: v.isEmpty,
          output: v.isEmpty
              ? ''
              : 'Concrete blocs/cubits need `implements AnalyticsNamed` and '
                    '`analyticsName => \'<ClassName>\'`:\n${v.join('\n')}',
        );
      },
    ),
    Job(
      id: 'clock',
      run: () async {
        final v = clockViolations(readClockSources(root));
        return JobResult(
          ok: v.isEmpty,
          output: v.isEmpty
              ? ''
              : 'Read time from an injected Clock, not '
                    'DateTime.now()/DateTime.timestamp():\n${v.join('\n')}',
        );
      },
    ),
  ];

  final failed = <String>[];
  final logs = <String, String>{};
  await for (final o in Scheduler(jobs: list.length).run(list)) {
    logs[o.id] = o.output;
    if (o.status != JobStatus.passed) failed.add(o.id);
  }
  if (failed.isEmpty) {
    out.writeln('LINT PASSED');
    return 0;
  }
  failed.sort();
  for (final n in failed) {
    out
      ..writeln('---------------- output: $n ----------------')
      ..writeln(logs[n]);
  }
  out
    ..writeln()
    ..writeln('LINT FAILED: ${failed.join(', ')}');
  return 1;
}
