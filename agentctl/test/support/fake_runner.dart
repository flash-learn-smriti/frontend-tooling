import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class FakeRunner extends Fake implements AgentRunner {
  FakeRunner(this.handler);

  final AgentOutcome Function(AgentSpec spec) handler;
  final List<AgentSpec> calls = <AgentSpec>[];

  @override
  Future<Either<Failure, AgentOutcome>> run(AgentSpec spec) async {
    calls.add(spec);
    return Right<Failure, AgentOutcome>(handler(spec));
  }
}
