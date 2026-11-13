import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/reporting/domain/run_stats.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// The run's saved records: each review stage's state and the disputes file.
@LazySingleton(scope: 'run')
class RunRecords with RunAccess {
  RunRecords({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.clock,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Clock clock;

  /// The saved review of [stage], or null: a damaged file is set aside and
  /// that review runs again.
  ReviewState? reviewState(String stage) => readJson(
    paths.review(tag, stage),
    ReviewState.fromJson,
    log: log,
    files: ws.files,
    clock: clock,
  );

  /// Every chain's disputes, as one file keeps them.
  Map<String, Object?> allDisputes() =>
      readJson(
        paths.disputes,
        (j) => j,
        log: log,
        files: ws.files,
        clock: clock,
      ) ??
      {};

  Map<String, Object?> disputes() =>
      ((allDisputes()[tag] as Map?) ?? {}).cast<String, Object?>();

  void saveDisputes(Map<String, Object?> chainDisputes) {
    final all = allDisputes();
    all[tag] = chainDisputes;
    writeAtomic(paths.disputes, jsonEncode(all), files: ws.files);
  }

  /// What each review stage raised and what became of it.
  Map<String, ReviewTally> reviewTallies() => {
    for (final stage in ['spec', 'quality'])
      if (reviewState(stage) case final r?)
        stage: ReviewTally(
          raised: r.findings.length,
          refuted: r.findings.where((f) => f.refuted).length,
          fixed: r.confirmed.length - r.deferred.length,
          deferred: r.deferred.length,
        ),
  };
}
