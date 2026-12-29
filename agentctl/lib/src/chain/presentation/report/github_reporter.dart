import 'package:agentctl/src/chain/domain/entities/review_state.dart';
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
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/github/domain/workflow_labels.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — the reporter projects run state onto the pull request body and label set, so it needs every source those read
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
        repo.templates,
        ChainPrFacts(
          topic: topic,
          chain: chain,
          status: status,
          commits: commits,
          ledger: ledger,
          disputes: records.disputes(),
          reviews: <String, ReviewState>{
            for (final String stage in reviewStateStages)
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
            (Map<String, Object?> j) => j,
            log: log,
            files: ws.files,
            clock: clock,
          ),
          started: started,
          now: clock.now(),
        ),
      );

  Future<void> syncGitHub(String status, {String narrative = ''}) async {
    final PullRequest? pr = this.pr;
    if (pr == null) {
      return;
    }
    this.status.update(chain: tag, state: 'github');
    final bool halted = status.startsWith('halted');
    final bool ready = status == 'ready for review';
    final bool overridden =
        commits.any((TrailerCommit c) => c.trailers.containsKey('Override')) ||
        ledger.rows().any((LedgerRow r) => r is OverrideRow);
    final bool deferred = <ReviewState>[
      for (final String stage in reviewStateStages) ?records.reviewState(stage),
    ].any((ReviewState r) => r.deferred.isNotEmpty);
    final bool shown = await support.display(
      'the PR',
      () async => github
          .editPr(
            pr.number,
            body: await renderBody(status, narrative: narrative),
            addLabels: <String>[
              if (halted)
                'agent:halted'
              else if (ready)
                'agent:ready'
              else
                'agent:running',
              if (overridden) 'agent:overridden',
              if (deferred) 'agent:deferred',
            ],
            removeLabels: <String>[
              if (!halted) 'agent:halted',
              if (!ready) 'agent:ready',
              if (halted || ready) 'agent:running',
            ],
          )
          .orThrow(),
    );
    final Issue? issue = chainIssue;
    final bool tracked =
        issue == null ||
        await support.display('the chain issue', () async {
          await syncChecklist(github, issue.number, <String>{
            for (final TrailerCommit c in commits)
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
      if (ws.files.exists(paths.needsSync)) {
        ws.files.delete(paths.needsSync);
      }
    }
  }

  Future<List<String>> goldenLinks() async => <String>[
    for (final String path in <String>{
      for (final TrailerCommit c in commits.where(
        (TrailerCommit c) => c.phase == 'snap',
      ))
        ...(await git.out(<String>[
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
    final String remote = await git.out(<String>[
      'remote',
      'get-url',
      'origin',
    ]).orThrow();
    final RegExpMatch? m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    if (m == null) {
      return path;
    }
    return 'https://github.com/${m[1]}/${m[2]}/blob/$branch/$path';
  }

  Future<void> ensureLabel(String label) async {
    final (String color, String description) = workflowLabels[label]!;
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
