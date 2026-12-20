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
  if (dirty.isNotEmpty && running == null) {
    throw GateError(
      'uncommitted changes — commit or discard them before restacking:\n'
      '${dirty.take(10).map((Change c) => '  $c').join('\n')}',
    );
  }
  await repo.fetch();
  final String feat = featureBranch(topic);
  final List<Chain> chains = plan.chains;
  final Map<String, PullRequest> found =
      prs ?? await gh.findPrs(headPrefix: feat).orThrow();
  final List<PullRequest?> chainPrs = <PullRequest?>[
    for (final Chain c in chains) found[chainBranch(topic, c.tag)],
  ];

  for (int i = 0; i + 1 < chains.length; i++) {
    final (PullRequest? lower, PullRequest? upper) = (
      chainPrs[i],
      chainPrs[i + 1],
    );
    final (String lowerTag, String upperTag) = (
      chains[i].tag,
      chains[i + 1].tag,
    );
    if (lower == null) {
      continue;
    }
    if (lower.state == 'CLOSED') {
      throw GateError(
        'chain $lowerTag was closed without merging: ${lower.url}',
      );
    }
    if (lower.merged && !await repo.isAncestor(lower.headOid, 'origin/$feat')) {
      throw GateError(
        'chain $lowerTag was squash-merged — merge chain PRs with a merge '
        'commit; see ${lower.url}',
      );
    }
    if (upper != null && upper.merged && !lower.merged) {
      throw GateError('chain $upperTag was merged before chain $lowerTag');
    }
  }

  final List<String> lines = <String>[];
  final String original = await repo.gitRepository.branch().orThrow();
  try {
    for (int i = 0; i + 1 < chains.length; i++) {
      final (PullRequest? lower, PullRequest? upper) = (
        chainPrs[i],
        chainPrs[i + 1],
      );
      if (lower == null || upper == null || upper.merged) {
        continue;
      }
      final (String lowerTag, String upperTag) = (
        chains[i].tag,
        chains[i + 1].tag,
      );
      final String lowerBranch = chainBranch(topic, lowerTag);
      final String upperBranch = chainBranch(topic, upperTag);
      if (!await repo.remoteBranchExists(upperBranch)) {
        continue;
      }

      final String source = lower.merged ? feat : lowerBranch;
      final bool retarget = lower.merged && upper.base == lowerBranch;
      final bool merge =
          dirty.isEmpty &&
          upperBranch != running &&
          !await repo.isAncestor('origin/$source', 'origin/$upperBranch');
      if (!merge && !retarget) {
        continue;
      }

      if (merge) {
        if (await repo.gitRepository.branchExists(upperBranch).orThrow()) {
          await repo.gitRepository.out(<String>[
            'switch',
            upperBranch,
          ]).orThrow();
          await repo.gitRepository.out(<String>[
            'merge',
            '--ff-only',
            'origin/$upperBranch',
          ]).orThrow();
        } else {
          await repo.gitRepository.out(<String>[
            'switch',
            '--track',
            'origin/$upperBranch',
          ]).orThrow();
        }
        final MergeOutcome outcome = await repo.merge(
          'origin/$source',
          message: lower.merged
              ? 'Merge $feat into $upperBranch'
              : 'chore($topic): restack chain $upperTag on chain $lowerTag',
        );
        if (outcome == MergeOutcome.conflict) {
          final String what = lower.merged
              ? 'origin/$feat into $upperBranch'
              : 'chain $lowerTag into chain $upperTag';
          throw GateError(
            'restack: merging $what conflicts — resolve by hand with an '
            'Agent-Phase: human commit, then re-run',
          );
        }
        await repo.push(upperBranch);
      }
      if (retarget) {
        await gh.editPr(upper.number, base: feat).orThrow();
      }
      lines.add(
        'chain $upperTag: '
        '${<String>[if (retarget) 'retargeted to $feat', if (merge) 'merged origin/$source'].join(', ')}',
      );
    }
  } finally {
    await repo.gitRepository.out(<String>['switch', original]).orThrow();
  }

  for (int i = 0; i < chains.length; i++) {
    final PullRequest? pr = chainPrs[i];
    if (pr == null || !pr.merged) {
      continue;
    }
    final Issue? issue = await gh
        .findIssue(chainIssueTitle(topic, chains[i].tag, ''))
        .orThrow();
    if (issue != null && issue.open) {
      await gh
          .closeIssue(issue.number, comment: 'Accepted: ${pr.url} was merged.')
          .orThrow();
    }
    if (issue != null) {
      await setCard(board, issue.number, BoardStatus.done);
    }
  }
  return lines;
}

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
    final PullRequest? pr = prs[chainBranch(topic, chain.tag)];
    if (pr != null && (pr.ready || pr.merged)) {
      continue;
    }
    if (chain.isHuman) {
      say?.call('chain ${chain.tag} is run by hand — finish it, then re-run');
      return 1;
    }
    int rc = await runChain(chain.number);
    if (rc == chainInfraCode) {
      say?.call(
        'chain ${chain.tag} stopped on infrastructure; running it again',
      );
      rc = await runChain(chain.number);
    }
    if (rc != 0) {
      return rc;
    }
  }
  final Map<String, PullRequest> now = await gh
      .findPrs(headPrefix: featureBranch(topic))
      .orThrow();
  final PullRequest? feature = now[featureBranch(topic)];
  if (feature != null &&
      feature.base == HostProfile.current.baseBranch &&
      feature.isDraft &&
      feature.state == 'OPEN' &&
      await everyChainReady(gh, plan, except: 0, prs: now)) {
    await board?.ensureReady().orThrow();
    await finishStack(ws, plan, gh, board: board);
    say?.call('✔ every chain is ready: ${feature.url}');
  }
  return 0;
}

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
