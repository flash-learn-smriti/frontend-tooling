import 'package:agentctl/src/chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber;
import 'package:agentctl/src/chain/domain/exit_codes.dart' show chainInfraCode;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart'
    show BoardStatus;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/reporting/domain/estimates.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

part 'stack_restack.dart';

// quality-ignore: parameter-count — restack and featureRun take the GitHub port, optional board and repo or runner callbacks as independent injected collaborators, and each caller passes them by name

({String baseRef, String prBase}) stackBase(
  String topic,
  String tag,
  PullRequest? previous,
) {
  final String prev = (int.parse(tag) - 1).toString().padLeft(2, '0');
  if (previous == null) {
    throw GateError('chain $prev has no PR yet — run it first');
  }
  if (previous.merged) {
    final String feat = featureBranch(topic);
    return (baseRef: 'origin/$feat', prBase: feat);
  }
  if (previous.ready) {
    final String lower = chainBranch(topic, prev);
    return (baseRef: 'origin/$lower', prBase: lower);
  }
  if (previous.state == 'CLOSED') {
    throw GateError('chain $prev was closed without merging: ${previous.url}');
  }
  throw GateError('chain $prev is not ready yet: ${previous.url}');
}

Future<List<String>> restack(
  Workspace ws,
  String topic,
  Plan plan,
  GitHubRepositoryInterface gh, {
  required Repo repo,
  String? running,
  BoardRepositoryInterface? board,
  Map<String, PullRequest>? prs,
}) async {
  final List<Change> dirty = await repo.pending();
  _rejectDirty(dirty, running);
  await repo.fetch();
  final String feat = featureBranch(topic);
  final List<Chain> chains = plan.chains;
  final Map<String, PullRequest> found =
      prs ?? await gh.findPrs(headPrefix: feat).orThrow();
  final List<PullRequest?> chainPrs = _chainPrsOf(topic, chains, found);
  await _checkChainOrder(repo, feat, chains, chainPrs);

  final _Restack restacker = _Restack(
    repo: repo,
    gh: gh,
    topic: topic,
    chains: chains,
    chainPrs: chainPrs,
    running: running,
    clean: dirty.isEmpty,
  );
  final List<String> lines = <String>[];
  final String original = await repo.gitRepository.branch().orThrow();
  try {
    for (int i = 0; i + 1 < chains.length; i++) {
      final String? line = await restacker.restackPair(i);
      if (line != null) {
        lines.add(line);
      }
    }
  } finally {
    await repo.gitRepository.out(<String>['switch', original]).orThrow();
  }

  await _closeMergedChains(gh, board, topic, chains, chainPrs);
  return lines;
}

void _rejectDirty(List<Change> dirty, String? running) {
  if (dirty.isNotEmpty && running == null) {
    throw GateError(
      'uncommitted changes — commit or discard them before restacking:\n'
      '${dirty.take(10).map((Change c) => '  $c').join('\n')}',
    );
  }
}

List<PullRequest?> _chainPrsOf(
  String topic,
  List<Chain> chains,
  Map<String, PullRequest> found,
) => <PullRequest?>[
  for (final Chain c in chains) found[chainBranch(topic, c.tag)],
];

Future<int> featureRun(
  Workspace ws,
  String topic, {
  required GitHubRepositoryInterface gh,
  required Future<int> Function(int chain) runChain,
  BoardRepositoryInterface? board,
  void Function(String line)? say,
}) async {
  final Plan plan = Plan.load(ws, topic);
  final Map<String, PullRequest> prs = await gh
      .findPrs(headPrefix: featureBranch(topic))
      .orThrow();
  for (final Chain chain in plan.chains) {
    if (chainFinished(prs[chainBranch(topic, chain.tag)])) {
      continue;
    }
    if (chain.isHuman) {
      say?.call('chain ${chain.tag} is run by hand — finish it, then re-run');
      return 1;
    }
    final int rc = await _runChainWithRetry(chain, runChain, say);
    if (rc != 0) {
      return rc;
    }
  }
  final Map<String, PullRequest> now = await gh
      .findPrs(headPrefix: featureBranch(topic))
      .orThrow();
  final PullRequest? feature = now[featureBranch(topic)];
  if (feature != null &&
      _isOpenDraftToBase(feature) &&
      await everyChainReady(gh, plan, except: 0, prs: now)) {
    await board?.ensureReady().orThrow();
    await finishStack(ws, plan, gh, board: board);
    say?.call('✔ every chain is ready: ${feature.url}');
  }
  return 0;
}

Future<int> _runChainWithRetry(
  Chain chain,
  Future<int> Function(int chain) runChain,
  void Function(String line)? say,
) async {
  final int rc = await runChain(chain.number);
  if (rc != chainInfraCode) {
    return rc;
  }
  say?.call('chain ${chain.tag} stopped on infrastructure; running it again');
  return runChain(chain.number);
}

bool _isOpenDraftToBase(PullRequest pr) =>
    pr.base == HostProfile.current.baseBranch &&
    pr.isDraft &&
    pr.state == 'OPEN';

Future<void> finishStack(
  Workspace ws,
  Plan plan,
  GitHubRepositoryInterface gh, {
  BoardRepositoryInterface? board,
}) async {
  final PullRequest? pr = await gh
      .findPr(
        head: featureBranch(plan.topic),
        base: HostProfile.current.baseBranch,
      )
      .orThrow();
  if (pr != null && pr.isDraft && pr.state == 'OPEN') {
    await gh.markReady(pr.number).orThrow();
  }
  final int? feature = featureIssueNumber(ws.read(plan.requirements));
  if (feature == null) {
    return;
  }
  await board?.setStatus(feature, BoardStatus.inReview).orThrow();
  await commentDrift(ws, plan, gh, feature);
}

Future<void> commentDrift(
  Workspace ws,
  Plan plan,
  GitHubRepositoryInterface gh,
  int feature,
) async {
  final String doc = ws.read(plan.requirements);
  final double? days = frontmatterNumber(doc, 'actual_days');
  final double? perDay = frontmatterNumber(doc, 'steps_per_day_actual');
  final double? steps = frontmatterNumber(doc, 'planned_steps');
  if (days == null || perDay == null || steps == null) {
    return;
  }
  await gh
      .commentIssue(
        feature,
        driftReport(
          estimateSteps: frontmatterNumber(doc, 'estimate_steps')?.round(),
          estimateDays: frontmatterNumber(doc, 'estimate_days')?.round(),
          plannedSteps: steps.round(),
          plannedDays: frontmatterNumber(doc, 'planned_days')?.round() ?? 0,
          actual: Actuals(days: days, stepsPerDay: perDay),
        ),
      )
      .orThrow();
}

Future<bool> everyChainReady(
  GitHubRepositoryInterface gh,
  Plan plan, {
  required int except,
  Map<String, PullRequest>? prs,
}) async {
  final Map<String, PullRequest> found =
      prs ?? await gh.findPrs(headPrefix: featureBranch(plan.topic)).orThrow();
  for (final Chain c in plan.chains) {
    if (c.number == except) {
      continue;
    }
    final PullRequest? pr = found[chainBranch(plan.topic, c.tag)];
    if (pr == null || !(pr.ready || pr.merged)) {
      return false;
    }
  }
  return true;
}
