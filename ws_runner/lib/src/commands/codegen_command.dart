import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/codegen/codegen_stamp.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/scheduler/budget.dart';
import 'package:ws_runner/src/scheduler/job.dart';
import 'package:ws_runner/src/scheduler/scheduler.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

class CodegenOptions {
  const CodegenOptions({
    required this.root,
    required this.env,
    required this.cores,
    this.jobs,
    this.force = false,
    this.host,
  });

  final String root;

  /// The host config; read from [root] when `null`.
  final HostConfig? host;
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
  final HostConfig host = options.host ?? HostConfig.load(options.root);
  final String? envDir = host.codegenEnvDir;
  if (envDir != null) {
    final String envRel = p.posix.join(envDir, '.env.${options.env}');
    if (!File(p.join(options.root, envRel)).existsSync()) {
      out.writeln('missing env file: $envRel');
      return 1;
    }
  }
  final List<WorkspaceMember> members = loadWorkspace(options.root);
  final File stampFile = File(
    p.join(
      options.root,
      '.dart_tool',
      'ws_runner',
      'codegen.${options.env}.sha256',
    ),
  );
  final String before = codegenStamp(
    options.root,
    members,
    options.env,
    envDir: envDir,
  );
  if (!options.force &&
      stampFile.existsSync() &&
      stampFile.readAsStringSync().trim() == before) {
    out.writeln('codegen up to date (${options.env})');
    return 0;
  }

  final Map<String, WorkspaceMember> byName = <String, WorkspaceMember>{
    for (final WorkspaceMember m in members) m.name: m,
  };
  Set<String> reach(WorkspaceMember m, Set<String> seen) {
    final Set<String> found = <String>{};
    for (final String d in m.workspaceDeps) {
      if (!seen.add(d)) {
        continue;
      }
      final WorkspaceMember? dep = byName[d];
      if (dep == null) {
        continue;
      }
      if (dep.hasBuildRunner) {
        found.add(d);
      }
      found.addAll(reach(dep, seen));
    }
    return found;
  }

  final int jobs = options.jobs ?? defaultJobs(options.cores);
  final List<Job> list = <Job>[
    for (final WorkspaceMember m in members)
      if (m.hasBuildRunner)
        Job(
          id: m.name,
          after: reach(m, <String>{m.name}),
          run: () async {
            final ProcessOutput r = await runner.run('dart', <String>[
              'run',
              'build_runner',
              'build',
              '--delete-conflicting-outputs',
              '--define=envied_generator:envied=path=env/.env.${options.env}',
            ], workingDirectory: p.join(options.root, m.dir));
            if (r.exitCode != 0) {
              return JobResult(ok: false, output: r.output);
            }
            // ponytail: Reformats the output because `injectable_generator`
            // always writes the short format style, so a build would otherwise
            // dirty the committed files.
            final List<String> injectable = _injectableOutputs(
              p.join(options.root, m.dir),
            );
            if (injectable.isEmpty) {
              return JobResult(ok: true, output: r.output);
            }
            final ProcessOutput f = await runner.run('dart', <String>[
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
  final List<String> failed = <String>[];
  final Map<String, String> logs = <String, String>{};
  await for (final JobOutcome o in Scheduler(jobs: jobs).run(list)) {
    logs[o.id] = o.output;
    if (o.status != JobStatus.passed) {
      failed.add(o.id);
    }
    final String label = switch (o.status) {
      JobStatus.passed => 'OK',
      JobStatus.failed => 'FAIL',
      JobStatus.skipped => 'SKIPPED',
    };
    out.writeln('  ${o.id.padRight(18)} $label');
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
      ..writeln('CODEGEN FAILED  (${failed.length}/${list.length} packages)');
    return 1;
  }
  stampFile.parent.createSync(recursive: true);
  stampFile.writeAsStringSync(
    codegenStamp(options.root, members, options.env, envDir: envDir),
  );
  out.writeln('CODEGEN DONE');
  return 0;
}

List<String> _injectableOutputs(String packageDir) {
  final Directory lib = Directory(p.join(packageDir, 'lib'));
  if (!lib.existsSync()) {
    return const <String>[];
  }
  return <String>[
    for (final File f in lib.listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.module.dart') || f.path.endsWith('.config.dart'))
        f.path,
  ];
}
