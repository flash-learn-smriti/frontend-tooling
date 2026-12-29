import 'dart:convert';

import 'package:agentctl/src/agents/domain/agent_settings.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

// quality-ignore: parameter-count — sandboxLayout takes the workspace and sdk plus three independent collaborators, control, host and git, that callers inject by name.

bool _passThrough(String key) =>
    const <String>{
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

Map<String, String> agentBaseEnv(
  String sdk,
  Map<String, String> common, {
  required HostEnvironment host,
}) {
  final Map<String, String> env = host.all;
  return <String, String>{
    for (final MapEntry<String, String> e in env.entries)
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
  String? gitRoot,
}) async {
  final String common = (await git.commonDir()).getOrElse((_) => '');
  final Option<int> uid = await control.userId().orThrow();
  final List<FileEntry> tmpEntries = ws.files.exists('/tmp')
      ? ws.files.list('/tmp').getOrElse((_) => <FileEntry>[])
      : <FileEntry>[];
  final String? sysctl = ws.files
      .read('/proc/sys/kernel/apparmor_restrict_unprivileged_userns')
      .fold<String?>((_) => null, (String v) => v);
  final String gitCommonDir = ws.files
      .resolveLinks(
        p.isAbsolute(common) ? common : p.join(gitRoot ?? ws.root, common),
      )
      .orThrow();
  final List<String> hostSockets = _presentSockets(
    ws.files,
    hostSocketCandidates(uid, _basenamesOf(tmpEntries)),
  );
  final bool nestedBlocked = await control.nestedUsernsBlocked();
  return SandboxLayout(
    worktree: ws.root,
    gitCommonDir: gitCommonDir,
    sdk: sdk,
    home: host['HOME']!,
    hostSockets: hostSockets,
    allowAllUnixSockets: needsUnixSocketWorkaround(
      sysctl,
      nestedUsernsBlocked: nestedBlocked,
    ),
    sdkEntries: listSdkEntries(sdk, files: ws.files),
  );
}

List<String> _basenamesOf(List<FileEntry> entries) => <String>[
  for (final FileEntry e in entries) p.basename(e.path),
];

List<String> _presentSockets(FileStore files, List<String> candidates) =>
    <String>[
      for (final String path in candidates)
        if (files.type(path, followLinks: false) != EntryType.notFound) path,
    ];

void writeSettings(
  StatePaths paths,
  SandboxLayout layout, {
  required FileStore files,
  bool selfHosting = false,
}) {
  for (final Role r in roles.values) {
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
