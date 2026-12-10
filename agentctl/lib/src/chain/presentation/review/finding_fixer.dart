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
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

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

  Future<void> fixFinding(
    String stage,
    Finding f,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    log('  finding ${f.id}: ${f.title}');
    final String findingText = fenced(
      const JsonEncoder.withIndent('  ').convert(f.data),
      'json',
    );
    final String pkg = f.package.isNotEmpty
        ? f.package
        : (Workspace.owningPackage(f.file) ?? '');
    final String? dir = pkg.isEmpty ? null : ws.packageDir(pkg);
    final bool needsTest = f.isCorrectness && f.inLib && dir != null;
    final List<String> removable = f.removeTests;
    final String head = await git.head().orThrow();
    final String? allowFile = removable.isEmpty
        ? null
        : paths.allowRemoved(tag, f.id);
    if (allowFile != null) {
      writeAtomic(allowFile, jsonEncode(removable), files: ws.files);
    }
    final QuickCall check = QuickCall(
      topic,
      since: head,
      requireNewTest: needsTest ? dir : null,
    );
    final String selfCheck = check.toArgs().join(' ');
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
        brief: (int rung, List<GateOutcome> failures, String? notes) => sections(<
          (String, String)
        >[
          (
            '',
            'You are the **fixer** for review finding ${f.id} of chain $tag '
                'of **$topic**.',
          ),
          (
            'Your task',
            <String>[
              "Fix exactly this finding, in the repository's conventions. You may add tests or strengthen assertions; never delete or weaken one",
              if (removable.isEmpty) '.' else ', except the ones named below.',
              if (needsTest) '\n\nAdd or strengthen a test that fails without your fix and passes with it: the gate fails a fix that adds no test.',
            ].join(),
          ),
          if (removable.isNotEmpty)
            (
              'Tests to remove or rename',
              'The gate allows removing exactly these tests: '
                  '${removable.map((String t) => '`$t`').join(', ')}. Your own `quick` '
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
      if (!h.deferrable) {
        rethrow;
      }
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

  Future<void> _discardAttempt() async {
    final List<String> tracked = (await git.out(<String>[
      'ls-tree',
      '--name-only',
      'HEAD',
      '--',
      'packages',
      'apps',
      'pubspec.lock',
    ]).orThrow()).split('\n').where((String l) => l.trim().isNotEmpty).toList();
    if (tracked.isNotEmpty) {
      await git.out(<String>[
        'restore',
        '--staged',
        '--worktree',
        '--source=HEAD',
        '--',
        ...tracked,
      ]).orThrow();
    }
    await git.out(<String>['clean', '-fd', '--', 'packages', 'apps']).orThrow();
  }

  Future<void> replyDeferred(
    Finding f,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final PullRequest? pr = this.pr;
    if (pr == null) {
      return;
    }
    try {
      await github
          .replyToFinding(
            pr.number,
            f.id,
            '**Not fixed by the agent** — ${f.deferReason}. Left for the reviewer.'
            '\n\n${f.id}: ${f.title} (`${f.file}:${f.line}`)',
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
