import 'package:path/path.dart' as p;

import '../../../core/failure_bridge.dart';
import '../../../plan/domain/spec.dart' show selfHostingAtHead;
import '../../../workspace/domain/repositories/config_files.dart';
import '../../../workspace/domain/repositories/git_repository_interface.dart'
    show GitFor;
import '../../../workspace/domain/trusted_root.dart';
import '../../../workspace/domain/workspace.dart';
import '../../domain/entities/agentctl_config.dart';
import '../../domain/entities/budgets.dart';
import '../../domain/entities/ladder_config.dart';

/// What a run reads from `config.yaml`.
typedef RunConfig = ({
  AgentctlConfig? board,
  Budgets budgets,
  LadderConfig ladder,
});

/// The `config.yaml` loads of a chain run, read through [root]: under self
/// hosting nothing an agent wrote in it steers the run.
RunConfig loadRunConfig(
  Workspace ws,
  TrustedRoot root, {
  required ConfigFiles configFiles,
}) {
  final config = configFiles.at(p.join(root.dir, 'tool/agentctl/config.yaml'));
  return (
    board: config.board().orThrow(),
    budgets: config.budgets().orThrow(),
    ladder: config.ladder().orThrow(),
  );
}

/// The root a command about [topic] reads agentctl's own files from: the
/// worktree, or under self hosting the launcher's trusted root.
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
