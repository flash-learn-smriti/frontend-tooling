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
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: cohesion — reconcileLedger and the spend checks share the guard ledger, while tooBig is the halt factory that launcher and ladder tests stub on this class
// quality-ignore: dependency-fan-out — BudgetGuard is the run single budget gate and reads the ledger, workspace files, transcript paths and run commits to rule on spend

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

  void reconcileLedger() {
    final List<LedgerRow> rows = ledger.rows();
    final Map<String, String> transcripts = _transcripts(rows);
    for (final LedgerRow row in _reconciledRows(rows, transcripts)) {
      ledger.record(row);
    }
  }

  Map<String, String> _transcripts(List<LedgerRow> rows) => <String, String>{
    for (final LaunchRow r in _unrecordedLaunches(rows))
      if (ws.files.exists(paths.log(r.session)))
        r.session: ws.files.read(paths.log(r.session)).orThrow(),
  };

  Iterable<AgentRow> runs(String key) {
    final DateTime? cutoff = commits
        .where((TrailerCommit c) {
          final String? st = c.step;
          return c.phase == 'human' &&
              c.time != null &&
              st != null &&
              (key == st || key.startsWith('$st/'));
        })
        .map((TrailerCommit c) => c.time!)
        .fold<DateTime?>(
          null,
          (DateTime? a, DateTime t) => a == null || t.isAfter(a) ? t : a,
        );
    return ledger.agentRows.where(
      (AgentRow r) =>
          r.key == key && (cutoff == null || (r.ts?.isAfter(cutoff) ?? false)),
    );
  }

  int spent(String key) => runs(key).fold(
    0,
    (int sum, AgentRow r) =>
        sum +
        r.usage.input +
        r.usage.output +
        r.usage.cacheWrite +
        (r.usage.cacheRead * budgets.cacheReadWeight).round(),
  );

  Halt tooBig(String key, String step, String why, [GateOutcome? g]) => Halt(
    key,
    'step too big: $why',
    details: <String>[
      'Split the step in its plan so each part fits the budget (`budgets:` in `${HostProfile.current.agentctlPath('config.yaml')}`), or raise the budget.',
      if (g != null) ...<String>[
        'Last gate result:',
        fenced(g.feedback, 'json'),
      ],
    ].join('\n\n'),
    step: step,
    deferrable: true,
  );

  void checkBudget(String key) {
    final int? budget = tokenBudget(historyPath, files: ws.files);
    if (budget == null) {
      return;
    }
    final int used = ledger.usage.total;
    if (used > budget) {
      throw Halt(
        key,
        'token budget exceeded: $used > $budget '
        '($budgetFactor × the median of earlier chains)',
      );
    }
  }

  static const int budgetFactor = 10;

  static int? tokenBudget(String historyPath, {required FileStore files}) =>
      files.exists(historyPath)
      ? _medianBudget(files.read(historyPath).orThrow())
      : null;
}

List<LaunchRow> _unrecordedLaunches(List<LedgerRow> rows) {
  final Set<String> launched = <String>{
    for (final AgentRow r in rows.whereType<AgentRow>()) r.launch,
  };
  return <LaunchRow>[
    for (final LaunchRow r in rows.whereType<LaunchRow>())
      if (!launched.contains(r.launch)) r,
  ];
}

List<LedgerRow> _reconciledRows(
  List<LedgerRow> rows,
  Map<String, String> transcripts,
) {
  final List<AgentRow> agentRows = rows.whereType<AgentRow>().toList();
  final Set<String> launched = <String>{
    for (final AgentRow r in agentRows) r.launch,
  };
  final Map<String, Usage> recorded = <String, Usage>{};
  final Map<String, double> paid = <String, double>{};
  for (final AgentRow r in agentRows) {
    recorded[r.session] = (recorded[r.session] ?? const Usage()) + r.usage;
    paid[r.session] = (paid[r.session] ?? 0) + r.costUsd;
  }
  final List<LedgerRow> added = <LedgerRow>[];
  for (final LaunchRow r in rows.whereType<LaunchRow>()) {
    final String? transcript = transcripts[r.session];
    if (launched.contains(r.launch) || transcript == null) {
      continue;
    }
    final String session = r.session;
    final StreamParser parser = StreamParser(session);
    const LineSplitter().convert(transcript).forEach(parser.add);
    final Usage seen = recorded[session] ?? const Usage();
    final Usage streamed = parser.streamed;
    int over(int total, int counted) => total > counted ? total - counted : 0;
    final Usage usage = Usage(
      input: over(streamed.input, seen.input),
      output: over(streamed.output, seen.output),
      cacheRead: over(streamed.cacheRead, seen.cacheRead),
      cacheWrite: over(streamed.cacheWrite, seen.cacheWrite),
    );
    added.add(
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
  return added;
}

int? _medianBudget(String history) {
  final List<int> totals = <int>[];
  for (final String l in const LineSplitter().convert(history)) {
    if (l.trim().isEmpty) {
      continue;
    }
    try {
      totals.add(
        ((jsonDecode(l) as Map<String, Object?>)['tokens']! as num).toInt(),
      );
    } on FormatException {
      // ignore: avoid_catching_errors
    } on TypeError catch (_) {}
  }
  totals.sort();
  if (totals.length < 2) {
    return null;
  }
  final int mid = totals.length ~/ 2;
  final int median = totals.length.isOdd
      ? totals[mid]
      : (totals[mid - 1] + totals[mid]) ~/ 2;
  return median * BudgetGuard.budgetFactor;
}
