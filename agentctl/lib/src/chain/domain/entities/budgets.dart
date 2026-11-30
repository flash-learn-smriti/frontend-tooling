import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'budgets.freezed.dart';

const _configPath = 'tool/agentctl/config.yaml';

/// Hard per-run limits (`budgets:` in `tool/agentctl/config.yaml`; every key
/// optional). The orchestrator kills a run that passes [runTokens] and stops a
/// phase whose runs together spent [phaseTokens].
///
/// [systemPrompt] is `append` (role prompts go after Claude Code's own) or
/// `replace` (after `prompts/_base.md`). The `*Minutes` fields are watchdogs:
/// keep [agentIdleMinutes] above 10, since a package's test run is silent for
/// minutes.
@Freezed(fromJson: false, toJson: false)
abstract class Budgets with _$Budgets {
  const Budgets._();

  const factory Budgets({
    @Default(500000) int runTokens,
    @Default(1500000) int phaseTokens,
    @Default(30) int maxTurns,
    @Default(2) int attemptsPerRung,
    @Default(2) int overruns,
    @Default(2) int disputesPerStep,
    @Default(15000) int briefTokens,
    @Default('append') String systemPrompt,
    @Default(15) int agentIdleMinutes,
    @Default(45) int agentMaxMinutes,
    @Default(15) int stepGateMinutes,
    @Default(30) int deviceFileMinutes,
    @Default(75) int deviceGateMinutes,
    @Default(45) int workspaceGateMinutes,
    @Default(30) int infraRetryMinutes,
    @Default(5) int resumeWithinMinutes,
    @Default(8) int lessonsMax,
    @Default(3) int stuckAfter,
    @Default(8) int skepticBatch,
    @Default(2) int reviewMaxRung,
  }) = _Budgets;

  static const workspaceGates = {'chain-gate', 'bench'};

  Duration get agentIdle => Duration(minutes: agentIdleMinutes);
  Duration get agentMax => Duration(minutes: agentMaxMinutes);
  Duration get infraRetry => Duration(minutes: infraRetryMinutes);
  Duration get resumeWithin => Duration(minutes: resumeWithinMinutes);

  /// How long gate [name] (`agentctl <name> …`) may run.
  Duration gateTimeout(String name, {bool device = false}) => Duration(
    minutes: workspaceGates.contains(name)
        ? workspaceGateMinutes
        : device
        ? deviceGateMinutes
        : stepGateMinutes,
  );
}

/// The `budgets:` node of config.yaml (null: defaults) → Budgets, or a parse
/// failure.
Either<Failure, Budgets> parseBudgets(Object? node) {
  if (node == null) return const Right(Budgets());
  if (node is! Map) {
    return const Left(Failure.parse(_configPath, 'budgets is not a map'));
  }
  const d = Budgets();
  Failure? bad;
  int at(String key, int fallback) {
    final v = node[key];
    if (v == null) return fallback;
    if (v is! int || v < 1) {
      bad ??= Failure.parse(_configPath, 'budgets.$key must be a positive int');
      return fallback;
    }
    return v;
  }

  final budgets = Budgets(
    runTokens: at('run_tokens', d.runTokens),
    phaseTokens: at('phase_tokens', d.phaseTokens),
    maxTurns: at('max_turns', d.maxTurns),
    attemptsPerRung: at('attempts_per_rung', d.attemptsPerRung),
    overruns: at('overruns', d.overruns),
    disputesPerStep: at('disputes_per_step', d.disputesPerStep),
    briefTokens: at('brief_tokens', d.briefTokens),
    agentIdleMinutes: at('agent_idle_minutes', d.agentIdleMinutes),
    agentMaxMinutes: at('agent_max_minutes', d.agentMaxMinutes),
    stepGateMinutes: at('step_gate_minutes', d.stepGateMinutes),
    deviceFileMinutes: at('device_file_minutes', d.deviceFileMinutes),
    deviceGateMinutes: at('device_gate_minutes', d.deviceGateMinutes),
    workspaceGateMinutes: at('workspace_gate_minutes', d.workspaceGateMinutes),
    infraRetryMinutes: at('infra_retry_minutes', d.infraRetryMinutes),
    resumeWithinMinutes: at('resume_within_minutes', d.resumeWithinMinutes),
    lessonsMax: at('lessons_max', d.lessonsMax),
    stuckAfter: at('stuck_after', d.stuckAfter),
    skepticBatch: at('skeptic_batch', d.skepticBatch),
    reviewMaxRung: at('review_max_rung', d.reviewMaxRung),
    systemPrompt: switch (node['system_prompt']) {
      null => d.systemPrompt,
      final String v when v == 'append' || v == 'replace' => v,
      _ => '',
    },
  );
  if (bad != null) return Left(bad!);
  if (budgets.systemPrompt.isEmpty) {
    return const Left(
      Failure.parse(
        _configPath,
        'budgets.system_prompt must be append or replace',
      ),
    );
  }
  return Right(budgets);
}
