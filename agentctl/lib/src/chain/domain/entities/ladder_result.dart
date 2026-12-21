import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ladder_result.freezed.dart';

@freezed
abstract class LadderResult with _$LadderResult {
  const factory LadderResult({
    required int rung,
    AgentOutcome? dispute,
    GateOutcome? testFailure,
    GateOutcome? lastFailure,
  }) = _LadderResult;

  const LadderResult._();

  bool get passed => dispute == null && testFailure == null;
}
