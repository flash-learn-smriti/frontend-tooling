import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/codegen/codegen_stamp.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

class CodegenOptions {
  const CodegenOptions({
    required this.root,
    required this.env,
    this.force = false,
    this.host,
  });

  final String root;

  /// The host config; read from [root] when `null`.
  final HostConfig? host;
  final String env;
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

  final List<WorkspaceMember> builders = <WorkspaceMember>[
    for (final WorkspaceMember m in members)
      if (m.hasBuildRunner) m,
  ];
  out.writeln(
    'Running build_runner once for ${builders.length} packages (--workspace)',
  );
  final bool rootLibExisted = Directory(p.join(options.root, 'lib'))
      .existsSync();
  final List<String> define = <String>['run', 'build_runner', 'build'];
  final String defineEnv =
      '--define=envied_generator:envied=path=env/.env.${options.env}';

  Future<bool> build(String label, List<String> args, String dir) async {
    final ProcessOutput r = await runner.run(
      'dart',
      args,
      workingDirectory: dir,
    );
    if (r.exitCode == 0) {
      return true;
    }
    out
      ..writeln()
      ..writeln('---------------- output: $label ----------------')
      ..writeln(_tail(r.output))
      ..writeln()
      ..writeln('CODEGEN FAILED  ($label exit ${r.exitCode})');
    return false;
  }

  bool ok = await build('build_runner', <String>[
    ...define,
    '--workspace',
    '--delete-conflicting-outputs',
    defineEnv,
  ], options.root);
  // ponytail: hive_ce_generator's forceWriteAsString writes relative to the
  // process cwd, so a workspace build puts those files under the root; the
  // cwd_members are rebuilt from their own directory and the stray root lib
  // is removed when it did not exist before.
  if (ok) {
    for (final String dir in host.codegenCwdMembers) {
      ok = await build('build_runner $dir', <String>[
        ...define,
        '--delete-conflicting-outputs',
        defineEnv,
      ], p.join(options.root, dir));
      if (!ok) {
        break;
      }
    }
  }
  final Directory strayLib = Directory(p.join(options.root, 'lib'));
  if (!rootLibExisted && strayLib.existsSync()) {
    strayLib.deleteSync(recursive: true);
  }
  if (!ok) {
    return 1;
  }
  // ponytail: Reformats the output because `injectable_generator` always
  // writes the short format style, so a build would otherwise dirty the
  // committed files.
  final List<String> injectable = <String>[
    for (final WorkspaceMember m in builders)
      ..._injectableOutputs(p.join(options.root, m.dir)),
  ];
  if (injectable.isNotEmpty) {
    final ProcessOutput f = await runner.run('dart', <String>[
      'format',
      ...injectable,
    ], workingDirectory: options.root);
    if (f.exitCode != 0) {
      out
        ..writeln()
        ..writeln('---------------- output: dart format ----------------')
        ..writeln(_tail(f.output))
        ..writeln()
        ..writeln('CODEGEN FAILED  (dart format exit ${f.exitCode})');
      return 1;
    }
  }
  stampFile.parent.createSync(recursive: true);
  stampFile.writeAsStringSync(
    codegenStamp(options.root, members, options.env, envDir: envDir),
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
