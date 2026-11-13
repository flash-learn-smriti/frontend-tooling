import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_result.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// Fixes a stage's confirmed findings one by one, or defers them.
@LazySingleton(scope: 'run')
class FindingFixer with RunAccess {
  FindingFixer({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ledger,
    required this.git,
    required this.github,
    required this.ladder,
    required this.committer,
    required this.reporter,
    required this.lessons,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Ledger ledger;
  final GitRepositoryInterface git;
  final GitHubRepositoryInterface github;
  final Ladder ladder;
  final Committer committer;
  final GitHubReporter reporter;
  final Lessons lessons;

  /// One `fixer` run per confirmed finding, on the ladder up to
  /// `Budgets.reviewMaxRung`. A fix that is not there by then is deferred
  /// ([_defer]); only the ladder's own halts are, never a guard of the run.
  /// A correctness fix in `lib/` must come with a new test, and a finding
  /// that asks to delete or rename tests gets the gate to allow exactly those.
  Future<void> fixFinding(
    String stage,
    Finding f,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    log('  finding ${f.id}: ${f.title}');
    final findingText = fenced(
      const JsonEncoder.withIndent('  ').convert(f.data),
      'json',
    );
    final pkg = f.package.isNotEmpty
        ? f.package
        : (Workspace.owningPackage(f.file) ?? '');
    final dir = pkg.isEmpty ? null : ws.packageDir(pkg);
    final needsTest = f.isCorrectness && f.inLib && dir != null;
    final removable = f.removeTests;
    final head = await git.head().orThrow();
    // Not a gate argument, so a fixer can't name its own exceptions.
    final allowFile = removable.isEmpty ? null : paths.allowRemoved(tag, f.id);
    if (allowFile != null) {
      writeAtomic(allowFile, jsonEncode(removable), files: ws.files);
    }
    final check = QuickCall(
      topic,
      since: head,
      requireNewTest: needsTest ? dir : null,
    );
    final selfCheck = check.toArgs().join(' ');
    final LadderResult r;
    try {
      r = await ladder.climb(
        key: 'review/$stage/${f.id}-fix',
        role: role('fixer'),
        gate: check.copyWith(allowRemoved: allowFile).toArgs(),
        phase: 'fix',
        step: 'review/$stage/${f.id}',
        maxRung: budgets.reviewMaxRung,
        diagnoseLast: false,
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **fixer** for review finding ${f.id} of chain $tag '
                'of **$topic**.',
          ),
          (
            'Your task',
            [
              "Fix exactly this finding, in the repository's conventions. "
                  'You may add tests or strengthen assertions; never delete or '
                  'weaken one',
              if (removable.isEmpty) '.' else ', except the ones named below.',
              if (needsTest)
                '\n\nAdd or strengthen a test that fails without your fix and '
                    'passes with it: the gate fails a fix that adds no test.',
            ].join(),
          ),
          if (removable.isNotEmpty)
            (
              'Tests to remove or rename',
              'The gate allows removing exactly these tests: '
                  '${removable.map((t) => '`$t`').join(', ')}. Your own `quick` '
                  'run cannot see that list and reports them as removed; that '
                  'is expected, nothing else may go.',
            ),
          ('The finding', findingText),
          (
            'Ground rules',
            groundRules(worktree: ws.root, writes: true, selfCheck: selfCheck),
          ),
          ('Previous attempts', failuresSection(failures)),
          ('Lessons from earlier chains', lessons.forRole(role('fixer'))),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
    } on Halt catch (h) {
      if (!h.deferrable) rethrow;
      await _defer(stage, f, h, book, save);
      return;
    }
    await committer.commitPhase(
      subject: 'fix($topic): review finding ${f.id}',
      body: f.title,
      trailers: trailersFor(
        'review-fix',
        review: stage,
        finding: f.id,
        rung: r.rung,
      ),
      scope: CommitScope(allowed: inRunPackages),
    );
  }

  /// Leaves [f] to the human reviewer: the attempt's work is discarded (only
  /// under `packages`, `apps` and `pubspec.lock`; ignored build output and the
  /// env files stay), an empty commit records it so a re-run on any machine
  /// does not try again, and the finding's PR comment says so.
  Future<void> _defer(
    String stage,
    Finding f,
    Halt h,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    log('  finding ${f.id}: deferred to the reviewer — ${h.reason}');
    await _discardAttempt();
    await committer.commitPhase(
      subject: 'chore($topic): defer review finding ${f.id}',
      body: '${f.title}\n\n${h.reason}',
      trailers: trailersFor('review-defer', review: stage, finding: f.id),
      scope: CommitScope(allowed: inRunPackages),
    );
    ledger.record(LedgerRow.deferred(stage: stage, id: f.id, reason: h.reason));
    f = book.put(f.copyWith(deferred: true, deferReason: h.reason));
    save(book.state);
    await reporter.ensureLabel('agent:deferred');
    await replyDeferred(f, book, save);
  }

  /// Puts the tree back at the last commit, where an agent could have
  /// written: tracked files restored, untracked ones removed.
  Future<void> _discardAttempt() async {
    final tracked = (await git.out([
      'ls-tree',
      '--name-only',
      'HEAD',
      '--',
      'packages',
      'apps',
      'pubspec.lock',
    ]).orThrow()).split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (tracked.isNotEmpty) {
      await git.out([
        'restore',
        '--staged',
        '--worktree',
        '--source=HEAD',
        '--',
        ...tracked,
      ]).orThrow();
    }
    await git.out(['clean', '-fd', '--', 'packages', 'apps']).orThrow();
  }

  /// The finding's inline comment gets a reply; a PR comment when it shows
  /// none. A GitHub that cannot be reached is the run's infrastructure halt,
  /// and the next run sends the reply; anything else is only logged, and the
  /// PR body's table still lists the finding.
  Future<void> replyDeferred(
    Finding f,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final pr = this.pr;
    if (pr == null) return;
    try {
      await github
          .replyToFinding(
            pr.number,
            f.id,
            '**Not fixed by the agent** — ${f.deferReason}. Left for the reviewer.',
          )
          .orThrow();
    } on InfraFailure {
      rethrow;
    } on GateError catch (e) {
      log('  (could not reply on finding ${f.id}: ${e.message})');
      return;
    }
    book.put(f.copyWith(replied: true));
    save(book.state);
  }
}
