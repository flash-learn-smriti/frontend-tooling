import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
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

// quality-ignore: dependency-fan-out — the skeptic launches one verdict agent per finding batch and records each verdict in the ledger, so the launcher, diffs and committer are all used per batch
class _Round {
  const _Round(this.stage, this.book, this.save, this.base);

  final String stage;
  final ReviewBook book;
  final void Function(ReviewState) save;
  final String base;

  Finding current(Finding f) =>
      book.state.findings.firstWhere((Finding x) => x.id == f.id);
}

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

  Future<void> challengeFindings(
    String stage,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final List<Finding> pending = book.state.findings
        .where((Finding f) => !f.challenged)
        .toList();
    if (pending.isEmpty) {
      return;
    }
    final _Round round = _Round(stage, book, save, await committer.chainBase());
    for (final MapEntry<String, List<Finding>>(
          key: String unit,
          value: List<Finding> group,
        )
        in _groupBySource(pending).entries) {
      final String source = group.first.source;
      final List<Finding> all = book.state.findings
          .where((Finding f) => f.source == source)
          .toList();
      final String diff = source.isEmpty
          ? ''
          : await diffs.unitDiff(stage, source, round.base);
      for (int i = 0; i < group.length; i += budgets.skepticBatch) {
        final List<Finding> chunk = group
            .skip(i)
            .take(budgets.skepticBatch)
            .toList();
        final String key = _chunkKey(stage, unit, source, all, chunk);
        await _askChunk(round, key, chunk, diff);
      }
    }
  }

  static Map<String, List<Finding>> _groupBySource(List<Finding> pending) {
    final Map<String, List<Finding>> groups = <String, List<Finding>>{};
    for (final Finding f in pending) {
      groups
          .putIfAbsent(f.source.isEmpty ? f.id : f.source, () => <Finding>[])
          .add(f);
    }
    return groups;
  }

  String _chunkKey(
    String stage,
    String unit,
    String source,
    List<Finding> all,
    List<Finding> chunk,
  ) {
    final int n = source.isEmpty
        ? 0
        : all.indexOf(chunk.first) ~/ budgets.skepticBatch;
    return 'review/$stage/$unit-skeptic${n == 0 ? '' : '-${n + 1}'}';
  }

  Future<void> _askChunk(
    _Round round,
    String key,
    List<Finding> chunk,
    String diff,
  ) async {
    await _ask(round, key, chunk, diff);
    List<Finding> left = _unchallenged(round, chunk);
    if (left.isNotEmpty) {
      await _ask(round, '$key-retry', left, diff);
      left = _unchallenged(round, left);
    }
    for (final Finding f in left) {
      _rule(
        round.stage,
        round.book,
        round.current(f),
        false,
        'no verdict returned',
      );
    }
    round.save(round.book.state);
  }

  List<Finding> _unchallenged(_Round round, List<Finding> findings) =>
      findings.where((Finding f) => !round.current(f).challenged).toList();

  Future<void> _ask(
    _Round round,
    String key,
    List<Finding> findings,
    String diff,
  ) async {
    final AgentOutcome o = await agents.runFixed(
      key: key,
      role: role('skeptic'),
      brief: _skepticBrief(round.stage, findings, diff, round.base),
    );
    _applyVerdicts(round, key, findings, o);
    round.save(round.book.state);
  }

  void _applyVerdicts(
    _Round round,
    String key,
    List<Finding> findings,
    AgentOutcome o,
  ) {
    final Map<String, Finding> byId = _byId(findings);
    for (final Map<String, Object?> v in _verdicts(o)) {
      _applyVerdict(round, key, byId, v);
    }
  }

  static Map<String, Finding> _byId(List<Finding> findings) =>
      <String, Finding>{for (final Finding f in findings) f.id: f};

  static Iterable<Map<String, Object?>> _verdicts(AgentOutcome o) =>
      ((o.structured?['verdicts'] as List<Object?>?) ?? const <Object?>[])
          .whereType<Map<String, Object?>>();

  void _applyVerdict(
    _Round round,
    String key,
    Map<String, Finding> byId,
    Map<String, Object?> v,
  ) {
    final Finding? f = byId['${v['id']}'];
    if (f == null) {
      log('  $key: verdict for unknown finding ${v['id']} ignored');
      return;
    }
    if (!round.current(f).challenged && v['refuted'] is bool) {
      _rule(
        round.stage,
        round.book,
        round.current(f),
        v['refuted']! as bool,
        '${v['reasoning'] ?? ''}',
      );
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
        category: '${f.data['category'] ?? ''}',
        title: '${f.data['title'] ?? ''}',
        file: '${f.data['file'] ?? ''}',
        rule: f.rule,
      ),
    );
  }

  String _skepticBrief(
    String stage,
    List<Finding> findings,
    String diff,
    String base,
  ) => sections(<(String, String)>[
    (
      '',
      'You are the **skeptic** for the ${findings.length == 1 ? 'finding' : 'findings'} '
          '${findings.map((Finding f) => f.id).join(', ')} of the $stage review of '
          'chain $tag of **$topic**. Return one verdict per finding id.',
    ),
    (
      'The findings',
      fenced(
        const JsonEncoder.withIndent('  ').convert(<Map<String, Object?>>[
          for (final Finding f in findings)
            <String, Object?>{'id': f.id, ...f.data},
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
