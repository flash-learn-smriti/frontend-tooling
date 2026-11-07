import 'package:agentctl/src/chain/domain/state_paths.dart';

/// The environment every launch and gate of a run shares. Hooks and the gate
/// sandbox learn self hosting from `AGENT_SELF_HOSTING`.
Map<String, String> commonEnv({
  required String topic,
  required int chain,
  required String worktree,
  required String sdk,
  required StatePaths paths,
  required bool selfHosting,
}) => {
  'AGENT_TOPIC': topic,
  'AGENT_CHAIN': chain.toString().padLeft(2, '0'),
  'AGENT_WT': worktree,
  'AGENT_STATE_DIR': paths.dir,
  'AGENT_SDK': sdk,
  'AGENT_BIN': paths.agentctlBin,
  'AGENT_BIN_DIR': paths.binDir,
  'AGENT_TOOLING': paths.toolingDir,
  if (selfHosting) 'AGENT_SELF_HOSTING': '1',
};
