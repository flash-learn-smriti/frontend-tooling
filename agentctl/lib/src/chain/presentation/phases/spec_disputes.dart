import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/plan_amender.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/report/spec_issues.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/plan/domain/entities/amendment.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — SpecDisputes.amend hands one dispute to the amender, the issue tracker and the dispute records

@LazySingleton(scope: 'run')
class SpecDisputes with RunAccess {
  SpecDisputes({
    required this.ctx,
    required this.store,
    required this.amender,
    required this.issues,
    required this.records,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final PlanAmender amender;
  final SpecIssues issues;
  final RunRecords records;

  Future<Map<String, Object?>> amend(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict, {
    required String phase,
  }) async {
    final List<Object?> list = (records.disputes()[s.id]! as List<Object?>)
        .cast<Object?>();
    final Map<String, Object?> entry = (list.last! as Map<Object?, Object?>)
        .cast<String, Object?>();
    final TrailerCommit? amended = commits
        .where((TrailerCommit c) => c.phase == 'amend' && c.step == s.id)
        .lastOrNull;
    final Either<String, ({String sha, String summary})> result =
        await _amendment(s, dispute, verdict, phase, amended);
    return result.fold<Future<Map<String, Object?>>>(
      (String reason) async {
        await issues.openSpecDefect(s, dispute, verdict, notAmended: reason);
        final bool flags = phase != 'green';
        throw Halt(
          '${s.id} $phase',
          'the arbiter ruled the spec wrong; a spec-defect issue is open',
          details: '${rulingText(entry)}\n\nNot amended: $reason',
          step: s.id,
          overridable: flags,
          deferrable: flags,
        );
      },
      (({String sha, String summary}) done) async {
        entry['amendment'] = <String, String>{
          'sha': done.sha,
          'summary': done.summary,
        };
        list[list.length - 1] = entry;
        records.saveDisputes(<String, Object?>{
          ...records.disputes(),
          s.id: list,
        });
        await issues.openAmended(
          s,
          dispute,
          verdict,
          sha: done.sha,
          summary: done.summary,
        );
        return entry;
      },
    );
  }

  Future<Either<String, ({String sha, String summary})>> _amendment(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict,
    String phase,
    TrailerCommit? amended,
  ) async {
    final String once = amended == null
        ? ''
        : 'one amendment per step: ${s.id} was amended in '
              '${amended.sha.substring(0, 8)}';
    if (amended != null && !budgets.autoAmendScope) {
      return left(once);
    }
    final Either<String, Amendment> proposed = await amender.propose(
      s,
      dispute,
      verdict,
      phase: phase,
    );
    if (proposed.isLeft()) {
      return left(proposed.getLeft().toNullable()!);
    }
    final Amendment a = proposed.getRight().toNullable()!;
    final bool scopeOnly = amender.isScopeOnly(s, a);
    if (amended != null && !scopeOnly) {
      return left(once);
    }
    final Either<String, String> applied = await amender.apply(s, a);
    if (scopeOnly && applied.isRight()) {
      final String sha = applied.getRight().toNullable()!;
      ctx.ledger?.record(
        LedgerRow.amendment(step: s.id, sha: sha, summary: a.summary),
      );
      log(
        'amendment ${s.id} ${sha.substring(0, 8)} (scope only): ${a.summary}',
      );
    }
    return applied.map((String sha) => (sha: sha, summary: a.summary));
  }
}
