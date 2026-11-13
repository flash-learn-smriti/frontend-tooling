import 'dart:convert';

import 'package:path/path.dart' as p;

import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/host_environment.dart';
import '../../workspace/domain/process_control.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/state_file.dart';
import '../../workspace/domain/workspace.dart';
import 'agent_settings.dart';
import 'roles.dart';

/// Environment variables an agent (and so its sandboxed Bash) may see. Tokens
/// and sockets in the operator's shell stay out.
bool _passThrough(String key) =>
    const {
      'HOME',
      'USER',
      'LOGNAME',
      'SHELL',
      'LANG',
      'LC_ALL',
      'LC_CTYPE',
      'TERM',
      'COLORTERM',
      'TMPDIR',
    }.contains(key) ||
    key.startsWith('ANTHROPIC_') ||
    key.startsWith('CLAUDE_');

/// The environment an agent launches with: the operator's pass-through variables, the SDK on
/// PATH and [common].
Map<String, String> agentBaseEnv(
  String sdk,
  Map<String, String> common, {
  required HostEnvironment host,
}) {
  final env = host.all;
  return {
    for (final e in env.entries)
      if (_passThrough(e.key)) e.key: e.value,
    'PATH': '$sdk/bin:${env['PATH']}',
    ...common,
  };
}

Future<SandboxLayout> sandboxLayout(
  Workspace ws,
  String sdk, {
  required ProcessControl control,
  required HostEnvironment host,
  required GitRepositoryInterface git,
}) async {
  final common = (await git.commonDir()).getOrElse((_) => '');
  final uid = await control.userId().orThrow();
  final tmpNames = ws.files.exists('/tmp')
      ? [
          for (final e in ws.files.list('/tmp').getOrElse((_) => []))
            p.basename(e.path),
        ]
      : <String>[];
  final sysctl = ws.files.read(
    '/proc/sys/kernel/apparmor_restrict_unprivileged_userns',
  );
  return SandboxLayout(
    worktree: ws.root,
    gitCommonDir: ws.files
        .resolveLinks(p.isAbsolute(common) ? common : ws.abs(common))
        .orThrow(),
    sdk: sdk,
    home: host['HOME']!,
    hostSockets: [
      for (final path in hostSocketCandidates(uid, tmpNames))
        if (ws.files.type(path, followLinks: false) != EntryType.notFound) path,
    ],
    allowAllUnixSockets: needsUnixSocketWorkaround(
      sysctl.fold((_) => null, (v) => v),
      nestedUsernsBlocked: await control.nestedUsernsBlocked(),
    ),
    sdkEntries: listSdkEntries(sdk, files: ws.files),
  );
}

/// Writes one settings file per role; they live outside the worktree so no
/// agent can loosen the next agent's sandbox.
void writeSettings(
  StatePaths paths,
  SandboxLayout layout, {
  required FileStore files,
  bool selfHosting = false,
}) {
  for (final r in roles.values) {
    writeAtomic(
      paths.settings(r.name),
      const JsonEncoder.withIndent('  ').convert(
        agentSettings(
          layout,
          r,
          tooling: paths.toolingDir,
          selfHosting: selfHosting,
          files: files,
        ),
      ),
      files: files,
    );
  }
}
