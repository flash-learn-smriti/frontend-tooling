import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart';
import 'package:agentctl/src/chain/presentation/phases/record_ruling.dart';
import 'package:agentctl/src/chain/presentation/phases/ruling_text.dart';
import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — GateDisputes wires the arbiter, amendment hand-off, records and ledger together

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

  Future<String?> settle(
    Step s,
    LadderResult r, {
    required String phase,
    required List<String> gate,
  }) async {
    final AgentOutcome out = r.dispute!;
    final Map<String, Object?>? structured = out.structured;
    final Iterable<String> parts = <Object?>[
      structured?['summary'],
      structured?['notes'],
      (structured?['dispute'] as Map<Object?, Object?>?)?['claim'],
    ].whereType<String>().where((String t) => t.isNotEmpty);
    final Map<String, Object?> dispute = <String, Object?>{
      'gate': gate.first,
      'claim': structured == null ? out.text : parts.join('\n\n'),
      if (phase == 'green' && (r.lastFailure?.failedOnDiff ?? false))
        'earlier_gate_result': r.lastFailure!.summary,
    };
    final Map<String, Object?> disputes = records.disputes();
    final int count = records.countedDisputes(s.id) + 1;
    if (count > budgets.disputesPerStep) {
      throw Halt(
        '${s.id} $phase',
        'gate dispute $count in one step '
            '(`disputes_per_step: ${budgets.disputesPerStep}`)',
        details: <String>[
          fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
          Arbiter.agentReport(out),
        ].where((String t) => t.isNotEmpty).join('\n\n'),
        step: s.id,
        overridable: true,
        deferrable: true,
      );
    }
    final Map<String, Object?> verdict = await arbiter.arbitrateGate(
      s,
      dispute,
      phase: phase,
      gate: gate,
    );
    final Map<String, Object?> saved = recordRuling(
      ledger: ledger,
      records: records,
      disputes: disputes,
      ruling: DisputeVerdict(step: s.id, dispute: dispute, verdict: verdict),
    );
    if (verdict['verdict'] == 'spec_wrong') {
      await specDisputes.amend(s, dispute, verdict, phase: phase);
      return null;
    }
    return rulingText(saved);
  }
}
