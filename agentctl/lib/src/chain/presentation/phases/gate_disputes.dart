import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:injectable/injectable.dart';

/// Settles a `test_dispute` the red ladder's test-writer or the check
/// ladder's fixer ends with: an arbiter ruling, then an amendment or a ruling
/// for the next climb.
@LazySingleton(scope: 'run')
class GateDisputes with RunAccess {
  GateDisputes({
    required this.ctx,
    required this.store,
    required this.arbiter,
    required this.specDisputes,
    required this.records,
    required this.ledger,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Arbiter arbiter;
  final SpecDisputes specDisputes;
  final RunRecords records;
  final Ledger ledger;

  /// Settles the dispute [r] ended with on [phase]'s [gate]: null after an
  /// amendment, so the gate runs again first; else the ruling text the next
  /// climb starts from.
  Future<String?> settle(
    Step s,
    LadderResult r, {
    required String phase,
    required List<String> gate,
  }) async {
    final out = r.dispute!;
    final structured = out.structured;
    final parts = [
      structured?['summary'],
      structured?['notes'],
    ].whereType<String>().where((t) => t.isNotEmpty);
    final dispute = <String, Object?>{
      'gate': gate.first,
      'claim': structured == null ? out.text : parts.join('\n\n'),
    };
    final disputes = records.disputes();
    final count = ((disputes[s.id] as List?)?.length ?? 0) + 1;
    if (count > budgets.disputesPerStep) {
      throw Halt(
        '${s.id} $phase',
        'gate dispute $count in one step '
            '(`disputes_per_step: ${budgets.disputesPerStep}`)',
        details: [
          fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
          Arbiter.agentReport(out),
        ].where((t) => t.isNotEmpty).join('\n\n'),
        step: s.id,
        overridable: true,
        deferrable: true,
      );
    }
    final verdict = await arbiter.arbitrateGate(
      s,
      dispute,
      phase: phase,
      gate: gate,
    );
    ledger.record(
      LedgerRow.ruling(step: s.id, verdict: '${verdict['verdict']}'),
    );
    final saved = <String, Object?>{'dispute': dispute, 'ruling': verdict};
    disputes[s.id] = [...((disputes[s.id] as List?) ?? const []), saved];
    records.saveDisputes(disputes);
    if (verdict['verdict'] == 'spec_wrong') {
      await specDisputes.amend(s, dispute, verdict, phase: phase);
      return null;
    }
    return rulingText(saved);
  }
}
