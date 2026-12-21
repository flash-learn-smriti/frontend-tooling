import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';

export 'entities/agent_entities.dart';

abstract interface class AgentRunner {
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec);
}

typedef AgentRunnerFor = AgentRunner Function({
  required String worktree,
  required Map<String, String> baseEnv,
  required String Function(String) transcriptPath,
  void Function(String)? log,
});
