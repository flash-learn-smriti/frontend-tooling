import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/review/review_diffs.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// The skeptic pass over a reviewer's findings.
@LazySingleton(scope: 'run')
class Skeptic with RunAccess {
  Skeptic({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ledger,
    required this.agents,
    required this.diffs,
    required this.committer,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ledger ledger;
  final AgentLauncher agents;
  final ReviewDiffs diffs;
  final Committer committer;

  /// One skeptic per reviewer run for its findings not yet challenged (at most
  /// `Budgets.skepticBatch` each), saving after every launch. A finding saved
  /// without a [Finding.source] is challenged alone.
  Future<void> challengeFindings(
    String stage,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    Finding current(Finding f) =>
        book.state.findings.firstWhere((x) => x.id == f.id);
    final pending = book.state.findings.where((f) => !f.challenged).toList();
    if (pending.isEmpty) return;
    final base = await committer.chainBase();
    final groups = <String, List<Finding>>{};
    for (final f in pending) {
      groups.putIfAbsent(f.source.isEmpty ? f.id : f.source, () => []).add(f);
    }
    for (final MapEntry(key: unit, value: group) in groups.entries) {
      final source = group.first.source;
      final all = book.state.findings.where((f) => f.source == source).toList();
      final diff = source.isEmpty
          ? ''
          : await diffs.unitDiff(stage, source, base);
      for (var i = 0; i < group.length; i += budgets.skepticBatch) {
        final chunk = group.skip(i).take(budgets.skepticBatch).toList();
        final n = source.isEmpty
            ? 0
            : all.indexOf(chunk.first) ~/ budgets.skepticBatch;
        final key = 'review/$stage/$unit-skeptic${n == 0 ? '' : '-${n + 1}'}';
        Future<void> ask(String key, List<Finding> findings) async {
          final o = await agents.runFixed(
            key: key,
            role: role('skeptic'),
            brief: _skepticBrief(stage, findings, diff, base),
          );
          final byId = {for (final f in findings) f.id: f};
          for (final v
              in ((o.structured?['verdicts'] as List?) ?? const [])
                  .whereType<Map<String, Object?>>()) {
            final f = byId['${v['id']}'];
            if (f == null) {
              log('  $key: verdict for unknown finding ${v['id']} ignored');
            } else if (!current(f).challenged && v['refuted'] is bool) {
              _rule(
                stage,
                book,
                current(f),
                v['refuted']! as bool,
                '${v['reasoning'] ?? ''}',
              );
            }
          }
          save(book.state);
        }

        await ask(key, chunk);
        var left = chunk.where((f) => !current(f).challenged).toList();
        if (left.isNotEmpty) {
          await ask('$key-retry', left);
          left = left.where((f) => !current(f).challenged).toList();
        }
        for (final f in left) {
          _rule(stage, book, current(f), false, 'no verdict returned');
        }
        save(book.state);
      }
    }
  }

  void _rule(
    String stage,
    ReviewBook book,
    Finding f,
    bool refuted,
    String reasoning,
  ) {
    book.put(
      f.copyWith(refuted: refuted, skeptic: reasoning, challenged: true),
    );
    ledger.record(
      LedgerRow.verdict(
        stage: stage,
        id: f.id,
        refuted: refuted,
        source: f.source,
      ),
    );
  }

  String _skepticBrief(
    String stage,
    List<Finding> findings,
    String diff,
    String base,
  ) => sections([
    (
      '',
      'You are the **skeptic** for the ${findings.length == 1 ? 'finding' : 'findings'} '
          '${findings.map((f) => f.id).join(', ')} of the $stage review of '
          'chain $tag of **$topic**. Return one verdict per finding id.',
    ),
    (
      'The findings',
      fenced(
        const JsonEncoder.withIndent('  ').convert([
          for (final f in findings) {'id': f.id, ...f.data},
        ]),
        'json',
      ),
    ),
    (stage == 'spec' ? "The step's diff" : 'The diff', diff),
    (
      'Context',
      'Chain diff: `git diff $base..HEAD`. Plan Decisions: '
          '`${plan.dir}/plan.md`. Requirements: `${plan.requirements}`.',
    ),
    ('Ground rules', groundRules(worktree: ws.root, writes: false)),
  ]);
}
