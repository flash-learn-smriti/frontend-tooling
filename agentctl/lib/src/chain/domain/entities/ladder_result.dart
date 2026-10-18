import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'ladder_result.freezed.dart';

/// What a ladder climb ended with.
@freezed
abstract class LadderResult with _$LadderResult {
  const factory LadderResult({
    /// The rung that passed (0: the gate passed before any agent ran).
    required int rung,

    /// Set when an arbitrated role disputed a test instead of finishing.
    AgentOutcome? dispute,
  }) = _LadderResult;

  const LadderResult._();

  bool get passed => dispute == null;
}
