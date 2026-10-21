import 'package:fpdart/fpdart.dart';

import '../../core/failure.dart';
import 'entities/agent_entities.dart';

export 'entities/agent_entities.dart';

abstract interface class AgentRunner {
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec);
}

/// Builds the runner of one agent session in [worktree].
typedef AgentRunnerFor = AgentRunner Function({
  required String worktree,
  required Map<String, String> baseEnv,
  required String Function(String) transcriptPath,
  void Function(String)? log,
});
