import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'run_state.freezed.dart';

@Freezed(fromJson: false, toJson: false)
abstract class RunState with _$RunState {
  const factory RunState({
    required String baseRef,
    required String prBase,
    Plan? plan,
    Chain? chain,
    @Default(<TrailerCommit>[]) List<TrailerCommit> commits,
    PullRequest? pr,
    Issue? chainIssue,
    @Default('') String stackLine,
    int? featureIssue,
    @Default('') String lessonsAdded,
    GateOverride? pendingOverride,
    String? overrideReason,
    AgentOutcome? lastAgent,
    String? retryUnit,
    @Default(false) bool retryExhausted,
    @Default(false) bool haltStale,
    @Default('') String currentKey,
    @Default(false) bool interruptRecorded,
    @Default(<String>[]) List<String> mutationNotes,
  }) = _RunState;
}

class RunStateStore {
  RunStateStore(this._value);

  RunState _value;

  RunState get value => _value;

  void update(RunState Function(RunState) change) => _value = change(_value);
}
