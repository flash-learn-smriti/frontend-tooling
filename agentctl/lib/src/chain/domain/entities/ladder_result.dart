import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ladder_result.freezed.dart';

@freezed
abstract class LadderResult with _$LadderResult {
  const factory LadderResult({required int rung, AgentOutcome? dispute}) =
      _LadderResult;

  const LadderResult._();

  bool get passed => dispute == null;
}
