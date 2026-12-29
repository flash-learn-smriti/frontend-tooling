import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/codegen/codegen_stamp.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

class CodegenOptions {
  const CodegenOptions({
    required this.root,
    required this.env,
    this.force = false,
    this.host,
    this.files = const IoHostFiles(),
  });

  final String root;

  /// The host config; read from [root] when `null`.
  final HostConfig? host;
  final String env;
  final bool force;
  final HostFiles files;
}

Future<int> runCodegen(
  CodegenOptions options, {
  required ProcessRunner runner,
  required StringSink out,
}) async {
  final HostConfig host =
      options.host ?? HostConfig.load(options.root, files: options.files);
  final List<WorkspaceMember> members = loadWorkspace(
    options.root,
    files: options.files,
  );
  final File stampFile = options.files.file(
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
    hostFiles: options.files,
  );
  if (!options.force &&
      stampFile.existsSync() &&
      stampFile.readAsStringSync().trim() == before) {
    out.writeln('codegen up to date (${options.env})');
    return 0;
  }

  final List<WorkspaceMember> builders = <WorkspaceMember>[
    for (final WorkspaceMember m in members)
      if (m.hasBuildRunner) m,
  ];
  out.writeln(
    'Running build_runner once for ${builders.length} packages (--workspace)',
  );
  final ProcessOutput r = await _runBuildRunner(
    runner: runner,
    root: options.root,
    cwdMember: host.codegenCwdMember,
  );
  if (r.exitCode != 0) {
    _writeStepFailure(out, 'build_runner', r);
    return 1;
  }
  final ProcessOutput? f = await _formatInjectable(
    runner: runner,
    root: options.root,
    builders: builders,
    files: options.files,
  );
  if (f != null && f.exitCode != 0) {
    _writeStepFailure(out, 'dart format', f);
    return 1;
  }
  stampFile.parent.createSync(recursive: true);
  stampFile.writeAsStringSync(
    codegenStamp(options.root, members, options.env, hostFiles: options.files),
  );
  out.writeln('CODEGEN DONE');
  return 0;
}

const int _tailLines = 80;

String _tail(String output) {
  final List<String> lines = output.trimRight().split('\n');
  return lines.length <= _tailLines
      ? lines.join('\n')
      : lines.sublist(lines.length - _tailLines).join('\n');
}

void _writeStepFailure(StringSink out, String step, ProcessOutput r) {
  out
    ..writeln()
    ..writeln('---------------- output: $step ----------------')
    ..writeln(_tail(r.output))
    ..writeln()
    ..writeln('CODEGEN FAILED  ($step exit ${r.exitCode})');
}

// ponytail: hive_ce_generator's forceWriteAsString writes relative to the
// process cwd, so the build runs from codegen.cwd_member; only that one
// member's force-written files land in place.
Future<ProcessOutput> _runBuildRunner({
  required ProcessRunner runner,
  required String root,
  required String? cwdMember,
}) {
  return runner.run('dart', <String>[
    'run',
    'build_runner',
    'build',
    '--workspace',
    '--delete-conflicting-outputs',
  ], workingDirectory: cwdMember == null ? root : p.join(root, cwdMember));
}

// ponytail: Reformats the output because `injectable_generator` always
// writes the short format style, so a build would otherwise dirty the
// committed files.
Future<ProcessOutput?> _formatInjectable({
  required ProcessRunner runner,
  required String root,
  required List<WorkspaceMember> builders,
  required HostFiles files,
}) async {
  final List<String> injectable = <String>[
    for (final WorkspaceMember m in builders)
      ..._injectableOutputs(p.join(root, m.dir), files: files),
  ];
  if (injectable.isEmpty) {
    return null;
  }
  return runner.run('dart', <String>[
    'format',
    ...injectable,
  ], workingDirectory: root);
}

List<String> _injectableOutputs(String packageDir, {required HostFiles files}) {
  final Directory lib = files.directory(p.join(packageDir, 'lib'));
  if (!lib.existsSync()) {
    return const <String>[];
  }
  return <String>[
    for (final File f in lib.listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.module.dart') || f.path.endsWith('.config.dart'))
        f.path,
  ];
}
