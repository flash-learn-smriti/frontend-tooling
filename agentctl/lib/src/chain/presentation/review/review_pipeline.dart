import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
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

/// Runs the spec and quality reviews of a chain: review, challenge, post,
/// fix, then the chain gate over the fixes.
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
    if (has('review', review: stage)) return;
    log('▶ review  $stage');
    void save(ReviewState state) => writeAtomic(
      paths.review(tag, stage),
      jsonEncode(state.toJson()),
      files: ws.files,
    );
    final book = ReviewBook(
      records.reviewState(stage) ?? const ReviewState(findings: []),
    );
    if (!book.state.complete) await conductReview(stage, book, save);
    await skeptic.challengeFindings(stage, book, save);
    if (!book.state.posted) {
      await poster.postReview(stage, book);
      book.markPosted();
      save(book.state);
    }
    for (final f in book.state.confirmed) {
      if (_settled(stage, f)) {
        // A halt between the deferral's commit and its reply left the reply.
        if (f.deferred && !f.replied) await fixer.replyDeferred(f, book, save);
        continue;
      }
      await fixer.fixFinding(stage, f, book, save);
    }
    var rung = 0;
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

  /// Whether a commit already answers [f]: its fix, its deferral, or an
  /// operator's fix after a halt on it (the chain gate after the review
  /// verifies that one).
  bool _settled(String stage, Finding f) {
    if (has('review-fix', review: stage, finding: f.id) ||
        has('review-defer', review: stage, finding: f.id)) {
      return true;
    }
    if (lastFor('review/$stage/${f.id}')?.phase != 'human') return false;
    log('  finding ${f.id}: resolved by hand');
    return true;
  }

  /// Whether the review's fixes changed anything: a fix or a hand fix is on
  /// the branch. A review that only deferred has nothing for the chain gate
  /// to check.
  bool _fixedByCommit(String stage) => commits.any(
    (c) =>
        c.chain == tag &&
        ((c.phase == 'review-fix' && c.review == stage) ||
            (c.phase == 'human' &&
                (c.step ?? '').startsWith('review/$stage/'))),
  );

  /// The spec review runs once per step against that step's file and diff,
  /// skipping `characterize` steps (their code predates the chain); the
  /// quality review runs once over the chain. Progress is saved per reviewer.
  Future<void> conductReview(
    String stage,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    if (stage == 'spec') {
      final steps = chain.steps;
      for (final s in steps) {
        if (s.tdd == 'characterize' || book.state.reviewed.contains(s.id)) {
          continue;
        }
        final own = commits.where((c) => c.chain == tag && c.step == s.id);
        if (own.isNotEmpty) {
          book.addFindings('S', await _reviewStep(s, steps, own), s.id);
        }
        book.markReviewed(s.id);
        save(book.state);
      }
    } else {
      final reviewer = role('quality-reviewer');
      final base = await committer.chainBase();
      final batches = await diffs.qualityBatches(base);
      for (final (i, files) in batches.indexed) {
        final id = 'B${i + 1}';
        if (book.state.reviewed.contains(id)) continue;
        Future<AgentOutcome> launch(
          String key,
          String what,
          List<String> part, {
          bool overrunOk = false,
        }) async {
          final packages = {
            for (final f in part)
              Workspace.owningPackage(f) ?? p.posix.dirname(f),
          };
          return agents.runFixed(
            key: 'review/$stage/$key',
            role: reviewer,
            overrunOk: overrunOk,
            brief: sections([
              (
                '',
                'You are the **${reviewer.name}** for chain $tag of '
                    '**$topic**, $what ${i + 1} of ${batches.length}.',
              ),
              (
                'What to review',
                'This batch of the chain diff, below: ${packages.join(', ')}. '
                    'Other batches go to other reviewers; open code outside it '
                    'only where a hunk needs it. Steps: `${chain.dir}/`. '
                    'Plan: `${plan.dir}/plan.md`.',
              ),
              ('The diff', await diffs.diffOf(base, part)),
              ('Ground rules', groundRules(worktree: ws.root, writes: false)),
              ('Lessons from earlier chains', lessons.forRole(reviewer)),
            ]),
          );
        }

        final (first, second) = halves(files);
        final parts = [('${id}a', first), ('${id}b', second)];
        final marker = '$id-split';
        final split =
            book.state.reviewed.contains(marker) ||
            parts.any((h) => book.state.reviewed.contains(h.$1));
        if (!split) {
          final o = await launch(
            id,
            'batch',
            files,
            overrunOk: files.length > 1,
          );
          if (o.structured != null || files.length < 2) {
            book.addFindings('Q', o, id);
            book.markReviewed(id);
            save(book.state);
            continue;
          }
          book.markReviewed(marker);
          save(book.state);
        }
        for (final (half, part) in parts) {
          if (book.state.reviewed.contains(half)) continue;
          final letter = half.substring(half.length - 1);
          final o = await launch(half, 'half $letter of batch', part);
          book.addFindings('Q', o, half);
          book.markReviewed(half);
          save(book.state);
        }
        book.markReviewed(id);
        save(book.state);
      }
    }
    book.markComplete();
    save(book.state);
  }

  Future<AgentOutcome> _reviewStep(
    Step s,
    List<Step> steps,
    Iterable<TrailerCommit> own,
  ) async {
    final reviewer = role('spec-reviewer');
    final later = steps.skipWhile((o) => o.id != s.id).skip(1);
    return agents.runFixed(
      key: 'review/spec/${s.id}',
      role: reviewer,
      brief: sections([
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
          [
            specPointer(
              plan,
              s,
              plan.format >= 4 ? specNotes(ws, plan) : const [],
              cited: citedExamples(ws.read(s.path)),
            ),
            if (later.isNotEmpty)
              "Later steps of this chain do what their files say; don't "
                  'report a gap one of them fills: '
                  '${[for (final o in later) '${o.id} ${o.title} (`${o.path}`)'].join('; ')}.',
          ].join('\n\n'),
        ),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('Lessons from earlier chains', lessons.forRole(reviewer)),
      ]),
    );
  }
}
