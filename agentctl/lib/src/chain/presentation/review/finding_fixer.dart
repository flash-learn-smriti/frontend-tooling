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
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;

// quality-ignore: dependency-fan-out — one fix attempt drives the escalation ladder, committer, ledger, reporter and lessons in turn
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
  ) => fixBatch(stage, <Finding>[f], book, save);

  Future<void> fixBatch(
    String stage,
    List<Finding> findings,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final List<String> ids = <String>[for (final Finding f in findings) f.id];
    for (final Finding f in findings) {
      log('  finding ${f.id}: ${f.title}');
    }
    final String findingText = _findingText(findings);
    final String? testDir = _testDirFor(findings);
    final List<String> removable = <String>[
      for (final Finding f in findings) ...f.removeTests,
    ];
    final String head = await git.head().orThrow();
    final String? allowFile = _writeAllowList(ids.first, removable);
    final QuickCall check = QuickCall(
      topic,
      since: head,
      requireNewTest: testDir,
    );
    final _FixJob job = _FixJob(
      findings: findings,
      removable: removable,
      needsTest: testDir != null,
      findingText: findingText,
      selfCheck: check.toArgs().join(' '),
    );
    final LadderResult r;
    try {
      r = await ladder.climb(
        key: 'review/$stage/${ids.join('+')}-fix',
        role: role('fixer'),
        gate: check.copyWith(allowRemoved: allowFile).toArgs(),
        phase: 'fix',
        step: 'review/$stage/${ids.first}',
        maxRung: budgets.reviewMaxRung,
        diagnoseLast: false,
        brief: (int rung, List<GateOutcome> failures, String? notes) =>
            _fixBrief(job, failures, notes),
      );
    } on Halt catch (h) {
      if (!h.deferrable) {
        rethrow;
      }
      await _defer(stage, findings, h, book, save);
      return;
    }
    await _commitFix(stage, job, r.rung);
  }

  String? _writeAllowList(String firstId, List<String> removable) {
    if (removable.isEmpty) {
      return null;
    }
    final String file = paths.allowRemoved(tag, firstId);
    writeAtomic(file, jsonEncode(removable), files: ws.files);
    return file;
  }

  String? _testDirFor(List<Finding> findings) {
    String? testDir;
    for (final Finding f in findings) {
      final String pkg = f.package.isNotEmpty
          ? f.package
          : (Workspace.owningPackage(f.file) ?? '');
      final String? dir = pkg.isEmpty ? null : ws.packageDir(pkg);
      if (f.isCorrectness && f.inLib && dir != null) {
        testDir ??= dir;
      }
    }
    return testDir;
  }

  String _fixBrief(_FixJob job, List<GateOutcome> failures, String? notes) =>
      sections(<(String, String)>[
        (
          '',
          job.single
              ? 'You are the **fixer** for review finding ${job.ids.first} of '
                    'chain $tag of **$topic**.'
              : 'You are the **fixer** for review findings ${job.idList} of '
                    'chain $tag of **$topic**.',
        ),
        ('Your task', _fixTask(job)),
        if (job.removable.isNotEmpty)
          ('Tests to remove or rename', _removalNote(job.removable)),
        (job.single ? 'The finding' : 'The findings', job.findingText),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: job.selfCheck,
          ),
        ),
        ('Previous attempts', failuresSection(failures)),
        ('Lessons from earlier chains', lessons.forRole(role('fixer'))),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]);

  String _fixTask(_FixJob job) => <String>[
    "Fix exactly ${job.single ? 'this finding' : 'these findings, together'}, in the repository's conventions. You may add tests or strengthen assertions; never delete or weaken one",
    if (job.removable.isEmpty) '.' else ', except the ones named below.',
    if (job.needsTest) '\n\nAdd or strengthen a test that fails without your fix and passes with it: the gate fails a fix that adds no test.',
  ].join();

  String _removalNote(List<String> removable) =>
      'The gate allows removing exactly these tests: '
      '${removable.map((String t) => '`$t`').join(', ')}. Your own `quick` '
      'run cannot see that list and reports them as removed; that '
      'is expected, nothing else may go.';

  Future<void> _commitFix(String stage, _FixJob job, int rung) async {
    await committer.commitPhase(
      subject: job.single
          ? 'fix($topic): review finding ${job.ids.first}'
          : 'fix($topic): review findings ${job.idList}',
      body: job.title,
      trailers: trailersFor(
        'review-fix',
        review: stage,
        finding: job.idList,
        rung: rung,
      ),
      scope: CommitScope(allowed: inRunPackages),
    );
  }

  Future<void> _defer(
    String stage,
    List<Finding> findings,
    Halt h,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    final String idList = _idList(findings);
    for (final Finding f in findings) {
      log('  finding ${f.id}: deferred to the reviewer — ${h.reason}');
    }
    await _discardAttempt();
    await committer.commitPhase(
      subject: _deferSubject(topic, findings, idList),
      body: _deferBody(findings, h.reason),
      trailers: trailersFor('review-defer', review: stage, finding: idList),
      scope: CommitScope(allowed: inRunPackages),
    );
    for (final Finding f in findings) {
      await _recordDeferral(stage, f, h.reason, book, save);
    }
  }

  Future<void> _recordDeferral(
    String stage,
    Finding f,
    String reason,
    ReviewBook book,
    void Function(ReviewState) save,
  ) async {
    ledger.record(LedgerRow.deferred(stage: stage, id: f.id, reason: reason));
    final Finding deferred = book.put(
      f.copyWith(deferred: true, deferReason: reason),
    );
    save(book.state);
    await reporter.ensureLabel('agent:deferred');
    await replyDeferred(deferred, book, save);
  }

  List<String> get _agentDirs {
    final String own = HostProfile.current.agentctlDir;
    return <String>[
      for (final String root in <String>[
        ...HostLayout.packageRoots,
        ...HostLayout.appRoots,
      ])
        root.substring(0, root.length - 1),
      if (selfHosting && !p.isAbsolute(own)) own,
    ];
  }

  Future<void> _discardAttempt() async {
    final List<String> dirs = _agentDirs;
    final List<String> tracked = (await git.out(<String>[
      'ls-tree',
      '--name-only',
      'HEAD',
      '--',
      ...dirs,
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
    if (dirs.isNotEmpty) {
      await git.out(<String>['clean', '-fd', '--', ...dirs]).orThrow();
    }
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

String _idList(List<Finding> findings) =>
    findings.map((Finding f) => f.id).join(', ');

String _deferSubject(String topic, List<Finding> findings, String idList) =>
    findings.length == 1
    ? 'chore($topic): defer review finding ${findings.first.id}'
    : 'chore($topic): defer review findings $idList';

String _deferBody(List<Finding> findings, String reason) {
  final bool single = findings.length == 1;
  final String titles = findings
      .map((Finding f) => single ? f.title : '${f.id}: ${f.title}')
      .join('\n');
  return '$titles\n\n$reason';
}

String _findingText(List<Finding> findings) {
  final bool single = findings.length == 1;
  return findings
      .map(
        (Finding f) => single
            ? fenced(const JsonEncoder.withIndent('  ').convert(f.data), 'json')
            : '### ${f.id}: ${f.title}\n\n${fenced(const JsonEncoder.withIndent('  ').convert(f.data), 'json')}',
      )
      .join('\n\n');
}

class _FixJob {
  const _FixJob({
    required this.findings,
    required this.removable,
    required this.needsTest,
    required this.findingText,
    required this.selfCheck,
  });

  final List<Finding> findings;
  final List<String> removable;
  final bool needsTest;
  final String findingText;
  final String selfCheck;

  bool get single => findings.length == 1;
  List<String> get ids => <String>[for (final Finding f in findings) f.id];
  String get idList => ids.join(', ');
  String get title => single
      ? findings.first.title
      : findings.map((Finding f) => '${f.id}: ${f.title}').join('\n');
}
