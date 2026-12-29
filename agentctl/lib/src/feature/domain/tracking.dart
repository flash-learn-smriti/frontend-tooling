library;

import 'package:agentctl/src/chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber, titleOfChain;
import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart' show renderFeaturePr;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/chain_issue.dart'
    show createChainIssue;
import 'package:agentctl/src/feature/domain/local_env.dart' show RepoFor;
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/milestone.dart' show daysFor, sizeFor;
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

part 'tracking_refresh.dart';

final RegExp _keyword = RegExp(
  r'\b(close[sd]?|fix(e[sd])?|resolve[sd]?)\s+#(\d+)\b',
  caseSensitive: false,
);

bool hasClosingKeyword(String body, int issue) =>
    _keyword.allMatches(body).any((RegExpMatch m) => m[3] == '$issue');

/// ponytail: Targets the default branch for a moment so GitHub links the
/// closing keyword, then retargets to its base; a merged or closed PR can't be
/// retargeted.
Future<bool> linkPr(
  GitHubRepositoryInterface gh,
  PullRequest pr,
  int issue, {
  String? base,
}) async {
  if (pr.state != 'OPEN' || pr.linkedIssues.contains(issue)) {
    return false;
  }
  final String home = base ?? pr.base;
  final String main = await gh.defaultBranch().orThrow();
  if (home == main) {
    throw GateError('#${pr.number} must not target $main');
  }
  if (!hasClosingKeyword(pr.body, issue)) {
    await gh
        .editPr(pr.number, body: '${pr.body.trimRight()}\n\nCloses #$issue\n')
        .orThrow();
  }
  try {
    await gh.editPr(pr.number, base: main).orThrow();
  } finally {
    await gh.editPr(pr.number, base: home).orThrow();
  }
  return true;
}

bool chainFinished(PullRequest? pr) => pr != null && (pr.ready || pr.merged);

BoardStatus chainStatus(PullRequest? pr, {bool issueOpen = true}) {
  if (pr == null) {
    return issueOpen ? BoardStatus.ready : BoardStatus.done;
  }
  if (pr.merged) {
    return BoardStatus.done;
  }
  if (pr.state == 'CLOSED') {
    return BoardStatus.ready;
  }
  return pr.isDraft ? BoardStatus.inProgress : BoardStatus.inReview;
}

Future<bool> setCard(
  BoardRepositoryInterface? board,
  int number,
  BoardStatus status,
) async {
  if (board == null || await board.status(number).orThrow() == status) {
    return false;
  }
  await board.setStatus(number, status).orThrow();
  return true;
}

Future<bool> closeMilestoneIfDone(
  GitHubRepositoryInterface gh,
  String? title,
) async {
  if (title == null) {
    return false;
  }
  final Milestone? milestone = await gh.findMilestone(title).orThrow();
  if (milestone == null || !milestone.open) {
    return false;
  }
  final List<Issue> issues = await gh.milestoneIssues(title).orThrow();
  if (issues.isEmpty || issues.any((Issue i) => i.open)) {
    return false;
  }
  await gh.closeMilestone(milestone.number).orThrow();
  return true;
}

typedef ChainSlot = ({DateTime start, DateTime target, int days, String size});

List<ChainSlot> scheduleChains(
  List<int> steps,
  DateTime start,
  int stepsPerDay,
) {
  final List<ChainSlot> slots = <ChainSlot>[];
  int before = 0;
  for (final int n in steps) {
    final int first = before ~/ stepsPerDay;
    final int through = before + n;
    int last = daysFor(through, stepsPerDay) - 1;
    if (last < first) {
      last = first;
    }
    slots.add((
      start: start.add(Duration(days: first)),
      target: start.add(Duration(days: last)),
      days: last - first + 1,
      size: sizeFor(n),
    ));
    before = through;
  }
  return slots;
}

String tickSteps(String body, Set<String> done) => body.replaceAllMapped(
  RegExp(r'^- \[[ xX]\] \[`(\d\d-\d\d)`\]', multiLine: true),
  (Match m) => '- [${done.contains(m[1]) ? 'x' : ' '}] [`${m[1]}`]',
);

Future<bool> syncChecklist(
  GitHubRepositoryInterface gh,
  int issue,
  Set<String> done,
) async {
  final String body = (await gh.issue(issue).orThrow()).body;
  final String ticked = tickSteps(body, done);
  if (ticked == body) {
    return false;
  }
  await gh.editIssue(issue, body: ticked).orThrow();
  return true;
}

