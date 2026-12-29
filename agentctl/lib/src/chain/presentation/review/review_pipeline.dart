import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/rule_ids.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/review_batches.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/review/review_diffs.dart';
import 'package:agentctl/src/chain/presentation/review/review_poster.dart';
import 'package:agentctl/src/chain/presentation/review/skeptic.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_text.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

// quality-ignore: dependency-fan-out — the review orchestrator sequences diffs, skeptic, poster, fixer and records, and each collaborator is one stage of that sequence
@LazySingleton(scope: 'run')
class ReviewPipeline with RunAccess {
  ReviewPipeline({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.agents,
    required this.diffs,
    required this.skeptic,
    required this.poster,
    required this.fixer,
    required this.chainGate,
    required this.committer,
    required this.records,
    required this.reporter,
    required this.lessons,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final AgentLauncher agents;
  final ReviewDiffs diffs;
  final Skeptic skeptic;
  final ReviewPoster poster;
  final FindingFixer fixer;
  final ChainGate chainGate;
  final Committer committer;
  final RunRecords records;
  final GitHubReporter reporter;
  final Lessons lessons;

  Future<void> runReview(String stage) async {
    if (has('review', review: stage)) {
      return;
    }
    log('▶ review  $stage');
    void save(ReviewState state) => writeAtomic(
      paths.review(tag, stage),
      jsonEncode(state.toJson()),
      files: ws.files,
    );
    final ReviewBook book = ReviewBook(
      records.reviewState(stage) ?? const ReviewState(findings: <Finding>[]),
    );
    if (!book.state.complete) {
      await conductReview(stage, book, save);
    }
    await skeptic.challengeFindings(stage, book, save);
    if (!book.state.posted) {
      await poster.postReview(stage, book);
      book.markPosted();
      save(book.state);
    }
    for (final Finding f in book.state.confirmed) {
      if (_settled(stage, f)) {
        if (f.deferred && !f.replied) {
          await fixer.replyDeferred(f, book, save);
        }
        continue;
      }
      await fixer.fixFinding(stage, f, book, save);
    }
    int rung = 0;
    if (_fixedByCommit(stage)) {
      rung = await chainGate.greenOrFix(
        'review/$stage/gate',
        GateCall.chainGate(
          topic,
          tag,
          base: await committer.chainBase(),
        ).toArgs(),
        'chain $tag after the $stage review fixes',
      );
    }
    await committer.commitPhase(
      subject: 'chore($topic): chain $tag $stage review',
      body:
          '${book.state.confirmed.length} confirmed, '
          '${book.state.findings.length - book.state.confirmed.length} refuted'
          '${book.state.deferred.isEmpty ? '' : ', ${book.state.deferred.length} deferred'}.',
      trailers: trailersFor('review', review: stage, rung: rung),
      scope: CommitScope(allowed: inRunPackages),
    );
    await reporter.syncGitHub('running');
  }

  bool _settled(String stage, Finding f) {
    if (has('review-fix', review: stage, finding: f.id) ||
        has('review-defer', review: stage, finding: f.id)) {
      return true;
    }
    if (lastFor('review/$stage/${f.id}')?.phase != 'human') {
      return false;
    }
    log('  finding ${f.id}: resolved by hand');
    return true;
  }

  bool _fixedByCommit(String stage) => commits.any(
    (TrailerCommit c) =>
        c.chain == tag &&
        ((c.phase == 'review-fix' && c.review == stage) ||
            (c.phase == 'human' &&
                (c.step ?? '').startsWith('review/$stage/'))),
  );

  Future<void> conductReview(
    String stage,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    if (stage == 'spec') {
      await _reviewSpecSteps(book, save);
    } else {
      await _reviewQualityBatches(stage, book, save);
    }
    book.markComplete();
    save(book.state);
  }

  Future<void> _reviewSpecSteps(
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final List<Step> steps = chain.steps;
    for (final Step s in _stepsToReview(steps, book)) {
      final Iterable<TrailerCommit> own = _ownCommits(s.id);
      if (own.isNotEmpty) {
        book.addFindings('S', await _reviewStep(s, steps, own), s.id);
      }
      book.markReviewed(s.id);
      save(book.state);
    }
  }

  Iterable<Step> _stepsToReview(List<Step> steps, ReviewBook book) =>
      steps.where(
        (Step s) =>
            s.tdd != 'characterize' && !book.state.reviewed.contains(s.id),
      );

  Iterable<TrailerCommit> _ownCommits(String stepId) =>
      commits.where((TrailerCommit c) => c.chain == tag && c.step == stepId);

  Future<void> _reviewQualityBatches(
    String stage,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final Role reviewer = role('quality-reviewer');
    final String base = await committer.chainBase();
    final List<List<String>> batches = await diffs.qualityBatches(base);
    for (final (int i, List<String> files) in batches.indexed) {
      final _QualityBatch batch = _QualityBatch(
        stage: stage,
        reviewer: reviewer,
        base: base,
        number: i + 1,
        total: batches.length,
      );
      if (book.state.reviewed.contains(batch.id)) {
        continue;
      }
      await _reviewBatch(batch, files, book, save);
    }
  }

  Future<void> _reviewBatch(
    _QualityBatch b,
    List<String> files,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final String id = b.id;
    final (List<String> first, List<String> second) = halves(files);
    final List<(String, List<String>)> parts = <(String, List<String>)>[
      ('${id}a', first),
      ('${id}b', second),
    ];
    final String marker = '$id-split';
    final bool split =
        book.state.reviewed.contains(marker) ||
        parts.any(
          ((String, List<String>) h) => book.state.reviewed.contains(h.$1),
        );
    if (!split && await _settleWholeBatch(b, files, book, save)) {
      return;
    }
    for (final (String half, List<String> part) in parts) {
      if (book.state.reviewed.contains(half)) {
        continue;
      }
      final String letter = half.substring(half.length - 1);
      final AgentOutcome o = await _launchQuality(
        b,
        half,
        'half $letter of batch',
        part,
      );
      book
        ..addFindings('Q', o, half)
        ..markReviewed(half);
      save(book.state);
    }
    book.markReviewed(id);
    save(book.state);
  }

  Future<bool> _settleWholeBatch(
    _QualityBatch b,
    List<String> files,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final AgentOutcome o = await _launchQuality(
      b,
      b.id,
      'batch',
      files,
      overrunOk: files.length > 1,
    );
    final bool settled = o.structured != null || files.length < 2;
    if (settled) {
      book
        ..addFindings('Q', o, b.id)
        ..markReviewed(b.id);
    } else {
      book.markReviewed('${b.id}-split');
    }
    save(book.state);
    return settled;
  }

  Future<AgentOutcome> _launchQuality(
    _QualityBatch b,
    String key,
    String what,
    List<String> part, {
    bool overrunOk = false,
  }) async {
    final Set<String> packages = <String>{
      for (final String f in part)
        Workspace.owningPackage(f) ?? p.posix.dirname(f),
    };
    return agents.runFixed(
      key: 'review/${b.stage}/$key',
      role: b.reviewer,
      overrunOk: overrunOk,
      brief: sections(<(String, String)>[
        (
          '',
          'You are the **${b.reviewer.name}** for chain $tag of '
              '**$topic**, $what ${b.number} of ${b.total}.',
        ),
        (
          'What to review',
          'This batch of the chain diff, below: ${packages.join(', ')}. '
              'Other batches go to other reviewers; open code outside it '
              'only where a hunk needs it. Steps: `${chain.dir}/`. '
              'Plan: `${plan.dir}/plan.md`.',
        ),
        ('The diff', await diffs.diffOf(b.base, part)),
        ('Shipped rule ids', shippedRuleList()),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('Untested hunks', _untestedHunks()),
        ('Lessons from earlier chains', lessons.forRole(b.reviewer)),
      ]),
    );
  }

  String _untestedHunks() {
    final List<String> notes = <String>[
      ...store.value.mutationNotes,
      for (final MutationRow r in Ledger(
        paths.ledger(tag),
        files: ws.files,
        clock: records.clock,
      ).rows().whereType<MutationRow>())
        ...r.notes.where((String n) => !store.value.mutationNotes.contains(n)),
    ];
    return notes.isEmpty ? 'None' : notes.join('\n\n');
  }

  Future<AgentOutcome> _reviewStep(
    Step s,
    List<Step> steps,
    Iterable<TrailerCommit> own,
  ) async {
    final Role reviewer = role('spec-reviewer');
    final Iterable<Step> later = steps
        .skipWhile((Step o) => o.id != s.id)
        .skip(1);
    return agents.runFixed(
      key: 'review/spec/${s.id}',
      role: reviewer,
      brief: sections(<(String, String)>[
        (
          '',
          'You are the **${reviewer.name}** for step ${s.id} of chain $tag '
              'of **$topic**.',
        ),
        ('The step file', fenced(ws.read(s.path), 'markdown')),
        (
          "The step's diff",
          await diffs.inlineDiff('${own.first.sha}^', own.last.sha),
        ),
        (
          'The spec',
          <String>[
            specPointer(
              plan,
              s,
              plan.format >= 4 ? specNotes(ws, plan) : const <LinkedNote>[],
              cited: citedExamples(ws.read(s.path)),
            ),
            if (later.isNotEmpty)
              "Later steps of this chain do what their files say; don't report a gap one of them fills: ${<String>[for (final Step o in later) '${o.id} ${o.title} (`${o.path}`)'].join('; ')}.",
          ].join('\n\n'),
        ),
        ('Shipped rule ids', shippedRuleList()),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('Lessons from earlier chains', lessons.forRole(reviewer)),
      ]),
    );
  }
}

class _QualityBatch {
  _QualityBatch({
    required this.stage,
    required this.reviewer,
    required this.base,
    required this.number,
    required this.total,
  });

  final String stage;
  final Role reviewer;
  final String base;
  final int number;
  final int total;

  String get id => 'B$number';
}
