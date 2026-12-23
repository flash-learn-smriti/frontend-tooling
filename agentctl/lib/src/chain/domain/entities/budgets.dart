import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'budgets.freezed.dart';

const String _configPath = 'tool/agentctl/config.yaml';

/// ponytail: Keep `agentIdleMinutes` above 10, since a package's test run stays
/// silent for minutes and a lower watchdog would kill it.
@Freezed(fromJson: false, toJson: false)
abstract class Budgets with _$Budgets {
  const factory Budgets({
    @Default(500000) int runTokens,
    @Default(1500000) int phaseTokens,
    @Default(3000000) int reviewTokens,
    @Default(0.1) double cacheReadWeight,
    @Default(30) int maxTurns,
    @Default(2) int attemptsPerRung,
    @Default(2) int overruns,
    @Default(3) int disputesPerStep,
    @Default(3) int mutationHunksPerStep,
    @Default(15000) int briefTokens,
    @Default(2) int stepMaxTestFiles,
    @Default(4) int stepMaxLibFiles,
    @Default(true) bool autoAmendScope,
    @Default('append') String systemPrompt,
    @Default(15) int agentIdleMinutes,
    @Default(45) int agentMaxMinutes,
    @Default(15) int stepGateMinutes,
    @Default(30) int deviceFileMinutes,
    @Default(75) int deviceGateMinutes,
    @Default(45) int workspaceGateMinutes,
    @Default(30) int infraRetryMinutes,
    @Default(120) int platformGateMinutes,
    @Default(5) int resumeWithinMinutes,
    @Default(8) int lessonsMax,
    @Default(3) int stuckAfter,
    @Default(8) int skepticBatch,
    @Default(2) int reviewMaxRung,
    @Default(8) int cloneMinLines,
    @Default(<String>['apps', 'packages']) List<String> clonePackages,
  }) = _Budgets;
  const Budgets._();

  static const Set<String> workspaceGates = <String>{
    'chain-gate',
    'chain-lint',
    'remote-tests',
    'bench',
  };

  static const Set<String> platformGates = <String>{
    'chain-tests',
    'platform-builds',
    'route-walk',
  };

  Duration get agentIdle => Duration(minutes: agentIdleMinutes);
  Duration get agentMax => Duration(minutes: agentMaxMinutes);
  Duration get infraRetry => Duration(minutes: infraRetryMinutes);
  Duration get resumeWithin => Duration(minutes: resumeWithinMinutes);

  Duration gateTimeout(String name, {bool device = false}) => Duration(
    minutes: platformGates.contains(name)
        ? platformGateMinutes
        : workspaceGates.contains(name)
        ? workspaceGateMinutes
        : device
        ? deviceGateMinutes
        : stepGateMinutes,
  );
}

Either<Failure, Budgets> parseBudgets(Object? node) {
  if (node == null) {
    return const Right<Failure, Budgets>(Budgets());
  }
  if (node is! Map) {
    return const Left<Failure, Budgets>(
      Failure.parse(_configPath, 'budgets is not a map'),
    );
  }
  const Budgets d = Budgets();
  Failure? bad;
  int at(String key, int fallback) {
    final Object? v = node[key];
    if (v == null) {
      return fallback;
    }
    if (v is! int || v < 1) {
      bad ??= Failure.parse(_configPath, 'budgets.$key must be a positive int');
      return fallback;
    }
    return v;
  }

  double weight(String key, double fallback) {
    final Object? v = node[key];
    if (v == null) {
      return fallback;
    }
    if (v is! num || v < 0 || v > 1) {
      bad ??= Failure.parse(
        _configPath,
        'budgets.$key must be a number from 0 to 1',
      );
      return fallback;
    }
    return v.toDouble();
  }

  bool flag(String key, bool fallback) {
    final Object? v = node[key];
    if (v == null) {
      return fallback;
    }
    if (v is! bool) {
      bad ??= Failure.parse(_configPath, 'budgets.$key must be true or false');
      return fallback;
    }
    return v;
  }

  List<String> strings(String key, List<String> fallback) {
    final Object? v = node[key];
    if (v == null) {
      return fallback;
    }
    if (v is! List || v.any((Object? e) => e is! String)) {
      bad ??= Failure.parse(
        _configPath,
        'budgets.$key must be a list of strings',
      );
      return fallback;
    }
    return List<String>.from(v);
  }

  final Budgets budgets = Budgets(
    runTokens: at('run_tokens', d.runTokens),
    phaseTokens: at('phase_tokens', d.phaseTokens),
    reviewTokens: at('review_tokens', d.reviewTokens),
    cacheReadWeight: weight('cache_read_weight', d.cacheReadWeight),
    maxTurns: at('max_turns', d.maxTurns),
    attemptsPerRung: at('attempts_per_rung', d.attemptsPerRung),
    overruns: at('overruns', d.overruns),
    disputesPerStep: at('disputes_per_step', d.disputesPerStep),
    mutationHunksPerStep: at('mutation_hunks_per_step', d.mutationHunksPerStep),
    briefTokens: at('brief_tokens', d.briefTokens),
    stepMaxTestFiles: at('step_max_test_files', d.stepMaxTestFiles),
    stepMaxLibFiles: at('step_max_lib_files', d.stepMaxLibFiles),
    autoAmendScope: flag('auto_amend_scope', d.autoAmendScope),
    agentIdleMinutes: at('agent_idle_minutes', d.agentIdleMinutes),
    agentMaxMinutes: at('agent_max_minutes', d.agentMaxMinutes),
    stepGateMinutes: at('step_gate_minutes', d.stepGateMinutes),
    deviceFileMinutes: at('device_file_minutes', d.deviceFileMinutes),
    deviceGateMinutes: at('device_gate_minutes', d.deviceGateMinutes),
    workspaceGateMinutes: at('workspace_gate_minutes', d.workspaceGateMinutes),
    infraRetryMinutes: at('infra_retry_minutes', d.infraRetryMinutes),
    platformGateMinutes: at('platform_gate_minutes', d.platformGateMinutes),
    resumeWithinMinutes: at('resume_within_minutes', d.resumeWithinMinutes),
    lessonsMax: at('lessons_max', d.lessonsMax),
    stuckAfter: at('stuck_after', d.stuckAfter),
    skepticBatch: at('skeptic_batch', d.skepticBatch),
    reviewMaxRung: at('review_max_rung', d.reviewMaxRung),
    cloneMinLines: at('clone_min_lines', d.cloneMinLines),
    clonePackages: strings('clone_packages', d.clonePackages),
    systemPrompt: switch (node['system_prompt']) {
      null => d.systemPrompt,
      final String v when v == 'append' || v == 'replace' => v,
      _ => '',
    },
  );
  if (bad != null) {
    return Left<Failure, Budgets>(bad!);
  }
  if (budgets.systemPrompt.isEmpty) {
    return const Left<Failure, Budgets>(
      Failure.parse(
        _configPath,
        'budgets.system_prompt must be append or replace',
      ),
    );
  }
  return Right<Failure, Budgets>(budgets);
}
