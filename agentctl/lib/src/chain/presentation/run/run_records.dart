import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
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

  ReviewState? reviewState(String stage) => readJson(
    paths.review(tag, stage),
    ReviewState.fromJson,
    log: log,
    files: ws.files,
    clock: clock,
  );

  Map<String, Object?> allDisputes() =>
      readJson(
        paths.disputes,
        (Map<String, Object?> j) => j,
        log: log,
        files: ws.files,
        clock: clock,
      ) ??
      <String, Object?>{};

  Map<String, Object?> disputes() =>
      ((allDisputes()[tag] as Map<Object?, Object?>?) ?? <Object?, Object?>{})
          .cast<String, Object?>();

  int countedDisputes(String stepId) =>
      ((disputes()[stepId] as List<Object?>?) ?? const <Object?>[]).where((
        Object? d,
      ) {
        final Object? ruling = (d as Map<Object?, Object?>?)?['ruling'];
        return !(ruling is Map && ruling['verdict'] == 'implementer_wrong');
      }).length;

  void saveDisputes(Map<String, Object?> chainDisputes) {
    final Map<String, Object?> all = allDisputes();
    all[tag] = chainDisputes;
    writeAtomic(paths.disputes, jsonEncode(all), files: ws.files);
  }

  Map<String, ReviewTally> reviewTallies() => <String, ReviewTally>{
    for (final String stage in reviewStateStages)
      if (reviewState(stage) case final ReviewState r?)
        stage: ReviewTally(
          raised: r.findings.length,
          refuted: r.findings.where((Finding f) => f.refuted).length,
          fixed: r.confirmed.length - r.deferred.length,
          deferred: r.deferred.length,
        ),
  };
}
