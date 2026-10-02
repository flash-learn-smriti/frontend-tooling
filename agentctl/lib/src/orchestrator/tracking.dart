/// How chain and feature work shows on GitHub beside the code: issue ↔ PR
/// links, board cards, statuses and planning fields, milestones, and the
/// chain issue's step checklist. Every function is safe to re-run.
library;

import '../config.dart';
import '../milestone.dart' show daysFor, sizeFor;
import '../result.dart';
import '../spec.dart';
import '../workspace.dart';
import 'board.dart';
import 'github.dart';
import 'paths.dart';
import 'pr_body.dart' show renderFeaturePr;
import 'templates.dart';
import 'repo.dart';
import 'feature.dart' show createChainIssue;
import 'run_chain.dart' show chainIssueTitle, featureIssueNumber, titleOfChain;
import 'trailers.dart';

final _keyword = RegExp(
  r'\b(close[sd]?|fix(e[sd])?|resolve[sd]?)\s+#(\d+)\b',
  caseSensitive: false,
);

/// True when [body] carries a closing keyword for [issue].
bool hasClosingKeyword(String body, int issue) =>
    _keyword.allMatches(body).any((m) => m[3] == '$issue');

/// Puts [issue] in [pr]'s Development panel; true when it had to. GitHub links
/// a closing keyword only on a PR into the default branch, and the link
/// outlives a retarget: so the PR targets it for a moment, then [base] (its
/// own base by default). A base edit starts no CI (`pull_request` runs on
/// `opened`/`synchronize`). A merged or closed PR can't be retargeted.
Future<bool> linkPr(
  GitHub gh,
  PullRequest pr,
  int issue, {
  String? base,
}) async {
  if (pr.state != 'OPEN' || pr.linkedIssues.contains(issue)) return false;
  final home = base ?? pr.base;
  final main = await gh.defaultBranch();
  if (home == main) {
    throw GateError('#${pr.number} must not target $main');
  }
  if (!hasClosingKeyword(pr.body, issue)) {
    await gh.editPr(
      pr.number,
      body: '${pr.body.trimRight()}\n\nCloses #$issue\n',
    );
  }
  try {
    await gh.editPr(pr.number, base: main);
  } finally {
    await gh.editPr(pr.number, base: home);
  }
  return true;
}

/// The status a chain's issue and PR show on the board, from the PR: Ready
/// until it runs, In progress while a draft, In review once ready, Done once
/// merged. A closed issue without a merged PR is Done too.
BoardStatus chainStatus(PullRequest? pr, {bool issueOpen = true}) {
  if (pr == null) return issueOpen ? BoardStatus.ready : BoardStatus.done;
  if (pr.merged) return BoardStatus.done;
  if (pr.state == 'CLOSED') return BoardStatus.ready;
  return pr.isDraft ? BoardStatus.inProgress : BoardStatus.inReview;
}

/// Sets [number]'s card to [status] when it differs; puts it on the board
/// first. True when it wrote. A no-op without a board.
Future<bool> setCard(Board? board, int number, BoardStatus status) async {
  if (board == null || await board.status(number) == status) return false;
  await board.setStatus(number, status);
  return true;
}

/// The feature issue's card and, when it is open or merged, the feature PR's
/// card show [status].
Future<void> setFeatureStatus(
  GitHub gh,
  Board? board,
  String topic,
  int feature,
  BoardStatus status,
) async {
  if (board == null) return;
  await board.setStatus(feature, status);
  final pr = await gh.findPr(head: featureBranch(topic), base: 'dev');
  if (pr != null && pr.state != 'CLOSED') {
    await setCard(board, pr.number, status);
  }
}

/// Closes the milestone titled [title] once every issue in it is closed;
/// true when it did.
Future<bool> closeMilestoneIfDone(GitHub gh, String? title) async {
  if (title == null) return false;
  final milestone = await gh.findMilestone(title);
  if (milestone == null || !milestone.open) return false;
  final issues = await gh.milestoneIssues(title);
  if (issues.isEmpty || issues.any((i) => i.open)) return false;
  await gh.closeMilestone(milestone.number);
  return true;
}

/// One chain's slot in the feature's window.
typedef ChainSlot = ({DateTime start, DateTime target, int days, String size});

