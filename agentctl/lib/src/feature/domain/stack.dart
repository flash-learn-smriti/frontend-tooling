import '../../chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber;
import '../../chain/domain/exit_codes.dart' show chainInfraCode;
import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../github/domain/entities/board_config.dart' show BoardStatus;
import '../../github/domain/entities/github_entities.dart';
import '../../github/domain/repositories/board_repository_interface.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../plan/domain/spec.dart';
import '../../reporting/domain/estimates.dart';
import '../../workspace/domain/repo.dart';
import '../../workspace/domain/workspace.dart';
import 'tracking.dart';

/// Where chain [tag] branches from and what its PR targets, given the
/// previous chain's PR. Throws [GateError] naming the previous PR's URL when
/// it is missing, a draft, or closed unmerged.
({String baseRef, String prBase}) stackBase(
  String topic,
  String tag,
  PullRequest? previous,
) {
  final prev = (int.parse(tag) - 1).toString().padLeft(2, '0');
  if (previous == null) {
    throw GateError('chain $prev has no PR yet — run it first');
  }
  if (previous.merged) {
    final feat = featureBranch(topic);
    return (baseRef: 'origin/$feat', prBase: feat);
  }
  if (previous.ready) {
    final lower = chainBranch(topic, prev);
    return (baseRef: 'origin/$lower', prBase: lower);
  }
  if (previous.state == 'CLOSED') {
    throw GateError('chain $prev was closed without merging: ${previous.url}');
  }
  throw GateError('chain $prev is not ready yet: ${previous.url}');
}

