import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;

// quality-ignore: parameter-count — each argument feeds one AGENT_ variable and the three callers pass them straight from the run context

Map<String, String> commonEnv({
  required String topic,
  required int chain,
  required String worktree,
  required String sdk,
  required StatePaths paths,
  required bool selfHosting,
}) => <String, String>{
  'AGENT_TOPIC': topic,
  'AGENT_CHAIN': chain.toString().padLeft(2, '0'),
  'AGENT_WT': worktree,
  'AGENT_STATE_DIR': paths.dir,
  'AGENT_SDK': sdk,
  'AGENT_BIN': paths.agentctlBin,
  'AGENT_BIN_DIR': paths.binDir,
  'AGENT_TOOLING': paths.toolingDir,
  if (selfHosting) 'AGENT_SELF_HOSTING': '1',
  ...hostEnv(worktree),
};

Map<String, String> hostEnv(String worktree) {
  final HostProfile host = HostProfile.current;
  String abs(String path) => p.posix.normalize(p.posix.join(worktree, path));
  final List<String> outside = <String>[
    for (final String dir in <String>[
      abs(host.agentctlDir),
      abs(host.wsRunnerDir),
    ])
      if (!p.isWithin(worktree, dir)) dir,
  ];
  return <String, String>{
    'AGENTCTL_HOME': abs(host.agentctlDir),
    'AGENT_AGENTCTL_DIR': host.agentctlDir,
    'AGENT_WS_RUNNER': abs(host.wsRunnerDir),
    'AGENT_PACKAGE_ROOTS': HostLayout.codeRoots.join(' '),
    'AGENT_PROTECTED': protectedPaths.join(' '),
    'AGENT_SPECS_DIR': host.specsDir,
    'AGENT_HOST_SDK': host.usesFlutter ? 'flutter' : 'dart',
    'AGENT_BASE_BRANCH': host.baseBranch,
    if (outside.isNotEmpty) 'AGENT_TOOLING_RO': outside.join(' '),
  };
}
