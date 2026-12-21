part of 'tracking.dart';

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
    final String state = cp == null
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

  int? blocker;
  for (final (int i, Chain c) in plan.chains.indexed) {
    Issue? found = await gh
        .findIssue(chainIssueTitle(topic, c.tag, ''))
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
    final Issue issue = await gh.issue(found.number).orThrow();
    final PullRequest? pr = await gh
        .findPr(head: chainBranch(topic, c.tag))
        .orThrow();
    final bool finished = pr != null && (pr.ready || pr.merged);
    for (final String line in await syncChain(
      gh,
      board,
      tag: c.tag,
      feature: feature,
      issue: issue,
      pr: pr,
      blocker: blocker,
      slot: slots?[i],
      priority: priority,
      done: finished
          ? <String>{for (final Step s in c.steps) s.id}
          : await doneSteps(repo, topic, c.tag),
    )) {
      report(line);
    }
    blocker = issue.number;
  }

  await refreshFeaturePrChains(ws, plan, gh, feature, read: read);
  final PullRequest? pr = await gh
      .findPr(head: featureBranch(topic), base: HostProfile.current.baseBranch)
      .orThrow();
  if (pr != null) {
    if (await linkPr(gh, pr, feature)) {
      report('${pr.url} linked to #$feature');
    }
  }
  return GateResult(
    'gh-sync',
    ok: true,
    summary: lines.isEmpty ? 'GitHub is in sync' : lines.join('\n'),
  );
}