/// Chains back to back from [start], at [stepsPerDay]: a chain starts on the
/// day its first step falls and ends on the day its last one does, so the
/// slots fill the feature's own Start…Target window and may share a day.
List<ChainSlot> scheduleChains(
  List<int> steps,
  DateTime start,
  int stepsPerDay,
) {
  final slots = <ChainSlot>[];
  var before = 0;
  for (final n in steps) {
    final first = before ~/ stepsPerDay;
    final through = before + n;
    var last = daysFor(through, stepsPerDay) - 1;
    if (last < first) last = first;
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

/// [body]'s step checklist (`- [ ] [`CC-SS`](…)`) with exactly the [done]
/// steps ticked.
String tickSteps(String body, Set<String> done) => body.replaceAllMapped(
  RegExp(r'^- \[[ xX]\] \[`(\d\d-\d\d)`\]', multiLine: true),
  (m) => '- [${done.contains(m[1]) ? 'x' : ' '}] [`${m[1]}`]',
);

/// Ticks [issue]'s checklist to match [done]; true when the body changed.
Future<bool> syncChecklist(GitHub gh, int issue, Set<String> done) async {
  final body = (await gh.issue(issue)).body;
  final ticked = tickSteps(body, done);
  if (ticked == body) return false;
  await gh.editIssue(issue, body: ticked);
  return true;
}

/// Brings one chain's issue and PR in line: sub-issue of [feature], blocked
/// by [blocker], the [milestone], PR linked to the issue, both cards at the
/// PR's status, the [slot] and [priority] on the issue, the checklist ticked
/// to [done]. Returns one line per change.
Future<List<String>> syncChain(
  GitHub gh,
  Board? board, {
  required String tag,
  required int feature,
  required Issue issue,
  required PullRequest? pr,
  int? milestone,
  int? blocker,
  ChainSlot? slot,
  String? priority,
  Set<String>? done,
}) async {
  final lines = <String>[];
  final n = issue.number;
  await gh.addSubIssue(feature, n);
  if (milestone != null && issue.milestoneNumber != milestone) {
    await gh.setMilestone(n, milestone);
    lines.add('chain $tag: #$n milestoned');
  }
  if (blocker != null &&
      !(await gh.blockedBy(n)).any((b) => b.number == blocker)) {
    await gh.addBlockedBy(n, blocker);
    lines.add('chain $tag: #$n blocked by #$blocker');
  }
  // Link first: the board's own "PR linked" workflow moves the issue to In
  // progress, and the card write below has to come after it.
  if (pr != null) {
    if (await linkPr(gh, pr, n)) {
      lines.add('chain $tag: ${pr.url} linked to #$n');
    }
    if (!pr.linkedIssues.contains(n) && pr.state != 'OPEN') {
      lines.add(
        'chain $tag: ${pr.url} is ${pr.state.toLowerCase()} and '
        'unlinked — link #$n by hand in its Development panel',
      );
    }
    if (milestone != null) await gh.setMilestone(pr.number, milestone);
  }
  final status = chainStatus(pr, issueOpen: issue.open);
  if (await setCard(board, n, status)) {
    lines.add('chain $tag: #$n → ${status.name}');
  }
  if (pr != null && await setCard(board, pr.number, status)) {
    lines.add('chain $tag: ${pr.url} → ${status.name}');
  }
  if (board != null && (slot != null || priority != null)) {
    await board.setFields(
      n,
      priority: priority,
      size: slot?.size,
      estimate: slot?.days,
      start: slot?.start,
      target: slot?.target,
    );
  }
  if (done != null && await syncChecklist(gh, n, done)) {
    lines.add('chain $tag: #$n checklist ${done.length} done');
  }
  return lines;
}

/// The steps of [tag] with a `done` commit on `origin/<chain branch>`; empty
/// when the branch isn't pushed.
Future<Set<String>> doneSteps(Repo repo, String topic, String tag) async {
  final branch = chainBranch(topic, tag);
  if (!await repo.remoteBranchExists(branch)) return {};
  final log = await repo.git.out([
    'log',
    '--format=%H%x1f%s%x1f%B%x1e',
    'origin/${featureBranch(topic)}..origin/$branch',
  ]);
  return {
    for (final c in parseLog(log))
      if (c.topic == topic && c.chain == tag && c.phase == 'done') c.step!,
  };
}

/// The slot and priority each chain issue gets: the feature's Priority, and
/// [scheduleChains] from the feature's Start date (today when it has none).
Future<(List<ChainSlot>?, String?)> chainFields(
  Board? board,
  Plan plan,
  int feature,
  AgentctlConfig? config,
) async {
  if (board == null || config == null) return (null, null);
  final today = DateTime.now();
  final start =
      await board.startDate(feature) ??
      DateTime.utc(today.year, today.month, today.day);
  return (
    scheduleChains(
      [for (final c in plan.chains) c.steps.length],
      start,
      config.stepsPerDay,
    ),
    await board.priority(feature),
  );
}

/// Rewrites the feature PR's chain list: one line per chain of [plan] with
/// its PR and state. Leaves a body that already says so alone.
Future<void> refreshFeaturePrChains(
  Workspace ws,
  Plan plan,
  GitHub gh,
  int? featureIssue,
) async {
  final feature = await gh.findPr(head: featureBranch(plan.topic), base: 'dev');
  if (feature == null) return;
  final lines = <String>[];
  for (final c in plan.chains) {
    final cp = await gh.findPr(head: chainBranch(plan.topic, c.tag));
    final state = cp == null
        ? 'not started'
        : cp.merged
        ? 'merged'
        : cp.isDraft
        ? 'running'
        : 'ready for review';
    lines.add(
      '- [${cp?.merged ?? false ? 'x' : ' '}] ${c.tag} ${titleOfChain(c)} — '
      '${cp == null ? state : '${cp.url} ($state)'}',
    );
  }
  final body = renderFeaturePr(
    ws,
    Templates(ws),
    plan.topic,
    featureIssue,
    lines.join('\n'),
  );
  if (body != feature.body) await gh.editPr(feature.number, body: body);
}

/// Re-applies everything [syncChain] covers to every chain of [topic],
/// opening the issue of a chain planned after `publish-plan`, then rewrites
/// the feature PR's chain list, links it to the feature issue and mirrors
/// its card. For a feature started before agentctl did all this, a chain
/// added late, or after a hand edit.
Future<GateResult> ghSync(
  Workspace ws,
  String topic,
  GitHub gh,
  void Function(String line) say, {
  Board? board,
  AgentctlConfig? config,
}) async {
  final plan = Plan.load(ws, topic);
  final feature =
      featureIssueNumber(ws.read(plan.requirements)) ??
      (throw GateError(
        '${plan.requirements} has no GitHub issue — fill the **GitHub issue** cell',
      ));
  await board?.ensureReady();
  final repo = Repo(ws);
  await repo.fetch();
  final milestone = (await gh.issue(feature)).milestoneNumber;
  final (slots, priority) = await chainFields(board, plan, feature, config);
  final lines = <String>[];
  void report(String line) {
    lines.add(line);
    say(line);
  }

  int? blocker;
  for (final (i, c) in plan.chains.indexed) {
    var found = await gh.findIssue(chainIssueTitle(topic, c.tag, ''));
    if (found == null) {
      found = await createChainIssue(ws, plan, c, gh, feature);
      report('chain ${c.tag}: created #${found.number}');
    }
    final issue = await gh.issue(found.number);
    final pr = await gh.findPr(head: chainBranch(topic, c.tag));
    // A finished human chain has no `done` commits to read.
    final finished = pr != null && (pr.ready || pr.merged);
    for (final line in await syncChain(
      gh,
      board,
      tag: c.tag,
      feature: feature,
      issue: issue,
      pr: pr,
      milestone: milestone,
      blocker: blocker,
      slot: slots?[i],
      priority: priority,
      done: finished
          ? {for (final s in c.steps) s.id}
          : await doneSteps(repo, topic, c.tag),
    )) {
      report(line);
    }
    blocker = issue.number;
  }

  await refreshFeaturePrChains(ws, plan, gh, feature);
  final pr = await gh.findPr(head: featureBranch(topic), base: 'dev');
  if (pr != null) {
    if (await linkPr(gh, pr, feature)) report('${pr.url} linked to #$feature');
    if (milestone != null) await gh.setMilestone(pr.number, milestone);
    final status = pr.merged ? BoardStatus.done : await board?.status(feature);
    if (status != null && await setCard(board, pr.number, status)) {
      report('${pr.url} → ${status.name}');
    }
  }
  return GateResult(
    'gh-sync',
    ok: true,
    summary: lines.isEmpty ? 'GitHub is in sync' : lines.join('\n'),
  );
}
