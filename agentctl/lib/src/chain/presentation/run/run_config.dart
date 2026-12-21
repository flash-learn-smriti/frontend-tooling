import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/spec.dart' show selfHostingAtHead;
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart'
    show GitFor;
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

typedef RunConfig = ({
  AgentctlConfig? board,
  Budgets budgets,
  LadderConfig ladder,
});

RunConfig loadRunConfig(
  Workspace ws,
  TrustedRoot root, {
  required ConfigFiles configFiles,
}) {
  final ConfigRepositoryInterface config = configFiles.at(
    p.join(root.dir, HostProfile.current.agentctlPath('config.yaml')),
  );
  return (
    board: config.board().orThrow(),
    budgets: config.budgets().orThrow(),
    ladder: config.ladder().orThrow(),
  );
}

Future<TrustedRoot> topicRoot(
  Workspace ws,
  String topic, {
  required Map<String, String> env,
  required GitFor gitFor,
}) async => TrustedRoot.resolve(
  ws,
  selfHosting: await selfHostingAtHead(gitFor(ws), topic),
  env: env,
  gitFor: gitFor,
);