/// Brings every chain branch of [topic] up to date with what's below it.
/// Returns one line per action taken. Throws [GateError] on a squash-merged,
/// closed-unmerged or out-of-order lower chain (before anything is pushed),
/// or on a conflict (nothing of that chain pushed). Merges and fast-forward
/// pushes only: history is never rewritten.
///
/// [prs] are the stack's PRs by head branch (`GitHubRepositoryInterface.findPrs`), when the
/// caller has just asked for them.
///
/// [running] is the branch of a chain that has already started: it is never
/// merged into (a merge mid-step would land lower-chain lines in the step's
/// diff), only retargeted; the merge waits for the next restack. It also lets
/// restack run on a dirty tree, where no branch is switched and nothing is
/// merged at all.
Future<List<String>> restack(
  Workspace ws,
  String topic,
  Plan plan,
  GitHubRepositoryInterface gh, {
  String? running,
  BoardRepositoryInterface? board,
  Map<String, PullRequest>? prs,
  required Repo repo,
}) async {
  final dirty = await repo.pending();
  if (dirty.isNotEmpty && running == null) {
    throw GateError(
      'uncommitted changes — commit or discard them before restacking:\n'
      '${dirty.take(10).map((c) => '  $c').join('\n')}',
    );
  }
  await repo.fetch();
  final feat = featureBranch(topic);
  final chains = plan.chains;
  // One query for the whole stack, unless the caller already has it.
  final found = prs ?? await gh.findPrs(headPrefix: feat).orThrow();
  final chainPrs = [for (final c in chains) found[chainBranch(topic, c.tag)]];

  for (var i = 0; i + 1 < chains.length; i++) {
    final (lower, upper) = (chainPrs[i], chainPrs[i + 1]);
    final (lowerTag, upperTag) = (chains[i].tag, chains[i + 1].tag);
    if (lower == null) continue;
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

  final lines = <String>[];
  final original = await repo.gitRepository.branch().orThrow();
  try {
    for (var i = 0; i + 1 < chains.length; i++) {
      final (lower, upper) = (chainPrs[i], chainPrs[i + 1]);
      if (lower == null || upper == null || upper.merged) continue;
      final (lowerTag, upperTag) = (chains[i].tag, chains[i + 1].tag);
      final lowerBranch = chainBranch(topic, lowerTag);
      final upperBranch = chainBranch(topic, upperTag);
      if (!await repo.remoteBranchExists(upperBranch)) continue;

      // What the upper chain must contain: the feature branch once the lower
      // chain is merged, else the lower chain's own branch (hand fixes).
      final source = lower.merged ? feat : lowerBranch;
      final retarget = lower.merged && upper.base == lowerBranch;
      final merge =
          dirty.isEmpty &&
          upperBranch != running &&
          !await repo.isAncestor('origin/$source', 'origin/$upperBranch');
      if (!merge && !retarget) continue;

      if (merge) {
        if (await repo.gitRepository.branchExists(upperBranch).orThrow()) {
          await repo.gitRepository.out(['switch', upperBranch]).orThrow();
          await repo.gitRepository.out([
            'merge',
            '--ff-only',
            'origin/$upperBranch',
          ]).orThrow();
        } else {
          await repo.gitRepository.out([
            'switch',
            '--track',
            'origin/$upperBranch',
          ]).orThrow();
        }
        final outcome = await repo.merge(
          'origin/$source',
          message: lower.merged
              ? 'Merge $feat into $upperBranch'
              : 'chore($topic): restack chain $upperTag on chain $lowerTag',
        );
        if (outcome == MergeOutcome.conflict) {
          final what = lower.merged
              ? 'origin/$feat into $upperBranch'
              : 'chain $lowerTag into chain $upperTag';
          throw GateError(
            'restack: merging $what conflicts — resolve by hand with an '
            'Agent-Phase: human commit, then re-run',
          );
        }
        await repo.push(upperBranch);
      }
      // After the push, so a failed merge leaves the PR to be found again.
      if (retarget) await gh.editPr(upper.number, base: feat).orThrow();
      lines.add(
        'chain $upperTag: '
        '${[if (retarget) 'retargeted to $feat', if (merge) 'merged origin/$source'].join(', ')}',
      );
    }
  } finally {
    await repo.gitRepository.out(['switch', original]).orThrow();
  }

  for (var i = 0; i < chains.length; i++) {
    final pr = chainPrs[i];
    if (pr == null || !pr.merged) continue;
    final issue = await gh
        .findIssue(chainIssueTitle(topic, chains[i].tag, ''))
        .orThrow();
    if (issue != null && issue.open) {
      await gh
          .closeIssue(issue.number, comment: 'Accepted: ${pr.url} was merged.')
          .orThrow();
    }
    if (issue != null) await setCard(board, issue.number, BoardStatus.done);
  }
  return lines;
}

/// Runs every chain of [topic] whose PR is neither ready nor merged, in order,
/// via [runChain]; returns the first non-zero exit code (75 included), or 0.
/// A chain that exits [chainInfraCode] runs once more.
/// A chain run by hand that is unfinished ends the run: it is yours to finish.
/// Once every chain is ready, a feature PR still a draft gets [finishStack]
/// (a last chain run by hand has no wrap-up to do it).
Future<int> featureRun(
  Workspace ws,
  String topic, {
  required GitHubRepositoryInterface gh,
  required Future<int> Function(int chain) runChain,
  BoardRepositoryInterface? board,
  void Function(String line)? say,
}) async {
  final plan = Plan.load(ws, topic);
  final prs = await gh.findPrs(headPrefix: featureBranch(topic)).orThrow();
  for (final chain in plan.chains) {
    final pr = prs[chainBranch(topic, chain.tag)];
    if (pr != null && (pr.ready || pr.merged)) continue;
    if (chain.isHuman) {
      say?.call('chain ${chain.tag} is run by hand — finish it, then re-run');
      return 1;
    }
    var rc = await runChain(chain.number);
    // Infrastructure stopped it: nothing to fix, so once more unchanged.
    if (rc == chainInfraCode) {
      say?.call(
        'chain ${chain.tag} stopped on infrastructure; running it again',
      );
      rc = await runChain(chain.number);
    }
    if (rc != 0) return rc;
  }
  // The chains moved while they ran: ask again, once, for them and the feature PR.
  final now = await gh.findPrs(headPrefix: featureBranch(topic)).orThrow();
  final feature = now[featureBranch(topic)];
  if (feature != null &&
      feature.base == 'dev' &&
      feature.isDraft &&
      feature.state == 'OPEN' &&
      await everyChainReady(gh, plan, except: 0, prs: now)) {
    await board?.ensureReady().orThrow();
    await finishStack(ws, plan, gh, board: board);
    say?.call('✔ every chain is ready: ${feature.url}');
  }
  return 0;
}

/// Once every chain of [plan] is ready or merged: marks the feature PR into
/// dev ready — the bottom of the stack, reviewed first and merged last —
/// moves the feature's card to In review and posts the drift report.
Future<void> finishStack(
  Workspace ws,
  Plan plan,
  GitHubRepositoryInterface gh, {
  BoardRepositoryInterface? board,
}) async {
  final pr = await gh
      .findPr(head: featureBranch(plan.topic), base: 'dev')
      .orThrow();
  if (pr != null && pr.isDraft && pr.state == 'OPEN') {
    await gh.markReady(pr.number).orThrow();
  }
  final feature = featureIssueNumber(ws.read(plan.requirements));
  if (feature == null) return;
  await board?.setStatus(feature, BoardStatus.inReview).orThrow();
  await commentDrift(ws, plan, gh, feature);
}

/// The drift report on the [feature] issue, from the actuals requirements.md
/// records; nothing without them.
Future<void> commentDrift(
  Workspace ws,
  Plan plan,
  GitHubRepositoryInterface gh,
  int feature,
) async {
  final doc = ws.read(plan.requirements);
  final days = frontmatterNumber(doc, 'actual_days');
  final perDay = frontmatterNumber(doc, 'steps_per_day_actual');
  final steps = frontmatterNumber(doc, 'planned_steps');
  if (days == null || perDay == null || steps == null) return;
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

/// True when every chain of [plan] other than [except] has a PR that is ready
/// or merged.
Future<bool> everyChainReady(
  GitHubRepositoryInterface gh,
  Plan plan, {
  required int except,
  Map<String, PullRequest>? prs,
}) async {
  final found =
      prs ?? await gh.findPrs(headPrefix: featureBranch(plan.topic)).orThrow();
  for (final c in plan.chains) {
    if (c.number == except) continue;
    final pr = found[chainBranch(plan.topic, c.tag)];
    if (pr == null || !(pr.ready || pr.merged)) return false;
  }
  return true;
}
