import 'package:fpdart/fpdart.dart';

import '../../core/failure.dart';
import 'entities/agent_entities.dart';

export 'entities/agent_entities.dart';

abstract interface class AgentRunner {
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec);
}
