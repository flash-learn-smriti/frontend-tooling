import 'dart:convert';
import 'dart:math';

import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// What the run's agents may spend: the chain's token budget, each step's
/// phase budget, and the ledger a killed run leaves behind.
@LazySingleton(scope: 'run')
class BudgetGuard with RunAccess {
  BudgetGuard({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ledger,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Ledger ledger;

  /// Counts what a killed run spent. A launch with no agent record and a
  /// transcript is given one, `interrupted`, with the usage the transcript
  /// shows and its cost at list prices. Several launches of one session share a transcript, so each is
  /// charged what the session's earlier records did not cover.
  void reconcileLedger() {
    final rows = ledger.rows();
    final launched = {for (final r in rows.whereType<AgentRow>()) r.launch};
    final recorded = <String, Usage>{};
    final paid = <String, double>{};
    for (final r in rows.whereType<AgentRow>()) {
      recorded[r.session] = (recorded[r.session] ?? const Usage()) + r.usage;
      paid[r.session] = (paid[r.session] ?? 0) + r.costUsd;
    }
    for (final r in rows.whereType<LaunchRow>()) {
      if (launched.contains(r.launch)) continue;
      final session = r.session;
      if (!ws.files.exists(paths.log(session))) continue;
      final parser = StreamParser(session);
      const LineSplitter()
          .convert(ws.files.read(paths.log(session)).orThrow())
          .forEach(parser.add);
      final seen = recorded[session] ?? const Usage();
      final streamed = parser.streamed;
      int over(int total, int counted) => total > counted ? total - counted : 0;
      final usage = Usage(
        input: over(streamed.input, seen.input),
        output: over(streamed.output, seen.output),
        cacheRead: over(streamed.cacheRead, seen.cacheRead),
        cacheWrite: over(streamed.cacheWrite, seen.cacheWrite),
      );
      ledger.record(
        LedgerRow.agent(
          reconciled: true,
          key: r.key,
          role: r.role,
          rung: r.rung,
          attempt: r.attempt,
          model: r.model,
          effort: r.effort,
          session: session,
          launch: r.launch,
          subtype: 'interrupted',
          usage: usage,
          costUsd: max(0, parser.costUsd() - (paid[session] ?? 0)),
          calls: parser.calls,
        ),
      );
      launched.add(r.launch);
      recorded[session] = seen + usage;
      paid[session] = max(paid[session] ?? 0, parser.costUsd());
    }
  }

  /// Ledger rows of the agent runs for [key] since the newest `human` commit
  /// of its step, which resets the budget; a row with no `ts` is older. With
  /// no such commit, every row of [key].
  Iterable<AgentRow> runs(String key) {
    final cutoff = commits
        .where((c) {
          final st = c.step;
          return c.phase == 'human' &&
              c.time != null &&
              st != null &&
              (key == st || key.startsWith('$st/'));
        })
        .map((c) => c.time!)
        .fold<DateTime?>(null, (a, t) => a == null || t.isAfter(a) ? t : a);
    return ledger.agentRows.where(
      (r) =>
          r.key == key && (cutoff == null || (r.ts?.isAfter(cutoff) ?? false)),
    );
  }

  /// Tokens the runs for [key] processed since the last human commit of its
  /// step, so a human fix resets the phase budget.
  int spent(String key) => runs(key).fold(0, (sum, r) => sum + r.usage.total);

  /// A step whose phase can't finish inside its budget: a bigger model
  /// doesn't shrink it, a re-plan does.
  Halt tooBig(String key, String step, String why, [GateOutcome? g]) => Halt(
    key,
    'step too big: $why',
    details: [
      'Split the step in its plan so each part fits the budget '
          '(`budgets:` in `tool/agentctl/config.yaml`), or raise the budget.',
      if (g != null) ...['Last gate result:', fenced(g.feedback, 'json')],
    ].join('\n\n'),
    step: step,
    deferrable: true,
  );

  void checkBudget(String key) {
    final budget = tokenBudget(historyPath, files: ws.files);
    if (budget == null) return;
    final used = ledger.usage.total;
    if (used > budget) {
      throw Halt(
        key,
        'token budget exceeded: $used > $budget '
        '($budgetFactor × the median of earlier chains)',
      );
    }
  }

  /// Headroom over a typical chain: some chains genuinely need far more.
  static const budgetFactor = 10;

  /// [budgetFactor] × the median of finished chains' totals; none until two
  /// exist.
  static int? tokenBudget(String historyPath, {required FileStore files}) {
    if (!files.exists(historyPath)) return null;
    final totals = <int>[];
    final lines = const LineSplitter().convert(
      files.read(historyPath).orThrow(),
    );
    for (final l in lines) {
      if (l.trim().isEmpty) continue;
      try {
        totals.add(
          ((jsonDecode(l) as Map<String, Object?>)['tokens']! as num).toInt(),
        );
      } on FormatException {
        // A half-written line is no chain's total.
      } on TypeError {
        // Nor is one of the wrong shape.
      }
    }
    totals.sort();
    if (totals.length < 2) return null;
    final mid = totals.length ~/ 2;
    final median = totals.length.isOdd
        ? totals[mid]
        : (totals[mid - 1] + totals[mid]) ~/ 2;
    return median * budgetFactor;
  }
}
