part of 'tracking.dart';

// quality-ignore: computational-isolation — ghSync reads and writes each linked issue in turn because the issue number becomes the blocker of the next one
// quality-ignore: parameter-count — ghSync is the gate entry point and its repo factory, clock, board, config and reader are independent injected options
// quality-ignore: dependency-fan-out — _ChainIssues only forwards the workspace, parsed topic data, GitHub port, repo factory and reader to one issue creation call

Future<void> refreshFeaturePrChains(
  Workspace ws,
  Plan plan,
  GitHubRepositoryInterface gh,
  int? featureIssue, {
  String Function(String rel)? read,
}) async {
  final PullRequest? feature = await gh
      .findPr(
        head: featureBranch(plan.topic),
        base: HostProfile.current.baseBranch,
      )
      .orThrow();
  if (feature == null) {
    return;
  }
  final List<String> lines = <String>[];
  for (final Chain c in plan.chains) {
    final PullRequest? cp = await gh
        .findPr(head: chainBranch(plan.topic, c.tag))
        .orThrow();
    lines.add(_chainPrLine(c, cp));
  }
  final String body = renderFeaturePr(
    ws,
    Templates(ws, read: read),
    plan.topic,
    featureIssue,
    lines.join('\n'),
  );
  if (body != feature.body) {
    await gh.editPr(feature.number, body: body).orThrow();
  }
}

String _chainPrLine(Chain c, PullRequest? cp) {
  final String state = _chainPrState(cp);
  return '- [${cp?.merged ?? false ? 'x' : ' '}] ${c.tag} ${titleOfChain(c)} — '
      '${cp == null ? state : '${cp.url} ($state)'}';
}

String _chainPrState(PullRequest? cp) {
  if (cp == null) {
    return 'not started';
  }
  if (cp.merged) {
    return 'merged';
  }
  return cp.isDraft ? 'running' : 'ready for review';
}

Future<GateResult> ghSync(
  Workspace ws,
  String topic,
  GitHubRepositoryInterface gh,
  void Function(String line) say, {
  required RepoFor repoFor,
  required Clock clock,
  BoardRepositoryInterface? board,
  AgentctlConfig? config,
  String Function(String rel)? read,
}) async {
  final Repo repo = repoFor(ws, read: read);
  final Plan plan = Plan.load(ws, topic);
  final int feature =
      featureIssueNumber(ws.read(plan.requirements)) ??
      (throw GateError(
        '${plan.requirements} has no GitHub issue — fill the **GitHub issue** cell',
      ));
  await board?.ensureReady().orThrow();
  await repo.fetch();
  final (List<ChainSlot>? slots, String? priority) = await chainFields(
    board,
    plan,
    feature,
    config,
    clock: clock,
  );
  final List<String> lines = <String>[];
  void report(String line) {
    lines.add(line);
    say(line);
  }

  final _ChainIssues chainIssues = _ChainIssues(
    ws: ws,
    plan: plan,
    gh: gh,
    feature: feature,
    repoFor: repoFor,
    read: read,
  );
  int? blocker;
  for (final (int i, Chain c) in plan.chains.indexed) {
    final Issue issue = await chainIssues.ensure(c, report);
    final PullRequest? pr = await gh
        .findPr(head: chainBranch(topic, c.tag))
        .orThrow();
    final ChainSync sync = ChainSync(
      tag: c.tag,
      feature: feature,
      issue: issue,
      pr: pr,
      blocker: blocker,
      slot: slots?[i],
      priority: priority,
      done: await _doneFor(repo, topic, c, pr),
    );
    for (final String line in await syncChain(gh, board, sync)) {
      report(line);
    }
    blocker = issue.number;
  }

  await refreshFeaturePrChains(ws, plan, gh, feature, read: read);
  await _linkFeaturePr(gh, topic, feature, report);
  return GateResult(
    'gh-sync',
    ok: true,
    summary: lines.isEmpty ? 'GitHub is in sync' : lines.join('\n'),
  );
}

Future<Set<String>> _doneFor(
  Repo repo,
  String topic,
  Chain c,
  PullRequest? pr,
) async {
  if (chainFinished(pr)) {
    return <String>{for (final Step s in c.steps) s.id};
  }
  return doneSteps(repo, topic, c.tag);
}

Future<void> _linkFeaturePr(
  GitHubRepositoryInterface gh,
  String topic,
  int feature,
  void Function(String line) report,
) async {
  final PullRequest? pr = await gh
      .findPr(head: featureBranch(topic), base: HostProfile.current.baseBranch)
      .orThrow();
  if (pr != null && await linkPr(gh, pr, feature)) {
    report('${pr.url} linked to #$feature');
  }
}

final class _ChainIssues {
  _ChainIssues({
    required this.ws,
    required this.plan,
    required this.gh,
    required this.feature,
    required this.repoFor,
    required this.read,
  });

  final Workspace ws;
  final Plan plan;
  final GitHubRepositoryInterface gh;
  final int feature;
  final RepoFor repoFor;
  final String Function(String rel)? read;

  Future<Issue> ensure(Chain c, void Function(String line) report) async {
    Issue? found = await gh
        .findIssue(chainIssueTitle(plan.topic, c.tag, ''))
        .orThrow();
    if (found == null) {
      found = await createChainIssue(
        ws,
        plan,
        c,
        gh,
        feature,
        repoFor: repoFor,
        read: read,
      );
      report('chain ${c.tag}: created #${found.number}');
    }
    return gh.issue(found.number).orThrow();
  }
}
