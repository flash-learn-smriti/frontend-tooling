import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart'
    show BoardStatus;
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/github/domain/workflow_labels.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// What GitHub shows of the run: the PR body and labels, the chain issue.
@LazySingleton(scope: 'run')
class GitHubReporter with RunAccess {
  GitHubReporter({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.git,
    required this.repo,
    required this.ledger,
    required this.github,
    required this.status,
    required this.clock,
    required this.support,
    required this.records,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final GitRepositoryInterface git;
  final Repo repo;
  final Ledger ledger;
  final GitHubRepositoryInterface github;
  final StatusFile status;
  final Clock clock;
  final RunSupport support;
  final RunRecords records;

  Future<String> renderBody(String status, {String narrative = ''}) async =>
      renderChainPr(
        templates: repo.templates,
        topic: topic,
        chain: chain,
        status: status,
        commits: commits,
        ledger: ledger,
        disputes: records.disputes(),
        reviews: {
          for (final stage in ['spec', 'quality'])
            stage: ?records.reviewState(stage),
        },
        chainIssue: chainIssue?.number,
        featureIssue: featureIssue,
        featureBranch: featBranch,
        narrative: narrative,
        stack: stackLine,
        lessons: lessonsAdded,
        goldens: await goldenLinks(),
        bench: readJson(
          paths.bench(tag),
          (j) => j,
          log: log,
          files: ws.files,
          clock: clock,
        ),
        started: started,
        now: clock.now(),
      );

  /// Everything GitHub only shows, recomputed from current state: the PR
  /// body and labels, the chain issue's checklist and card. Each part has its
  /// own try and the short budget; one that fails is logged, never fatal, and
  /// the next run starts with a sync again. [status] is `running`,
  /// `halted at …` or `ready for review`.
  Future<void> syncGitHub(String status, {String narrative = ''}) async {
    final pr = this.pr;
    if (pr == null) return;
    this.status.update(chain: tag, state: 'github');
    final halted = status.startsWith('halted');
    final ready = status == 'ready for review';
    final overridden =
        commits.any((c) => c.trailers.containsKey('Override')) ||
        ledger.rows().any((r) => r is OverrideRow);
    final deferred = [
      for (final stage in ['spec', 'quality']) ?records.reviewState(stage),
    ].any((r) => r.deferred.isNotEmpty);
    final shown = await support.display(
      'the PR',
      () async => github
          .editPr(
            pr.number,
            body: await renderBody(status, narrative: narrative),
            addLabels: [
              if (halted)
                'agent:halted'
              else if (ready)
                'agent:ready'
              else
                'agent:running',
              if (overridden) 'agent:overridden',
              if (deferred) 'agent:deferred',
            ],
            removeLabels: [
              if (!halted) 'agent:halted',
              if (!ready) 'agent:ready',
              if (halted || ready) 'agent:running',
            ],
          )
          .orThrow(),
    );
    final issue = chainIssue;
    final tracked = issue == null
        ? true
        : await support.display('the chain issue', () async {
            await syncChecklist(github, issue.number, {
              for (final c in commits)
                if (c.chain == tag && c.phase == 'done') c.step!,
            });
            if (!halted) {
              await setCard(
                board,
                issue.number,
                ready ? BoardStatus.inReview : BoardStatus.inProgress,
              );
            }
          });
    if (shown && tracked) {
      if (ws.files.exists(paths.needsSync)) ws.files.delete(paths.needsSync);
    }
  }

  /// PNGs the chain's snap commits wrote, as links for the PR body.
  Future<List<String>> goldenLinks() async => [
    for (final path in {
      for (final c in commits.where((c) => c.phase == 'snap'))
        ...(await git.out([
          'diff-tree',
          '--no-commit-id',
          '--name-only',
          '-r',
          c.sha,
        ]).orThrow()).split('\n'),
    })
      if (path.endsWith('.png')) '[$path](${await blobUrl(path)})',
  ];

  Future<String> blobUrl(String path) async {
    final remote = await git.out(['remote', 'get-url', 'origin']).orThrow();
    final m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    if (m == null) return path;
    return 'https://github.com/${m[1]}/${m[2]}/blob/$branch/$path';
  }

  Future<void> ensureLabel(String label) async {
    final (color, description) = workflowLabels[label]!;
    await support.display(
      'the $label label',
      () => github.ensureLabel(label, color, description).orThrow(),
    );
  }

  Future<void> refreshFeaturePr() => refreshFeaturePrChains(
    ws,
    plan,
    github,
    featureIssue,
    read: support.readAgentctl,
  );
}