final class ChainSync {
  const ChainSync({
    required this.tag,
    required this.feature,
    required this.issue,
    required this.pr,
    this.blocker,
    this.slot,
    this.priority,
    this.done,
  });
  final String tag;
  final int feature;
  final Issue issue;
  final PullRequest? pr;
  final int? blocker;
  final ChainSlot? slot;
  final String? priority;
  final Set<String>? done;
}

Future<List<String>> syncChain(
  GitHubRepositoryInterface gh,
  BoardRepositoryInterface? board,
  ChainSync sync,
) async {
  final List<String> lines = <String>[];
  final String tag = sync.tag;
  final PullRequest? pr = sync.pr;
  final Issue issue = sync.issue;
  final int n = issue.number;
  await gh.addSubIssue(sync.feature, n).orThrow();
  lines.addAll(await _blockerLines(gh, tag, n, sync.blocker));
  // ponytail: Links the PR to the issue before the card write, because the
  // board's own "PR linked" workflow moves the issue to In progress and would
  // overwrite the card.
  if (pr != null) {
    lines.addAll(await _prLinkLines(gh, tag, pr, n));
  }
  final BoardStatus status = chainStatus(pr, issueOpen: issue.open);
  if (await setCard(board, n, status)) {
    lines.add('chain $tag: #$n → ${status.name}');
  }
  final ChainSlot? slot = sync.slot;
  final String? priority = sync.priority;
  final bool hasFields = slot != null || priority != null;
  if (board != null && hasFields) {
    await _setChainFields(board, n, priority, slot);
  }
  final Set<String>? done = sync.done;
  if (done != null && await syncChecklist(gh, n, done)) {
    lines.add('chain $tag: #$n checklist ${done.length} done');
  }
  return lines;
}

Future<List<String>> _blockerLines(
  GitHubRepositoryInterface gh,
  String tag,
  int n,
  int? blocker,
) async {
  if (blocker == null ||
      (await gh.blockedBy(n).orThrow()).any((Issue b) => b.number == blocker)) {
    return const <String>[];
  }
  await gh.addBlockedBy(n, blocker).orThrow();
  return <String>['chain $tag: #$n blocked by #$blocker'];
}

Future<List<String>> _prLinkLines(
  GitHubRepositoryInterface gh,
  String tag,
  PullRequest pr,
  int n,
) async {
  final List<String> lines = <String>[];
  if (await linkPr(gh, pr, n)) {
    lines.add('chain $tag: ${pr.url} linked to #$n');
  }
  if (!pr.linkedIssues.contains(n) && pr.state != 'OPEN') {
    lines.add(
      'chain $tag: ${pr.url} is ${pr.state.toLowerCase()} and '
      'unlinked — link #$n by hand in its Development panel',
    );
  }
  return lines;
}

Future<void> _setChainFields(
  BoardRepositoryInterface board,
  int n,
  String? priority,
  ChainSlot? slot,
) async {
  await board
      .setFields(
        n,
        priority: priority,
        size: slot?.size,
        estimate: slot?.days,
        start: slot?.start,
        target: slot?.target,
      )
      .orThrow();
}

Future<Set<String>> doneSteps(Repo repo, String topic, String tag) async {
  final String branch = chainBranch(topic, tag);
  if (!await repo.remoteBranchExists(branch)) {
    return <String>{};
  }
  final String log = await repo.gitRepository.out(<String>[
    'log',
    '--format=%H%x1f%s%x1f%B%x1e',
    'origin/${featureBranch(topic)}..origin/$branch',
  ]).orThrow();
  return <String>{
    for (final TrailerCommit c in parseLog(log))
      if (c.topic == topic && c.chain == tag && c.phase == 'done') c.step!,
  };
}

Future<(List<ChainSlot>?, String?)> chainFields(
  BoardRepositoryInterface? board,
  Plan plan,
  int feature,
  AgentctlConfig? config, {
  required Clock clock,
}) async {
  if (board == null || config == null) {
    return (null, null);
  }
  final DateTime today = clock.now();
  final DateTime start =
      await board.startDate(feature).orThrow() ??
      DateTime.utc(today.year, today.month, today.day);
  return (
    scheduleChains(
      <int>[for (final Chain c in plan.chains) c.steps.length],
      start,
      config.stepsPerDay,
    ),
    await board.priority(feature).orThrow(),
  );
}
