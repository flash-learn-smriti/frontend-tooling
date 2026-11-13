import 'dart:io';

import 'package:path/path.dart' as p;

import '../codegen/codegen_stamp.dart';
import '../process/process_runner.dart';
import '../scheduler/budget.dart';
import '../scheduler/job.dart';
import '../scheduler/scheduler.dart';
import '../workspace/load_workspace.dart';
import '../workspace/workspace_member.dart';

class CodegenOptions {
  const CodegenOptions({
    required this.root,
    required this.env,
    required this.cores,
    this.jobs,
    this.force = false,
  });

  final String root;
  final String env;
  final int cores;
  final int? jobs;
  final bool force;
}

Future<int> runCodegen(
  CodegenOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  final envRel = 'packages/core/env/.env.${options.env}';
  if (!File(p.join(options.root, envRel)).existsSync()) {
    out.writeln('missing env file: $envRel');
    return 1;
  }
  final members = loadWorkspace(options.root);
  final stampFile = File(
    p.join(
      options.root,
      '.dart_tool',
      'ws_runner',
      'codegen.${options.env}.sha256',
    ),
  );
  final before = codegenStamp(options.root, members, options.env);
  if (!options.force &&
      stampFile.existsSync() &&
      stampFile.readAsStringSync().trim() == before) {
    out.writeln('codegen up to date (${options.env})');
    return 0;
  }

  final byName = {for (final m in members) m.name: m};
  // Build_runner members reachable through workspaceDeps; a dependency
  // without build_runner passes its own on.
  Set<String> reach(WorkspaceMember m, Set<String> seen) {
    final found = <String>{};
    for (final d in m.workspaceDeps) {
      if (!seen.add(d)) continue;
      final dep = byName[d];
      if (dep == null) continue;
      if (dep.hasBuildRunner) found.add(d);
      found.addAll(reach(dep, seen));
    }
    return found;
  }

  final jobs = options.jobs ?? defaultJobs(options.cores);
  final list = [
    for (final m in members)
      if (m.hasBuildRunner)
        Job(
          id: m.name,
          after: reach(m, {m.name}),
          run: () async {
            final r = await runner.run('dart', [
              'run',
              'build_runner',
              'build',
              '--delete-conflicting-outputs',
              '--define=envied_generator:envied=path=env/.env.${options.env}',
            ], workingDirectory: p.join(options.root, m.dir));
            if (r.exitCode != 0) return JobResult(ok: false, output: r.output);
            // injectable_generator always writes the short format style;
            // reformat so a build doesn't dirty the committed files.
            final injectable = _injectableOutputs(p.join(options.root, m.dir));
            if (injectable.isEmpty) {
              return JobResult(ok: true, output: r.output);
            }
            final f = await runner.run('dart', [
              'format',
              ...injectable,
            ], workingDirectory: p.join(options.root, m.dir));
            return JobResult(
              ok: f.exitCode == 0,
              output: '${r.output}\n${f.output}',
            );
          },
        ),
  ];

  out.writeln('Running build_runner in ${list.length} packages');
  final failed = <String>[];
  final logs = <String, String>{};
  await for (final o in Scheduler(jobs: jobs).run(list)) {
    logs[o.id] = o.output;
    if (o.status != JobStatus.passed) failed.add(o.id);
    final label = switch (o.status) {
      JobStatus.passed => 'OK',
      JobStatus.failed => 'FAIL',
      JobStatus.skipped => 'SKIPPED',
    };
    out.writeln('  ${o.id.padRight(18)} $label');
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
      ..writeln('CODEGEN FAILED  (${failed.length}/${list.length} packages)');
    return 1;
  }
  stampFile.parent.createSync(recursive: true);
  stampFile.writeAsStringSync(codegenStamp(options.root, members, options.env));
  out.writeln('CODEGEN DONE');
  return 0;
}

List<String> _injectableOutputs(String packageDir) {
  final lib = Directory(p.join(packageDir, 'lib'));
  if (!lib.existsSync()) return const [];
  return [
    for (final f in lib.listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.module.dart') || f.path.endsWith('.config.dart'))
        f.path,
  ];
}
